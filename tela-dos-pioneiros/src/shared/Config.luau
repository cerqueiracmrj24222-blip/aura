--!strict
-- Configuração central do jogo "Tela dos Pioneiros".
-- Para lançar novas telas no futuro, basta adicionar uma entrada em
-- Config.CANVASES com enabled = true e publicar uma atualização.

local Config = {}

-- Nome do jogo, mostrado no título do menu.
Config.GAME_NAME = "Van blox"

-- ID do Developer Product de 1 Robux que representa a compra de 1 pixel.
-- Crie o produto no Creator Hub (Monetização > Produtos do desenvolvedor)
-- e cole o ID aqui. Enquanto for 0, a compra mostra um aviso de configuração.
Config.PIXEL_PRODUCT_ID = 0

-- Tamanho físico da tela no mundo, em studs (a tela é sempre quadrada).
Config.CANVAS_SIZE_STUDS = 100

-- Tamanho do chunk de persistência (chunks de 100x100 pixels no DataStore).
Config.CHUNK_SIZE = 100

-- Quantos pixels são enviados por pacote ao carregar a tela no cliente.
Config.SNAPSHOT_BATCH = 20000

-- name e description têm uma versão por idioma (pt e en); o cliente escolhe
-- a certa com o módulo Locale, conforme o idioma do jogador.
export type CanvasConfig = {
	id: string,
	name: { [string]: string },
	size: number, -- lado em pixels (1000 -> 1.000.000 de pixels)
	enabled: boolean,
	position: Vector3,
	description: { [string]: string },
}

Config.CANVASES = {
	{
		id = "pioneiros",
		name = { pt = "Tela dos Pioneiros", en = "Pioneers' Canvas" },
		size = 1000,
		enabled = true,
		position = Vector3.new(0, 75, -140),
		description = {
			pt = "A primeira tela. Um milhão de pixels para os pioneiros.",
			en = "The first canvas. One million pixels for the pioneers.",
		},
	},
	{
		id = "tela2",
		name = { pt = "Tela II", en = "Canvas II" },
		size = 1000,
		enabled = false,
		position = Vector3.new(170, 75, -140),
		description = { pt = "Em breve", en = "Coming soon" },
	},
	{
		id = "tela3",
		name = { pt = "Tela III", en = "Canvas III" },
		size = 1000,
		enabled = false,
		position = Vector3.new(-170, 75, -140),
		description = { pt = "Em breve", en = "Coming soon" },
	},
} :: { CanvasConfig }

-- Paleta de cores disponível para pintar pixels.
-- O índice na lista é o que fica salvo no DataStore, então NUNCA remova ou
-- reordene cores já publicadas — apenas adicione novas no final.
Config.PALETTE = {
	"#FFFFFF", "#C4C4C4", "#888888", "#4E4E4E", "#000000",
	"#FF4500", "#FFA800", "#FFD635", "#FFF8B8",
	"#00A368", "#00CC78", "#7EED56",
	"#00756F", "#009EAA",
	"#2450A4", "#3690EA", "#51E9F4",
	"#493AC1", "#6A5CFF",
	"#811E9F", "#B44AC0", "#E4ABFF",
	"#DE107F", "#FF3881", "#FF99AA",
	"#6D482F", "#9C6926", "#FFB470",
}

function Config.getCanvas(canvasId: string): CanvasConfig?
	for _, canvas in Config.CANVASES do
		if canvas.id == canvasId then
			return canvas
		end
	end
	return nil
end

function Config.paletteColor(index: number): Color3?
	local hex = Config.PALETTE[index]
	if hex then
		return Color3.fromHex(hex)
	end
	return nil
end

return Config
