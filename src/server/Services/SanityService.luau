--!strict
-- Tracks per-player Sanity, room temperatures, darkness drain, and broadcasts HUD & Van Monitor updates

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Remotes = require(Shared.Net.Remotes)
local WorldBuilderService = require(script.Parent.WorldBuilderService)

local SanityService = {}
SanityService.PlayerSanity = {} :: { [Player]: number }
SanityService.GetRoomTempFn = nil :: ((roomName: string?) -> number)?
SanityService.GetActivityLevelFn = nil :: (() -> number)?
SanityService.GetPhaseTextFn = nil :: (() -> string)?

local sanityEvent: RemoteEvent

function SanityService.ResetAll()
	for _, p in ipairs(Players:GetPlayers()) do
		SanityService.PlayerSanity[p] = GameConfig.MaxSanity
	end
end

function SanityService.GetSanity(player: Player): number
	return SanityService.PlayerSanity[player] or GameConfig.MaxSanity
end

function SanityService.AddSanity(player: Player, delta: number)
	local current = SanityService.GetSanity(player)
	SanityService.PlayerSanity[player] = math.clamp(current + delta, 0, GameConfig.MaxSanity)
end

function SanityService.GetAverageSanity(): number
	local list = Players:GetPlayers()
	if #list == 0 then return 100 end
	local sum = 0
	for _, p in ipairs(list) do
		sum += SanityService.GetSanity(p)
	end
	return sum / #list
end

function SanityService.GetAliveCounts(): (number, number)
	local list = Players:GetPlayers()
	local alive = 0
	for _, p in ipairs(list) do
		local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
		if hum and hum.Health > 0 then
			alive += 1
		end
	end
	return alive, #list
end

function SanityService.Init()
	sanityEvent = Remotes.GetEvent("SanityUpdated")

	Players.PlayerAdded:Connect(function(p)
		SanityService.PlayerSanity[p] = GameConfig.MaxSanity
	end)
	Players.PlayerRemoving:Connect(function(p)
		SanityService.PlayerSanity[p] = nil
	end)
	for _, p in ipairs(Players:GetPlayers()) do
		SanityService.PlayerSanity[p] = GameConfig.MaxSanity
	end

	-- 1 Hz optimized server tick (low CPU overhead, zero per-frame allocations)
	task.spawn(function()
		while true do
			task.wait(1.0)
			local avgSanity = SanityService.GetAverageSanity()
			local alive, total = SanityService.GetAliveCounts()
			local activity = SanityService.GetActivityLevelFn and SanityService.GetActivityLevelFn() or 0
			local phaseTxt = SanityService.GetPhaseTextFn and SanityService.GetPhaseTextFn() or "INVESTIGATING"
			WorldBuilderService.UpdateVanMonitor(avgSanity, activity, phaseTxt, alive, total)

			for _, p in ipairs(Players:GetPlayers()) do
				local hrp = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
				if hrp and hum and hum.Health > 0 then
					local pos = hrp.Position
					local room = WorldBuilderService.GetRoomAtPosition(pos)
					local inHouse = WorldBuilderService.IsInsideHouse(pos)
					local roomName = room and room.Name or (WorldBuilderService.IsInsideVan(pos) and "Investigation Van" or "Outside Yard")
					local roomLit = room and (room.IsLit and WorldBuilderService.BreakerOn) or true

					if inHouse then
						local drain = roomLit and GameConfig.LitRoomDrainPerSec or GameConfig.DarknessDrainPerSec
						SanityService.AddSanity(p, -drain)
					end

					local temp = SanityService.GetRoomTempFn and SanityService.GetRoomTempFn(room and room.Name or nil) or 14.5
					sanityEvent:FireClient(p, {
						MySanity = SanityService.GetSanity(p),
						AvgSanity = avgSanity,
						CurrentRoom = roomName,
						RoomTemp = temp,
						RoomLit = roomLit,
					})
				end
			end
		end
	end)
end

return SanityService
