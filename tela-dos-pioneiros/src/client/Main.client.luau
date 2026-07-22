--!strict
-- Cliente do "Tela dos Pioneiros": menu branco minimalista, transição de
-- fade para a tela, câmera com zoom/arrastar, paleta de cores e compra.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Locale = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Locale"))
local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))
local CanvasRenderer = require(script.Parent:WaitForChild("CanvasRenderer"))

local LocalizationService = game:GetService("LocalizationService")

local localPlayer = Players.LocalPlayer

-- Idioma do jogador: português para "pt-*", inglês para o resto.
local localeId = localPlayer.LocaleId
if localeId == "" then
	localeId = LocalizationService.RobloxLocaleId
end
local LANG = Locale.languageFor(localeId)
local T = Locale.translator(LANG)
local playerGui = localPlayer:WaitForChild("PlayerGui")
local camera = workspace.CurrentCamera

local COLOR_INK = Color3.fromRGB(20, 20, 20)
local COLOR_GRAY = Color3.fromRGB(130, 130, 130)
local COLOR_HAIRLINE = Color3.fromRGB(224, 224, 224)

----------------------------------------------------------------------
-- Estado
----------------------------------------------------------------------

type Selection = { x: number, y: number }

local state = {
	view = "menu" :: "menu" | "canvas",
	canvas = nil :: Config.CanvasConfig?,
	renderer = nil :: CanvasRenderer.CanvasRenderer?,
	painted = {} :: { [number]: boolean }, -- pixels que já têm dono
	mine = {} :: { [number]: boolean }, -- pixels do jogador local
	soldCount = 0,
	credits = 0,
	loadingSnapshot = false,
	selection = nil :: Selection?,
	selectedColor = 5, -- começa no preto
	focusWorld = Vector3.zero,
	dist = 10,
	connections = {} :: { RBXScriptConnection },
}

----------------------------------------------------------------------
-- Helpers de UI
----------------------------------------------------------------------

local function new(className: string, props: { [string]: any }, parent: Instance?): any
	local instance = Instance.new(className)
	for key, value in props do
		(instance :: any)[key] = value
	end
	if parent then
		instance.Parent = parent
	end
	return instance
end

local function corner(parent: Instance, radius: number)
	new("UICorner", { CornerRadius = UDim.new(0, radius) }, parent)
end

local function stroke(parent: Instance, color: Color3, thickness: number): UIStroke
	return new("UIStroke", { Color = color, Thickness = thickness }, parent)
end

local function formatThousands(n: number): string
	local formatted = tostring(n)
	while true do
		local replaced
		formatted, replaced = formatted:gsub("^(-?%d+)(%d%d%d)", "%1.%2")
		if replaced == 0 then
			break
		end
	end
	return formatted
end

----------------------------------------------------------------------
-- Menu (a "área minimalista de tela branca")
----------------------------------------------------------------------

local menuGui = new("ScreenGui", {
	Name = "TelaMenu",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	DisplayOrder = 10,
}, playerGui)

local menuRoot: CanvasGroup = new("CanvasGroup", {
	Name = "Root",
	BackgroundColor3 = Color3.new(1, 1, 1),
	BorderSizePixel = 0,
	Size = UDim2.fromScale(1, 1),
}, menuGui)

local menuScale: UIScale = new("UIScale", { Scale = 1 }, menuRoot)

local menuColumn = new("Frame", {
	BackgroundTransparency = 1,
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromScale(1, 0.8),
}, menuRoot)

new("UIListLayout", {
	FillDirection = Enum.FillDirection.Vertical,
	HorizontalAlignment = Enum.HorizontalAlignment.Center,
	VerticalAlignment = Enum.VerticalAlignment.Center,
	Padding = UDim.new(0, 28),
	SortOrder = Enum.SortOrder.LayoutOrder,
}, menuColumn)

new("TextLabel", {
	LayoutOrder = 1,
	BackgroundTransparency = 1,
	Size = UDim2.new(1, 0, 0, 18),
	Font = Enum.Font.Gotham,
	Text = T("menu_tagline"),
	TextColor3 = COLOR_GRAY,
	TextSize = 13,
}, menuColumn)

new("TextLabel", {
	LayoutOrder = 2,
	BackgroundTransparency = 1,
	Size = UDim2.new(1, 0, 0, 52),
	Font = Enum.Font.GothamMedium,
	Text = Config.GAME_NAME,
	TextColor3 = COLOR_INK,
	TextSize = 44,
}, menuColumn)

local cardsRow = new("Frame", {
	LayoutOrder = 3,
	BackgroundTransparency = 1,
	Size = UDim2.new(1, 0, 0, 320),
}, menuColumn)

new("UIListLayout", {
	FillDirection = Enum.FillDirection.Horizontal,
	HorizontalAlignment = Enum.HorizontalAlignment.Center,
	VerticalAlignment = Enum.VerticalAlignment.Center,
	Padding = UDim.new(0, 24),
	SortOrder = Enum.SortOrder.LayoutOrder,
}, cardsRow)

local enterCanvas -- definida mais abaixo

local function buildCard(canvas: Config.CanvasConfig, order: number)
	local card = new("Frame", {
		LayoutOrder = order,
		BackgroundColor3 = Color3.new(1, 1, 1),
		Size = UDim2.fromOffset(270, 300),
	}, cardsRow)
	corner(card, 14)
	local cardStroke = stroke(card, COLOR_HAIRLINE, 1)

	new("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 24, 0, 34),
		Size = UDim2.new(1, -48, 0, 56),
		Font = Enum.Font.GothamMedium,
		Text = Locale.pick(canvas.name, LANG),
		TextColor3 = if canvas.enabled then COLOR_INK else COLOR_GRAY,
		TextSize = 24,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, card)

	new("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 24, 0, 100),
		Size = UDim2.new(1, -48, 0, 64),
		Font = Enum.Font.Gotham,
		Text = Locale.pick(canvas.description, LANG),
		TextColor3 = COLOR_GRAY,
		TextSize = 14,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
	}, card)

	new("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 24, 0, 170),
		Size = UDim2.new(1, -48, 0, 20),
		Font = Enum.Font.Gotham,
		Text = if canvas.enabled
			then T("card_stats", formatThousands(canvas.size * canvas.size))
			else "· · ·",
		TextColor3 = COLOR_GRAY,
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, card)

	local button: TextButton = new("TextButton", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -24),
		Size = UDim2.new(1, -48, 0, 48),
		BackgroundColor3 = if canvas.enabled then COLOR_INK else Color3.fromRGB(238, 238, 238),
		AutoButtonColor = canvas.enabled,
		Font = Enum.Font.GothamMedium,
		Text = if canvas.enabled then T("enter") else T("coming_soon"),
		TextColor3 = if canvas.enabled then Color3.new(1, 1, 1) else COLOR_GRAY,
		TextSize = 16,
	}, card)
	corner(button, 24)

	if canvas.enabled then
		button.MouseEnter:Connect(function()
			TweenService:Create(cardStroke, TweenInfo.new(0.15), { Color = COLOR_INK }):Play()
		end)
		button.MouseLeave:Connect(function()
			TweenService:Create(cardStroke, TweenInfo.new(0.15), { Color = COLOR_HAIRLINE }):Play()
		end)
		button.Activated:Connect(function()
			enterCanvas(canvas)
		end)
	end
end

for order, canvas in Config.CANVASES do
	buildCard(canvas, order)
end

----------------------------------------------------------------------
-- HUD da tela (paleta, compra, voltar)
----------------------------------------------------------------------

local hudGui = new("ScreenGui", {
	Name = "TelaHud",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	DisplayOrder = 5,
	Enabled = false,
}, playerGui)

local backButton: TextButton = new("TextButton", {
	Position = UDim2.fromOffset(20, 20),
	Size = UDim2.fromOffset(110, 40),
	BackgroundColor3 = Color3.new(1, 1, 1),
	Font = Enum.Font.GothamMedium,
	Text = T("back"),
	TextColor3 = COLOR_INK,
	TextSize = 15,
}, hudGui)
corner(backButton, 20)
stroke(backButton, COLOR_HAIRLINE, 1)

local titleLabel: TextLabel = new("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 20),
	Size = UDim2.fromOffset(420, 40),
	BackgroundColor3 = Color3.new(1, 1, 1),
	Font = Enum.Font.GothamMedium,
	Text = "",
	TextColor3 = COLOR_INK,
	TextSize = 15,
}, hudGui)
corner(titleLabel, 20)
stroke(titleLabel, COLOR_HAIRLINE, 1)

local toastLabel: TextLabel = new("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 72),
	Size = UDim2.fromOffset(460, 36),
	BackgroundColor3 = COLOR_INK,
	BackgroundTransparency = 1,
	Font = Enum.Font.Gotham,
	Text = "",
	TextColor3 = Color3.new(1, 1, 1),
	TextTransparency = 1,
	TextSize = 14,
}, hudGui)
corner(toastLabel, 18)

local bottomBar = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -20),
	Size = UDim2.fromOffset(660, 118),
	BackgroundColor3 = Color3.new(1, 1, 1),
}, hudGui)
corner(bottomBar, 16)
stroke(bottomBar, COLOR_HAIRLINE, 1)

local paletteFrame = new("Frame", {
	Position = UDim2.fromOffset(16, 14),
	Size = UDim2.fromOffset(420, 90),
	BackgroundTransparency = 1,
}, bottomBar)

new("UIGridLayout", {
	CellSize = UDim2.fromOffset(26, 26),
	CellPadding = UDim2.fromOffset(4, 4),
	SortOrder = Enum.SortOrder.LayoutOrder,
}, paletteFrame)

local swatchStrokes: { [number]: UIStroke } = {}

local function refreshPalette()
	for index, swatchStroke in swatchStrokes do
		swatchStroke.Color = if index == state.selectedColor then COLOR_INK else COLOR_HAIRLINE
		swatchStroke.Thickness = if index == state.selectedColor then 2 else 1
	end
end

for index, hex in Config.PALETTE do
	local swatch: TextButton = new("TextButton", {
		LayoutOrder = index,
		BackgroundColor3 = Color3.fromHex(hex),
		AutoButtonColor = false,
		Text = "",
	}, paletteFrame)
	corner(swatch, 7)
	swatchStrokes[index] = stroke(swatch, COLOR_HAIRLINE, 1)
	swatch.Activated:Connect(function()
		state.selectedColor = index
		refreshPalette()
	end)
end
refreshPalette()

local infoLabel: TextLabel = new("TextLabel", {
	Position = UDim2.fromOffset(452, 14),
	Size = UDim2.fromOffset(192, 34),
	BackgroundTransparency = 1,
	Font = Enum.Font.Gotham,
	Text = T("click_pixel_info"),
	TextColor3 = COLOR_GRAY,
	TextSize = 13,
	TextWrapped = true,
}, bottomBar)

local actionButton: TextButton = new("TextButton", {
	Position = UDim2.fromOffset(452, 52),
	Size = UDim2.fromOffset(192, 40),
	BackgroundColor3 = COLOR_INK,
	Font = Enum.Font.GothamMedium,
	Text = "—",
	TextColor3 = Color3.new(1, 1, 1),
	TextSize = 14,
}, bottomBar)
corner(actionButton, 20)

local creditsLabel: TextLabel = new("TextLabel", {
	Position = UDim2.fromOffset(452, 94),
	Size = UDim2.fromOffset(192, 16),
	BackgroundTransparency = 1,
	Font = Enum.Font.Gotham,
	Text = "",
	TextColor3 = COLOR_GRAY,
	TextSize = 12,
}, bottomBar)

----------------------------------------------------------------------
-- Feedback
----------------------------------------------------------------------

local toastToken = 0

local function showToast(message: string)
	toastToken += 1
	local myToken = toastToken
	toastLabel.Text = message
	TweenService:Create(toastLabel, TweenInfo.new(0.2), {
		BackgroundTransparency = 0.1,
		TextTransparency = 0,
	}):Play()
	task.delay(3, function()
		if toastToken == myToken then
			TweenService:Create(toastLabel, TweenInfo.new(0.4), {
				BackgroundTransparency = 1,
				TextTransparency = 1,
			}):Play()
		end
	end)
end

local function refreshTitle()
	local canvas = state.canvas
	if not canvas then
		return
	end
	local total = canvas.size * canvas.size
	local suffix = if state.loadingSnapshot
		then T("loading_pixels")
		else T("sold_counter", formatThousands(state.soldCount), formatThousands(total))
	titleLabel.Text = `{Locale.pick(canvas.name, LANG)}   ·   {suffix}`
end

local function refreshAction()
	local canvas = state.canvas
	local selection = state.selection
	creditsLabel.Text = if state.credits > 0 then T("credits_stored", state.credits) else ""
	if not canvas or not selection then
		infoLabel.Text = T("click_pixel_info")
		actionButton.Text = T("select_pixel")
		actionButton.BackgroundColor3 = Color3.fromRGB(238, 238, 238)
		actionButton.TextColor3 = COLOR_GRAY
		actionButton.Active = false
		return
	end
	local index = selection.y * canvas.size + selection.x
	infoLabel.Text = T("pixel_at", selection.x, selection.y)
	actionButton.Active = true
	actionButton.BackgroundColor3 = COLOR_INK
	actionButton.TextColor3 = Color3.new(1, 1, 1)
	if state.mine[index] then
		actionButton.Text = T("repaint_free")
	elseif state.painted[index] then
		infoLabel.Text ..= T("has_owner_suffix")
		actionButton.Text = T("pixel_taken_button")
		actionButton.BackgroundColor3 = Color3.fromRGB(238, 238, 238)
		actionButton.TextColor3 = COLOR_GRAY
		actionButton.Active = false
	elseif state.credits > 0 then
		actionButton.Text = T("use_credit")
	else
		actionButton.Text = T("buy_one_robux")
	end
end

----------------------------------------------------------------------
-- Câmera (zoom com scroll, arrastar com botão direito/meio)
----------------------------------------------------------------------

local function canvasPartOf(canvas: Config.CanvasConfig): Part?
	return workspace:FindFirstChild(`Tela_{canvas.id}`) :: Part?
end

local function maxDistFor(part: Part): number
	local halfSpan = math.max(part.Size.X, part.Size.Y) / 2
	return halfSpan / math.tan(math.rad(camera.FieldOfView / 2)) * 1.15
end

local function clampFocus(part: Part, focus: Vector3): Vector3
	local localPoint = part.CFrame:PointToObjectSpace(focus)
	local clamped = Vector3.new(
		math.clamp(localPoint.X, -part.Size.X / 2, part.Size.X / 2),
		math.clamp(localPoint.Y, -part.Size.Y / 2, part.Size.Y / 2),
		-part.Size.Z / 2
	)
	return part.CFrame:PointToWorldSpace(clamped)
end

local function updateCamera(part: Part)
	local normal = part.CFrame.LookVector
	camera.CFrame = CFrame.lookAt(state.focusWorld + normal * state.dist, state.focusWorld, part.CFrame.UpVector)
end

-- Interseção do raio do mouse com o plano da tela.
local function mouseHitOnCanvas(part: Part, screenX: number, screenY: number): Vector3?
	local ray = camera:ViewportPointToRay(screenX, screenY)
	local normal = part.CFrame.LookVector
	local denom = ray.Direction:Dot(normal)
	if math.abs(denom) < 1e-6 then
		return nil
	end
	local planePoint = part.Position + normal * (part.Size.Z / 2)
	local t = (planePoint - ray.Origin):Dot(normal) / denom
	if t < 0 then
		return nil
	end
	return ray.Origin + ray.Direction * t
end

----------------------------------------------------------------------
-- Entrar/sair da tela
----------------------------------------------------------------------

local function disconnectAll()
	for _, connection in state.connections do
		connection:Disconnect()
	end
	table.clear(state.connections)
end

local function fadeMenu(visible: boolean, callback: (() -> ())?)
	menuGui.Enabled = true
	local info = TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	menuRoot.GroupTransparency = if visible then 1 else 0
	menuScale.Scale = if visible then 1.06 else 1
	local tween = TweenService:Create(menuRoot, info, { GroupTransparency = if visible then 0 else 1 })
	TweenService:Create(menuScale, info, { Scale = if visible then 1 else 1.06 }):Play()
	tween:Play()
	tween.Completed:Once(function()
		if not visible then
			menuGui.Enabled = false
		end
		if callback then
			callback()
		end
	end)
end

local function leaveCanvas()
	if state.view ~= "canvas" then
		return
	end
	state.view = "menu"
	disconnectAll()
	if state.renderer then
		state.renderer:destroy()
		state.renderer = nil
	end
	state.canvas = nil
	state.selection = nil
	table.clear(state.painted)
	table.clear(state.mine)
	hudGui.Enabled = false
	camera.CameraType = Enum.CameraType.Custom
	fadeMenu(true)
end

enterCanvas = function(canvas: Config.CanvasConfig)
	if state.view ~= "menu" then
		return
	end
	local part = canvasPartOf(canvas)
	if not part then
		return
	end

	state.view = "canvas"
	state.canvas = canvas
	state.loadingSnapshot = true
	state.soldCount = 0
	state.selection = nil
	table.clear(state.painted)
	table.clear(state.mine)

	state.renderer = CanvasRenderer.new(part, canvas.size)
	Remotes.RequestSnapshot:FireServer(canvas.id)

	-- Câmera enquadrando a tela inteira.
	camera.CameraType = Enum.CameraType.Scriptable
	state.focusWorld = clampFocus(part, part.Position)
	state.dist = maxDistFor(part)
	updateCamera(part)

	refreshTitle()
	refreshAction()
	hudGui.Enabled = true

	-- Transição: o menu branco se dissolve revelando a tela.
	fadeMenu(false)

	-- Interações desta sessão de tela.
	local dragging = false
	local clickStart: Vector2? = nil

	table.insert(state.connections, RunService.RenderStepped:Connect(function()
		updateCamera(part)
	end))

	table.insert(state.connections, UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch then
			clickStart = Vector2.new(input.Position.X, input.Position.Y)
		elseif input.UserInputType == Enum.UserInputType.MouseButton2
			or input.UserInputType == Enum.UserInputType.MouseButton3 then
			dragging = true
		elseif input.KeyCode == Enum.KeyCode.Escape then
			leaveCanvas()
		end
	end))

	table.insert(state.connections, UserInputService.InputEnded:Connect(function(input, _processed)
		if input.UserInputType == Enum.UserInputType.MouseButton2
			or input.UserInputType == Enum.UserInputType.MouseButton3 then
			dragging = false
		elseif (input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch) and clickStart then
			local endPos = Vector2.new(input.Position.X, input.Position.Y)
			local moved = (endPos - clickStart).Magnitude
			clickStart = nil
			if moved > 6 then
				return
			end
			-- Clique simples: seleciona o pixel sob o cursor.
			local hit = mouseHitOnCanvas(part, endPos.X, endPos.Y)
			local renderer = state.renderer
			if hit and renderer then
				local x, y = renderer:worldToPixel(hit)
				if x and y then
					state.selection = { x = x, y = y }
					renderer:setCursor(x, y)
					refreshAction()
				end
			end
		end
	end))

	table.insert(state.connections, UserInputService.InputChanged:Connect(function(input, processed)
		if input.UserInputType == Enum.UserInputType.MouseWheel and not processed then
			-- Zoom em direção ao cursor.
			local mouse = UserInputService:GetMouseLocation()
			local hit = mouseHitOnCanvas(part, mouse.X, mouse.Y)
			local oldDist = state.dist
			local factor = if input.Position.Z > 0 then 0.82 else 1 / 0.82
			state.dist = math.clamp(oldDist * factor, 1.5, maxDistFor(part))
			if hit then
				local scale = state.dist / oldDist
				state.focusWorld = clampFocus(part, hit + (state.focusWorld - hit) * scale)
			end
		elseif input.UserInputType == Enum.UserInputType.MouseMovement and dragging then
			-- Arrastar para mover a vista.
			local viewportY = camera.ViewportSize.Y
			local worldPerPixel = 2 * state.dist * math.tan(math.rad(camera.FieldOfView / 2)) / viewportY
			local delta = input.Delta
			local move = camera.CFrame.RightVector * (-delta.X * worldPerPixel)
				+ camera.CFrame.UpVector * (delta.Y * worldPerPixel)
			state.focusWorld = clampFocus(part, state.focusWorld + move)
		end
	end))
end

----------------------------------------------------------------------
-- Botões e remotes
----------------------------------------------------------------------

backButton.Activated:Connect(leaveCanvas)

actionButton.Activated:Connect(function()
	local canvas = state.canvas
	local selection = state.selection
	if not canvas or not selection or not actionButton.Active then
		return
	end
	Remotes.RequestPaint:FireServer(canvas.id, selection.x, selection.y, state.selectedColor)
end)

Remotes.SnapshotChunk.OnClientEvent:Connect(function(canvasId: string, packed: buffer)
	local canvas = state.canvas
	local renderer = state.renderer
	if canvas and renderer and canvas.id == canvasId then
		renderer:applyBuffer(packed, function(index)
			state.painted[index] = true
		end)
	end
end)

Remotes.SnapshotDone.OnClientEvent:Connect(function(canvasId: string, myPixels: { number }, credits: number, soldCount: number)
	local canvas = state.canvas
	if not canvas or canvas.id ~= canvasId then
		return
	end
	for _, index in myPixels do
		state.mine[index] = true
	end
	state.credits = credits
	state.soldCount = soldCount
	state.loadingSnapshot = false
	refreshTitle()
	refreshAction()
end)

Remotes.PixelPainted.OnClientEvent:Connect(function(canvasId: string, index: number, colorIndex: number, ownerUserId: number)
	local canvas = state.canvas
	local renderer = state.renderer
	if not canvas or not renderer or canvas.id ~= canvasId then
		return
	end
	renderer:setPixel(index, colorIndex)
	if not state.painted[index] then
		state.painted[index] = true
		state.soldCount += 1
	end
	if ownerUserId == localPlayer.UserId then
		state.mine[index] = true
	end
	refreshTitle()
	local selection = state.selection
	if selection and selection.y * canvas.size + selection.x == index then
		refreshAction()
	end
end)

Remotes.PaintResult.OnClientEvent:Connect(function(_ok: boolean, messageKey: string)
	showToast(T(messageKey))
	refreshAction()
end)

Remotes.CreditsChanged.OnClientEvent:Connect(function(credits: number)
	state.credits = credits
	refreshAction()
end)
