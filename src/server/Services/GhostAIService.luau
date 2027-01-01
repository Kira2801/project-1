--!strict
-- Manages Ghost selection, Favorite Room, all 7 Blair Evidences, ambient paranormal events,
-- and full LOS-based Hunt State Machine (Demon, Revenant, Spirit, Shade, Mare, Lament, Nook, Faejkur)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local GhostConfig = require(Shared.Config.GhostConfig)
local Remotes = require(Shared.Net.Remotes)
local WorldBuilderService = require(script.Parent.WorldBuilderService)
local SanityService = require(script.Parent.SanityService)
local EquipmentService = require(script.Parent.EquipmentService)

type GhostProfile = GhostConfig.GhostProfile
type RoomData = WorldBuilderService.RoomData

local GhostAIService = {}
GhostAIService.CurrentGhost = nil :: GhostProfile?
GhostAIService.FavoriteRoom = nil :: RoomData?
GhostAIService.IsHunting = false
GhostAIService.InGracePeriod = false
GhostAIService.CurrentActivityLevel = 0
GhostAIService.LastHuntEndTime = 0
GhostAIService.RoundStartTime = 0
GhostAIService.RoundActive = false

local ghostActivityEvent: RemoteEvent
local huntStateEvent: RemoteEvent
local spiritBoxResponseEvent: RemoteEvent

local ghostModel: Model? = nil
local activeEmfSpots: { { Position: Vector3, Level: number, ExpiresAt: number } } = {}
local rng = Random.new()

local SPIRIT_BOX_LINES = {
	"BEHIND YOU...",
	"GET OUT...",
	"I AM HERE...",
	"COLD...",
	"LEAVE NOW...",
	"DO NOT RUN...",
	"KILL...",
}

local function clearVisualEvidences()
	for _, r in ipairs(WorldBuilderService.RoomList) do
		r.UVPrintPart:SetAttribute("UVActive", false)
		local orbPart = r.OrbAttachment.Parent
		if orbPart then
			orbPart:SetAttribute("OrbActive", false)
		end
		r.SLSModel:SetAttribute("SLSActive", false)
	end
	table.clear(activeEmfSpots)
end

local function registerEMFSpot(pos: Vector3, baseLevel: number)
	local ghost = GhostAIService.CurrentGhost
	local level = baseLevel
	if ghost and GhostConfig.HasEvidence(ghost, "EMF5") and rng:NextNumber() < 0.58 then
		level = 5
	end
	table.insert(activeEmfSpots, {
		Position = pos,
		Level = level,
		ExpiresAt = os.clock() + 22,
	})
	GhostAIService.CurrentActivityLevel = math.max(GhostAIService.CurrentActivityLevel, level)

	ghostActivityEvent:FireAllClients({
		Type = "EMFSpike",
		Position = pos,
		EmfLevel = level,
		RoomName = GhostAIService.FavoriteRoom and GhostAIService.FavoriteRoom.Name or "",
	})
end

function GhostAIService.GetRoomTemperature(roomName: string?): number
	local ghost = GhostAIService.CurrentGhost
	local fav = GhostAIService.FavoriteRoom
	local jitter = math.sin(os.clock() * 0.7) * 0.35
	if not roomName or not fav or not ghost then
		return 15.2 + jitter
	end
	if roomName == fav.Name then
		if GhostConfig.HasEvidence(ghost, "Freezing") then
			return -1.8 + jitter -- Clearly <= 0.0°C for Freezing Temperature evidence!
		else
			return 4.6 + jitter -- Cold ghost room, but above freezing
		end
	end
	return 15.8 + jitter
end

function GhostAIService.GetCurrentActivity(): number
	local now = os.clock()
	local maxLvl = GhostAIService.IsHunting and 5 or 0
	for i = #activeEmfSpots, 1, -1 do
		local spot = activeEmfSpots[i]
		if now > spot.ExpiresAt then
			table.remove(activeEmfSpots, i)
		elseif spot.Level > maxLvl then
			maxLvl = spot.Level
		end
	end
	GhostAIService.CurrentActivityLevel = maxLvl
	return maxLvl
end

function GhostAIService.StartNewRound()
	GhostAIService.StopHunt()
	clearVisualEvidences()

	local list = GhostConfig.List
	local chosen = list[rng:NextInteger(1, #list)]
	local rooms = WorldBuilderService.RoomList
	-- Avoid picking Foyer so player actually explores inside the house!
	local candidateRooms = {}
	for _, r in ipairs(rooms) do
		if r.Name ~= "Foyer" then
			table.insert(candidateRooms, r)
		end
	end
	local favRoom = candidateRooms[rng:NextInteger(1, #candidateRooms)]

	GhostAIService.CurrentGhost = chosen
	GhostAIService.FavoriteRoom = favRoom
	GhostAIService.RoundStartTime = os.clock()
	GhostAIService.LastHuntEndTime = os.clock()
	GhostAIService.RoundActive = true

	-- Activate passive room-bound evidences (Ghost Orb & SLS Anomaly) cleanly on Favorite Room
	if GhostConfig.HasEvidence(chosen, "GhostOrb") then
		local orbPart = favRoom.OrbAttachment.Parent
		if orbPart then
			orbPart:SetAttribute("OrbActive", true)
		end
	end
	if GhostConfig.HasEvidence(chosen, "SLSAnomaly") then
		favRoom.SLSModel:SetAttribute("SLSActive", true)
	end
	-- Pre-seed an initial subtle EMF & UV clue if applicable so investigation feels alive early!
	if GhostConfig.HasEvidence(chosen, "Ultraviolet") then
		favRoom.UVPrintPart:SetAttribute("UVActive", true)
	end

	print(string.format("[Blair GhostAI] New Contract -> Ghost: %s | Favorite Room: %s | Evidences: %s",
		chosen.Name, favRoom.Name, table.concat(chosen.Evidences, ", ")))
end

local function triggerAmbientInteraction()
	local ghost = GhostAIService.CurrentGhost
	local fav = GhostAIService.FavoriteRoom
	if not ghost or not fav or GhostAIService.IsHunting then return end

	-- Shade is shy when multiple players are standing inside its room
	if ghost.ShyNearPlayers then
		local nearCount = 0
		for _, p in ipairs(Players:GetPlayers()) do
			local hrp = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if hrp and (hrp.Position - fav.Center).Magnitude < 16 then
				nearCount += 1
			end
		end
		if nearCount >= 1 and rng:NextNumber() < 0.65 then
			return
		end
	end

	local roll = rng:NextNumber()
	if roll < 0.35 and fav.DoorPivot then
		-- Ghost creaks / opens or closes its room door + leaves UV print if Ultraviolet
		fav.DoorOpen = not fav.DoorOpen
		WorldBuilderService.SetDoorState(fav.DoorPivot, fav.DoorOpen)
		if GhostConfig.HasEvidence(ghost, "Ultraviolet") then
			fav.UVPrintPart:SetAttribute("UVActive", true)
		end
		registerEMFSpot(fav.DoorPivot.Position, rng:NextInteger(2, 3))
	elseif roll < 0.65 then
		-- Ghost flickers / switches off light (Mare loves turning off lights!)
		if fav.IsLit and (ghost.DarknessBonus or rng:NextNumber() < 0.55) then
			WorldBuilderService.SetRoomLight(fav, false)
			if GhostConfig.HasEvidence(ghost, "Ultraviolet") then
				fav.UVPrintPart:SetAttribute("UVActive", true)
			end
			registerEMFSpot(fav.SwitchPart.Position, rng:NextInteger(2, 4))
		else
			-- Eerie thump & ghost wind sound in favorite room
			local s = Instance.new("Sound")
			s.SoundId = (rng:NextNumber() < 0.5) and GameConfig.Sounds.GhostThump or GameConfig.Sounds.GhostWind
			s.Volume = 0.65
			s.RollOffMaxDistance = 65
			s.Parent = fav.LightPart
			s:Play()
			task.delay(4, function() if s.Parent then s:Destroy() end end)
			registerEMFSpot(fav.Center + Vector3.new(0, 3, 0), rng:NextInteger(2, 4))
		end
	else
		-- Check if a Ghost Writing Book is sitting in Favorite Room!
		if GhostConfig.HasEvidence(ghost, "GhostWriting") then
			for _, b in ipairs(EquipmentService.PlacedBooks) do
				if not b.Written and b.RoomName == fav.Name then
					EquipmentService.MarkBookWritten(b)
					registerEMFSpot(fav.Center + Vector3.new(0, 2, 0), 3)
					return
				end
			end
		end
		-- Minor Ghost Event: drains nearby players' sanity slightly!
		for _, p in ipairs(Players:GetPlayers()) do
			local hrp = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if hrp and (hrp.Position - fav.Center).Magnitude < 18 then
				SanityService.AddSanity(p, -GameConfig.GhostEventSanityDrop * 0.5)
			end
		end
		registerEMFSpot(fav.Center + Vector3.new(0, 3, 0), 4)
	end
end

-- Build eerie manifested Ghost Entity during a Hunt
local function spawnGhostEntity(spawnPos: Vector3, silentSteps: boolean): Model
	local m = Instance.new("Model")
	m.Name = "ManifestedGhost"

	local root = Instance.new("Part")
	root.Name = "Root"
	root.Anchored = true
	root.CanCollide = false
	root.Size = Vector3.new(2.2, 5.2, 1.4)
	root.Position = spawnPos + Vector3.new(0, 3.2, 0)
	root.Color = Color3.fromRGB(16, 18, 22)
	root.Material = Enum.Material.ForceField
	root.Transparency = 0.25
	root.Parent = m

	local head = Instance.new("Part")
	head.Name = "Head"
	head.Shape = Enum.PartType.Ball
	head.Anchored = true
	head.CanCollide = false
	head.Size = Vector3.new(1.5, 1.65, 1.5)
	head.Position = root.Position + Vector3.new(0, 3.2, 0)
	head.Color = Color3.fromRGB(22, 24, 28)
	head.Material = Enum.Material.SmoothPlastic
	head.Transparency = 0.15
	head.Parent = m

	for _, ex in ipairs({ -0.32, 0.32 }) do
		local eye = Instance.new("Part")
		eye.Name = "Eye"
		eye.Shape = Enum.PartType.Ball
		eye.Anchored = true
		eye.CanCollide = false
		eye.Size = Vector3.new(0.26, 0.26, 0.26)
		eye.Position = head.Position + Vector3.new(ex, 0.12, -0.68)
		eye.Color = Color3.fromRGB(255, 48, 48)
		eye.Material = Enum.Material.Neon
		eye.Parent = m
	end

	local mist = Instance.new("ParticleEmitter")
	mist.Texture = "rbxasset://textures/particles/smoke_main.dds"
	mist.Color = ColorSequence.new(Color3.fromRGB(12, 12, 16))
	mist.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.8), NumberSequenceKeypoint.new(1, 4.2) })
	mist.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) })
	mist.Lifetime = NumberRange.new(0.6, 1.2)
	mist.Rate = 24
	mist.Speed = NumberRange.new(1, 3)
	mist.Parent = root

	local huntAudio = Instance.new("Sound")
	huntAudio.Name = "HuntAudio"
	huntAudio.SoundId = GameConfig.Sounds.GhostWind
	huntAudio.Volume = silentSteps and 0.28 or 1.25
	huntAudio.PlaybackSpeed = 0.72
	huntAudio.Looped = true
	huntAudio.RollOffMode = Enum.RollOffMode.InverseTapered
	huntAudio.RollOffMinDistance = 10
	huntAudio.RollOffMaxDistance = silentSteps and 26 or 78
	huntAudio.Playing = true
	huntAudio.Parent = root

	local redGlow = Instance.new("PointLight")
	redGlow.Color = Color3.fromRGB(255, 42, 42)
	redGlow.Brightness = 1.6
	redGlow.Range = 16
	redGlow.Parent = root

	m.PrimaryPart = root
	m.Parent = workspace:FindFirstChild("BlairMap") or workspace
	return m
end

local function hasLineOfSight(fromPos: Vector3, targetChar: Model): boolean
	local hrp = targetChar:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then return false end
	local diff = hrp.Position - fromPos
	if diff.Magnitude > 55 then return false end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = { targetChar }
	if ghostModel then table.insert(ignore, ghostModel) end
	params.FilterDescendantsInstances = ignore
	local hit = workspace:Raycast(fromPos, diff, params)
	return hit == nil
end

function GhostAIService.StopHunt()
	if not GhostAIService.IsHunting and not ghostModel then return end
	GhostAIService.IsHunting = false
	GhostAIService.InGracePeriod = false
	GhostAIService.LastHuntEndTime = os.clock()
	if ghostModel then
		ghostModel:Destroy()
		ghostModel = nil
	end
	WorldBuilderService.SetFrontDoorLocked(false)
	huntStateEvent:FireAllClients({ Active = false, Grace = false })
end

function GhostAIService.StartHunt()
	local ghost = GhostAIService.CurrentGhost
	local fav = GhostAIService.FavoriteRoom
	if not ghost or not fav or GhostAIService.IsHunting then return end

	GhostAIService.IsHunting = true
	GhostAIService.InGracePeriod = true
	WorldBuilderService.SetFrontDoorLocked(true)

	-- Flicker lights dramatically during grace warning!
	huntStateEvent:FireAllClients({ Active = true, Grace = true, GhostPos = fav.Center })

	local entity = spawnGhostEntity(fav.Center, ghost.SilentSteps)
	ghostModel = entity

	task.spawn(function()
		local startT = os.clock()
		local patrolTarget = Vector3.new(0, 3.2, 0) -- Central hallway intersection
		local patrolIndex = 1
		local patrolPoints = {
			Vector3.new(0, 3.2, 16),   -- Foyer
			Vector3.new(0, 3.2, -4),   -- Mid Hall
			Vector3.new(-20, 3.2, 14), -- Living Room
			Vector3.new(20, 3.2, 14),  -- Dining Room
			Vector3.new(20, 3.2, -8),  -- Kitchen
			Vector3.new(-20, 3.2, -8), -- Master Bedroom
			Vector3.new(0, 3.2, -26),  -- Study
		}

		local lastTick = os.clock()
		while GhostAIService.IsHunting and ghostModel == entity do
			RunService.Heartbeat:Wait()
			local now = os.clock()
			local dt = math.clamp(now - lastTick, 0.001, 0.1)
			lastTick = now
			local elapsed = now - startT

			if elapsed >= GameConfig.HuntDurationSeconds then
				GhostAIService.StopHunt()
				break
			end

			if GhostAIService.InGracePeriod then
				if elapsed >= GameConfig.HuntGraceSeconds then
					GhostAIService.InGracePeriod = false
					huntStateEvent:FireAllClients({ Active = true, Grace = false })
				end
				continue
			end

			local root = entity.PrimaryPart
			if not root then break end
			local pos = root.Position

			-- Find closest alive player INSIDE the house with Line of Sight
			local chaseTargetPos: Vector3? = nil
			local chasePlayer: Player? = nil
			local bestDist = 999
			local hasLOS = false

			for _, p in ipairs(Players:GetPlayers()) do
				local char = p.Character
				local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
				local hum = char and char:FindFirstChildOfClass("Humanoid")
				if char and hrp and hum and hum.Health > 0 and WorldBuilderService.IsInsideHouse(hrp.Position) then
					local d = (hrp.Position - pos).Magnitude
					if hasLineOfSight(pos + Vector3.new(0, 1.5, 0), char) then
						if d < bestDist then
							bestDist = d
							chaseTargetPos = Vector3.new(hrp.Position.X, 3.2, hrp.Position.Z)
							chasePlayer = p
							hasLOS = true
						end
					elseif not hasLOS and d < 14 and d < bestDist then
						-- Ghost senses very close breathing even around corners
						bestDist = d
						chaseTargetPos = Vector3.new(hrp.Position.X, 3.2, hrp.Position.Z)
						chasePlayer = p
					end
				end
			end

			local moveTarget = chaseTargetPos
			if not moveTarget then
				if (patrolTarget - pos).Magnitude < 3.5 then
					patrolIndex = (patrolIndex % #patrolPoints) + 1
					patrolTarget = patrolPoints[patrolIndex]
				end
				moveTarget = patrolTarget
			end

			local speed = hasLOS and ghost.LOSHuntSpeed or ghost.BaseHuntSpeed
			local dir = (moveTarget :: Vector3) - pos
			local flatDir = Vector3.new(dir.X, 0, dir.Z)
			if flatDir.Magnitude > 0.1 then
				local step = math.min(flatDir.Magnitude, speed * dt)
				local nextPos = pos + flatDir.Unit * step
				local lookCF = CFrame.lookAt(nextPos, nextPos + flatDir.Unit)
				-- Flicker ghost visibility authentically like Blair/Phasmophobia!
				local blink = (math.floor(now * 6) % 4 == 0)
				root.CFrame = lookCF
				root.Transparency = blink and 0.82 or 0.22
				local head = entity:FindFirstChild("Head") :: BasePart?
				if head then
					head.CFrame = lookCF * CFrame.new(0, 3.2, 0)
					head.Transparency = blink and 0.85 or 0.12
				end
				local eyeIdx = 0
				for _, c in ipairs(entity:GetChildren()) do
					if c.Name == "Eye" and c:IsA("BasePart") then
						eyeIdx += 1
						local ox = (eyeIdx == 1) and -0.32 or 0.32
						c.CFrame = lookCF * CFrame.new(ox, 3.32, -0.68)
					end
				end
			end

			-- Broadcast ghost position every ~0.2s for proximity heartbeat audio
			if math.floor(now * 5) ~= math.floor((now - dt) * 5) then
				huntStateEvent:FireAllClients({ Active = true, Grace = false, GhostPos = root.Position })
			end

			-- Eliminate player on contact!
			if chasePlayer and chasePlayer.Character then
				local hrp = chasePlayer.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				local hum = chasePlayer.Character:FindFirstChildOfClass("Humanoid")
				if hrp and hum and hum.Health > 0 and (hrp.Position - root.Position).Magnitude < 4.4 then
					hum.Health = 0
					GhostAIService.StopHunt()
					break
				end
			end
		end
	end)
end

function GhostAIService.Init()
	ghostActivityEvent = Remotes.GetEvent("GhostActivity")
	huntStateEvent = Remotes.GetEvent("HuntStateChanged")
	spiritBoxResponseEvent = Remotes.GetEvent("SpiritBoxResponse")

	-- Handle Spirit Box Questions from players
	local spiritBoxQueryEv = Remotes.GetEvent("SpiritBoxQuery")
	spiritBoxQueryEv.OnServerEvent:Connect(function(player)
		local ghost = GhostAIService.CurrentGhost
		local fav = GhostAIService.FavoriteRoom
		if not ghost or not fav then return end

		local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not hrp then return end
		local room = WorldBuilderService.GetRoomAtPosition(hrp.Position)
		local inFav = room ~= nil and room.Name == fav.Name
		local roomDark = room ~= nil and (not room.IsLit or not WorldBuilderService.BreakerOn)

		if inFav and roomDark and GhostConfig.HasEvidence(ghost, "SpiritBox") and rng:NextNumber() < 0.78 then
			local reply = SPIRIT_BOX_LINES[rng:NextInteger(1, #SPIRIT_BOX_LINES)]
			spiritBoxResponseEvent:FireClient(player, { Responded = true, Text = reply })
			registerEMFSpot(hrp.Position, 3)
		else
			local hint = (inFav and not roomDark) and "Terlalu terang — matikan lampu ruangan dulu..." or "... (hanya statis radio)"
			spiritBoxResponseEvent:FireClient(player, { Responded = false, Text = hint })
		end
	end)

	-- React quickly when a Ghost Writing Book is placed in Favorite Room
	EquipmentService.OnBookPlaced = function(entry)
		local ghost = GhostAIService.CurrentGhost
		local fav = GhostAIService.FavoriteRoom
		if ghost and fav and entry.RoomName == fav.Name and GhostConfig.HasEvidence(ghost, "GhostWriting") then
			task.delay(rng:NextNumber(4.5, 9.5), function()
				if GhostAIService.RoundActive and GhostAIService.CurrentGhost == ghost and entry.Model.Parent then
					EquipmentService.MarkBookWritten(entry)
					registerEMFSpot(fav.Center + Vector3.new(0, 2, 0), 3)
				end
			end)
		end
	end

	-- Main Ghost AI Ambient + Hunt Evaluation Loop
	task.spawn(function()
		while true do
			task.wait(6.5)
			local ghost = GhostAIService.CurrentGhost
			local fav = GhostAIService.FavoriteRoom
			if GhostAIService.RoundActive and ghost and fav and not GhostAIService.IsHunting then
				-- Ambient paranormal interaction roll
				if rng:NextNumber() < (0.58 * ghost.ActivityRate) then
					triggerAmbientInteraction()
				end

				-- Check if Hunt should trigger (after Prep + Cooldown, and at least 1 player inside house!)
				local now = os.clock()
				local prepDone = (now - GhostAIService.RoundStartTime) >= GameConfig.PrepDurationSeconds
				local coolDone = (now - GhostAIService.LastHuntEndTime) >= GameConfig.HuntCooldownSeconds
				if prepDone and coolDone then
					local someoneInside = false
					for _, p in ipairs(Players:GetPlayers()) do
						local hrp = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
						local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
						if hrp and hum and hum.Health > 0 and WorldBuilderService.IsInsideHouse(hrp.Position) then
							someoneInside = true
							break
						end
					end

					if someoneInside then
						local avgSanity = SanityService.GetAverageSanity()
						local threshold = ghost.HuntSanityThreshold
						if ghost.DarknessBonus then
							threshold += (not fav.IsLit) and 10 or -12
						end
						if avgSanity <= threshold and rng:NextNumber() < 0.42 then
							GhostAIService.StartHunt()
						end
					end
				end
			end
		end
	end)
end

return GhostAIService
