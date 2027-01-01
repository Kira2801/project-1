--!strict
-- Manages 3D Investigation Tools, Van Pickup, Flashlight/UV Sync, Ghost Writing Book placement, and Sanity Soda

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local EquipmentConfig = require(Shared.Config.EquipmentConfig)
local GameConfig = require(Shared.Config.GameConfig)
local Remotes = require(Shared.Net.Remotes)
local SanityService = require(script.Parent.SanityService)
local WorldBuilderService = require(script.Parent.WorldBuilderService)

local EquipmentService = {}
EquipmentService.PlacedBooks = {} :: { { Model: Model, RoomName: string, Written: boolean } }
EquipmentService.OnBookPlaced = nil :: ((bookEntry: { Model: Model, RoomName: string, Written: boolean }) -> ())?

local MAX_INVENTORY_TOOLS = 4 -- Authentic Blair/Phasmophobia feel (Flashlight + 3 tools)

local function createToolInstance(toolId: string): Tool?
	local cfg = EquipmentConfig.ById[toolId]
	if not cfg then return nil end

	local tool = Instance.new("Tool")
	tool.Name = cfg.Name
	tool.CanBeDropped = false
	tool.RequiresHandle = true
	tool:SetAttribute("ToolId", cfg.Id)

	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Color = cfg.Color
	handle.Material = Enum.Material.Metal
	handle.CanCollide = false
	handle.Massless = true

	if toolId == "Flashlight" or toolId == "UVLight" then
		handle.Shape = Enum.PartType.Cylinder
		handle.Size = Vector3.new(1.15, 0.32, 0.32)
		tool.Grip = CFrame.Angles(0, math.rad(90), 0)
		local light = Instance.new("SpotLight")
		light.Name = "BeamLight"
		light.Face = Enum.NormalId.Right
		light.Range = (toolId == "UVLight") and 26 or 54
		light.Angle = (toolId == "UVLight") and 52 or 58
		light.Brightness = (toolId == "UVLight") and 2.6 or 2.8
		light.Color = cfg.AccentColor
		light.Shadows = true
		light.Enabled = (toolId == "Flashlight")
		light.Parent = handle
	elseif toolId == "GhostBook" then
		handle.Size = Vector3.new(1.2, 0.22, 1.5)
		handle.Material = Enum.Material.Leather
	elseif toolId == "SanitySoda" then
		handle.Shape = Enum.PartType.Cylinder
		handle.Size = Vector3.new(0.72, 0.42, 0.42)
		tool.Grip = CFrame.Angles(0, 0, math.rad(90))
	else
		handle.Size = Vector3.new(0.55, 0.28, 0.95)
	end

	local led = Instance.new("Part")
	led.Name = "IndicatorLED"
	led.Size = Vector3.new(0.18, 0.12, 0.18)
	led.Color = cfg.AccentColor
	led.Material = Enum.Material.Neon
	led.CanCollide = false
	led.Massless = true
	led.CFrame = handle.CFrame * CFrame.new(0, 0.16, 0)
	led.Parent = tool
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = handle
	weld.Part1 = led
	weld.Parent = led

	handle.Parent = tool
	return tool
end

function EquipmentService.GiveStarterKit(player: Player)
	local backpack = player:FindFirstChildOfClass("Backpack")
	if not backpack then return end
	-- Clear previous round tools
	for _, t in ipairs(backpack:GetChildren()) do
		if t:IsA("Tool") then t:Destroy() end
	end
	if player.Character then
		for _, t in ipairs(player.Character:GetChildren()) do
			if t:IsA("Tool") then t:Destroy() end
		end
	end
	-- Give starter kit: Flashlight + EMF Reader + Thermometer so player can investigate right away!
	for _, id in ipairs({ "Flashlight", "EMFReader", "Thermometer" }) do
		local tool = createToolInstance(id)
		if tool then tool.Parent = backpack end
	end
end

function EquipmentService.GiveTool(player: Player, toolId: string)
	local cfg = EquipmentConfig.ById[toolId]
	if not cfg then return end
	local backpack = player:FindFirstChildOfClass("Backpack")
	if not backpack then return end

	-- Prevent duplicate of same tool
	if backpack:FindFirstChild(cfg.Name) or (player.Character and player.Character:FindFirstChild(cfg.Name)) then
		return
	end

	-- Count currently carried tools; if full, swap out oldest non-Flashlight tool
	local carried = {}
	for _, t in ipairs(backpack:GetChildren()) do
		if t:IsA("Tool") then table.insert(carried, t) end
	end
	if player.Character then
		for _, t in ipairs(player.Character:GetChildren()) do
			if t:IsA("Tool") then table.insert(carried, t) end
		end
	end
	if #carried >= MAX_INVENTORY_TOOLS then
		for _, t in ipairs(carried) do
			if t:GetAttribute("ToolId") ~= "Flashlight" then
				t:Destroy()
				break
			end
		end
	end

	local tool = createToolInstance(toolId)
	if tool then
		tool.Parent = backpack
	end
end

function EquipmentService.ClearPlacedBooks()
	for _, entry in ipairs(EquipmentService.PlacedBooks) do
		if entry.Model and entry.Model.Parent then
			entry.Model:Destroy()
		end
	end
	table.clear(EquipmentService.PlacedBooks)
end

function EquipmentService.MarkBookWritten(entry: { Model: Model, RoomName: string, Written: boolean })
	if entry.Written then return end
	entry.Written = true
	local pages = entry.Model:FindFirstChild("Pages") :: BasePart?
	if pages then
		local sg = pages:FindFirstChildOfClass("SurfaceGui")
		local lbl = sg and sg:FindFirstChildOfClass("TextLabel")
		if lbl then
			lbl.Text = "GET OUT...\nDIE... LEAVE..."
			lbl.TextColor3 = Color3.fromRGB(165, 18, 18)
		end
	end
	entry.Model:SetAttribute("Written", true)
end

function EquipmentService.Init()
	WorldBuilderService.OnEquipmentPickup = function(player, toolId)
		EquipmentService.GiveTool(player, toolId)
	end

	local toggleLightEv = Remotes.GetEvent("ToggleFlashlight")
	toggleLightEv.OnServerEvent:Connect(function(player, enabled: boolean)
		local char = player.Character
		if not char then return end
		local tool = char:FindFirstChildOfClass("Tool")
		if not tool then return end
		local handle = tool:FindFirstChild("Handle")
		local beam = handle and handle:FindFirstChild("BeamLight") :: SpotLight?
		if beam then
			beam.Enabled = (enabled == true)
		end
	end)

	local placeBookEv = Remotes.GetEvent("PlaceGhostBook")
	placeBookEv.OnServerEvent:Connect(function(player)
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not hrp then return end
		local bookTool = char:FindFirstChild("Ghost Writing Book")
		if not bookTool then return end

		local room = WorldBuilderService.GetRoomAtPosition(hrp.Position)
		local roomName = room and room.Name or "Outside"

		local placed = Instance.new("Model")
		placed.Name = "PlacedGhostBook"
		placed:SetAttribute("Written", false)
		placed:SetAttribute("RoomName", roomName)

		local pos = Vector3.new(hrp.Position.X, 0.62, hrp.Position.Z) + hrp.CFrame.LookVector * 2.4
		local cover = Instance.new("Part")
		cover.Name = "Cover"
		cover.Anchored = true
		cover.CanCollide = false
		cover.Size = Vector3.new(2.0, 0.12, 1.5)
		cover.Position = pos
		cover.Color = Color3.fromRGB(110, 42, 34)
		cover.Material = Enum.Material.Leather
		cover.Parent = placed

		local pages = Instance.new("Part")
		pages.Name = "Pages"
		pages.Anchored = true
		pages.CanCollide = false
		pages.Size = Vector3.new(1.85, 0.14, 1.38)
		pages.Position = pos + Vector3.new(0, 0.05, 0)
		pages.Color = Color3.fromRGB(238, 228, 205)
		pages.Material = Enum.Material.SmoothPlastic
		pages.Parent = placed

		local sg = Instance.new("SurfaceGui")
		sg.Face = Enum.NormalId.Top
		sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sg.PixelsPerStud = 60
		sg.Parent = pages
		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.fromScale(1, 1)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.Antique
		lbl.TextScaled = true
		lbl.TextColor3 = Color3.fromRGB(95, 85, 72)
		lbl.Text = "(Halaman Kosong)"
		lbl.Parent = sg

		placed.Parent = workspace:FindFirstChild("BlairMap") or workspace
		bookTool:Destroy()

		local entry = { Model = placed, RoomName = roomName, Written = false }
		table.insert(EquipmentService.PlacedBooks, entry)
		if EquipmentService.OnBookPlaced then
			EquipmentService.OnBookPlaced(entry)
		end
	end)

	local sodaEv = Remotes.GetEvent("ConsumeSanitySoda")
	sodaEv.OnServerEvent:Connect(function(player)
		local char = player.Character
		if not char then return end
		local soda = char:FindFirstChild("Sanity Soda")
		if not soda then return end
		SanityService.AddSanity(player, GameConfig.SanitySodaRestore)
		soda:Destroy()
	end)

	local reqEqEv = Remotes.GetEvent("RequestEquipment")
	reqEqEv.OnServerEvent:Connect(function(player, toolId: string)
		local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if hrp and WorldBuilderService.IsInsideVan(hrp.Position) then
			EquipmentService.GiveTool(player, toolId)
		end
	end)

	Players.PlayerAdded:Connect(function(p)
		p.CharacterAdded:Connect(function()
			task.wait(0.25)
			EquipmentService.GiveStarterKit(p)
		end)
	end)
end

return EquipmentService
