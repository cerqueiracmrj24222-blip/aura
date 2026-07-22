--!strict
-- Servidor do "Tela dos Pioneiros": monta o mundo minimalista, carrega as
-- telas do DataStore, valida pedidos de pintura e transmite os pixels.

local HttpService = game:GetService("HttpService")
local Lighting = game:GetService("Lighting")
local MessagingService = game:GetService("MessagingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))
local PixelStore = require(script.Parent.PixelStore)
local PurchaseHandler = require(script.Parent.PurchaseHandler)

local MESSAGING_TOPIC = "TDP_PixelPainted"
local PAINT_COOLDOWN_SECONDS = 0.4

local stores: { [string]: PixelStore.PixelStore } = {}
local lastPaintAt: { [number]: number } = {}

----------------------------------------------------------------------
-- Mundo minimalista
----------------------------------------------------------------------

local function buildLighting()
	Lighting.Ambient = Color3.fromRGB(200, 200, 200)
	Lighting.OutdoorAmbient = Color3.fromRGB(215, 215, 215)
	Lighting.Brightness = 2
	Lighting.ClockTime = 14
	Lighting.FogColor = Color3.fromRGB(245, 245, 245)
	Lighting.FogStart = 300
	Lighting.FogEnd = 900
end

-- As peças do mundo podem já existir no arquivo do place (visíveis no
-- Studio); só criamos as que estiverem faltando.
local function buildFloor()
	if workspace:FindFirstChild("Chao") == nil then
		local floor = Instance.new("Part")
		floor.Name = "Chao"
		floor.Anchored = true
		floor.Size = Vector3.new(2048, 4, 2048)
		floor.Position = Vector3.new(0, -2, 0)
		floor.Color = Color3.fromRGB(248, 248, 248)
		floor.Material = Enum.Material.SmoothPlastic
		floor.TopSurface = Enum.SurfaceType.Smooth
		floor.Parent = workspace
	end

	if workspace:FindFirstChild("Spawn") == nil then
		local spawnLocation = Instance.new("SpawnLocation")
		spawnLocation.Name = "Spawn"
		spawnLocation.Anchored = true
		spawnLocation.Size = Vector3.new(12, 1, 12)
		spawnLocation.Position = Vector3.new(0, 0.5, 0)
		spawnLocation.Color = Color3.fromRGB(240, 240, 240)
		spawnLocation.Material = Enum.Material.SmoothPlastic
		spawnLocation.Neutral = true
		spawnLocation.Duration = 0
		spawnLocation.Parent = workspace
	end
end

local function buildCanvasPart(canvas: Config.CanvasConfig): Part
	local studs = Config.CANVAS_SIZE_STUDS

	-- Moldura fina atrás da tela, para destacá-la do céu branco.
	if workspace:FindFirstChild(`Moldura_{canvas.id}`) == nil then
		local frame = Instance.new("Part")
		frame.Name = `Moldura_{canvas.id}`
		frame.Anchored = true
		frame.CanCollide = false
		frame.Size = Vector3.new(studs + 2, studs + 2, 0.5)
		frame.CFrame = CFrame.new(canvas.position) * CFrame.new(0, 0, 0.5)
		frame.Color = Color3.fromRGB(30, 30, 30)
		frame.Material = Enum.Material.SmoothPlastic
		frame.Parent = workspace
	end

	local part = workspace:FindFirstChild(`Tela_{canvas.id}`) :: Part?
	if part == nil then
		part = Instance.new("Part")
		part.Name = `Tela_{canvas.id}`
		part.Anchored = true
		part.CanCollide = false
		part.Size = Vector3.new(studs, studs, 0.5)
		part.CFrame = CFrame.new(canvas.position)
		part.Color = Color3.fromRGB(255, 255, 255)
		part.Material = Enum.Material.SmoothPlastic
		part.Parent = workspace
	end
	part:SetAttribute("CanvasId", canvas.id)
	part:SetAttribute("CanvasSize", canvas.size)

	return part
end

----------------------------------------------------------------------
-- Snapshot: envia o estado atual da tela para um cliente em pacotes
----------------------------------------------------------------------

local BYTES_PER_PIXEL = 5 -- u32 índice + u8 cor

local function streamSnapshot(player: Player, canvasId: string)
	local store = stores[canvasId]
	if not store then
		return
	end
	while not store.loaded do
		task.wait(0.25)
	end

	local batch = buffer.create(Config.SNAPSHOT_BATCH * BYTES_PER_PIXEL)
	local count = 0
	local myPixels: { number } = {}

	local function flush()
		if count == 0 then
			return
		end
		local trimmed = buffer.create(count * BYTES_PER_PIXEL)
		buffer.copy(trimmed, 0, batch, 0, count * BYTES_PER_PIXEL)
		Remotes.SnapshotChunk:FireClient(player, canvasId, trimmed)
		count = 0
	end

	for index, pixel in store.pixels do
		local offset = count * BYTES_PER_PIXEL
		buffer.writeu32(batch, offset, index)
		buffer.writeu8(batch, offset + 4, pixel.c)
		count += 1
		if pixel.o == player.UserId then
			table.insert(myPixels, index)
		end
		if count >= Config.SNAPSHOT_BATCH then
			flush()
			task.wait()
		end
	end
	flush()

	Remotes.SnapshotDone:FireClient(
		player,
		canvasId,
		myPixels,
		PurchaseHandler.getCredits(player.UserId),
		store.soldCount
	)
end

----------------------------------------------------------------------
-- Pintura
----------------------------------------------------------------------

local function broadcastPixel(canvasId: string, index: number, colorIndex: number, ownerUserId: number)
	Remotes.PixelPainted:FireAllClients(canvasId, index, colorIndex, ownerUserId)
	pcall(function()
		MessagingService:PublishAsync(MESSAGING_TOPIC, HttpService:JSONEncode({
			s = game.JobId,
			c = canvasId,
			i = index,
			k = colorIndex,
			o = ownerUserId,
		}))
	end)
end

-- Consome 1 crédito e grava o pixel. Pressupõe que o pixel está livre.
local function placeWithCredit(player: Player, canvasId: string, index: number, colorIndex: number): boolean
	local store = stores[canvasId]
	if not store or not PurchaseHandler.consumeCredit(player.UserId) then
		return false
	end
	if store:commit(index, colorIndex, player.UserId) then
		broadcastPixel(canvasId, index, colorIndex, player.UserId)
		PurchaseHandler.notifyCredits(player.UserId)
		return true
	end
	-- A gravação falhou: devolve o crédito para o jogador não perder Robux.
	PurchaseHandler.refundCredit(player.UserId)
	PurchaseHandler.notifyCredits(player.UserId)
	return false
end

-- Chamado pelo PurchaseHandler logo após uma compra ser confirmada.
local function placePendingAfterPurchase(userId: number)
	local player = Players:GetPlayerByUserId(userId)
	local pending = PurchaseHandler.getPending(userId)
	if not player or not pending then
		return
	end
	PurchaseHandler.setPending(userId, nil)

	local store = stores[pending.canvasId]
	if not store then
		return
	end
	local existing = store:get(pending.index)
	if existing then
		-- Alguém comprou esse pixel primeiro: o crédito fica guardado.
		Remotes.PaintResult:FireClient(player, false, "msg_pixel_sniped")
		return
	end
	if placeWithCredit(player, pending.canvasId, pending.index, pending.colorIndex) then
		Remotes.PaintResult:FireClient(player, true, "msg_bought")
	else
		Remotes.PaintResult:FireClient(player, false, "msg_commit_failed_credit")
	end
end

local function onRequestPaint(player: Player, canvasId: unknown, x: unknown, y: unknown, colorIndex: unknown)
	-- Validação dos argumentos vindos do cliente.
	if typeof(canvasId) ~= "string" or typeof(x) ~= "number" or typeof(y) ~= "number" or typeof(colorIndex) ~= "number" then
		return
	end
	local canvas = Config.getCanvas(canvasId)
	local store = stores[canvasId]
	if not canvas or not store or not store.loaded then
		Remotes.PaintResult:FireClient(player, false, "msg_loading")
		return
	end
	x, y, colorIndex = math.floor(x), math.floor(y), math.floor(colorIndex)
	if x < 0 or x >= canvas.size or y < 0 or y >= canvas.size then
		return
	end
	if not Config.PALETTE[colorIndex] then
		return
	end

	local now = os.clock()
	if now - (lastPaintAt[player.UserId] or 0) < PAINT_COOLDOWN_SECONDS then
		return
	end
	lastPaintAt[player.UserId] = now

	local index = y * canvas.size + x
	local existing = store:get(index)

	if existing and existing.o == player.UserId then
		-- Repintar o próprio pixel é grátis.
		if store:commit(index, colorIndex, player.UserId) then
			broadcastPixel(canvasId, index, colorIndex, player.UserId)
			Remotes.PaintResult:FireClient(player, true, "msg_repainted")
		else
			Remotes.PaintResult:FireClient(player, false, "msg_repaint_failed")
		end
		return
	end

	if existing then
		Remotes.PaintResult:FireClient(player, false, "msg_pixel_owned")
		return
	end

	-- Pixel livre: usa um crédito ou abre a compra de 1 Robux.
	if PurchaseHandler.getCredits(player.UserId) > 0 then
		if placeWithCredit(player, canvasId, index, colorIndex) then
			Remotes.PaintResult:FireClient(player, true, "msg_bought")
		else
			Remotes.PaintResult:FireClient(player, false, "msg_commit_failed")
		end
		return
	end

	if Config.PIXEL_PRODUCT_ID == 0 then
		Remotes.PaintResult:FireClient(player, false, "msg_product_not_configured")
		return
	end

	PurchaseHandler.setPending(player.UserId, { canvasId = canvasId, index = index, colorIndex = colorIndex })
	PurchaseHandler.promptPurchase(player)
end

----------------------------------------------------------------------
-- Sincronização entre servidores
----------------------------------------------------------------------

local function subscribeCrossServer()
	pcall(function()
		MessagingService:SubscribeAsync(MESSAGING_TOPIC, function(message)
			local ok, data = pcall(HttpService.JSONDecode, HttpService, message.Data)
			if not ok or typeof(data) ~= "table" or data.s == game.JobId then
				return
			end
			local store = stores[data.c]
			if store and typeof(data.i) == "number" and typeof(data.k) == "number" and typeof(data.o) == "number" then
				store:applyLocal(data.i, data.k, data.o)
				Remotes.PixelPainted:FireAllClients(data.c, data.i, data.k, data.o)
			end
		end)
	end)
end

----------------------------------------------------------------------
-- Inicialização
----------------------------------------------------------------------

buildLighting()
buildFloor()

for _, canvas in Config.CANVASES do
	if canvas.enabled then
		buildCanvasPart(canvas)
		local store = PixelStore.new(canvas.id, canvas.size)
		stores[canvas.id] = store
		task.spawn(function()
			store:load()
		end)
	end
end

PurchaseHandler.init(placePendingAfterPurchase)
subscribeCrossServer()

Remotes.RequestSnapshot.OnServerEvent:Connect(function(player, canvasId)
	if typeof(canvasId) == "string" then
		task.spawn(streamSnapshot, player, canvasId)
	end
end)

Remotes.RequestPaint.OnServerEvent:Connect(onRequestPaint)

Players.PlayerRemoving:Connect(function(player)
	lastPaintAt[player.UserId] = nil
end)

print("[TelaDosPioneiros] Servidor iniciado.")
