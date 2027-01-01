--!strict
-- Blair Paranormal Investigation MVP - Client Bootstrapper

local Controllers = script:WaitForChild("Controllers")
local AtmosphereController = require(Controllers.AtmosphereController)
local EquipmentController = require(Controllers.EquipmentController)
local JournalUIController = require(Controllers.JournalUIController)

AtmosphereController.Init()
EquipmentController.Init()
JournalUIController.Init()

print("[BLAIR MVP Client] All controllers initialized successfully!")
