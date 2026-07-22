--!strict
-- Cria (no servidor) ou espera (no cliente) os RemoteEvents do jogo.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FOLDER_NAME = "TelaRemotes"

local EVENT_NAMES = {
	"RequestSnapshot", -- cliente -> servidor: (canvasId)
	"SnapshotChunk", -- servidor -> cliente: (canvasId, buffer)
	"SnapshotDone", -- servidor -> cliente: (canvasId, myPixels, credits, soldCount)
	"RequestPaint", -- cliente -> servidor: (canvasId, x, y, colorIndex)
	"PixelPainted", -- servidor -> todos: (canvasId, index, colorIndex, ownerUserId)
	"PaintResult", -- servidor -> cliente: (ok, message)
	"CreditsChanged", -- servidor -> cliente: (credits)
}

local Remotes = {}

local folder: Folder
if RunService:IsServer() then
	folder = Instance.new("Folder")
	folder.Name = FOLDER_NAME
	for _, name in EVENT_NAMES do
		local event = Instance.new("RemoteEvent")
		event.Name = name
		event.Parent = folder
	end
	folder.Parent = ReplicatedStorage
else
	folder = ReplicatedStorage:WaitForChild(FOLDER_NAME) :: Folder
end

for _, name in EVENT_NAMES do
	Remotes[name] = folder:WaitForChild(name) :: RemoteEvent
end

return Remotes :: { [string]: RemoteEvent }
