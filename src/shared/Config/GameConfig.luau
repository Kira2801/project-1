--!strict
-- Central configuration for Blair-inspired Paranormal Investigation MVP

local GameConfig = {
	GameTitle = "BLAIR // Paranormal Investigation",
	PrepDurationSeconds = 18,       -- Brief setup grace period before hunts can begin
	RoundResultDuration = 12,       -- Summary display before resetting for next contract
	HuntDurationSeconds = 26,       -- Active hunt duration
	HuntCooldownSeconds = 35,       -- Minimum time between hunts
	HuntGraceSeconds = 3.5,         -- Warning flicker before ghost can kill

	-- Sanity settings
	MaxSanity = 100,
	DarknessDrainPerSec = 0.28,     -- Drain while inside house in an unlit room
	LitRoomDrainPerSec = 0.04,      -- Minimal drain in lit rooms
	GhostEventSanityDrop = 12,      -- Instant drop on nearby paranormal event
	SanitySodaRestore = 35,         -- Restored when drinking Sanity Soda

	-- Player movement
	WalkSpeed = 13.5,
	SprintSpeed = 20.5,
	MaxStamina = 100,
	StaminaDrainPerSec = 28,
	StaminaRegenPerSec = 16,

	-- Rewards
	RewardCorrectGhost = 150,
	RewardSurvivalBonus = 50,

	-- Verified 100% Free Official ProSoundEffects & APM Audio IDs
	Sounds = {
		Heartbeat = "rbxassetid://1842342421",       -- APMOfficial Heartbeat (a)
		GhostWind = "rbxassetid://9114574159",       -- ProSoundEffects Ghost Wind Swirling
		RadioStatic = "rbxassetid://9113402832",     -- ProSoundEffects Beeps Squawks Static
		DoorCreak = "rbxassetid://9120839010",       -- ProSoundEffects Wood Door Creak
		LightSwitch = "rbxassetid://9125609743",     -- ProSoundEffects Light Switch Click
		GhostThump = "rbxassetid://9119882039",      -- ProSoundEffects Deep Thump / Scare
	},
}

return GameConfig
