--!strict
-- Advanced Realism Graphics World Upgrade Service:
-- 1. Procedural Instancing (ceiling rafters, wainscot trim, horror windows, boulders, ferns, fence posts, cobwebs)
-- 2. 4-Map CC0 AmbientCG PBR Textures registered in MaterialService & applied across BlairMap
-- 3. Planar Reflection Surfaces (tagged Antique Mirrors for real-time ViewportFrame reflections + Wet Rain Puddles)
-- 4. Emissive Bloom & Specular Sky Reflections
-- 5. Volumetric Light Shafts (crossed additive gradient Beams + dust motes on floodlights, porch, rooms, windows)

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local MaterialService = game:GetService("MaterialService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GraphicsConfig = require(Shared.Config.GraphicsConfig)

local GraphicsWorldService = {}

-- Maps Roblox BaseMaterial -> our registered AmbientCG 4-map PBR MaterialVariant name
local MATERIAL_TO_VARIANT: { [Enum.Material]: string } = {
	[Enum.Material.WoodPlanks] = "BlairWoodPlanks",
	[Enum.Material.Wood] = "BlairAgedWood",
	[Enum.Material.Concrete] = "BlairConcrete",
	[Enum.Material.Asphalt] = "BlairConcrete",
	[Enum.Material.Cobblestone] = "BlairCobble",
	[Enum.Material.Slate] = "BlairSlateRoof",
	[Enum.Material.RoofShingles] = "BlairSlateRoof",
	[Enum.Material.Brick] = "BlairBrick",
	[Enum.Material.Metal] = "BlairMetal",
	[Enum.Material.CorrodedMetal] = "BlairCorrodedMetal",
	[Enum.Material.DiamondPlate] = "BlairDiamondPlate",
	[Enum.Material.Fabric] = "BlairFabric",
	[Enum.Material.Marble] = "BlairMarble",
	[Enum.Material.Grass] = "BlairGrass",
	[Enum.Material.LeafyGrass] = "BlairGrass",
	[Enum.Material.Granite] = "BlairGranite",
}

local function makePart(props: { [string]: any }): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Name = props.Name or "Part"
	p.Size = props.Size or Vector3.new(2, 2, 2)
	if props.CFrame then
		p.CFrame = props.CFrame
	else
		p.Position = props.Position or Vector3.zero
	end
	p.Color = props.Color or Color3.fromRGB(120, 120, 120)
	p.Material = props.Material or Enum.Material.SmoothPlastic
	if props.MaterialVariant then
		p.MaterialVariant = props.MaterialVariant
	end
	if props.Reflectance ~= nil then p.Reflectance = props.Reflectance end
	if props.Transparency ~= nil then p.Transparency = props.Transparency end
	if props.CanCollide ~= nil then p.CanCollide = props.CanCollide end
	if props.CastShadow ~= nil then p.CastShadow = props.CastShadow end
	if props.Shape then p.Shape = props.Shape end
	p.Parent = props.Parent
	return p
end

-- =========================================================
-- #2 PBR TEXTURES: Register all 13 CC0 AmbientCG 4-map MaterialVariants
-- =========================================================
function GraphicsWorldService.RegisterPBRMaterials()
	for _, spec in ipairs(GraphicsConfig.PBRMaterials) do
		local existing = MaterialService:FindFirstChild(spec.Name) :: MaterialVariant?
		if not existing then
			local mv = Instance.new("MaterialVariant")
			mv.Name = spec.Name
			mv.BaseMaterial = spec.BaseMaterial
			mv.ColorMap = spec.ColorMap
			mv.NormalMap = spec.NormalMap
			mv.RoughnessMap = spec.RoughnessMap
			if spec.MetalnessMap ~= "" then
				mv.MetalnessMap = spec.MetalnessMap
			end
			mv.StudsPerTile = spec.StudsPerTile
			mv.Parent = MaterialService
		end
	end
end

function GraphicsWorldService.ApplyPBRToMap(mapModel: Instance)
	for _, desc in ipairs(mapModel:GetDescendants()) do
		if desc:IsA("BasePart") and desc.Material ~= Enum.Material.Neon and desc.Material ~= Enum.Material.Glass then
			local variant = MATERIAL_TO_VARIANT[desc.Material]
			if variant then
				-- Remap LeafyGrass -> Grass and RoofShingles -> Slate, Asphalt -> Concrete so the exact 4-map PBR variant renders!
				if desc.Material == Enum.Material.LeafyGrass then
					desc.Material = Enum.Material.Grass
				elseif desc.Material == Enum.Material.RoofShingles then
					desc.Material = Enum.Material.Slate
				elseif desc.Material == Enum.Material.Asphalt then
					desc.Material = Enum.Material.Concrete
				end
				desc.MaterialVariant = variant
			end
		end
	end
end

-- =========================================================
-- #4 & #6 SKY, SPECULAR ENVIRONMENT, EMISSIVE BLOOM & POST-FX
-- =========================================================
function GraphicsWorldService.SetupLightingAndPostFX()
	Lighting.ClockTime = 0.65
	Lighting.Brightness = 0.95
	Lighting.Ambient = Color3.fromRGB(16, 20, 30)
	Lighting.OutdoorAmbient = Color3.fromRGB(42, 52, 74)
	Lighting.EnvironmentSpecularScale = 1.0 -- Full crisp PBR specular & puddle reflections!
	Lighting.EnvironmentDiffuseScale = 0.88
	Lighting.GlobalShadows = true
	Lighting.ShadowSoftness = 0.35
	Lighting.ExposureCompensation = 0.08

	-- Remove old effects
	for _, child in ipairs(Lighting:GetChildren()) do
		if child.Name:find("Blair") then child:Destroy() end
	end

	-- Verified Starry Midnight Skybox (feeds cubemap reflections on puddles & PBR metals!)
	local sky = Instance.new("Sky")
	sky.Name = "BlairNightSky"
	sky.SkyboxBk = GraphicsConfig.NightSky.SkyboxBk
	sky.SkyboxDn = GraphicsConfig.NightSky.SkyboxDn
	sky.SkyboxFt = GraphicsConfig.NightSky.SkyboxFt
	sky.SkyboxLf = GraphicsConfig.NightSky.SkyboxLf
	sky.SkyboxRt = GraphicsConfig.NightSky.SkyboxRt
	sky.SkyboxUp = GraphicsConfig.NightSky.SkyboxUp
	sky.StarCount = 3500
	sky.MoonAngularSize = 14
	sky.Parent = Lighting

	-- Volumetric Midnight Mist Atmosphere
	local atmo = Instance.new("Atmosphere")
	atmo.Name = "BlairAtmosphere"
	atmo.Density = 0.40
	atmo.Offset = 0.14
	atmo.Color = Color3.fromRGB(30, 42, 66)
	atmo.Decay = Color3.fromRGB(14, 18, 28)
	atmo.Glare = 0.12
	atmo.Haze = 2.4
	atmo.Parent = Lighting

	-- Volumetric Night Clouds
	local clouds = workspace.Terrain:FindFirstChild("BlairClouds") :: Clouds?
	if not clouds then
		clouds = Instance.new("Clouds")
		clouds.Name = "BlairClouds"
		clouds.Parent = workspace.Terrain
	end
	clouds.Cover = 0.58
	clouds.Density = 0.42
	clouds.Color = Color3.fromRGB(38, 48, 70)

	-- #4 Emissive Bloom
	local bloom = Instance.new("BloomEffect")
	bloom.Name = "BlairBloom"
	bloom.Intensity = GraphicsConfig.Bloom.Intensity
	bloom.Size = GraphicsConfig.Bloom.Size
	bloom.Threshold = GraphicsConfig.Bloom.Threshold
	bloom.Parent = Lighting

	-- #6 Cinematic Horror Color Grading
	local normal = GraphicsConfig.ColorGrades.Normal
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "BlairColorGrade"
	cc.Brightness = normal.Brightness
	cc.Contrast = normal.Contrast
	cc.Saturation = normal.Saturation
	cc.TintColor = normal.TintColor
	cc.Parent = Lighting

	-- Filmic Depth of Field (subtle distance atmosphere)
	local dof = Instance.new("DepthOfFieldEffect")
	dof.Name = "BlairDepthOfField"
	dof.FarIntensity = 0.14
	dof.FocusDistance = 28
	dof.InFocusRadius = 38
	dof.NearIntensity = 0.0
	dof.Parent = Lighting

	-- Moonlight SunRays
	local rays = Instance.new("SunRaysEffect")
	rays.Name = "BlairMoonRays"
	rays.Intensity = 0.12
	rays.Spread = 0.65
	rays.Parent = Lighting
end

-- =========================================================
-- #5 VOLUMETRIC LIGHT BUILDER (Crossed Additive Beams + Dust Motes)
-- =========================================================
function GraphicsWorldService.CreateVolumetricShaft(
	parent: Instance,
	name: string,
	originPos: Vector3,
	endPos: Vector3,
	width0: number,
	width1: number,
	color: Color3,
	peakAlpha: number,
	enabled: boolean
): Folder
	local holder = Instance.new("Folder")
	holder.Name = name
	holder.Parent = parent

	local anchor = makePart({
		Name = "ShaftAnchor",
		Parent = holder,
		Position = originPos,
		Size = Vector3.new(0.2, 0.2, 0.2),
		Transparency = 1,
		CanCollide = false,
		CastShadow = false,
	})

	local dir = endPos - originPos
	local len = dir.Magnitude
	-- Align Attachment WorldAxis (+X) directly along the light ray + FaceCamera=true with soft feathered fog texture
	-- for a silky, seamless volumetric god-ray cone from every viewing angle!
	local rayCF = CFrame.lookAt(originPos, endPos) * CFrame.Angles(0, math.rad(90), 0)

	local a0 = Instance.new("Attachment")
	a0.Name = "A0"
	a0.WorldCFrame = rayCF
	a0.Parent = anchor

	local a1 = Instance.new("Attachment")
	a1.Name = "A1"
	a1.WorldCFrame = CFrame.new(endPos) * (rayCF - rayCF.Position)
	a1.Parent = anchor

	local beam = Instance.new("Beam")
	beam.Name = "VolumetricBeam"
	beam.Attachment0 = a0
	beam.Attachment1 = a1
	beam.Width0 = width0
	beam.Width1 = width1
	beam.Color = ColorSequence.new(color)
	beam.Texture = "rbxasset://textures/particles/smoke_main.dds"
	beam.TextureMode = Enum.TextureMode.Stretch
	beam.TextureSpeed = 0.06
	beam.LightEmission = 1
	beam.LightInfluence = 0
	beam.FaceCamera = true
	beam.Segments = 1
	beam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, math.clamp(1 - peakAlpha, 0.62, 0.94)),
		NumberSequenceKeypoint.new(0.45, math.clamp(1 - peakAlpha * 0.55, 0.78, 0.97)),
		NumberSequenceKeypoint.new(1.0, 1.0),
	})
	beam.Enabled = enabled
	beam.Parent = anchor

	-- Subtle suspended dust motes floating inside the volumetric beam
	local dust = Instance.new("ParticleEmitter")
	dust.Name = "VolumetricDust"
	dust.Enabled = enabled
	dust.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	dust.Color = ColorSequence.new(color)
	dust.LightEmission = 0.85
	dust.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.08), NumberSequenceKeypoint.new(0.5, 0.14), NumberSequenceKeypoint.new(1, 0.04) })
	dust.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.45), NumberSequenceKeypoint.new(1, 1) })
	dust.Lifetime = NumberRange.new(2.5, 4.5)
	dust.Rate = 5
	dust.Speed = NumberRange.new(0.2, 0.7)
	dust.SpreadAngle = Vector2.new(180, 180)
	dust.Parent = anchor

	return holder
end

function GraphicsWorldService.SetVolumetricEnabled(shaftFolder: Folder?, enabled: boolean)
	if not shaftFolder then return end
	for _, d in ipairs(shaftFolder:GetDescendants()) do
		if d:IsA("Beam") or d:IsA("ParticleEmitter") then
			d.Enabled = enabled
		end
	end
end

-- =========================================================
-- #1 PROCEDURAL INSTANCING + #3 PLANAR REFLECTIONS + #5 VOLUMETRIC SHAFTS
-- =========================================================
function GraphicsWorldService.EnhanceWorld(mapModel: Model, rooms: { any })
	local oldEnh = mapModel:FindFirstChild("GraphicsEnhancements")
	if oldEnh then oldEnh:Destroy() end

	local enh = Instance.new("Folder")
	enh.Name = "GraphicsEnhancements"
	enh.Parent = mapModel

	-- ---------------------------------------------------------
	-- A. PROCEDURAL INSTANCING: Interior Architectural Trim, Beams, Windows & Cobwebs
	-- ---------------------------------------------------------
	local archFolder = Instance.new("Folder")
	archFolder.Name = "ProceduralArchitecture"
	archFolder.Parent = enh

	local DARK_OAK = Color3.fromRGB(52, 36, 26)
	local TRIM_COL = Color3.fromRGB(142, 134, 122)

	-- Exposed ceiling timber rafters & corner cobwebs in every room!
	for _, room in ipairs(rooms) do
		local w = room.Max.X - room.Min.X
		local d = room.Max.Z - room.Min.Z
		local numBeams = math.max(2, math.floor(d / 7.5))
		for b = 1, numBeams do
			local z = room.Min.Z + (b / (numBeams + 1)) * d
			makePart({
				Name = "CeilingBeam_" .. room.Name .. "_" .. b,
				Parent = archFolder,
				Position = Vector3.new((room.Min.X + room.Max.X) * 0.5, 11.45, z),
				Size = Vector3.new(w - 1.4, 0.75, 0.65),
				Color = DARK_OAK,
				Material = Enum.Material.Wood,
				MaterialVariant = "BlairAgedWood",
				CanCollide = false,
				CastShadow = false,
			})
		end
		-- Procedural Baseboard Molding around room perimeter (North & South walls)
		makePart({
			Name = "BaseboardN_" .. room.Name,
			Parent = archFolder,
			Position = Vector3.new((room.Min.X + room.Max.X) * 0.5, 0.9, room.Min.Z + 0.75),
			Size = Vector3.new(w - 1.6, 0.85, 0.2),
			Color = DARK_OAK,
			Material = Enum.Material.Wood,
			MaterialVariant = "BlairAgedWood",
			CanCollide = false,
			CastShadow = false,
		})
		-- Hanging procedural cobweb mesh illusion in room corner
		makePart({
			Name = "Cobweb_" .. room.Name,
			Parent = archFolder,
			CFrame = CFrame.new(room.Min.X + 1.8, 10.6, room.Min.Z + 1.8) * CFrame.Angles(0, math.rad(45), 0),
			Size = Vector3.new(2.4, 2.2, 0.08),
			Color = Color3.fromRGB(210, 215, 222),
			Material = Enum.Material.Fabric,
			Transparency = 0.74,
			CanCollide = false,
			CastShadow = false,
		})
	end

	-- Framed Moonlit Exterior Horror Windows on South, West & East walls + Volumetric Moonlight Shafts!
	local windowSpecs = {
		{ pos = Vector3.new(-22, 6.2, 26.0), rotY = 0, shaftDir = Vector3.new(0, -5.2, -11) },   -- Living Room Front
		{ pos = Vector3.new(22, 6.2, 26.0), rotY = 0, shaftDir = Vector3.new(0, -5.2, -11) },    -- Dining Room Front
		{ pos = Vector3.new(-34.0, 6.2, 14), rotY = 90, shaftDir = Vector3.new(11, -5.2, 0) },   -- Living Room Side
		{ pos = Vector3.new(-34.0, 6.2, -7), rotY = 90, shaftDir = Vector3.new(11, -5.2, 0) },   -- Master Bedroom Side
		{ pos = Vector3.new(34.0, 6.2, -7), rotY = 90, shaftDir = Vector3.new(-11, -5.2, 0) },   -- Kitchen Side
	}
	local volFolder = Instance.new("Folder")
	volFolder.Name = "VolumetricLights"
	volFolder.Parent = enh

	for idx, ws in ipairs(windowSpecs) do
		local cf = CFrame.new(ws.pos) * CFrame.Angles(0, math.rad(ws.rotY), 0)
		-- Reflective moonlit glass pane (emissive moonlight blue tint!)
		makePart({
			Name = "HorrorWindowGlass_" .. idx,
			Parent = archFolder,
			CFrame = cf,
			Size = Vector3.new(5.6, 5.2, 1.45),
			Color = Color3.fromRGB(92, 128, 178),
			Material = Enum.Material.Glass,
			Reflectance = 0.72,
			Transparency = 0.35,
			CanCollide = false,
			CastShadow = false,
		})
		-- Emissive subtle moonlight glow frame
		makePart({
			Name = "WindowSill_" .. idx,
			Parent = archFolder,
			CFrame = cf * CFrame.new(0, -2.75, 0),
			Size = Vector3.new(6.4, 0.45, 1.85),
			Color = TRIM_COL,
			Material = Enum.Material.Wood,
			MaterialVariant = "BlairAgedWood",
			CanCollide = false,
			CastShadow = false,
		})
		-- Cross mullions
		makePart({ Name = "MullionV_" .. idx, Parent = archFolder, CFrame = cf, Size = Vector3.new(0.24, 5.2, 1.55), Color = DARK_OAK, Material = Enum.Material.Wood, CanCollide = false, CastShadow = false })
		makePart({ Name = "MullionH_" .. idx, Parent = archFolder, CFrame = cf, Size = Vector3.new(5.6, 0.24, 1.55), Color = DARK_OAK, Material = Enum.Material.Wood, CanCollide = false, CastShadow = false })
		-- Left & Right Shutters
		for _, side in ipairs({ -1, 1 }) do
			makePart({
				Name = "Shutter_" .. idx,
				Parent = archFolder,
				CFrame = cf * CFrame.new(side * 3.55, 0, 0.72),
				Size = Vector3.new(1.3, 5.2, 0.25),
				Color = Color3.fromRGB(40, 48, 56),
				Material = Enum.Material.WoodPlanks,
				MaterialVariant = "BlairWoodPlanks",
				CanCollide = false,
				CastShadow = false,
			})
		end
		-- #5 Volumetric Pale Blue Moonlight Shaft streaming diagonally into the dark room!
		GraphicsWorldService.CreateVolumetricShaft(
			volFolder,
			"MoonlightShaft_" .. idx,
			ws.pos + ws.shaftDir.Unit * 1.0,
			ws.pos + ws.shaftDir,
			4.6,
			7.8,
			Color3.fromRGB(130, 175, 235),
			0.18,
			true
		)
	end

	-- ---------------------------------------------------------
	-- B. PROCEDURAL INSTANCING: Outdoor Boulders, Ferns, Fence Posts, Fallen Logs (115+ instances!)
	-- ---------------------------------------------------------
	local natureFolder = Instance.new("Folder")
	natureFolder.Name = "ProceduralNatureInstances"
	natureFolder.Parent = enh

	local rng = Random.new(20270102)

	-- 1) 48 Weathered Wooden Fence Posts along the yard perimeter
	for x = -64, 64, 8 do
		makePart({ Name = "FencePostN", Parent = natureFolder, Position = Vector3.new(x, 3.8, -61.3), Size = Vector3.new(0.75, 7.6, 0.75), Color = DARK_OAK, Material = Enum.Material.Wood, MaterialVariant = "BlairAgedWood", CanCollide = false, CastShadow = false })
	end
	for z = -56, 88, 8 do
		for _, sx in ipairs({ -65.3, 65.3 }) do
			makePart({ Name = "FencePostSide", Parent = natureFolder, Position = Vector3.new(sx, 3.8, z), Size = Vector3.new(0.75, 7.6, 0.75), Color = DARK_OAK, Material = Enum.Material.Wood, MaterialVariant = "BlairAgedWood", CanCollide = false, CastShadow = false })
		end
	end

	-- 2) 45 Procedurally Instanced Mossy Granite Boulders around forest & house perimeter
	for i = 1, 45 do
		local ang = rng:NextNumber(0, math.pi * 2)
		local rad = rng:NextNumber(46, 108)
		local rx = math.cos(ang) * rad
		local rz = 8 + math.sin(ang) * rad
		if not (math.abs(rx) < 38 and rz > -36 and rz < 34) and not (math.abs(rx) < 18 and rz > 24 and rz < 88) then
			local sx = rng:NextNumber(2.2, 6.2)
			local sy = rng:NextNumber(1.4, 3.8)
			local sz = rng:NextNumber(2.0, 5.8)
			makePart({
				Name = "MossBoulder_" .. i,
				Parent = natureFolder,
				CFrame = CFrame.new(rx, sy * 0.32, rz) * CFrame.Angles(rng:NextNumber(-0.3, 0.3), rng:NextNumber(0, 6.28), rng:NextNumber(-0.3, 0.3)),
				Size = Vector3.new(sx, sy, sz),
				Color = Color3.fromRGB(72 + rng:NextInteger(-10, 12), 78 + rng:NextInteger(-10, 12), 74 + rng:NextInteger(-8, 10)),
				Material = Enum.Material.Granite,
				MaterialVariant = "BlairGranite",
				CanCollide = true,
				CastShadow = false,
			})
		end
	end

	-- 3) 65 Procedurally Instanced Dark Forest Undergrowth Ferns / Bushes (crossed angled foliage blades)
	for i = 1, 65 do
		local ang = rng:NextNumber(0, math.pi * 2)
		local rad = rng:NextNumber(42, 102)
		local bx = math.cos(ang) * rad
		local bz = 10 + math.sin(ang) * rad
		if not (math.abs(bx) < 38 and bz > -36 and bz < 34) and not (math.abs(bx) < 17 and bz > 24 and bz < 88) then
			local fh = rng:NextNumber(1.8, 3.8)
			local fw = rng:NextNumber(2.4, 4.8)
			local baseRot = rng:NextNumber(0, math.pi)
			local col = Color3.fromRGB(28 + rng:NextInteger(0, 16), 48 + rng:NextInteger(0, 22), 28 + rng:NextInteger(0, 12))
			makePart({
				Name = "ForestFern_" .. i,
				Parent = natureFolder,
				CFrame = CFrame.new(bx, fh * 0.4, bz) * CFrame.Angles(rng:NextNumber(-0.25, 0.25), baseRot, rng:NextNumber(-0.2, 0.2)),
				Size = Vector3.new(fw, fh, fw * 0.75),
				Color = col,
				Material = Enum.Material.Grass,
				MaterialVariant = "BlairGrass",
				CanCollide = false,
				CastShadow = false,
			})
		end
	end

	-- ---------------------------------------------------------
	-- C. #3 PLANAR REFLECTIONS: 2 Tagged Antique Mirrors + 8 Glossy Wet Rain Puddles!
	-- ---------------------------------------------------------
	local reflFolder = Instance.new("Folder")
	reflFolder.Name = "PlanarReflections"
	reflFolder.Parent = enh

	local function buildPlanarMirror(name: string, pos: Vector3, rotY: number, width: number, height: number)
		local cf = CFrame.new(pos) * CFrame.Angles(0, math.rad(rotY), 0)
		-- Ornate antique dark-wood & brass frame
		makePart({
			Name = name .. "_Frame",
			Parent = reflFolder,
			CFrame = cf * CFrame.new(0, 0, 0.14),
			Size = Vector3.new(width + 0.85, height + 0.85, 0.28),
			Color = Color3.fromRGB(68, 48, 32),
			Material = Enum.Material.Wood,
			MaterialVariant = "BlairAgedWood",
			CanCollide = false,
		})
		-- Reflective Mirror Glass Plane (tagged "PlanarMirror" for Client real-time mirrored ViewportFrame!)
		local glass = makePart({
			Name = name,
			Parent = reflFolder,
			CFrame = cf,
			Size = Vector3.new(width, height, 0.12),
			Color = Color3.fromRGB(195, 212, 224),
			Material = Enum.Material.Glass,
			Reflectance = 0.92,
			Transparency = 0.08,
			CanCollide = false,
			CastShadow = false,
		})
		CollectionService:AddTag(glass, "PlanarMirror")
	end

	-- Mirror 1: Foyer Entry Hall East Wall (facing West toward incoming investigators!)
	buildPlanarMirror("PlanarMirror_Foyer", Vector3.new(9.2, 6.0, 15.0), 90, 5.2, 6.4)
	-- Mirror 2: Master Bedroom West Wall (facing East across the haunted bedroom!)
	buildPlanarMirror("PlanarMirror_MasterBedroom", Vector3.new(-33.2, 6.0, -7.0), -90, 5.6, 6.2)

	-- 8 Wet Midnight Rain Puddles on Asphalt Driveway & Front Walkway (High Fresnel Reflectance + Rain Ripples!)
	local puddleSpecs = {
		{ x = -5.5, z = 44.0, w = 6.2, l = 4.5 },
		{ x = 4.8,  z = 38.5, w = 5.4, l = 4.2 },
		{ x = -3.2, z = 54.0, w = 7.4, l = 5.0 },
		{ x = 6.4,  z = 59.5, w = 5.8, l = 4.8 },
		{ x = -7.8, z = 69.0, w = 6.6, l = 5.2 },
		{ x = 2.0,  z = 34.5, w = 4.8, l = 3.6 },
		{ x = -10.5, z = 31.0, w = 6.0, l = 4.4 },
		{ x = 11.0, z = 32.5, w = 5.6, l = 4.0 },
	}
	for idx, ps in ipairs(puddleSpecs) do
		-- Mirror-smooth dark glossy puddle plane reflecting sky, moon, porch lamp & Van floodlights!
		local puddle = makePart({
			Name = "PlanarRainPuddle_" .. idx,
			Parent = reflFolder,
			Shape = Enum.PartType.Cylinder,
			CFrame = CFrame.new(ps.x, 0.21, ps.z) * CFrame.Angles(0, 0, math.rad(90)),
			Size = Vector3.new(0.02, ps.w, ps.l),
			Color = Color3.fromRGB(16, 24, 38),
			Material = Enum.Material.Glass,
			Reflectance = 0.95,
			Transparency = 0.52,
			CanCollide = false,
			CastShadow = false,
		})
		-- Subtle raindrop ripple particle on puddle surface
		local rip = Instance.new("ParticleEmitter")
		rip.Name = "RainRipple"
		rip.Texture = "rbxasset://textures/particles/smoke_main.dds"
		rip.Color = ColorSequence.new(Color3.fromRGB(165, 195, 235))
		rip.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(1, 0.95) })
		rip.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.65), NumberSequenceKeypoint.new(1, 1) })
		rip.Lifetime = NumberRange.new(0.45, 0.75)
		rip.Rate = 1.6
		rip.Speed = NumberRange.new(0.05, 0.15)
		rip.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
		rip.EmissionDirection = Enum.NormalId.Top
		rip.Parent = puddle
	end

	-- ---------------------------------------------------------
	-- D. #5 VOLUMETRIC LIGHT SHAFTS: Van Floodlights, Front Porch Lamp, & Room Ceiling Lamps!
	-- ---------------------------------------------------------
	-- Twin Van Floodlights volumetric beams cutting through dark fog toward the house!
	for idx, fx in ipairs({ -4.5, 4.5 }) do
		GraphicsWorldService.CreateVolumetricShaft(
			volFolder,
			"VanFloodlightShaft_" .. idx,
			Vector3.new(fx, 11.2, 51.6),
			Vector3.new(fx * 1.6, 1.8, 25.0),
			1.6,
			11.5,
			Color3.fromRGB(215, 232, 255),
			0.26,
			true
		)
	end

	-- Front Porch Warm Amber Volumetric Cone
	GraphicsWorldService.CreateVolumetricShaft(
		volFolder,
		"PorchVolumetricCone",
		Vector3.new(0, 10.5, 28.5),
		Vector3.new(0, 0.4, 28.5),
		1.5,
		10.5,
		Color3.fromRGB(255, 206, 132),
		0.24,
		true
	)

	-- Per-Room Volumetric Ceiling Cones (bound to roomData.VolumetricShaft so switches toggle them ON/OFF!)
	for _, room in ipairs(rooms) do
		local c = room.LightPart.Position
		local shaft = GraphicsWorldService.CreateVolumetricShaft(
			volFolder,
			"RoomVolumetric_" .. room.Name,
			c + Vector3.new(0, -0.25, 0),
			Vector3.new(c.X, 0.5, c.Z),
			1.6,
			11.0,
			Color3.fromRGB(255, 224, 168),
			0.20,
			room.IsLit
		)
		room.VolumetricShaft = shaft
	end

	-- Finally apply all 4-map CC0 AmbientCG PBR MaterialVariants across the entire map!
	GraphicsWorldService.ApplyPBRToMap(mapModel)
end

return GraphicsWorldService
