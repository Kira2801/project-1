--!strict
-- Controls full Blair Investigation Contract Loop:
-- Prep -> Active Investigation -> Van Departure Submission -> Scoring & Payout -> Next Contract

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local GhostConfig = require(Shared.Config.GhostConfig)
local EvidenceConfig = require(Shared.Config.EvidenceConfig)
local Remotes = require(Shared.Net.Remotes)
local WorldBuilderService = require(script.Parent.WorldBuilderService)
local SanityService = require(script.Parent.SanityService)
local EquipmentService = require(script.Parent.EquipmentService)
local GhostAIService = require(script.Parent.GhostAIService)

local RoundService = {}
RoundService.Phase = "INVESTIGATING"
RoundService.PlayerGuesses = {} :: { [Player]: string }
RoundService.PlayerCash = {} :: { [Player]: number }

local roundStateEvent: RemoteEvent
local roundResultEvent: RemoteEvent

local function updateLeaderstats(player: Player)
	local ls = player:FindFirstChild("leaderstats") :: Folder?
	if not ls then
		ls = Instance.new("Folder")
		ls.Name = "leaderstats"
		ls.Parent = player
	end
	local cashVal = ls:FindFirstChild("Cash") :: IntValue?
	if not cashVal then
		cashVal = Instance.new("IntValue")
		cashVal.Name = "Cash"
		cashVal.Parent = ls
	end
	cashVal.Value = RoundService.PlayerCash[player] or 0
end

local function teleportAllToVan()
	for idx, p in ipairs(Players:GetPlayers()) do
		if not p.Character or not p.Character:FindFirstChild("HumanoidRootPart") then
			p:LoadCharacter()
		else
			local hum = p.Character:FindFirstChildOfClass("Humanoid")
			if hum and hum.Health <= 0 then
				p:LoadCharacter()
			else
				local hrp = p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if hrp then
					local offset = Vector3.new(((idx - 1) % 3 - 1) * 3, 0, math.floor((idx - 1) / 3) * 3)
					hrp.CFrame = CFrame.new(Vector3.new(0, 4.5, 65) + offset)
				end
			end
		end
		EquipmentService.GiveStarterKit(p)
	end
end

function RoundService.StartNewContract()
	RoundService.Phase = "INVESTIGATING"
	table.clear(RoundService.PlayerGuesses)
	EquipmentService.ClearPlacedBooks()
	SanityService.ResetAll()

	-- Reset house lights & doors cleanly
	WorldBuilderService.BreakerOn = true
	WorldBuilderService.SetFrontDoorLocked(false)
	for _, r in ipairs(WorldBuilderService.RoomList) do
		WorldBuilderService.SetRoomLight(r, false)
	end

	GhostAIService.StartNewRound()
	teleportAllToVan()

	roundStateEvent:FireAllClients({
		Phase = "INVESTIGATING",
		Message = "Kontrak Baru Dimulai! Ambil alat di Van, temukan Ruang Favorit Hantu, & catat 3 bukti di Jurnal [J].",
	})
end

function RoundService.CompleteContract(triggeredBy: Player?)
	if RoundService.Phase ~= "INVESTIGATING" then return end
	RoundService.Phase = "RESULTS"
	GhostAIService.RoundActive = false
	GhostAIService.StopHunt()

	local ghost = GhostAIService.CurrentGhost
	if not ghost then return end

	local evNames = {}
	for _, evId in ipairs(ghost.Evidences) do
		local info = EvidenceConfig.ById[evId]
		table.insert(evNames, info and info.Name or evId)
	end

	local resultsByPlayer = {}
	for _, p in ipairs(Players:GetPlayers()) do
		local guessId = RoundService.PlayerGuesses[p]
		local guessProfile = guessId and GhostConfig.ById[guessId] or nil
		local correct = (guessId == ghost.Id)
		local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
		local survived = hum ~= nil and hum.Health > 0

		local payout = 0
		if correct then payout += GameConfig.RewardCorrectGhost end
		if survived then payout += GameConfig.RewardSurvivalBonus end

		RoundService.PlayerCash[p] = (RoundService.PlayerCash[p] or 0) + payout
		updateLeaderstats(p)

		resultsByPlayer[p.Name] = {
			GuessName = guessProfile and guessProfile.Name or "(Belum Memilih)",
			Correct = correct,
			Survived = survived,
			Payout = payout,
			TotalCash = RoundService.PlayerCash[p],
		}
	end

	roundResultEvent:FireAllClients({
		ActualGhostName = ghost.Name,
		FavoriteRoomName = GhostAIService.FavoriteRoom and GhostAIService.FavoriteRoom.Name or "Unknown",
		ActualEvidences = evNames,
		TriggeredBy = triggeredBy and triggeredBy.DisplayName or "Team",
		ResultsByPlayer = resultsByPlayer,
	})

	task.delay(GameConfig.RoundResultDuration, function()
		RoundService.StartNewContract()
	end)
end

function RoundService.Init()
	roundStateEvent = Remotes.GetEvent("RoundStateChanged")
	roundResultEvent = Remotes.GetEvent("RoundResult")

	SanityService.GetRoomTempFn = GhostAIService.GetRoomTemperature
	SanityService.GetActivityLevelFn = GhostAIService.GetCurrentActivity
	SanityService.GetPhaseTextFn = function()
		if GhostAIService.IsHunting then return "HUNTING!" end
		return RoundService.Phase
	end

	local submitGuessEv = Remotes.GetEvent("SubmitGhostGuess")
	submitGuessEv.OnServerEvent:Connect(function(player, ghostId: string)
		if typeof(ghostId) == "string" and GhostConfig.ById[ghostId] then
			RoundService.PlayerGuesses[player] = ghostId
		end
	end)

	local depEv = Remotes.GetEvent("RequestVanDeparture")
	depEv.OnServerEvent:Connect(function(player)
		RoundService.CompleteContract(player)
	end)

	WorldBuilderService.OnVanDepartureRequested = function(player)
		RoundService.CompleteContract(player)
	end

	Players.PlayerAdded:Connect(function(p)
		RoundService.PlayerCash[p] = RoundService.PlayerCash[p] or 0
		updateLeaderstats(p)
	end)
	for _, p in ipairs(Players:GetPlayers()) do
		RoundService.PlayerCash[p] = RoundService.PlayerCash[p] or 0
		updateLeaderstats(p)
	end

	-- Start first contract cleanly
	RoundService.StartNewContract()
end

return RoundService
