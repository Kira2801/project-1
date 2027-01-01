--!strict
-- Client Realistic Graphics Controller:
-- 1. Real-Time Planar Reflections Engine (ViewportFrame mirrored camera on all "PlanarMirror" tagged glass planes)
-- 2. Dynamic Volumetric Light Beam attached to player's Flashlight & UV Light
-- 3. Dynamic Horror Color Grading & Emissive Bloom modulation (Normal / Low Sanity / Active Hunt)

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GraphicsConfig = require(Shared.Config.GraphicsConfig)
local Remotes = require(Shared.Net.Remotes)

local GraphicsController = {}

local player = Players.LocalPlayer
local currentSanity = 100
local isHunting = false

type MirrorEntry = {
	Part: BasePart,
	Viewport: ViewportFrame,
	Camera: Camera,
	World: WorldModel,
	AvatarProxy: Part,
}
local activeMirrors: { MirrorEntry } = {}

-- Reflects a point across a plane defined by planePos and unit normal
local function reflectPoint(p: Vector3, planePos: Vector3, normal: Vector3): Vector3
	local d = (p - planePos):Dot(normal)
	return p - normal * (2 * d)
end

-- Reflects a direction vector across a plane unit normal
local function reflectVector(v: Vector3, normal: Vector3): Vector3
	return v - normal * (2 * v:Dot(normal))
end

-- Builds a lightweight real-time Planar Reflection ViewportFrame on a tagged mirror part
local function setupPlanarMirror(mirrorPart: BasePart)
	if mirrorPart:FindFirstChild("PlanarReflectionGui") then return end

	local sg = Instance.new("SurfaceGui")
	sg.Name = "PlanarReflectionGui"
	sg.Face = Enum.NormalId.Front
	sg.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	sg.CanvasSize = Vector2.new(384, 384)
	sg.LightInfluence = 0.25
	sg.Brightness = 1.15
	sg.Parent = mirrorPart

	local vp = Instance.new("ViewportFrame")
	vp.Name = "MirrorViewport"
	vp.Size = UDim2.fromScale(1, 1)
	vp.BackgroundColor3 = Color3.fromRGB(16, 22, 32)
	vp.BackgroundTransparency = 0.08
	vp.Ambient = Color3.fromRGB(85, 95, 115)
	vp.LightColor = Color3.fromRGB(220, 232, 255)
	vp.LightDirection = Vector3.new(-0.4, -1, -0.5)
	vp.Parent = sg

	local world = Instance.new("WorldModel")
	world.Parent = vp

	local cam = Instance.new("Camera")
	cam.FieldOfView = 62
	cam.Parent = vp
	vp.CurrentCamera = cam

	-- Clone nearby room architecture within 34 studs into mirror WorldModel (one-time lightweight snapshot!)
	local map = workspace:FindFirstChild("BlairMap")
	if map then
		local mPos = mirrorPart.Position
		for _, desc in ipairs(map:GetDescendants()) do
			if desc:IsA("BasePart") and desc ~= mirrorPart and desc.Transparency < 0.85 then
				if (desc.Position - mPos).Magnitude < 32 and not desc.Name:find("PlanarMirror") then
					local clone = desc:Clone()
					for _, child in ipairs(clone:GetChildren()) do
						if child:IsA("ProximityPrompt") or child:IsA("Sound") or child:IsA("SurfaceGui") or child:IsA("ParticleEmitter") then
							child:Destroy()
						end
					end
					clone.Parent = world
				end
			end
		end
	end

	-- Live investigator silhouette proxy reflected in the mirror!
	local proxy = Instance.new("Part")
	proxy.Name = "PlayerReflectionProxy"
	proxy.Anchored = true
	proxy.CanCollide = false
	proxy.Size = Vector3.new(2.0, 5.2, 1.1)
	proxy.Color = Color3.fromRGB(58, 68, 86)
	proxy.Material = Enum.Material.SmoothPlastic
	proxy.Parent = world

	table.insert(activeMirrors, {
		Part = mirrorPart,
		Viewport = vp,
		Camera = cam,
		World = world,
		AvatarProxy = proxy,
	})
end

-- Attach a dynamic 3D volumetric light cone to Flashlight or UVLight tool handle!
local function attachToolVolumetricBeam(tool: Tool)
	local toolId = tool:GetAttribute("ToolId") :: string?
	if toolId ~= "Flashlight" and toolId ~= "UVLight" then return end
	local handle = tool:WaitForChild("Handle", 3) :: BasePart?
	if not handle or handle:FindFirstChild("ToolVolumetricBeam_1") then return end

	local isUV = (toolId == "UVLight")
	local beamColor = isUV and Color3.fromRGB(168, 82, 255) or Color3.fromRGB(255, 238, 198)
	local beamLen = isUV and 16 or 24
	local endWidth = isUV and 6.2 or 8.2

	local a0 = Instance.new("Attachment")
	a0.Name = "VolA0"
	a0.Position = Vector3.new(0.65, 0, 0)
	a0.Parent = handle

	local a1 = Instance.new("Attachment")
	a1.Name = "VolA1"
	a1.Position = Vector3.new(0.65 + beamLen, 0, 0)
	a1.Parent = handle

	local beam = Instance.new("Beam")
	beam.Name = "ToolVolumetricBeam_1"
	beam.Attachment0 = a0
	beam.Attachment1 = a1
	beam.Width0 = 0.45
	beam.Width1 = endWidth
	beam.Color = ColorSequence.new(beamColor)
	beam.Texture = "rbxasset://textures/particles/smoke_main.dds"
	beam.TextureMode = Enum.TextureMode.Stretch
	beam.TextureSpeed = 0.08
	beam.LightEmission = 1
	beam.LightInfluence = 0
	beam.FaceCamera = true
	beam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, isUV and 0.72 or 0.78),
		NumberSequenceKeypoint.new(0.45, 0.88),
		NumberSequenceKeypoint.new(1.0, 1.0),
	})
	beam.Parent = handle

	local spot = handle:FindFirstChild("BeamLight") :: SpotLight?
	if spot then
		beam.Enabled = spot.Enabled
		spot:GetPropertyChangedSignal("Enabled"):Connect(function()
			beam.Enabled = spot.Enabled
		end)
	end
end

function GraphicsController.Init()
	-- Subscribe to Sanity & Hunt state for Dynamic Color Grading
	local sanityEv = Remotes.GetEvent("SanityUpdated")
	sanityEv.OnClientEvent:Connect(function(data: { MySanity: number })
		currentSanity = data.MySanity or 100
	end)

	local huntEv = Remotes.GetEvent("HuntStateChanged")
	huntEv.OnClientEvent:Connect(function(data: { Active: boolean })
		isHunting = (data.Active == true)
	end)

	-- Bind Planar Mirrors (existing + dynamically streamed in)
	for _, inst in ipairs(CollectionService:GetTagged("PlanarMirror")) do
		if inst:IsA("BasePart") then
			task.defer(setupPlanarMirror, inst)
		end
	end
	CollectionService:GetInstanceAddedSignal("PlanarMirror"):Connect(function(inst)
		if inst:IsA("BasePart") then
			task.defer(setupPlanarMirror, inst)
		end
	end)

	-- Attach Volumetric Cone Beams to Flashlight / UV Light whenever equipped
	local function watchChar(char: Model)
		for _, c in ipairs(char:GetChildren()) do
			if c:IsA("Tool") then task.defer(attachToolVolumetricBeam, c) end
		end
		char.ChildAdded:Connect(function(c)
			if c:IsA("Tool") then task.defer(attachToolVolumetricBeam, c) end
		end)
	end
	if player.Character then watchChar(player.Character) end
	player.CharacterAdded:Connect(watchChar)

	-- Main Render Loop:
	-- 1) Throttled 24 Hz Planar Mirror Camera reflection updates (ONLY when within 34 studs!)
	-- 2) Smooth 60 FPS Dynamic Color Grading & Emissive Bloom interpolation
	local mirrorAccum = 0
	RunService.RenderStepped:Connect(function(dt)
		-- Dynamic Horror Color Grading & Bloom
		local cc = Lighting:FindFirstChild("BlairColorGrade") :: ColorCorrectionEffect?
		local bloom = Lighting:FindFirstChild("BlairBloom") :: BloomEffect?
		if cc then
			local target = GraphicsConfig.ColorGrades.Normal
			if isHunting then
				target = GraphicsConfig.ColorGrades.Hunt
			elseif currentSanity < 40 then
				target = GraphicsConfig.ColorGrades.LowSanity
			end
			local alpha = math.clamp(dt * 3.5, 0, 1)
			cc.Brightness += (target.Brightness - cc.Brightness) * alpha
			cc.Contrast += (target.Contrast - cc.Contrast) * alpha
			cc.Saturation += (target.Saturation - cc.Saturation) * alpha
			cc.TintColor = cc.TintColor:Lerp(target.TintColor, alpha)
		end
		if bloom then
			local targetBloom = isHunting and (GraphicsConfig.Bloom.Intensity + 0.35 * (math.sin(os.clock() * 9) * 0.5 + 0.5)) or GraphicsConfig.Bloom.Intensity
			bloom.Intensity += (targetBloom - bloom.Intensity) * math.clamp(dt * 6, 0, 1)
		end

		-- Throttled 24 Hz Real-Time Planar Reflections
		mirrorAccum += dt
		if mirrorAccum < 0.042 then return end
		mirrorAccum = 0

		local cam = workspace.CurrentCamera
		if not cam then return end
		local camPos = cam.CFrame.Position
		local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?

		for i = #activeMirrors, 1, -1 do
			local m = activeMirrors[i]
			if not m.Part or not m.Part.Parent then
				table.remove(activeMirrors, i)
				continue
			end
			local mPos = m.Part.Position
			local dist = (camPos - mPos).Magnitude
			if dist > 34 then
				continue
			end
			local normal = m.Part.CFrame.LookVector -- Front face normal
			-- Only update when camera is in front of the mirror plane
			if (camPos - mPos):Dot(normal) <= 0.1 then
				continue
			end

			local refCamPos = reflectPoint(camPos, mPos, normal)
			local refLook = reflectVector(cam.CFrame.LookVector, normal)
			m.Camera.CFrame = CFrame.lookAt(refCamPos, refCamPos + refLook)

			if hrp then
				m.AvatarProxy.CFrame = CFrame.new(hrp.Position)
				m.AvatarProxy.Transparency = 0
			else
				m.AvatarProxy.Transparency = 1
			end
		end
	end)
end

return GraphicsController
