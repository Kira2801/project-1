--!strict
-- Blair Paranormal Investigation MVP - Client Bootstrapper

local Controllers = script:WaitForChild("Controllers")
local AtmosphereController = require(Controllers.AtmosphereController)
local EquipmentController = require(Controllers.EquipmentController)
local JournalUIController = require(Controllers.JournalUIController)
local GraphicsController = require(Controllers.GraphicsController)

AtmosphereController.Init()
EquipmentController.Init()
JournalUIController.Init()
GraphicsController.Init()

print("[BLAIR MVP Client] All controllers + Realistic Graphics Pipeline initialized successfully!")
