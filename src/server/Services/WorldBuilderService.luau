--!strict
-- Builds or binds to the Haunted Suburban House ("Willow Creek House"),
-- Investigation Van (with live CCTV/Sanity Board, Equipment Rack, Departure Keypad),
-- 8 distinct rooms with toggleable lights, doors, breaker, furniture, and eerie midnight woods.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local EquipmentConfig = require(Shared.Config.EquipmentConfig)
local GraphicsWorldService = require(script.Parent.GraphicsWorldService)

export type RoomData = {
	Name: string,
	Center: Vector3,
	Min: Vector3,
	Max: Vector3,
	IsLit: boolean,
	LightPart: BasePart,
	PointLight: PointLight,
	SwitchPart: BasePart,
	DoorPivot: BasePart?,
	DoorOpen: boolean,
	UVPrintPart: BasePart,
	OrbAttachment: Attachment,
	SLSModel: Model,
	VolumetricShaft: Folder?,
}

local WorldBuilderService = {}
WorldBuilderService.Rooms = {} :: { [string]: RoomData }
WorldBuilderService.RoomList = {} :: { RoomData }
WorldBuilderService.FrontDoorPivot = nil :: BasePart?
WorldBuilderService.FrontDoorLocked = false
WorldBuilderService.FrontDoorOpen = false
WorldBuilderService.FrontDoorPrompt = nil :: ProximityPrompt?
WorldBuilderService.VanBounds = { Min = Vector3.new(-12, 0, 50), Max = Vector3.new(12, 14, 78) }
WorldBuilderService.HouseBounds = { Min = Vector3.new(-35, 0, -35), Max = Vector3.new(35, 16, 27) }
WorldBuilderService.VanMonitorLabels = {} :: { [string]: TextLabel }
WorldBuilderService.BreakerOn = true
WorldBuilderService.OnDoorInteracted = nil :: ((room: RoomData, byGhost: boolean) -> ())?
WorldBuilderService.OnLightToggled = nil :: ((room: RoomData, isLit: boolean) -> ())?
WorldBuilderService.OnEquipmentPickup = nil :: ((player: Player, toolId: string) -> ())?
WorldBuilderService.OnVanDepartureRequested = nil :: ((player: Player) -> ())?

local WALL_H = 12
local WALL_T = 1.2

local function makePart(props: { [string]: any }): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Name = props.Name or "Part"
	p.Size = props.Size or Vector3.new(4, 4, 4)
	if props.CFrame then
		p.CFrame = props.CFrame
	else
		p.Position = props.Position or Vector3.zero
	end
	p.Color = props.Color or Color3.fromRGB(120, 120, 120)
	p.Material = props.Material or Enum.Material.SmoothPlastic
	if props.Transparency ~= nil then p.Transparency = props.Transparency end
	if props.CanCollide ~= nil then p.CanCollide = props.CanCollide end
	if props.CastShadow ~= nil then p.CastShadow = props.CastShadow end
	if props.Shape then p.Shape = props.Shape end
	p.Parent = props.Parent
	return p
end

local function applyHorrorLighting()
	Lighting.ClockTime = 0.5
	Lighting.Brightness = 0.9
	Lighting.Ambient = Color3.fromRGB(18, 22, 30)
	Lighting.OutdoorAmbient = Color3.fromRGB(40, 48, 68)
	Lighting.FogColor = Color3.fromRGB(14, 18, 28)
	Lighting.FogEnd = 240
	Lighting.FogStart = 36
	Lighting.GlobalShadows = true
	Lighting.ExposureCompensation = 0.05

	for _, old in ipairs(Lighting:GetChildren()) do
		if old.Name:find("Blair") then old:Destroy() end
	end

	local atmo = Instance.new("Atmosphere")
	atmo.Name = "BlairAtmosphere"
	atmo.Density = 0.46
	atmo.Offset = 0.12
	atmo.Color = Color3.fromRGB(24, 30, 44)
	atmo.Decay = Color3.fromRGB(12, 14, 22)
	atmo.Glare = 0
	atmo.Haze = 2.6
	atmo.Parent = Lighting

	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "BlairColorGrade"
	cc.Brightness = -0.04
	cc.Contrast = 0.18
	cc.Saturation = -0.22
	cc.TintColor = Color3.fromRGB(224, 232, 248)
	cc.Parent = Lighting

	local bloom = Instance.new("BloomEffect")
	bloom.Name = "BlairBloom"
	bloom.Intensity = 0.35
	bloom.Size = 18
	bloom.Threshold = 1.2
	bloom.Parent = Lighting
end

local function makeSound(parent: Instance, name: string, soundId: string, vol: number, maxDist: number): Sound
	local s = Instance.new("Sound")
	s.Name = name
	s.SoundId = soundId
	s.Volume = vol
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = 8
	s.RollOffMaxDistance = maxDist
	s.Parent = parent
	return s
end

-- Helper to build a wall segment with optional doorway gap
local function buildWallWithDoor(
	parent: Instance,
	name: string,
	p1: Vector3,
	p2: Vector3,
	doorOffsetFrac: number?,
	doorWidth: number?,
	color: Color3,
	mat: Enum.Material
): (BasePart?, ProximityPrompt?)
	local dir = p2 - p1
	local len = dir.Magnitude
	local unit = dir.Unit
	local mid = (p1 + p2) * 0.5
	local look = CFrame.lookAt(Vector3.zero, unit)

	if not doorOffsetFrac then
		makePart({
			Name = name,
			Parent = parent,
			CFrame = CFrame.new(mid + Vector3.new(0, WALL_H * 0.5, 0)) * look,
			Size = Vector3.new(WALL_T, WALL_H, len),
			Color = color,
			Material = mat,
		})
		return nil, nil
	end

	local dw = doorWidth or 5.6
	local dh = 8.4
	local doorCenterDist = len * doorOffsetFrac
	local seg1Len = math.max(0.5, doorCenterDist - dw * 0.5)
	local seg2Len = math.max(0.5, len - (doorCenterDist + dw * 0.5))

	if seg1Len > 0.2 then
		local c1 = p1 + unit * (seg1Len * 0.5)
		makePart({
			Name = name .. "_A",
			Parent = parent,
			CFrame = CFrame.new(c1 + Vector3.new(0, WALL_H * 0.5, 0)) * look,
			Size = Vector3.new(WALL_T, WALL_H, seg1Len),
			Color = color,
			Material = mat,
		})
	end
	if seg2Len > 0.2 then
		local c2 = p1 + unit * (doorCenterDist + dw * 0.5 + seg2Len * 0.5)
		makePart({
			Name = name .. "_B",
			Parent = parent,
			CFrame = CFrame.new(c2 + Vector3.new(0, WALL_H * 0.5, 0)) * look,
			Size = Vector3.new(WALL_T, WALL_H, seg2Len),
			Color = color,
			Material = mat,
		})
	end
	-- Top lintel over doorway
	local doorPos = p1 + unit * doorCenterDist
	makePart({
		Name = name .. "_Header",
		Parent = parent,
		CFrame = CFrame.new(doorPos + Vector3.new(0, dh + (WALL_H - dh) * 0.5, 0)) * look,
		Size = Vector3.new(WALL_T, WALL_H - dh, dw),
		Color = color,
		Material = mat,
	})

	-- Interactive Wooden Door hinged at one edge
	local hingePos = p1 + unit * (doorCenterDist - dw * 0.5) + Vector3.new(0, dh * 0.5, 0)
	local hinge = makePart({
		Name = name .. "_DoorHinge",
		Parent = parent,
		CFrame = CFrame.new(hingePos) * look,
		Size = Vector3.new(0.4, dh, 0.4),
		Transparency = 1,
		CanCollide = false,
	})
	local doorLeaf = makePart({
		Name = name .. "_DoorLeaf",
		Parent = hinge,
		CFrame = hinge.CFrame * CFrame.new(0, 0, -dw * 0.5),
		Size = Vector3.new(0.45, dh - 0.15, dw - 0.25),
		Color = Color3.fromRGB(92, 62, 42),
		Material = Enum.Material.Wood,
	})
	-- Brass door knob
	makePart({
		Name = "Knob",
		Parent = doorLeaf,
		Shape = Enum.PartType.Ball,
		CFrame = doorLeaf.CFrame * CFrame.new(0.35, -0.4, -dw * 0.36),
		Size = Vector3.new(0.35, 0.35, 0.35),
		Color = Color3.fromRGB(205, 175, 95),
		Material = Enum.Material.Metal,
		CanCollide = false,
	})

	-- Weld doorLeaf to hinge? Since both are Anchored, we tween hinge+leaf via CFrame offset!
	doorLeaf:SetAttribute("RelOffsetZ", -dw * 0.5)
	makeSound(doorLeaf, "CreakSound", GameConfig.Sounds.DoorCreak, 0.65, 55)

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Buka / Tutup Pintu"
	prompt.ObjectText = "Pintu"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 9
	prompt.RequiresLineOfSight = false
	prompt.Parent = doorLeaf

	return hinge, prompt
end

function WorldBuilderService.SetDoorState(hinge: BasePart, open: boolean)
	local leaf = hinge:FindFirstChildOfClass("Part")
	if not leaf then return end
	local baseCF = hinge:GetAttribute("ClosedCF") :: CFrame?
	if not baseCF then
		baseCF = hinge.CFrame
		hinge:SetAttribute("ClosedCF", baseCF)
	end
	local targetAngle = open and math.rad(88) or 0
	local targetHingeCF = (baseCF :: CFrame) * CFrame.Angles(0, targetAngle, 0)
	local relZ = (leaf:GetAttribute("RelOffsetZ") :: number?) or -2.6
	local targetLeafCF = targetHingeCF * CFrame.new(0, 0, relZ)

	local creak = leaf:FindFirstChild("CreakSound") :: Sound?
	if creak then
		creak.TimePosition = 0
		creak:Play()
	end
	TweenService:Create(leaf, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		CFrame = targetLeafCF,
	}):Play()
	-- Keep knob attached
	local knob = leaf:FindFirstChild("Knob") :: BasePart?
	if knob then
		TweenService:Create(knob, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			CFrame = targetLeafCF * CFrame.new(0.35, -0.4, relZ * 0.7),
		}):Play()
	end
end

function WorldBuilderService.SetRoomLight(room: RoomData, isLit: boolean)
	if not WorldBuilderService.BreakerOn then
		isLit = false
	end
	room.IsLit = isLit
	room.PointLight.Enabled = isLit
	room.LightPart.Color = isLit and Color3.fromRGB(255, 232, 185) or Color3.fromRGB(58, 58, 62)
	room.LightPart.Material = isLit and Enum.Material.Neon or Enum.Material.SmoothPlastic
	GraphicsWorldService.SetVolumetricEnabled(room.VolumetricShaft, isLit)
	local swSound = room.SwitchPart:FindFirstChild("ClickSound") :: Sound?
	if swSound then
		swSound.TimePosition = 0
		swSound:Play()
	end
	if WorldBuilderService.OnLightToggled then
		WorldBuilderService.OnLightToggled(room, isLit)
	end
end

function WorldBuilderService.SetFrontDoorLocked(locked: boolean)
	WorldBuilderService.FrontDoorLocked = locked
	if locked and WorldBuilderService.FrontDoorPivot then
		WorldBuilderService.FrontDoorOpen = false
		WorldBuilderService.SetDoorState(WorldBuilderService.FrontDoorPivot, false)
	end
	if WorldBuilderService.FrontDoorPrompt then
		WorldBuilderService.FrontDoorPrompt.ActionText = locked and "TERKUNCI (HUNT!)" or "Buka / Tutup Pintu Depan"
	end
end

function WorldBuilderService.UpdateVanMonitor(avgSanity: number, activityLevel: number, phaseText: string, aliveCount: number, totalCount: number)
	local lbl = WorldBuilderService.VanMonitorLabels
	if lbl.Sanity then
		lbl.Sanity.Text = string.format("TEAM SANITY: %d%%", math.floor(avgSanity + 0.5))
		if avgSanity > 65 then
			lbl.Sanity.TextColor3 = Color3.fromRGB(110, 245, 145)
		elseif avgSanity > 35 then
			lbl.Sanity.TextColor3 = Color3.fromRGB(255, 210, 90)
		else
			lbl.Sanity.TextColor3 = Color3.fromRGB(255, 85, 85)
		end
	end
	if lbl.Activity then
		lbl.Activity.Text = string.format("EMF ACTIVITY: LVL %d / 5", math.clamp(activityLevel, 0, 5))
		lbl.Activity.TextColor3 = (activityLevel >= 4) and Color3.fromRGB(255, 75, 75) or Color3.fromRGB(110, 220, 255)
	end
	if lbl.Status then
		lbl.Status.Text = string.format("STATUS: %s  |  ALIVE: %d/%d", phaseText, aliveCount, totalCount)
	end
end

function WorldBuilderService.GetRoomAtPosition(pos: Vector3): RoomData?
	for _, room in ipairs(WorldBuilderService.RoomList) do
		if pos.X >= room.Min.X and pos.X <= room.Max.X
			and pos.Z >= room.Min.Z and pos.Z <= room.Max.Z
			and pos.Y >= -2 and pos.Y <= 15 then
			return room
		end
	end
	return nil
end

function WorldBuilderService.IsInsideVan(pos: Vector3): boolean
	local vb = WorldBuilderService.VanBounds
	return pos.X >= vb.Min.X and pos.X <= vb.Max.X and pos.Z >= vb.Min.Z and pos.Z <= vb.Max.Z
end

function WorldBuilderService.IsInsideHouse(pos: Vector3): boolean
	local hb = WorldBuilderService.HouseBounds
	return pos.X >= hb.Min.X and pos.X <= hb.Max.X and pos.Z >= hb.Min.Z and pos.Z <= hb.Max.Z
end

local function buildSLSFigure(parent: Instance, pos: Vector3): Model
	local m = Instance.new("Model")
	m.Name = "SLSAnomalyFigure"
	m.Parent = parent
	local col = Color3.fromRGB(70, 255, 115)
	local joints = {
		{ "Head", Vector3.new(0, 5.2, 0), Vector3.new(0.8, 0.8, 0.8), Enum.PartType.Ball },
		{ "Torso", Vector3.new(0, 3.6, 0), Vector3.new(0.22, 2.2, 0.22), Enum.PartType.Block },
		{ "LeftArm", Vector3.new(-0.9, 4.1, 0), Vector3.new(1.5, 0.18, 0.18), Enum.PartType.Block },
		{ "RightArm", Vector3.new(0.9, 4.1, 0), Vector3.new(1.5, 0.18, 0.18), Enum.PartType.Block },
		{ "LeftLeg", Vector3.new(-0.45, 1.5, 0), Vector3.new(0.2, 2.2, 0.2), Enum.PartType.Block },
		{ "RightLeg", Vector3.new(0.45, 1.5, 0), Vector3.new(0.2, 2.2, 0.2), Enum.PartType.Block },
	}
	for _, j in ipairs(joints) do
		makePart({
			Name = j[1],
			Parent = m,
			Position = pos + j[2],
			Size = j[3],
			Shape = j[4],
			Color = col,
			Material = Enum.Material.Neon,
			Transparency = 1, -- Hidden until SLS Camera detects it on Client!
			CanCollide = false,
			CastShadow = false,
		})
	end
	m:SetAttribute("SLSActive", false)
	return m
end

local function decorateRoomFurniture(parent: Instance, roomName: string, center: Vector3)
	local WOOD = Color3.fromRGB(82, 56, 38)
	local FABRIC = Color3.fromRGB(64, 52, 58)
	local METAL = Color3.fromRGB(92, 96, 102)
	if roomName == "Living Room" then
		makePart({ Name = "SofaBase", Parent = parent, Position = center + Vector3.new(-6, 1.4, 2), Size = Vector3.new(3.6, 2.2, 9.5), Color = FABRIC, Material = Enum.Material.Fabric })
		makePart({ Name = "SofaBack", Parent = parent, Position = center + Vector3.new(-7.4, 3.0, 2), Size = Vector3.new(1.0, 2.4, 9.5), Color = FABRIC, Material = Enum.Material.Fabric })
		makePart({ Name = "CoffeeTable", Parent = parent, Position = center + Vector3.new(-1.5, 1.1, 2), Size = Vector3.new(3.0, 1.4, 5.2), Color = WOOD, Material = Enum.Material.Wood })
		makePart({ Name = "OldTV", Parent = parent, Position = center + Vector3.new(4, 2.4, 6), Size = Vector3.new(3.2, 2.4, 1.8), Color = Color3.fromRGB(32, 34, 38), Material = Enum.Material.SmoothPlastic })
	elseif roomName == "Dining Room" then
		makePart({ Name = "DiningTable", Parent = parent, Position = center + Vector3.new(0, 2.5, 0), Size = Vector3.new(6.0, 0.5, 10.5), Color = WOOD, Material = Enum.Material.Wood })
		makePart({ Name = "TableBase", Parent = parent, Position = center + Vector3.new(0, 1.2, 0), Size = Vector3.new(2.2, 2.4, 6.5), Color = WOOD, Material = Enum.Material.Wood })
	elseif roomName == "Kitchen" then
		makePart({ Name = "CounterEast", Parent = parent, Position = center + Vector3.new(9.2, 1.8, 0), Size = Vector3.new(3.2, 3.6, 16), Color = Color3.fromRGB(165, 160, 152), Material = Enum.Material.Marble })
		makePart({ Name = "Fridge", Parent = parent, Position = center + Vector3.new(8.8, 4.0, -7.8), Size = Vector3.new(3.6, 8.0, 3.8), Color = Color3.fromRGB(198, 204, 210), Material = Enum.Material.Metal })
		makePart({ Name = "KitchenIsland", Parent = parent, Position = center + Vector3.new(-1, 1.8, 0), Size = Vector3.new(4.2, 3.6, 7.5), Color = WOOD, Material = Enum.Material.Wood })
	elseif roomName == "Master Bedroom" then
		makePart({ Name = "BedFrame", Parent = parent, Position = center + Vector3.new(-6, 1.3, 0), Size = Vector3.new(7.5, 1.8, 6.4), Color = WOOD, Material = Enum.Material.Wood })
		makePart({ Name = "Mattress", Parent = parent, Position = center + Vector3.new(-6, 2.4, 0), Size = Vector3.new(7.0, 0.9, 6.0), Color = Color3.fromRGB(152, 146, 142), Material = Enum.Material.Fabric })
		-- Hiding Wardrobe Locker
		makePart({ Name = "WardrobeBack", Parent = parent, Position = center + Vector3.new(7.5, 4.5, -7.2), Size = Vector3.new(4.6, 9.0, 0.5), Color = WOOD, Material = Enum.Material.Wood })
		makePart({ Name = "WardrobeSideL", Parent = parent, Position = center + Vector3.new(5.3, 4.5, -5.2), Size = Vector3.new(0.5, 9.0, 4.2), Color = WOOD, Material = Enum.Material.Wood })
		makePart({ Name = "WardrobeSideR", Parent = parent, Position = center + Vector3.new(9.7, 4.5, -5.2), Size = Vector3.new(0.5, 9.0, 4.2), Color = WOOD, Material = Enum.Material.Wood })
	elseif roomName == "Child Bedroom" then
		makePart({ Name = "SmallBed", Parent = parent, Position = center + Vector3.new(-6, 1.2, -1), Size = Vector3.new(6.2, 1.8, 4.0), Color = Color3.fromRGB(110, 126, 142), Material = Enum.Material.Fabric })
		makePart({ Name = "ToyChest", Parent = parent, Position = center + Vector3.new(4, 1.2, -4), Size = Vector3.new(3.8, 2.2, 2.4), Color = Color3.fromRGB(145, 76, 62), Material = Enum.Material.Wood })
	elseif roomName == "Study" then
		makePart({ Name = "StudyDesk", Parent = parent, Position = center + Vector3.new(0, 1.7, -3.5), Size = Vector3.new(6.8, 3.4, 3.2), Color = WOOD, Material = Enum.Material.Wood })
		makePart({ Name = "BookshelfW", Parent = parent, Position = center + Vector3.new(-8.2, 4.5, -2), Size = Vector3.new(1.8, 9.0, 8.5), Color = WOOD, Material = Enum.Material.Wood })
		makePart({ Name = "BookshelfE", Parent = parent, Position = center + Vector3.new(8.2, 4.5, -2), Size = Vector3.new(1.8, 9.0, 8.5), Color = WOOD, Material = Enum.Material.Wood })
	elseif roomName == "Utility Storage" then
		makePart({ Name = "BoilerTank", Parent = parent, Shape = Enum.PartType.Cylinder, CFrame = CFrame.new(center + Vector3.new(6.5, 3.8, -3.5)) * CFrame.Angles(0, 0, math.rad(90)), Size = Vector3.new(7.4, 3.8, 3.8), Color = METAL, Material = Enum.Material.CorrodedMetal })
		makePart({ Name = "StorageRack", Parent = parent, Position = center + Vector3.new(-4, 3.5, -5.8), Size = Vector3.new(8.0, 7.0, 2.2), Color = METAL, Material = Enum.Material.Metal })
	elseif roomName == "Foyer" then
		makePart({ Name = "ConsoleTable", Parent = parent, Position = center + Vector3.new(-6.8, 1.8, 2), Size = Vector3.new(2.4, 3.4, 5.5), Color = WOOD, Material = Enum.Material.Wood })
	end
end

function WorldBuilderService.BuildWorld()
	-- Clean old map if re-building
	local oldMap = workspace:FindFirstChild("BlairMap")
	if oldMap then oldMap:Destroy() end
	local oldBP = workspace:FindFirstChild("Baseplate")
	if oldBP then oldBP:Destroy() end
	local oldSpawn = workspace:FindFirstChild("SpawnLocation")
	if oldSpawn then oldSpawn:Destroy() end

	applyHorrorLighting()

	local mapModel = Instance.new("Model")
	mapModel.Name = "BlairMap"
	mapModel.Parent = workspace

	-- 1. Eerie Dark Grass Yard, Asphalt Driveway & Front Walkway
	makePart({ Name = "YardGround", Parent = mapModel, Position = Vector3.new(0, -1, 10), Size = Vector3.new(280, 2, 280), Color = Color3.fromRGB(36, 46, 32), Material = Enum.Material.LeafyGrass })
	makePart({ Name = "Driveway", Parent = mapModel, Position = Vector3.new(0, 0.08, 66), Size = Vector3.new(28, 0.25, 58), Color = Color3.fromRGB(48, 50, 54), Material = Enum.Material.Asphalt })
	makePart({ Name = "FrontWalkway", Parent = mapModel, Position = Vector3.new(0, 0.1, 36), Size = Vector3.new(8, 0.26, 22), Color = Color3.fromRGB(110, 108, 102), Material = Enum.Material.Cobblestone })

	-- Perimeter Wooden Yard Fence
	local fenceColor = Color3.fromRGB(54, 42, 32)
	makePart({ Name = "FenceNorth", Parent = mapModel, Position = Vector3.new(0, 3.5, -62), Size = Vector3.new(132, 7, 1.2), Color = fenceColor, Material = Enum.Material.WoodPlanks })
	makePart({ Name = "FenceWest", Parent = mapModel, Position = Vector3.new(-66, 3.5, 16), Size = Vector3.new(1.2, 7, 156), Color = fenceColor, Material = Enum.Material.WoodPlanks })
	makePart({ Name = "FenceEast", Parent = mapModel, Position = Vector3.new(66, 3.5, 16), Size = Vector3.new(1.2, 7, 156), Color = fenceColor, Material = Enum.Material.WoodPlanks })
	makePart({ Name = "FenceSouthW", Parent = mapModel, Position = Vector3.new(-42, 3.5, 94), Size = Vector3.new(48, 7, 1.2), Color = fenceColor, Material = Enum.Material.WoodPlanks })
	makePart({ Name = "FenceSouthE", Parent = mapModel, Position = Vector3.new(42, 3.5, 94), Size = Vector3.new(48, 7, 1.2), Color = fenceColor, Material = Enum.Material.WoodPlanks })

	-- 2. HAUNTED SUBURBAN HOUSE ("Willow Creek House", 8 rooms + Central Hallway)
	local house = Instance.new("Model")
	house.Name = "HauntedHouse"
	house.Parent = mapModel

	-- Foundation & Hardwood Floor + Front Porch
	makePart({ Name = "HouseFloor", Parent = house, Position = Vector3.new(0, 0.25, -4), Size = Vector3.new(68.4, 0.5, 60.4), Color = Color3.fromRGB(76, 56, 40), Material = Enum.Material.WoodPlanks })
	makePart({ Name = "FrontPorch", Parent = house, Position = Vector3.new(0, 0.25, 29.5), Size = Vector3.new(22, 0.5, 7.5), Color = Color3.fromRGB(72, 54, 40), Material = Enum.Material.WoodPlanks })
	makePart({ Name = "PorchRoof", Parent = house, Position = Vector3.new(0, 11.4, 29.5), Size = Vector3.new(23, 0.8, 8.2), Color = Color3.fromRGB(48, 48, 52), Material = Enum.Material.RoofShingles })
	for _, px in ipairs({ -9.5, 9.5 }) do
		makePart({ Name = "PorchPillar", Parent = house, Position = Vector3.new(px, 5.8, 32.6), Size = Vector3.new(0.9, 10.8, 0.9), Color = Color3.fromRGB(190, 186, 178), Material = Enum.Material.Wood })
	end
	-- Warm flickering Porch Light
	local porchBulb = makePart({ Name = "PorchBulb", Parent = house, Position = Vector3.new(0, 10.6, 28.5), Size = Vector3.new(1.2, 0.6, 1.2), Color = Color3.fromRGB(255, 215, 145), Material = Enum.Material.Neon, CanCollide = false })
	local porchLight = Instance.new("PointLight")
	porchLight.Color = Color3.fromRGB(255, 200, 128)
	porchLight.Brightness = 1.4
	porchLight.Range = 28
	porchLight.Parent = porchBulb

	-- Ceiling & Pitched Roof
	makePart({ Name = "HouseCeiling", Parent = house, Position = Vector3.new(0, WALL_H + 0.35, -4), Size = Vector3.new(70, 0.7, 62), Color = Color3.fromRGB(68, 66, 62), Material = Enum.Material.Plaster })
	local roofW = Instance.new("WedgePart")
	roofW.Name = "RoofWest"
	roofW.Anchored = true
	roofW.Size = Vector3.new(64, 14, 36)
	roofW.CFrame = CFrame.new(-18, WALL_H + 7.7, -4) * CFrame.Angles(0, math.rad(-90), 0)
	roofW.Color = Color3.fromRGB(42, 44, 48)
	roofW.Material = Enum.Material.RoofShingles
	roofW.Parent = house
	local roofE = Instance.new("WedgePart")
	roofE.Name = "RoofEast"
	roofE.Anchored = true
	roofE.Size = Vector3.new(64, 14, 36)
	roofE.CFrame = CFrame.new(18, WALL_H + 7.7, -4) * CFrame.Angles(0, math.rad(90), 0)
	roofE.Color = Color3.fromRGB(42, 44, 48)
	roofE.Material = Enum.Material.RoofShingles
	roofE.Parent = house

	-- Exterior Walls (South wall has Lockable Front Door at X=0, Z=26)
	local extColor = Color3.fromRGB(88, 92, 98)
	local intColor = Color3.fromRGB(118, 112, 102)
	buildWallWithDoor(house, "ExtNorth", Vector3.new(-34, 0, -34), Vector3.new(34, 0, -34), nil, nil, extColor, Enum.Material.WoodPlanks)
	buildWallWithDoor(house, "ExtWest", Vector3.new(-34, 0, -34), Vector3.new(-34, 0, 26), nil, nil, extColor, Enum.Material.WoodPlanks)
	buildWallWithDoor(house, "ExtEast", Vector3.new(34, 0, -34), Vector3.new(34, 0, 26), nil, nil, extColor, Enum.Material.WoodPlanks)
	local frontHinge, frontPrompt = buildWallWithDoor(house, "ExtSouth", Vector3.new(-34, 0, 26), Vector3.new(34, 0, 26), 0.5, 6.0, extColor, Enum.Material.WoodPlanks)
	WorldBuilderService.FrontDoorPivot = frontHinge
	WorldBuilderService.FrontDoorPrompt = frontPrompt
	if frontPrompt and frontHinge then
		frontPrompt.ActionText = "Buka / Tutup Pintu Depan"
		frontPrompt.ObjectText = "Pintu Utama Rumah"
		frontPrompt.Triggered:Connect(function()
			if WorldBuilderService.FrontDoorLocked then return end
			WorldBuilderService.FrontDoorOpen = not WorldBuilderService.FrontDoorOpen
			WorldBuilderService.SetDoorState(frontHinge, WorldBuilderService.FrontDoorOpen)
		end)
	end

	-- Interior Room Partition Walls (Clean 3-column layout: West [-34..-10], Center Hall [-10..10], East [10..34])
	-- Horizontal dividers at Z = +4 and Z = -18 on West & East wings, plus North room divider at Z = -18
	buildWallWithDoor(house, "Div_Living_Master", Vector3.new(-34, 0, 4), Vector3.new(-10, 0, 4), nil, nil, intColor, Enum.Material.Plaster)
	buildWallWithDoor(house, "Div_Master_Child", Vector3.new(-34, 0, -18), Vector3.new(-10, 0, -18), nil, nil, intColor, Enum.Material.Plaster)
	buildWallWithDoor(house, "Div_Dining_Kitchen", Vector3.new(10, 0, 4), Vector3.new(34, 0, 4), 0.5, 6.0, intColor, Enum.Material.Plaster)
	buildWallWithDoor(house, "Div_Kitchen_Utility", Vector3.new(10, 0, -18), Vector3.new(34, 0, -18), nil, nil, intColor, Enum.Material.Plaster)

	-- Vertical Hallway Walls with interactive doors into every single room!
	local doorMap: { [string]: { hinge: BasePart?, prompt: ProximityPrompt? } } = {}
	local function addHallWall(roomKey: string, p1: Vector3, p2: Vector3, frac: number)
		local h, pr = buildWallWithDoor(house, "Wall_" .. roomKey, p1, p2, frac, 5.6, intColor, Enum.Material.Plaster)
		doorMap[roomKey] = { hinge = h, prompt = pr }
	end
	addHallWall("Living Room", Vector3.new(-10, 0, 4), Vector3.new(-10, 0, 26), 0.45)
	addHallWall("Master Bedroom", Vector3.new(-10, 0, -18), Vector3.new(-10, 0, 4), 0.5)
	addHallWall("Child Bedroom", Vector3.new(-10, 0, -34), Vector3.new(-10, 0, -18), 0.5)
	addHallWall("Dining Room", Vector3.new(10, 0, 4), Vector3.new(10, 0, 26), 0.45)
	addHallWall("Kitchen", Vector3.new(10, 0, -18), Vector3.new(10, 0, 4), 0.5)
	addHallWall("Utility Storage", Vector3.new(10, 0, -34), Vector3.new(10, 0, -18), 0.5)
	addHallWall("Study", Vector3.new(-10, 0, -18), Vector3.new(10, 0, -18), 0.5)

	-- Register all 8 Rooms + Lights + Switches + UV Handprint Anchors + Ghost Orb + SLS Figures + Furniture
	local roomSpecs = {
		{ Name = "Foyer", Min = Vector3.new(-10, 0, 8), Max = Vector3.new(10, 12, 26), SwitchPos = Vector3.new(8.8, 4.6, 24.5) },
		{ Name = "Living Room", Min = Vector3.new(-34, 0, 4), Max = Vector3.new(-10, 12, 26), SwitchPos = Vector3.new(-11.2, 4.6, 18.5) },
		{ Name = "Dining Room", Min = Vector3.new(10, 0, 4), Max = Vector3.new(34, 12, 26), SwitchPos = Vector3.new(11.2, 4.6, 18.5) },
		{ Name = "Kitchen", Min = Vector3.new(10, 0, -18), Max = Vector3.new(34, 12, 4), SwitchPos = Vector3.new(11.2, 4.6, -2.5) },
		{ Name = "Master Bedroom", Min = Vector3.new(-34, 0, -18), Max = Vector3.new(-10, 12, 4), SwitchPos = Vector3.new(-11.2, 4.6, -2.5) },
		{ Name = "Child Bedroom", Min = Vector3.new(-34, 0, -34), Max = Vector3.new(-10, 12, -18), SwitchPos = Vector3.new(-11.2, 4.6, -21.5) },
		{ Name = "Study", Min = Vector3.new(-10, 0, -34), Max = Vector3.new(10, 12, -18), SwitchPos = Vector3.new(-6.2, 4.6, -19.2) },
		{ Name = "Utility Storage", Min = Vector3.new(10, 0, -34), Max = Vector3.new(34, 12, -18), SwitchPos = Vector3.new(11.2, 4.6, -21.5) },
	}

	WorldBuilderService.Rooms = {}
	WorldBuilderService.RoomList = {}

	local roomsFolder = Instance.new("Folder")
	roomsFolder.Name = "Rooms"
	roomsFolder.Parent = house

	for _, spec in ipairs(roomSpecs) do
		local rf = Instance.new("Folder")
		rf.Name = spec.Name
		rf.Parent = roomsFolder

		local center = (spec.Min + spec.Max) * 0.5
		local floorCenter = Vector3.new(center.X, 0.5, center.Z)

		-- Ceiling Lamp
		local lightPart = makePart({
			Name = "CeilingLight",
			Parent = rf,
			Position = Vector3.new(center.X, WALL_H - 0.3, center.Z),
			Size = Vector3.new(2.2, 0.4, 2.2),
			Color = Color3.fromRGB(58, 58, 62),
			Material = Enum.Material.SmoothPlastic,
			CanCollide = false,
		})
		local pl = Instance.new("PointLight")
		pl.Color = Color3.fromRGB(255, 224, 174)
		pl.Brightness = 1.65
		pl.Range = 30
		pl.Shadows = true
		pl.Enabled = false
		pl.Parent = lightPart

		-- Wall Light Switch
		local sw = makePart({
			Name = "LightSwitch",
			Parent = rf,
			Position = spec.SwitchPos,
			Size = Vector3.new(0.45, 0.85, 0.55),
			Color = Color3.fromRGB(220, 218, 210),
			Material = Enum.Material.SmoothPlastic,
		})
		makeSound(sw, "ClickSound", GameConfig.Sounds.LightSwitch, 0.7, 30)
		local swPrompt = Instance.new("ProximityPrompt")
		swPrompt.ActionText = "Saklar Lampu"
		swPrompt.ObjectText = spec.Name
		swPrompt.KeyboardKeyCode = Enum.KeyCode.E
		swPrompt.HoldDuration = 0
		swPrompt.MaxActivationDistance = 8
		swPrompt.RequiresLineOfSight = false
		swPrompt.Parent = sw

		-- Hidden UV Handprint Marker (glows bright green/violet ONLY when hit by UV Light on client!)
		local uvPart = makePart({
			Name = "UVHandprint",
			Parent = rf,
			Position = spec.SwitchPos + Vector3.new(0, 1.35, 0),
			Size = Vector3.new(0.15, 1.2, 1.0),
			Color = Color3.fromRGB(85, 255, 125),
			Material = Enum.Material.Neon,
			Transparency = 1,
			CanCollide = false,
			CastShadow = false,
		})
		uvPart:SetAttribute("UVActive", false)
		local uvGui = Instance.new("SurfaceGui")
		uvGui.Name = "UVDecal"
		uvGui.Enabled = false
		uvGui.Face = Enum.NormalId.Front
		uvGui.Parent = uvPart
		local uvLbl = Instance.new("TextLabel")
		uvLbl.Size = UDim2.fromScale(1, 1)
		uvLbl.BackgroundTransparency = 1
		uvLbl.Text = "✋"
		uvLbl.TextScaled = true
		uvLbl.TextColor3 = Color3.fromRGB(90, 255, 130)
		uvLbl.Parent = uvGui

		-- Ghost Orb Particle Anchor (visible ONLY through Video Camera Night Vision on client!)
		local orbPart = makePart({
			Name = "GhostOrbAnchor",
			Parent = rf,
			Position = Vector3.new(center.X, 4.5, center.Z),
			Size = Vector3.new(10, 5, 10),
			Transparency = 1,
			CanCollide = false,
			CastShadow = false,
		})
		orbPart:SetAttribute("OrbActive", false)
		local orbAtt = Instance.new("Attachment")
		orbAtt.Name = "OrbAttachment"
		orbAtt.Parent = orbPart
		local orbEmit = Instance.new("ParticleEmitter")
		orbEmit.Name = "GhostOrbEmitter"
		orbEmit.Enabled = false
		orbEmit.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		orbEmit.Color = ColorSequence.new(Color3.fromRGB(220, 255, 240))
		orbEmit.Size = NumberSequence.new(0.45)
		orbEmit.LightEmission = 1
		orbEmit.Lifetime = NumberRange.new(2.2, 3.8)
		orbEmit.Rate = 2.5
		orbEmit.Speed = NumberRange.new(1.2, 2.8)
		orbEmit.SpreadAngle = Vector2.new(180, 180)
		orbEmit.Parent = orbAtt

		-- SLS Anomaly Stick-Figure (visible ONLY when scanned by SLS Camera on client!)
		local slsModel = buildSLSFigure(rf, floorCenter + Vector3.new(2.5, 0, -1.5))

		-- Decorate Room Furniture
		decorateRoomFurniture(rf, spec.Name, floorCenter)

		local dm = doorMap[spec.Name]
		local roomData: RoomData = {
			Name = spec.Name,
			Center = floorCenter,
			Min = spec.Min,
			Max = spec.Max,
			IsLit = false,
			LightPart = lightPart,
			PointLight = pl,
			SwitchPart = sw,
			DoorPivot = dm and dm.hinge or nil,
			DoorOpen = false,
			UVPrintPart = uvPart,
			OrbAttachment = orbAtt,
			SLSModel = slsModel,
		}

		swPrompt.Triggered:Connect(function()
			WorldBuilderService.SetRoomLight(roomData, not roomData.IsLit)
		end)
		if dm and dm.prompt and dm.hinge then
			dm.prompt.ObjectText = "Pintu " .. spec.Name
			dm.prompt.Triggered:Connect(function()
				roomData.DoorOpen = not roomData.DoorOpen
				WorldBuilderService.SetDoorState(dm.hinge :: BasePart, roomData.DoorOpen)
				if WorldBuilderService.OnDoorInteracted then
					WorldBuilderService.OnDoorInteracted(roomData, false)
				end
			end)
		end

		WorldBuilderService.Rooms[spec.Name] = roomData
		table.insert(WorldBuilderService.RoomList, roomData)
	end

	-- Interactive Fuse Breaker Box in Utility Storage
	local breaker = makePart({
		Name = "FuseBreakerBox",
		Parent = house,
		Position = Vector3.new(33.1, 5.2, -26),
		Size = Vector3.new(0.8, 3.2, 2.4),
		Color = Color3.fromRGB(64, 72, 68),
		Material = Enum.Material.Metal,
	})
	local breakerLED = makePart({
		Name = "BreakerLED",
		Parent = breaker,
		Position = Vector3.new(32.65, 5.9, -26),
		Size = Vector3.new(0.15, 0.45, 0.45),
		Color = Color3.fromRGB(80, 255, 110),
		Material = Enum.Material.Neon,
		CanCollide = false,
	})
	local brkPrompt = Instance.new("ProximityPrompt")
	brkPrompt.ActionText = "Saklar Listrik Utama (ON)"
	brkPrompt.ObjectText = "Fuse Breaker"
	brkPrompt.KeyboardKeyCode = Enum.KeyCode.E
	brkPrompt.HoldDuration = 0
	brkPrompt.MaxActivationDistance = 9
	brkPrompt.Parent = breaker
	brkPrompt.Triggered:Connect(function()
		WorldBuilderService.BreakerOn = not WorldBuilderService.BreakerOn
		breakerLED.Color = WorldBuilderService.BreakerOn and Color3.fromRGB(80, 255, 110) or Color3.fromRGB(255, 65, 65)
		brkPrompt.ActionText = WorldBuilderService.BreakerOn and "Saklar Listrik Utama (ON)" or "Nyalakan Listrik Utama (OFF)"
		for _, r in ipairs(WorldBuilderService.RoomList) do
			if not WorldBuilderService.BreakerOn then
				r.PointLight.Enabled = false
				r.LightPart.Material = Enum.Material.SmoothPlastic
				r.LightPart.Color = Color3.fromRGB(58, 58, 62)
				GraphicsWorldService.SetVolumetricEnabled(r.VolumetricShaft, false)
			elseif r.IsLit then
				r.PointLight.Enabled = true
				r.LightPart.Material = Enum.Material.Neon
				r.LightPart.Color = Color3.fromRGB(255, 232, 185)
				GraphicsWorldService.SetVolumetricEnabled(r.VolumetricShaft, true)
			end
		end
	end)

	-- 3. INVESTIGATION VAN (Safe Zone + Equipment Rack + Live Sanity/Activity Monitor + Departure Keypad)
	local van = Instance.new("Model")
	van.Name = "InvestigationVan"
	van.Parent = mapModel

	local VAN_COL = Color3.fromRGB(218, 222, 228)
	local VAN_TRIM = Color3.fromRGB(42, 46, 54)
	makePart({ Name = "VanFloor", Parent = van, Position = Vector3.new(0, 1.0, 64), Size = Vector3.new(14, 0.8, 24), Color = VAN_TRIM, Material = Enum.Material.DiamondPlate })
	makePart({ Name = "VanCeiling", Parent = van, Position = Vector3.new(0, 11.2, 64), Size = Vector3.new(14.6, 0.8, 24.4), Color = VAN_COL, Material = Enum.Material.Metal })
	makePart({ Name = "VanWallWest", Parent = van, Position = Vector3.new(-7, 6.1, 64), Size = Vector3.new(0.8, 10, 24), Color = VAN_COL, Material = Enum.Material.Metal })
	makePart({ Name = "VanWallEast", Parent = van, Position = Vector3.new(7, 6.1, 64), Size = Vector3.new(0.8, 10, 24), Color = VAN_COL, Material = Enum.Material.Metal })
	makePart({ Name = "VanWallBack", Parent = van, Position = Vector3.new(0, 6.1, 76), Size = Vector3.new(14.6, 10, 0.8), Color = VAN_COL, Material = Enum.Material.Metal })
	-- Front Ramp facing house (Z = 52 -> 47)
	local ramp = Instance.new("WedgePart")
	ramp.Name = "VanRamp"
	ramp.Anchored = true
	ramp.Size = Vector3.new(10, 1.35, 6.5)
	ramp.CFrame = CFrame.new(0, 0.68, 49.0) * CFrame.Angles(0, math.rad(180), 0)
	ramp.Color = Color3.fromRGB(78, 82, 88)
	ramp.Material = Enum.Material.DiamondPlate
	ramp.Parent = van

	-- Interior Van Work Light
	local vanBulb = makePart({ Name = "VanLight", Parent = van, Position = Vector3.new(0, 10.6, 64), Size = Vector3.new(2, 0.3, 10), Color = Color3.fromRGB(225, 242, 255), Material = Enum.Material.Neon, CanCollide = false })
	local vl = Instance.new("PointLight")
	vl.Color = Color3.fromRGB(215, 236, 255)
	vl.Brightness = 1.8
	vl.Range = 26
	vl.Parent = vanBulb

	-- SpawnLocation safely inside Investigation Van
	local spawnLoc = Instance.new("SpawnLocation")
	spawnLoc.Name = "SpawnLocation"
	spawnLoc.Anchored = true
	spawnLoc.Position = Vector3.new(0, 1.5, 67)
	spawnLoc.Size = Vector3.new(6, 0.4, 6)
	spawnLoc.Transparency = 0.8
	spawnLoc.CanCollide = false
	spawnLoc.Parent = mapModel

	-- Live Sanity & Activity Monitor on Back Wall of Van (Backlit LCD Screen)
	local monitor = makePart({ Name = "VanMonitor", Parent = van, Position = Vector3.new(0, 6.6, 75.3), Size = Vector3.new(11.6, 5.4, 0.35), Color = Color3.fromRGB(16, 20, 26), Material = Enum.Material.SmoothPlastic })
	local mGui = Instance.new("SurfaceGui")
	mGui.Face = Enum.NormalId.Front
	mGui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	mGui.CanvasSize = Vector2.new(960, 450)
	mGui.LightInfluence = 0
	mGui.Brightness = 1.4
	mGui.Parent = monitor

	local mFrame = Instance.new("Frame")
	mFrame.Size = UDim2.fromScale(1, 1)
	mFrame.BackgroundColor3 = Color3.fromRGB(10, 16, 24)
	mFrame.Parent = mGui
	local mStroke = Instance.new("UIStroke")
	mStroke.Color = Color3.fromRGB(68, 128, 175)
	mStroke.Thickness = 6
	mStroke.Parent = mFrame

	-- Twin exterior floodlights mounted on front roof of Van illuminating the haunted house yard
	for _, fx in ipairs({ -4.5, 4.5 }) do
		local lamp = makePart({ Name = "VanFloodlight", Parent = van, Position = Vector3.new(fx, 11.4, 52.0), Size = Vector3.new(1.2, 0.7, 0.8), Color = Color3.fromRGB(255, 245, 215), Material = Enum.Material.Neon, CanCollide = false })
		local spot = Instance.new("SpotLight")
		spot.Face = Enum.NormalId.Front
		spot.Range = 55
		spot.Angle = 72
		spot.Brightness = 2.0
		spot.Color = Color3.fromRGB(230, 240, 255)
		spot.Parent = lamp
	end

	local function addMonText(name: string, yPos: number, h: number, txt: string, col: Color3, sz: number): TextLabel
		local l = Instance.new("TextLabel")
		l.Name = name
		l.Position = UDim2.new(0.04, 0, yPos, 0)
		l.Size = UDim2.new(0.92, 0, h, 0)
		l.BackgroundTransparency = 1
		l.Font = Enum.Font.Code
		l.TextScaled = true
		l.TextXAlignment = Enum.TextXAlignment.Left
		l.TextColor3 = col
		l.Text = txt
		l.Parent = mFrame
		return l
	end
	addMonText("Header", 0.04, 0.16, "BLAIR // PARANORMAL INVESTIGATION UNIT", Color3.fromRGB(230, 236, 248), 24)
	WorldBuilderService.VanMonitorLabels.Sanity = addMonText("Sanity", 0.24, 0.18, "TEAM SANITY: 100%", Color3.fromRGB(110, 245, 145), 22)
	WorldBuilderService.VanMonitorLabels.Activity = addMonText("Activity", 0.44, 0.18, "EMF ACTIVITY: LVL 0 / 5", Color3.fromRGB(110, 220, 255), 22)
	WorldBuilderService.VanMonitorLabels.Status = addMonText("Status", 0.64, 0.16, "STATUS: INVESTIGATING | ALIVE: 1/1", Color3.fromRGB(255, 220, 125), 18)
	addMonText("Guide", 0.82, 0.15, "[J] Jurnal | [F] Senter | [Shift] Lari | [E] Ambil Alat / Interaksi", Color3.fromRGB(175, 185, 200), 15)

	-- Equipment Rack Shelves along West & East walls of Van (All 9 Tools!)
	makePart({ Name = "ShelfWest", Parent = van, Position = Vector3.new(-5.7, 3.6, 63), Size = Vector3.new(1.8, 0.35, 18), Color = VAN_TRIM, Material = Enum.Material.Metal })
	makePart({ Name = "ShelfEast", Parent = van, Position = Vector3.new(5.7, 3.6, 63), Size = Vector3.new(1.8, 0.35, 18), Color = VAN_TRIM, Material = Enum.Material.Metal })

	for idx, eq in ipairs(EquipmentConfig.List) do
		local isWest = idx <= 5
		local slotIdx = isWest and idx or (idx - 5)
		local px = isWest and -5.6 or 5.6
		local pz = 55.5 + (slotIdx - 1) * 3.5
		local itemPart = makePart({
			Name = "Rack_" .. eq.Id,
			Parent = van,
			Position = Vector3.new(px, 4.35, pz),
			Size = Vector3.new(1.1, 1.0, 1.6),
			Color = eq.Color,
			Material = Enum.Material.Metal,
		})
		makePart({
			Name = "Accent",
			Parent = itemPart,
			Position = Vector3.new(px, 4.9, pz),
			Size = Vector3.new(0.45, 0.25, 0.65),
			Color = eq.AccentColor,
			Material = Enum.Material.Neon,
			CanCollide = false,
		})
		local pr = Instance.new("ProximityPrompt")
		pr.ActionText = "Ambil " .. eq.Name
		pr.ObjectText = eq.Name
		pr.KeyboardKeyCode = Enum.KeyCode.E
		pr.HoldDuration = 0
		pr.MaxActivationDistance = 8
		pr.RequiresLineOfSight = false
		pr.Parent = itemPart
		pr.Triggered:Connect(function(player)
			if WorldBuilderService.OnEquipmentPickup then
				WorldBuilderService.OnEquipmentPickup(player, eq.Id)
			end
		end)
	end

	-- Van Departure Keypad (Ends investigation & scores everyone's Ghost Guess!)
	local keypad = makePart({ Name = "DepartureKeypad", Parent = van, Position = Vector3.new(-6.4, 5.2, 53.2), Size = Vector3.new(0.45, 1.6, 1.2), Color = Color3.fromRGB(32, 36, 42), Material = Enum.Material.Metal })
	makePart({ Name = "KeypadGlow", Parent = keypad, Position = Vector3.new(-6.12, 5.2, 53.2), Size = Vector3.new(0.12, 0.9, 0.7), Color = Color3.fromRGB(80, 235, 120), Material = Enum.Material.Neon, CanCollide = false })
	local depPrompt = Instance.new("ProximityPrompt")
	depPrompt.ActionText = "Tutup Van & Selesaikan Kontrak"
	depPrompt.ObjectText = "Keypad Keberangkatan"
	depPrompt.KeyboardKeyCode = Enum.KeyCode.E
	depPrompt.HoldDuration = 0.8
	depPrompt.MaxActivationDistance = 9
	depPrompt.Parent = keypad
	depPrompt.Triggered:Connect(function(player)
		if WorldBuilderService.OnVanDepartureRequested then
			WorldBuilderService.OnVanDepartureRequested(player)
		end
	end)

	-- 4. SPOOKY PERIMETER FOREST (Uses Free PBR Pine Pack if inserted, else clean dark pines)
	local woods = Instance.new("Folder")
	woods.Name = "SpookyWoods"
	woods.Parent = mapModel

	local pbrPack = ReplicatedStorage:FindFirstChild("FreePBRPinePack")
	local treeTemplates = {}
	if pbrPack then
		-- Strip any scripts from free Creator Store pack for 100% safety
		for _, d in ipairs(pbrPack:GetDescendants()) do
			if d:IsA("BaseScript") then d:Destroy() end
		end
		for _, child in ipairs(pbrPack:GetChildren()) do
			if child:IsA("Model") or child:IsA("BasePart") then
				table.insert(treeTemplates, child)
			end
		end
	end

	local rng = Random.new(1337)
	for i = 1, 36 do
		local ang = (i / 36) * math.pi * 2
		local rad = rng:NextNumber(82, 122)
		local tx = math.cos(ang) * rad
		local tz = 12 + math.sin(ang) * rad
		-- Keep front yard, porch view, and driveway cleanly framed!
		if not (math.abs(tx) < 28 and tz > 22) then
			if #treeTemplates > 0 then
				local tmpl = treeTemplates[rng:NextInteger(1, #treeTemplates)]
				local clone = tmpl:Clone()
				if clone:IsA("Model") then
					local sc = rng:NextNumber(0.85, 1.35)
					clone:ScaleTo(sc)
					local bbCF, bbSz = clone:GetBoundingBox()
					local basePos = Vector3.new(bbCF.Position.X, bbCF.Position.Y - bbSz.Y * 0.5, bbCF.Position.Z)
					local xf = CFrame.new(tx, -0.5, tz) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0) * CFrame.new(-basePos)
					clone:PivotTo(xf * clone:GetPivot())
					for _, p in ipairs(clone:GetDescendants()) do
						if p:IsA("BasePart") then p.Anchored = true end
					end
				elseif clone:IsA("BasePart") then
					clone.Anchored = true
					clone.Position = Vector3.new(tx, clone.Size.Y * 0.5 - 0.5, tz)
				end
				clone.Name = "SpookyPine_" .. i
				clone.Parent = woods
			else
				-- Clean lightweight procedural dark pine fallback (when built purely via rojo build)
				local h = rng:NextNumber(22, 34)
				makePart({ Name = "PineTrunk_" .. i, Parent = woods, Shape = Enum.PartType.Cylinder, CFrame = CFrame.new(tx, h * 0.25, tz) * CFrame.Angles(0, 0, math.rad(90)), Size = Vector3.new(h * 0.5, 1.8, 1.8), Color = Color3.fromRGB(54, 40, 30), Material = Enum.Material.Wood })
				for tier = 1, 3 do
					local w = (4 - tier) * 4.2
					makePart({ Name = "PineLeaf_" .. i .. "_" .. tier, Parent = woods, Position = Vector3.new(tx, h * 0.35 + tier * 5.2, tz), Size = Vector3.new(w, 5.5, w), Color = Color3.fromRGB(24, 42, 28), Material = Enum.Material.Grass, CanCollide = false })
				end
			end
		end
	end

	-- Eerie Global Night Ambience Sound
	local amb = Instance.new("Sound")
	amb.Name = "NightWindAmbience"
	amb.SoundId = GameConfig.Sounds.GhostWind
	amb.Volume = 0.22
	amb.Looped = true
	amb.Playing = true
	amb.Parent = mapModel

	-- Apply full Realistic Graphics Pipeline (PBR, Procedural Instancing, Planar Mirrors/Puddles, Volumetric Lights, Bloom & Color Grading)
	GraphicsWorldService.RegisterPBRMaterials()
	GraphicsWorldService.SetupLightingAndPostFX()
	GraphicsWorldService.EnhanceWorld(mapModel, WorldBuilderService.RoomList)
end

return WorldBuilderService
