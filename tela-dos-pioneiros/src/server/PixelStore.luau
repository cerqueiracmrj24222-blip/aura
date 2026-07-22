--!strict
-- Guarda o estado de uma tela em memória e persiste no DataStore.
-- Os pixels são salvos em chunks de 100x100 para caber nos limites de
-- tamanho de chave do DataStore (uma tela 1000x1000 usa 100 chunks).

local DataStoreService = game:GetService("DataStoreService")

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

export type Pixel = { c: number, o: number } -- c = índice na paleta, o = UserId do dono

local PixelStore = {}
PixelStore.__index = PixelStore

export type PixelStore = typeof(setmetatable(
	{} :: {
		canvasId: string,
		size: number,
		chunksPerSide: number,
		pixels: { [number]: Pixel },
		soldCount: number,
		loaded: boolean,
		dataStore: DataStore,
	},
	PixelStore
))

local function retry<T...>(times: number, fn: () -> T...): (boolean, T...)
	local delaySeconds = 1
	for attempt = 1, times do
		local results = table.pack(pcall(fn))
		if results[1] then
			return true, table.unpack(results, 2, results.n)
		end
		warn(`[TelaDosPioneiros] DataStore falhou (tentativa {attempt}): {results[2]}`)
		if attempt < times then
			task.wait(delaySeconds)
			delaySeconds = math.min(delaySeconds * 2, 8)
		end
	end
	return false
end

function PixelStore.new(canvasId: string, size: number): PixelStore
	local self = setmetatable({
		canvasId = canvasId,
		size = size,
		chunksPerSide = size // Config.CHUNK_SIZE,
		pixels = {},
		soldCount = 0,
		loaded = false,
		dataStore = DataStoreService:GetDataStore("TelaPixels_v1"),
	}, PixelStore)
	return self
end

function PixelStore.chunkKey(self: PixelStore, chunkIndex: number): string
	return `{self.canvasId}/chunk/{chunkIndex}`
end

function PixelStore.chunkOfIndex(self: PixelStore, index: number): number
	local x = index % self.size
	local y = index // self.size
	local chunkX = x // Config.CHUNK_SIZE
	local chunkY = y // Config.CHUNK_SIZE
	return chunkY * self.chunksPerSide + chunkX
end

-- Carrega todos os chunks do DataStore para a memória. Chamado uma vez
-- na inicialização do servidor (em task.spawn, pois demora alguns segundos).
function PixelStore.load(self: PixelStore)
	local totalChunks = self.chunksPerSide * self.chunksPerSide
	for chunkIndex = 0, totalChunks - 1 do
		local ok, data = retry(3, function()
			return self.dataStore:GetAsync(self:chunkKey(chunkIndex))
		end)
		if ok and typeof(data) == "table" then
			for indexString, pixel in data :: { [string]: Pixel } do
				local index = tonumber(indexString)
				if index and typeof(pixel) == "table" and pixel.c and pixel.o then
					if self.pixels[index] == nil then
						self.soldCount += 1
					end
					self.pixels[index] = { c = pixel.c, o = pixel.o }
				end
			end
		end
		-- Pequena pausa para respeitar o orçamento de requisições do DataStore.
		if chunkIndex % 10 == 9 then
			task.wait(0.5)
		end
	end
	self.loaded = true
	print(`[TelaDosPioneiros] Tela "{self.canvasId}" carregada: {self.soldCount} pixels vendidos.`)
end

function PixelStore.get(self: PixelStore, index: number): Pixel?
	return self.pixels[index]
end

-- Grava um pixel no DataStore e, se der certo, atualiza a memória.
-- Retorna false se a persistência falhar (o chamador decide o que fazer).
function PixelStore.commit(self: PixelStore, index: number, colorIndex: number, ownerUserId: number): boolean
	local key = self:chunkKey(self:chunkOfIndex(index))
	local ok = retry(3, function()
		self.dataStore:UpdateAsync(key, function(current)
			local chunk = if typeof(current) == "table" then current else {}
			chunk[tostring(index)] = { c = colorIndex, o = ownerUserId }
			return chunk
		end)
	end)
	if ok then
		self:applyLocal(index, colorIndex, ownerUserId)
	end
	return ok
end

-- Atualiza apenas a memória (usado para eventos vindos de outros servidores,
-- que já persistiram o pixel por conta própria).
function PixelStore.applyLocal(self: PixelStore, index: number, colorIndex: number, ownerUserId: number)
	if self.pixels[index] == nil then
		self.soldCount += 1
	end
	self.pixels[index] = { c = colorIndex, o = ownerUserId }
end

return PixelStore
