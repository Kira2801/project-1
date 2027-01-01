--!strict
-- Controls all 9 Investigation Tools on Client:
-- Flashlight (F/Click), EMF Reader (5-LED bar + beeps), Thermometer (°C),
-- Spirit Box (static + ghost voice text), UV Light (reveals hidden UV handprints),
-- Ghost Book (floor placement), Video Camera (Night Vision + reveals Ghost Orbs),
-- SLS Camera (grid overlay + reveals SLS stick-figure), Sanity Soda (+35% sanity)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local EquipmentConfig = require(Shared.Config.EquipmentConfig)
local Remotes = require(Shared.Net.Remotes)

local EquipmentController = {}

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local currentToolId: string? = nil
local flashlightOn = true
local uvLightOn = true
local nightVisionOn = false
local slsScanOn = false
local currentRoomTemp = 15.0
local activeEmfSpots: { { Position: Vector3, Level: number, ExpiresAt: number } } = {}
local lastSpiritBoxReply = ""
local lastSpiritBoxTime = 0
local lastSpiritQueryAt = 0

function EquipmentController.Init()
	local toggleLightEv = Remotes.GetEvent("ToggleFlashlight")
	local spiritBoxQueryEv = Remotes.GetEvent("SpiritBoxQuery")
	local spiritBoxRespEv = Remotes.GetEvent("SpiritBoxResponse")
	local placeBookEv = Remotes.GetEvent("PlaceGhostBook")
	local sodaEv = Remotes.GetEvent("ConsumeSanitySoda")
	local ghostActEv = Remotes.GetEvent("GhostActivity")
	local sanityEv = Remotes.GetEvent("SanityUpdated")

	-- Build Tool Readout + Night Vision / SLS Camera Overlays
	local sg = Instance.new("ScreenGui")
	sg.Name = "BlairEquipmentGui"
	sg.IgnoreGuiInset = true
	sg.ResetOnSpawn = false
	sg.DisplayOrder = 4
	sg.Parent = playerGui

	-- Night Vision Overlay (Video Camera)
	local nvFrame = Instance.new("Frame")
	nvFrame.Name = "NightVisionOverlay"
	nvFrame.Size = UDim2.fromScale(1, 1)
	nvFrame.BackgroundColor3 = Color3.fromRGB(35, 145, 65)
	nvFrame.BackgroundTransparency = 0.78
	nvFrame.Visible = false
	nvFrame.Parent = sg

	local nvRec = Instance.new("TextLabel")
	nvRec.Position = UDim2.new(0, 24, 0, 74)
	nvRec.Size = UDim2.fromOffset(260, 32)
	nvRec.BackgroundTransparency = 1
	nvRec.Font = Enum.Font.Code
	nvRec.TextSize = 20
	nvRec.TextXAlignment = Enum.TextXAlignment.Left
	nvRec.TextColor3 = Color3.fromRGB(165, 255, 185)
	nvRec.Text = "● REC [NIGHT VISION] — SCANNING ORBS"
	nvRec.Parent = nvFrame

	-- SLS Grid Overlay (SLS Camera)
	local slsFrame = Instance.new("Frame")
	slsFrame.Name = "SLSOverlay"
	slsFrame.Size = UDim2.fromScale(1, 1)
	slsFrame.BackgroundColor3 = Color3.fromRGB(90, 20, 30)
	slsFrame.BackgroundTransparency = 0.85
	slsFrame.Visible = false
	slsFrame.Parent = sg

	local slsLbl = Instance.new("TextLabel")
	slsLbl.Position = UDim2.new(0, 24, 0, 74)
	slsLbl.Size = UDim2.fromOffset(310, 32)
	slsLbl.BackgroundTransparency = 1
	slsLbl.Font = Enum.Font.Code
	slsLbl.TextSize = 20
	slsLbl.TextXAlignment = Enum.TextXAlignment.Left
	slsLbl.TextColor3 = Color3.fromRGB(255, 110, 110)
	slsLbl.Text = "[SLS INFRARED GRID] — SCANNING ENTITIES"
	slsLbl.Parent = slsFrame

	-- Compact Live Tool Readout Panel (bottom-right)
	local readout = Instance.new("Frame")
	readout.Name = "ToolReadout"
	readout.AnchorPoint = Vector2.new(1, 1)
	readout.Position = UDim2.new(1, -20, 1, -24)
	readout.Size = UDim2.fromOffset(290, 108)
	readout.BackgroundColor3 = Color3.fromRGB(18, 20, 26)
	readout.BackgroundTransparency = 0.16
	readout.Visible = false
	readout.Parent = sg
	local rc = Instance.new("UICorner")
	rc.CornerRadius = UDim.new(0, 10)
	rc.Parent = readout
	local rs = Instance.new("UIStroke")
	rs.Color = Color3.fromRGB(95, 110, 132)
	rs.Thickness = 1.5
	rs.Parent = readout

	local toolTitle = Instance.new("TextLabel")
	toolTitle.Position = UDim2.fromOffset(12, 8)
	toolTitle.Size = UDim2.new(1, -24, 0, 22)
	toolTitle.BackgroundTransparency = 1
	toolTitle.Font = Enum.Font.GothamBold
	toolTitle.TextSize = 15
	toolTitle.TextXAlignment = Enum.TextXAlignment.Left
	toolTitle.TextColor3 = Color3.fromRGB(235, 240, 248)
	toolTitle.Text = "EMF Reader"
	toolTitle.Parent = readout

	local toolValue = Instance.new("TextLabel")
	toolValue.Position = UDim2.fromOffset(12, 34)
	toolValue.Size = UDim2.new(1, -24, 0, 34)
	toolValue.BackgroundTransparency = 1
	toolValue.Font = Enum.Font.Code
	toolValue.TextSize = 22
	toolValue.TextXAlignment = Enum.TextXAlignment.Left
	toolValue.TextColor3 = Color3.fromRGB(115, 245, 155)
	toolValue.Text = "EMF: 1"
	toolValue.Parent = readout

	-- EMF 5-LED Bar inside readout (shown only when holding EMFReader)
	local emfBar = Instance.new("Frame")
	emfBar.Position = UDim2.fromOffset(12, 38)
	emfBar.Size = UDim2.new(1, -24, 0, 26)
	emfBar.BackgroundTransparency = 1
	emfBar.Visible = false
	emfBar.Parent = readout
	local emfLeds: { Frame } = {}
	local ledColors = {
		Color3.fromRGB(65, 235, 105),
		Color3.fromRGB(165, 235, 65),
		Color3.fromRGB(245, 225, 65),
		Color3.fromRGB(255, 145, 50),
		Color3.fromRGB(255, 45, 45),
	}
	for i = 1, 5 do
		local led = Instance.new("Frame")
		led.Position = UDim2.new((i - 1) * 0.2, 2, 0, 2)
		led.Size = UDim2.new(0.18, 0, 1, -4)
		led.BackgroundColor3 = Color3.fromRGB(40, 44, 52)
		led.Parent = emfBar
		local lc = Instance.new("UICorner")
		lc.CornerRadius = UDim.new(0, 5)
		lc.Parent = led
		emfLeds[i] = led
	end

	local toolHint = Instance.new("TextLabel")
	toolHint.Position = UDim2.fromOffset(12, 72)
	toolHint.Size = UDim2.new(1, -24, 0, 30)
	toolHint.BackgroundTransparency = 1
	toolHint.Font = Enum.Font.Gotham
	toolHint.TextSize = 12
	toolHint.TextWrapped = true
	toolHint.TextXAlignment = Enum.TextXAlignment.Left
	toolHint.TextColor3 = Color3.fromRGB(175, 184, 198)
	toolHint.Text = ""
	toolHint.Parent = readout

	-- Client Audio SFX (Static / Spirit Box / EMF)
	local staticSound = Instance.new("Sound")
	staticSound.Name = "DeviceStatic"
	staticSound.SoundId = GameConfig.Sounds.RadioStatic
	staticSound.Volume = 0.45
	staticSound.Parent = sg

	local clickSound = Instance.new("Sound")
	clickSound.Name = "DeviceClick"
	clickSound.SoundId = GameConfig.Sounds.LightSwitch
	clickSound.Volume = 0.55
	clickSound.Parent = sg

	-- Listen to Server events
	sanityEv.OnClientEvent:Connect(function(data: { RoomTemp: number })
		currentRoomTemp = data.RoomTemp or 15.0
	end)

	ghostActEv.OnClientEvent:Connect(function(data: { Position: Vector3, EmfLevel: number })
		if data.Position and data.EmfLevel then
			table.insert(activeEmfSpots, {
				Position = data.Position,
				Level = data.EmfLevel,
				ExpiresAt = os.clock() + 22,
			})
		end
	end)

	spiritBoxRespEv.OnClientEvent:Connect(function(data: { Responded: boolean, Text: string })
		lastSpiritBoxReply = data.Responded and ("👻 \"" .. data.Text .. "\"") or data.Text
		lastSpiritBoxTime = os.clock()
		staticSound.TimePosition = 0
		staticSound.Volume = data.Responded and 0.75 or 0.35
		staticSound:Play()
		task.delay(1.8, function()
			if staticSound.IsPlaying then staticSound:Stop() end
		end)
	end)

	local function useCurrentTool()
		if not currentToolId then return end
		if currentToolId == "Flashlight" then
			flashlightOn = not flashlightOn
			clickSound:Play()
			toggleLightEv:FireServer(flashlightOn)
		elseif currentToolId == "UVLight" then
			uvLightOn = not uvLightOn
			clickSound:Play()
			toggleLightEv:FireServer(uvLightOn)
		elseif currentToolId == "VideoCamera" then
			nightVisionOn = not nightVisionOn
			clickSound:Play()
		elseif currentToolId == "SLSCamera" then
			slsScanOn = not slsScanOn
			clickSound:Play()
		elseif currentToolId == "SpiritBox" then
			if os.clock() - lastSpiritQueryAt < 2.2 then return end
			lastSpiritQueryAt = os.clock()
			lastSpiritBoxReply = "Memindai frekuensi..."
			lastSpiritBoxTime = os.clock()
			spiritBoxQueryEv:FireServer()
		elseif currentToolId == "GhostBook" then
			placeBookEv:FireServer()
		elseif currentToolId == "SanitySoda" then
			sodaEv:FireServer()
		end
	end

	-- Bind Tool Activated & Quick Key F
	local function bindTool(tool: Tool)
		tool.Activated:Connect(useCurrentTool)
	end
	local function watchCharacter(char: Model)
		char.ChildAdded:Connect(function(c)
			if c:IsA("Tool") then
				currentToolId = c:GetAttribute("ToolId") :: string?
				bindTool(c)
				if currentToolId == "Flashlight" then toggleLightEv:FireServer(flashlightOn) end
				if currentToolId == "UVLight" then toggleLightEv:FireServer(uvLightOn) end
			end
		end)
		char.ChildRemoved:Connect(function(c)
			if c:IsA("Tool") then
				currentToolId = nil
				nightVisionOn = false
				slsScanOn = false
			end
		end)
	end
	if player.Character then watchCharacter(player.Character) end
	player.CharacterAdded:Connect(watchCharacter)

	UserInputService.InputBegan:Connect(function(input, gp)
		if gp then return end
		if input.KeyCode == Enum.KeyCode.F then
			if currentToolId == "Flashlight" or currentToolId == "UVLight" then
				useCurrentTool()
			end
		end
	end)

	-- Throttled 10 Hz Client Update Loop (Zero-Lag Evidence Scanner!)
	local accum = 0
	RunService.RenderStepped:Connect(function(dt)
		accum += dt
		if accum < 0.1 then return end
		accum = 0

		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local cfg = currentToolId and EquipmentConfig.ById[currentToolId] or nil

		readout.Visible = (cfg ~= nil)
		nvFrame.Visible = (currentToolId == "VideoCamera" and nightVisionOn)
		slsFrame.Visible = (currentToolId == "SLSCamera" and slsScanOn)

		if cfg and hrp then
			toolTitle.Text = cfg.Name
			toolHint.Text = cfg.UsageHint
			emfBar.Visible = (currentToolId == "EMFReader")
			toolValue.Visible = (currentToolId ~= "EMFReader")

			if currentToolId == "EMFReader" then
				local now = os.clock()
				local maxEmf = 1
				for i = #activeEmfSpots, 1, -1 do
					local sp = activeEmfSpots[i]
					if now > sp.ExpiresAt then
						table.remove(activeEmfSpots, i)
					elseif (hrp.Position - sp.Position).Magnitude <= 19 then
						if sp.Level > maxEmf then maxEmf = sp.Level end
					end
				end
				for i = 1, 5 do
					emfLeds[i].BackgroundColor3 = (i <= maxEmf) and ledColors[i] or Color3.fromRGB(38, 42, 48)
				end
				rs.Color = (maxEmf >= 5) and Color3.fromRGB(255, 55, 55) or Color3.fromRGB(95, 110, 132)
				if maxEmf >= 4 and not staticSound.IsPlaying then
					staticSound.Volume = (maxEmf == 5) and 0.45 or 0.22
					staticSound.TimePosition = 0
					staticSound:Play()
					task.delay(0.35, function() if staticSound.IsPlaying then staticSound:Stop() end end)
				end
			elseif currentToolId == "Thermometer" then
				local freezing = currentRoomTemp <= 0.0
				toolValue.Text = string.format("%.1f °C%s", currentRoomTemp, freezing and "  [FREEZING!]" or "")
				toolValue.TextColor3 = freezing and Color3.fromRGB(95, 220, 255) or Color3.fromRGB(235, 240, 248)
				rs.Color = freezing and Color3.fromRGB(95, 220, 255) or Color3.fromRGB(95, 110, 132)
			elseif currentToolId == "SpiritBox" then
				local recent = (os.clock() - lastSpiritBoxTime) < 6.0
				toolValue.Text = recent and lastSpiritBoxReply or "SIAP — KLIK UNTUK BERTANYA"
				toolValue.TextColor3 = recent and Color3.fromRGB(255, 195, 95) or Color3.fromRGB(185, 192, 205)
				rs.Color = Color3.fromRGB(255, 165, 65)
			elseif currentToolId == "Flashlight" then
				toolValue.Text = flashlightOn and "LAMPU: MENYALA" or "LAMPU: MATI"
				toolValue.TextColor3 = flashlightOn and Color3.fromRGB(255, 242, 185) or Color3.fromRGB(140, 145, 155)
				rs.Color = Color3.fromRGB(95, 110, 132)
			elseif currentToolId == "UVLight" then
				toolValue.Text = uvLightOn and "SINAR UV: AKTIF" or "SINAR UV: MATI"
				toolValue.TextColor3 = uvLightOn and Color3.fromRGB(190, 125, 255) or Color3.fromRGB(140, 145, 155)
				rs.Color = Color3.fromRGB(168, 92, 255)
			elseif currentToolId == "VideoCamera" then
				toolValue.Text = nightVisionOn and "NIGHT VISION: ON" or "NIGHT VISION: OFF (KLIK)"
				toolValue.TextColor3 = nightVisionOn and Color3.fromRGB(120, 255, 155) or Color3.fromRGB(175, 182, 192)
				rs.Color = Color3.fromRGB(115, 255, 165)
			elseif currentToolId == "SLSCamera" then
				toolValue.Text = slsScanOn and "PEMINDAI SLS: ON" or "PEMINDAI SLS: OFF (KLIK)"
				toolValue.TextColor3 = slsScanOn and Color3.fromRGB(255, 95, 95) or Color3.fromRGB(175, 182, 192)
				rs.Color = Color3.fromRGB(255, 75, 75)
			elseif currentToolId == "GhostBook" then
				toolValue.Text = "KLIK UNTUK LETAKKAN"
				toolValue.TextColor3 = Color3.fromRGB(235, 215, 175)
				rs.Color = Color3.fromRGB(165, 95, 75)
			elseif currentToolId == "SanitySoda" then
				toolValue.Text = "KLIK UNTUK MINUM (+35%)"
				toolValue.TextColor3 = Color3.fromRGB(125, 225, 255)
				rs.Color = Color3.fromRGB(65, 185, 240)
			end
		end

		-- Local Evidence Visibility Engine (UV Handprints, Ghost Orbs, SLS Silhouettes!)
		local map = workspace:FindFirstChild("BlairMap")
		local house = map and map:FindFirstChild("HauntedHouse")
		local roomsFolder = house and house:FindFirstChild("Rooms")
		if roomsFolder and hrp then
			local uvActiveTool = (currentToolId == "UVLight" and uvLightOn)
			local nvActiveTool = (currentToolId == "VideoCamera" and nightVisionOn)
			local slsActiveTool = (currentToolId == "SLSCamera" and slsScanOn)

			for _, rf in ipairs(roomsFolder:GetChildren()) do
				-- 1. UV Handprint visibility
				local uvPart = rf:FindFirstChild("UVHandprint") :: BasePart?
				if uvPart then
					local isUV = (uvPart:GetAttribute("UVActive") == true)
					local showUV = uvActiveTool and isUV and (hrp.Position - uvPart.Position).Magnitude < 22
					uvPart.Transparency = showUV and 0.15 or 1
					local uvGui = uvPart:FindFirstChild("UVDecal") :: SurfaceGui?
					if uvGui then uvGui.Enabled = showUV end
				end

				-- 2. Ghost Orb visibility (ONLY via Video Camera Night Vision!)
				local orbPart = rf:FindFirstChild("GhostOrbAnchor") :: BasePart?
				if orbPart then
					local isOrb = (orbPart:GetAttribute("OrbActive") == true)
					local att = orbPart:FindFirstChild("OrbAttachment")
					local emit = att and att:FindFirstChild("GhostOrbEmitter") :: ParticleEmitter?
					if emit then
						emit.Enabled = nvActiveTool and isOrb
					end
				end

				-- 3. SLS Anomaly Stick-Figure visibility (ONLY via SLS Camera scan!)
				local slsModel = rf:FindFirstChild("SLSAnomalyFigure") :: Model?
				if slsModel then
					local isSLS = (slsModel:GetAttribute("SLSActive") == true)
					local showSLS = slsActiveTool and isSLS
					for _, p in ipairs(slsModel:GetChildren()) do
						if p:IsA("BasePart") then
							p.Transparency = showSLS and 0.18 or 1
						end
					end
				end
			end
		end
	end)
end

return EquipmentController
