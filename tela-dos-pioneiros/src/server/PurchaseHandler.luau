--!strict
-- Compra de pixels por Robux usando um sistema de créditos:
--   1. O jogador escolhe um pixel e uma cor e pede para pintar.
--   2. Sem crédito, o servidor abre o prompt do Developer Product (1 Robux).
--   3. ProcessReceipt adiciona 1 crédito de forma durável (com deduplicação
--      por PurchaseId) e só então responde PurchaseGranted.
--   4. O crédito é consumido para colocar o pixel. Se o pixel escolhido foi
--      tomado nesse meio tempo, o crédito fica guardado para outro pixel —
--      o jogador nunca perde Robux.

local DataStoreService = game:GetService("DataStoreService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))

export type PendingSelection = { canvasId: string, index: number, colorIndex: number }

type CreditsRecord = { n: number, r: { string } } -- n = créditos, r = últimos PurchaseIds

local MAX_RECEIPTS_REMEMBERED = 100

local PurchaseHandler = {}

local creditsStore = DataStoreService:GetDataStore("TelaCredits_v1")
local creditsCache: { [number]: number } = {}
local pendingByUserId: { [number]: PendingSelection } = {}

-- Definido em init(): tenta colocar o pixel pendente depois de uma compra.
local placePendingCallback: (userId: number) -> () = function() end

local function creditsKey(userId: number): string
	return `credits_{userId}`
end

local function updateCredits(userId: number, transform: (CreditsRecord) -> (CreditsRecord?, boolean)): boolean
	local applied = false
	local ok = pcall(function()
		creditsStore:UpdateAsync(creditsKey(userId), function(current)
			local record: CreditsRecord = if typeof(current) == "table"
				then { n = tonumber(current.n) or 0, r = if typeof(current.r) == "table" then current.r else {} }
				else { n = 0, r = {} }
			local newRecord, didApply = transform(record)
			applied = didApply
			if newRecord == nil then
				-- Cancela a escrita mantendo o valor atual.
				return current
			end
			return newRecord
		end)
	end)
	if ok and applied then
		return true
	end
	return false
end

function PurchaseHandler.getCredits(userId: number): number
	return creditsCache[userId] or 0
end

local function refreshCredits(userId: number)
	local ok, record = pcall(function()
		return creditsStore:GetAsync(creditsKey(userId))
	end)
	if ok and typeof(record) == "table" then
		creditsCache[userId] = tonumber(record.n) or 0
	else
		creditsCache[userId] = creditsCache[userId] or 0
	end
	local player = Players:GetPlayerByUserId(userId)
	if player then
		Remotes.CreditsChanged:FireClient(player, PurchaseHandler.getCredits(userId))
	end
end

-- Consome 1 crédito de forma durável. Retorna false se não havia crédito.
function PurchaseHandler.consumeCredit(userId: number): boolean
	local ok = updateCredits(userId, function(record)
		if record.n <= 0 then
			return nil, false
		end
		record.n -= 1
		return record, true
	end)
	if ok then
		creditsCache[userId] = math.max((creditsCache[userId] or 1) - 1, 0)
	end
	return ok
end

-- Devolve 1 crédito (usado se a gravação do pixel falhar após consumir).
function PurchaseHandler.refundCredit(userId: number)
	local ok = updateCredits(userId, function(record)
		record.n += 1
		return record, true
	end)
	if ok then
		creditsCache[userId] = (creditsCache[userId] or 0) + 1
	end
end

function PurchaseHandler.setPending(userId: number, selection: PendingSelection?)
	pendingByUserId[userId] = selection
end

function PurchaseHandler.getPending(userId: number): PendingSelection?
	return pendingByUserId[userId]
end

function PurchaseHandler.notifyCredits(userId: number)
	local player = Players:GetPlayerByUserId(userId)
	if player then
		Remotes.CreditsChanged:FireClient(player, PurchaseHandler.getCredits(userId))
	end
end

local function processReceipt(receiptInfo): Enum.ProductPurchaseDecision
	if receiptInfo.ProductId ~= Config.PIXEL_PRODUCT_ID then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	local userId = receiptInfo.PlayerId
	local purchaseId = tostring(receiptInfo.PurchaseId)

	local ok = updateCredits(userId, function(record)
		if table.find(record.r, purchaseId) then
			-- Recibo já processado antes: confirma sem dar crédito de novo.
			return nil, true
		end
		record.n += 1
		table.insert(record.r, purchaseId)
		while #record.r > MAX_RECEIPTS_REMEMBERED do
			table.remove(record.r, 1)
		end
		return record, true
	end)

	if not ok then
		-- Não conseguimos salvar: o Roblox vai tentar de novo mais tarde.
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	refreshCredits(userId)
	-- Se o jogador ainda tem um pixel selecionado, coloca automaticamente.
	task.spawn(placePendingCallback, userId)
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

function PurchaseHandler.promptPurchase(player: Player)
	MarketplaceService:PromptProductPurchase(player, Config.PIXEL_PRODUCT_ID)
end

function PurchaseHandler.init(onPlacePending: (userId: number) -> ())
	placePendingCallback = onPlacePending
	MarketplaceService.ProcessReceipt = processReceipt

	Players.PlayerAdded:Connect(function(player)
		task.spawn(refreshCredits, player.UserId)
	end)
	Players.PlayerRemoving:Connect(function(player)
		creditsCache[player.UserId] = nil
		pendingByUserId[player.UserId] = nil
	end)
end

return PurchaseHandler
