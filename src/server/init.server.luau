--!strict
-- Blair Paranormal Investigation MVP - Server Bootstrapper

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Net.Remotes)

-- 1. Initialize centralized network remotes first
Remotes.InitServer()

-- 2. Load modular server services
local Services = script:WaitForChild("Services")
local WorldBuilderService = require(Services.WorldBuilderService)
local SanityService = require(Services.SanityService)
local EquipmentService = require(Services.EquipmentService)
local GhostAIService = require(Services.GhostAIService)
local RoundService = require(Services.RoundService)

-- 3. Build Haunted House + Investigation Van + Eerie Forest
WorldBuilderService.BuildWorld()

-- 4. Initialize gameplay systems in clean dependency order
SanityService.Init()
EquipmentService.Init()
GhostAIService.Init()
RoundService.Init()

print("[BLAIR MVP Server] All services initialized successfully!")
