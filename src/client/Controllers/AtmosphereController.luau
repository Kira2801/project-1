--!strict
-- Handles Horror Atmosphere, Hunt Heartbeat proximity audio, Red Hunt Vignette,
-- Freezing Breath indicator, and balanced Stamina-based Sprint (Shift + WASD)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Remotes = require(Shared.Net.Remotes)

local AtmosphereController = {}
AtmosphereController.CurrentStamina = GameConfig.MaxStamina
AtmosphereController.IsHunting = false
AtmosphereController.InGrace = false
AtmosphereController.LastGhostPos = nil :: Vector3?
AtmosphereController.CurrentTemp = 15.0
AtmosphereController.OnStaminaChanged = nil :: ((stamina: number) -> ())?

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

function AtmosphereController.Init()
	-- Create subtle fullscreen horror vignette & hunt warning banner
	local sg = Instance.new("ScreenGui")
	sg.Name = "BlairAtmosphereGui"
	sg.IgnoreGuiInset = true
	sg.ResetOnSpawn = false
	sg.DisplayOrder = 5
	sg.Parent = playerGui

	local huntBorder = Instance.new("Frame")
	huntBorder.Name = "HuntVignette"
	huntBorder.Size = UDim2.fromScale(1, 1)
	huntBorder.BackgroundColor3 = Color3.fromRGB(165, 10, 14)
	huntBorder.BackgroundTransparency = 1
	huntBorder.BorderSizePixel = 0
	huntBorder.Parent = sg

	local huntAlert = Instance.new("TextLabel")
	huntAlert.Name = "HuntAlert"
	huntAlert.AnchorPoint = Vector2.new(0.5, 0)
	huntAlert.Position = UDim2.new(0.5, 0, 0.14, 0)
	huntAlert.Size = UDim2.fromOffset(440, 42)
	huntAlert.BackgroundColor3 = Color3.fromRGB(48, 8, 12)
	huntAlert.BackgroundTransparency = 0.25
	huntAlert.Visible = false
	huntAlert.Font = Enum.Font.GothamBold
	huntAlert.TextSize = 20
	huntAlert.TextColor3 = Color3.fromRGB(255, 90, 90)
	huntAlert.Text = "⚠ HUNT DIMULAI — SEMBUNYI & PUTUS PANDANGAN! ⚠"
	huntAlert.Parent = sg
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = huntAlert

	-- Proximity Heartbeat Sound
	local heartbeat = Instance.new("Sound")
	heartbeat.Name = "BlairHeartbeat"
	heartbeat.SoundId = GameConfig.Sounds.Heartbeat
	heartbeat.Looped = true
	heartbeat.Volume = 0
	heartbeat.Parent = sg

	-- Listen to Hunt & Sanity/Temperature events
	local huntEv = Remotes.GetEvent("HuntStateChanged")
	huntEv.OnClientEvent:Connect(function(data: { Active: boolean, Grace: boolean, GhostPos: Vector3? })
		AtmosphereController.IsHunting = data.Active
		AtmosphereController.InGrace = data.Grace
		AtmosphereController.LastGhostPos = data.GhostPos
		huntAlert.Visible = data.Active
		if data.Active then
			huntAlert.Text = data.Grace
				and "⚠ LAMPU BERKEDIP! PINTU TERKUNCI — HUNT SEGERA DIMULAI! ⚠"
				or "⚠ HANTU SEDANG BERBURU — SEMBUNYI! ⚠"
			if not heartbeat.IsPlaying then
				heartbeat:Play()
			end
		else
			heartbeat.Volume = 0
			heartbeat:Stop()
			huntBorder.BackgroundTransparency = 1
		end
	end)

	local sanityEv = Remotes.GetEvent("SanityUpdated")
	sanityEv.OnClientEvent:Connect(function(data: { RoomTemp: number })
		AtmosphereController.CurrentTemp = data.RoomTemp or 15.0
	end)

	-- Freezing Breath Emitter attached cleanly to player's Head
	local breathEmitter: ParticleEmitter? = nil
	local function attachBreath(char: Model)
		local head = char:WaitForChild("Head", 5) :: BasePart?
		if not head then return end
		local em = Instance.new("ParticleEmitter")
		em.Name = "FreezingBreath"
		em.Enabled = false
		em.Texture = "rbxasset://textures/particles/smoke_main.dds"
		em.Color = ColorSequence.new(Color3.fromRGB(215, 238, 255))
		em.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) })
		em.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1.1) })
		em.Lifetime = NumberRange.new(0.8, 1.3)
		em.Rate = 4
		em.Speed = NumberRange.new(0.8, 1.6)
		em.EmissionDirection = Enum.NormalId.Front
		em.Parent = head
		breathEmitter = em
	end
	if player.Character then attachBreath(player.Character) end
	player.CharacterAdded:Connect(attachBreath)

	-- Per-frame loop: Stamina Sprint + Heartbeat intensity + Hunt flicker + Freezing breath
	RunService.RenderStepped:Connect(function(dt)
		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?

		-- 1. Stamina-balanced Sprint (Shift + WASD)
		if hum and hum.Health > 0 then
			local typing = UserInputService:GetFocusedTextBox() ~= nil
			local shift = (not typing) and (UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) or UserInputService:IsKeyDown(Enum.KeyCode.RightShift))
			local moving = hum.MoveDirection.Magnitude > 0.05

			if shift and moving and AtmosphereController.CurrentStamina > 2 then
				hum.WalkSpeed = GameConfig.SprintSpeed
				AtmosphereController.CurrentStamina = math.max(0, AtmosphereController.CurrentStamina - GameConfig.StaminaDrainPerSec * dt)
			else
				hum.WalkSpeed = GameConfig.WalkSpeed
				AtmosphereController.CurrentStamina = math.min(GameConfig.MaxStamina, AtmosphereController.CurrentStamina + GameConfig.StaminaRegenPerSec * dt)
			end
			if AtmosphereController.OnStaminaChanged then
				AtmosphereController.OnStaminaChanged(AtmosphereController.CurrentStamina)
			end
		end

		-- 2. Freezing breath toggle when room temp <= 0°C
		if breathEmitter and breathEmitter.Parent then
			breathEmitter.Enabled = (AtmosphereController.CurrentTemp <= 0.0)
		end

		-- 3. Hunt Heartbeat & Red Pulse Vignette
		if AtmosphereController.IsHunting and hrp then
			local dist = AtmosphereController.LastGhostPos and (hrp.Position - AtmosphereController.LastGhostPos).Magnitude or 40
			local closeness = math.clamp(1 - (dist / 58), 0.15, 1)
			heartbeat.Volume = 0.2 + closeness * 1.15
			heartbeat.PlaybackSpeed = 0.9 + closeness * 0.7
			local pulse = (math.sin(os.clock() * (5 + closeness * 6)) * 0.5 + 0.5)
			huntBorder.BackgroundTransparency = 1 - (0.08 + closeness * 0.26 * pulse)
		end
	end)
end

return AtmosphereController
