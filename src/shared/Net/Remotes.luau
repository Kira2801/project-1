--!strict
-- Centralized RemoteEvent / RemoteFunction registry

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FOLDER_NAME = "BlairRemotes"

local EVENT_NAMES = {
	"RoundStateChanged",     -- Server -> AllClients: {Phase, TimeLeft, GhostNameHint?, Message}
	"SanityUpdated",         -- Server -> Client: {MySanity, AvgSanity, CurrentRoom, RoomTemp, RoomLit}
	"GhostActivity",         -- Server -> AllClients: {Type, Position, EmfLevel, RoomName, Message?}
	"HuntStateChanged",      -- Server -> AllClients: {Active, Grace, GhostPos?}
	"SpiritBoxQuery",        -- Client -> Server: request ghost response in current room
	"SpiritBoxResponse",     -- Server -> Client: {Responded, Text}
	"PlaceGhostBook",        -- Client -> Server: place writing book at player position
	"ConsumeSanitySoda",     -- Client -> Server: restore player sanity
	"SubmitGhostGuess",      -- Client -> Server: {GhostId}
	"RequestVanDeparture",   -- Client -> Server: lock in answers & end contract
	"RequestEquipment",      -- Client -> Server: {ToolId} pickup from van
	"ToggleFlashlight",      -- Client -> Server: sync flashlight/UV beam state
	"RoundResult",           -- Server -> AllClients: {ActualGhostName, ActualEvidences, ResultsByPlayer}
}

local Remotes = {}

function Remotes.InitServer(): Folder
	assert(RunService:IsServer(), "Remotes.InitServer must be called on Server")
	local folder = ReplicatedStorage:FindFirstChild(FOLDER_NAME) :: Folder?
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = FOLDER_NAME
		folder.Parent = ReplicatedStorage
	end
	for _, name in ipairs(EVENT_NAMES) do
		if not folder:FindFirstChild(name) then
			local ev = Instance.new("RemoteEvent")
			ev.Name = name
			ev.Parent = folder
		end
	end
	return folder
end

function Remotes.GetEvent(name: string): RemoteEvent
	local folder = ReplicatedStorage:WaitForChild(FOLDER_NAME)
	return folder:WaitForChild(name) :: RemoteEvent
end

return Remotes
