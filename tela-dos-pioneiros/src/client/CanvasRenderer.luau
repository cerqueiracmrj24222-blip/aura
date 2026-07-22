--!strict
-- Renderiza uma tela de pixels usando EditableImage (1000x1000 = 1 milhão
-- de pixels em uma única imagem — seria impossível usar Parts para isso).
-- Cada cliente mantém sua própria EditableImage e a atualiza conforme o
-- servidor envia o snapshot inicial e os eventos PixelPainted.

local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local CanvasRenderer = {}
CanvasRenderer.__index = CanvasRenderer

export type CanvasRenderer = typeof(setmetatable(
	{} :: {
		part: Part,
		size: number,
		editableImage: EditableImage,
		surfaceGui: SurfaceGui,
		cursor: Frame,
		paletteColors: { Color3 },
	},
	CanvasRenderer
))

local BYTES_PER_PIXEL = 5 -- u32 índice + u8 cor (mesmo formato do servidor)

function CanvasRenderer.new(part: Part, size: number): CanvasRenderer
	local editableImage = AssetService:CreateEditableImage({ Size = Vector2.new(size, size) })
	-- Fundo branco: a tela começa vazia.
	editableImage:DrawRectangle(
		Vector2.zero,
		Vector2.new(size, size),
		Color3.new(1, 1, 1),
		0,
		Enum.ImageCombineType.Overwrite
	)

	local surfaceGui = Instance.new("SurfaceGui")
	surfaceGui.Name = "TelaGui"
	surfaceGui.Face = Enum.NormalId.Front
	surfaceGui.LightInfluence = 0
	surfaceGui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	-- 1 pixel da tela == 1 pixel do gui (ex.: 1000 px / 100 studs = 10).
	surfaceGui.PixelsPerStud = size / Config.CANVAS_SIZE_STUDS
	surfaceGui.Parent = part

	local imageLabel = Instance.new("ImageLabel")
	imageLabel.Name = "Imagem"
	imageLabel.BackgroundTransparency = 1
	imageLabel.Size = UDim2.fromScale(1, 1)
	imageLabel.ResampleMode = Enum.ResamplerMode.Pixelated
	imageLabel.ImageContent = Content.fromObject(editableImage)
	imageLabel.Parent = surfaceGui

	-- Cursor de seleção: um quadradinho com contorno sobre o pixel escolhido.
	local cursor = Instance.new("Frame")
	cursor.Name = "Cursor"
	cursor.BackgroundTransparency = 1
	cursor.Size = UDim2.fromOffset(1, 1)
	cursor.Visible = false
	cursor.ZIndex = 5
	cursor.Parent = surfaceGui

	local strokeOuter = Instance.new("UIStroke")
	strokeOuter.Color = Color3.new(0, 0, 0)
	strokeOuter.Thickness = 0.6
	strokeOuter.Parent = cursor

	local inner = Instance.new("Frame")
	inner.BackgroundTransparency = 1
	inner.Size = UDim2.fromScale(1, 1)
	inner.ZIndex = 6
	inner.Parent = cursor

	local strokeInner = Instance.new("UIStroke")
	strokeInner.Color = Color3.new(1, 1, 1)
	strokeInner.Thickness = 0.25
	strokeInner.Parent = inner

	local paletteColors = table.create(#Config.PALETTE)
	for i, hex in Config.PALETTE do
		paletteColors[i] = Color3.fromHex(hex)
	end

	return setmetatable({
		part = part,
		size = size,
		editableImage = editableImage,
		surfaceGui = surfaceGui,
		cursor = cursor,
		paletteColors = paletteColors,
	}, CanvasRenderer)
end

function CanvasRenderer.setPixel(self: CanvasRenderer, index: number, colorIndex: number)
	local color = self.paletteColors[colorIndex]
	if not color then
		return
	end
	local x = index % self.size
	local y = index // self.size
	self.editableImage:DrawRectangle(Vector2.new(x, y), Vector2.one, color, 0, Enum.ImageCombineType.Overwrite)
end

-- Aplica um pacote de snapshot vindo do servidor. onPixel é chamado para
-- cada pixel aplicado (usado pelo Main para rastrear pixels com dono).
function CanvasRenderer.applyBuffer(self: CanvasRenderer, packed: buffer, onPixel: ((index: number) -> ())?)
	local total = buffer.len(packed) // BYTES_PER_PIXEL
	for i = 0, total - 1 do
		local offset = i * BYTES_PER_PIXEL
		local index = buffer.readu32(packed, offset)
		self:setPixel(index, buffer.readu8(packed, offset + 4))
		if onPixel then
			onPixel(index)
		end
	end
end

function CanvasRenderer.setCursor(self: CanvasRenderer, x: number?, y: number?)
	if x and y then
		self.cursor.Position = UDim2.fromOffset(x, y)
		self.cursor.Visible = true
	else
		self.cursor.Visible = false
	end
end

-- Converte um ponto do mundo (hit de raycast na tela) para coordenadas de
-- pixel. Retorna nil se o ponto cair fora da tela.
function CanvasRenderer.worldToPixel(self: CanvasRenderer, worldPoint: Vector3): (number?, number?)
	local localPoint = self.part.CFrame:PointToObjectSpace(worldPoint)
	local halfX = self.part.Size.X / 2
	local halfY = self.part.Size.Y / 2
	-- Vista de frente: u cresce ao longo de -X do part, v cresce para baixo.
	local u = (halfX - localPoint.X) / self.part.Size.X
	local v = (halfY - localPoint.Y) / self.part.Size.Y
	local x = math.floor(u * self.size)
	local y = math.floor(v * self.size)
	if x < 0 or x >= self.size or y < 0 or y >= self.size then
		return nil, nil
	end
	return x, y
end

function CanvasRenderer.destroy(self: CanvasRenderer)
	self.surfaceGui:Destroy()
	self.editableImage:Destroy()
end

return CanvasRenderer
