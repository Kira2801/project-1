--!strict
-- Authentic Blair Investigation Journal (J) with live 7-Evidence auto-filtering,
-- 8 Ghost Encyclopedia & Guessing, Top HUD (Room / Sanity / Stamina), and Contract Results Card

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local EvidenceConfig = require(Shared.Config.EvidenceConfig)
local GhostConfig = require(Shared.Config.GhostConfig)
local Remotes = require(Shared.Net.Remotes)
local AtmosphereController = require(script.Parent.AtmosphereController)

local JournalUIController = {}

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local checkedEvidences: { [string]: boolean } = {}
local selectedGhostId: string? = nil

function JournalUIController.Init()
	local sanityEv = Remotes.GetEvent("SanityUpdated")
	local roundStateEv = Remotes.GetEvent("RoundStateChanged")
	local roundResultEv = Remotes.GetEvent("RoundResult")
	local submitGuessEv = Remotes.GetEvent("SubmitGhostGuess")
	local reqDepEv = Remotes.GetEvent("RequestVanDeparture")

	local existing = playerGui:FindFirstChild("BlairJournalHUD")
	if existing then existing:Destroy() end

	local sg = Instance.new("ScreenGui")
	sg.Name = "BlairJournalHUD"
	sg.ResetOnSpawn = false
	sg.DisplayOrder = 10
	sg.Parent = playerGui

	-- =====================================================
	-- 1. COMPACT TOP HUD BAR (Room | Sanity | Stamina | [J] Journal)
	-- =====================================================
	local topBar = Instance.new("Frame")
	topBar.Name = "TopHUD"
	topBar.AnchorPoint = Vector2.new(0.5, 0)
	topBar.Position = UDim2.new(0.5, 0, 0, 12)
	topBar.Size = UDim2.fromOffset(620, 46)
	topBar.BackgroundColor3 = Color3.fromRGB(16, 18, 24)
	topBar.BackgroundTransparency = 0.18
	topBar.Parent = sg
	local tc = Instance.new("UICorner")
	tc.CornerRadius = UDim.new(0, 10)
	tc.Parent = topBar
	local ts = Instance.new("UIStroke")
	ts.Color = Color3.fromRGB(78, 88, 106)
	ts.Thickness = 1.5
	ts.Parent = topBar

	local roomLbl = Instance.new("TextLabel")
	roomLbl.Position = UDim2.fromOffset(14, 4)
	roomLbl.Size = UDim2.fromOffset(200, 38)
	roomLbl.BackgroundTransparency = 1
	roomLbl.Font = Enum.Font.GothamBold
	roomLbl.TextSize = 14
	roomLbl.TextXAlignment = Enum.TextXAlignment.Left
	roomLbl.TextColor3 = Color3.fromRGB(230, 236, 246)
	roomLbl.Text = "📍 Investigation Van"
	roomLbl.Parent = topBar

	local sanityLbl = Instance.new("TextLabel")
	sanityLbl.Position = UDim2.fromOffset(220, 4)
	sanityLbl.Size = UDim2.fromOffset(135, 38)
	sanityLbl.BackgroundTransparency = 1
	sanityLbl.Font = Enum.Font.Code
	sanityLbl.TextSize = 15
	sanityLbl.TextColor3 = Color3.fromRGB(110, 245, 145)
	sanityLbl.Text = "SANITY: 100%"
	sanityLbl.Parent = topBar

	-- Stamina mini-bar
	local stamBg = Instance.new("Frame")
	stamBg.Position = UDim2.fromOffset(365, 17)
	stamBg.Size = UDim2.fromOffset(110, 12)
	stamBg.BackgroundColor3 = Color3.fromRGB(36, 40, 48)
	stamBg.Parent = topBar
	Instance.new("UICorner", stamBg).CornerRadius = UDim.new(0, 4)
	local stamFill = Instance.new("Frame")
	stamFill.Size = UDim2.fromScale(1, 1)
	stamFill.BackgroundColor3 = Color3.fromRGB(95, 195, 255)
	stamFill.Parent = stamBg
	Instance.new("UICorner", stamFill).CornerRadius = UDim.new(0, 4)

	AtmosphereController.OnStaminaChanged = function(stamina)
		stamFill.Size = UDim2.fromScale(math.clamp(stamina / 100, 0, 1), 1)
	end

	local journalBtn = Instance.new("TextButton")
	journalBtn.Position = UDim2.fromOffset(488, 7)
	journalBtn.Size = UDim2.fromOffset(122, 32)
	journalBtn.BackgroundColor3 = Color3.fromRGB(54, 72, 108)
	journalBtn.Font = Enum.Font.GothamBold
	journalBtn.TextSize = 13
	journalBtn.TextColor3 = Color3.fromRGB(245, 248, 255)
	journalBtn.Text = "[J] JURNAL"
	journalBtn.Parent = topBar
	Instance.new("UICorner", journalBtn).CornerRadius = UDim.new(0, 7)

	-- Toast notification banner
	local toast = Instance.new("TextLabel")
	toast.AnchorPoint = Vector2.new(0.5, 0)
	toast.Position = UDim2.new(0.5, 0, 0, 66)
	toast.Size = UDim2.fromOffset(620, 34)
	toast.BackgroundColor3 = Color3.fromRGB(22, 26, 36)
	toast.BackgroundTransparency = 0.2
	toast.Font = Enum.Font.GothamMedium
	toast.TextSize = 13
	toast.TextColor3 = Color3.fromRGB(255, 230, 155)
	toast.Text = "Ambil alat di Van, masuk rumah & temukan 3 bukti hantu!"
	toast.Visible = false
	toast.Parent = sg
	Instance.new("UICorner", toast).CornerRadius = UDim.new(0, 7)

	local function showToast(msg: string, dur: number?)
		toast.Text = msg
		toast.Visible = true
		task.delay(dur or 5.5, function()
			if toast.Text == msg then toast.Visible = false end
		end)
	end

	-- =====================================================
	-- 2. BLAIR INVESTIGATION JOURNAL MODAL ([J])
	-- =====================================================
	local journal = Instance.new("Frame")
	journal.Name = "JournalPanel"
	journal.AnchorPoint = Vector2.new(0.5, 0.5)
	journal.Position = UDim2.fromScale(0.5, 0.52)
	journal.Size = UDim2.fromOffset(720, 470)
	journal.BackgroundColor3 = Color3.fromRGB(24, 22, 20)
	journal.Visible = false
	journal.Parent = sg
	Instance.new("UICorner", journal).CornerRadius = UDim.new(0, 12)
	local jStroke = Instance.new("UIStroke")
	jStroke.Color = Color3.fromRGB(168, 146, 108)
	jStroke.Thickness = 2
	jStroke.Parent = journal

	local jTitle = Instance.new("TextLabel")
	jTitle.Position = UDim2.fromOffset(18, 10)
	jTitle.Size = UDim2.new(1, -90, 0, 34)
	jTitle.BackgroundTransparency = 1
	jTitle.Font = Enum.Font.Antique
	jTitle.TextSize = 26
	jTitle.TextXAlignment = Enum.TextXAlignment.Left
	jTitle.TextColor3 = Color3.fromRGB(242, 228, 194)
	jTitle.Text = "JURNAL INVESTIGASI BLAIR"
	jTitle.Parent = journal

	local closeBtn = Instance.new("TextButton")
	closeBtn.Position = UDim2.new(1, -44, 0, 10)
	closeBtn.Size = UDim2.fromOffset(32, 32)
	closeBtn.BackgroundColor3 = Color3.fromRGB(125, 38, 38)
	closeBtn.Font = Enum.Font.GothamBold
	closeBtn.TextSize = 16
	closeBtn.TextColor3 = Color3.new(1, 1, 1)
	closeBtn.Text = "X"
	closeBtn.Parent = journal
	Instance.new("UICorner", closeBtn).CornerRadius = UDim.new(0, 6)

	-- Left Column: 7 Evidences Checklist
	local evCol = Instance.new("Frame")
	evCol.Position = UDim2.fromOffset(16, 52)
	evCol.Size = UDim2.fromOffset(230, 354)
	evCol.BackgroundColor3 = Color3.fromRGB(32, 30, 28)
	evCol.Parent = journal
	Instance.new("UICorner", evCol).CornerRadius = UDim.new(0, 8)

	local evHeader = Instance.new("TextLabel")
	evHeader.Position = UDim2.fromOffset(10, 8)
	evHeader.Size = UDim2.new(1, -20, 0, 24)
	evHeader.BackgroundTransparency = 1
	evHeader.Font = Enum.Font.GothamBold
	evHeader.TextSize = 14
	evHeader.TextXAlignment = Enum.TextXAlignment.Left
	evHeader.TextColor3 = Color3.fromRGB(235, 220, 180)
	evHeader.Text = "BUKTI DITEMUKAN (Pilih 3)"
	evHeader.Parent = evCol

	-- Right Column: 8 Ghost Cards (Auto-Filtered!)
	local ghostScroll = Instance.new("ScrollingFrame")
	ghostScroll.Position = UDim2.fromOffset(258, 52)
	ghostScroll.Size = UDim2.fromOffset(446, 354)
	ghostScroll.BackgroundColor3 = Color3.fromRGB(32, 30, 28)
	ghostScroll.BorderSizePixel = 0
	ghostScroll.CanvasSize = UDim2.fromOffset(0, 0)
	ghostScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	ghostScroll.ScrollBarThickness = 6
	ghostScroll.Parent = journal
	Instance.new("UICorner", ghostScroll).CornerRadius = UDim.new(0, 8)

	local gLayout = Instance.new("UIListLayout")
	gLayout.Padding = UDim.new(0, 8)
	gLayout.Parent = ghostScroll
	local gPad = Instance.new("UIPadding")
	gPad.PaddingTop = UDim.new(0, 8)
	gPad.PaddingBottom = UDim.new(0, 8)
	gPad.PaddingLeft = UDim.new(0, 8)
	gPad.PaddingRight = UDim.new(0, 12)
	gPad.Parent = ghostScroll

	-- Footer Status & Finish Contract Button
	local footerLbl = Instance.new("TextLabel")
	footerLbl.Position = UDim2.fromOffset(18, 418)
	footerLbl.Size = UDim2.fromOffset(440, 38)
	footerLbl.BackgroundTransparency = 1
	footerLbl.Font = Enum.Font.GothamBold
	footerLbl.TextSize = 14
	footerLbl.TextXAlignment = Enum.TextXAlignment.Left
	footerLbl.TextColor3 = Color3.fromRGB(235, 225, 195)
	footerLbl.Text = "Tebakan Terpilih: (Belum Ada)"
	footerLbl.Parent = journal

	local finishBtn = Instance.new("TextButton")
	finishBtn.Position = UDim2.new(1, -238, 1, -48)
	finishBtn.Size = UDim2.fromOffset(220, 36)
	finishBtn.BackgroundColor3 = Color3.fromRGB(46, 128, 72)
	finishBtn.Font = Enum.Font.GothamBold
	finishBtn.TextSize = 13
	finishBtn.TextColor3 = Color3.new(1, 1, 1)
	finishBtn.Text = "SELESAIKAN KONTRAK"
	finishBtn.Parent = journal
	Instance.new("UICorner", finishBtn).CornerRadius = UDim.new(0, 7)

	local ghostCards: { [string]: { Frame: Frame, SelectBtn: TextButton } } = {}
	local evButtons: { [string]: TextButton } = {}

	local function refreshGhostFilter()
		for _, g in ipairs(GhostConfig.List) do
			local card = ghostCards[g.Id]
			if card then
				local matchesAll = true
				for evId, isChecked in pairs(checkedEvidences) do
					if isChecked and not GhostConfig.HasEvidence(g, evId :: any) then
						matchesAll = false
						break
					end
				end
				card.Frame.Visible = matchesAll
				local isSel = (selectedGhostId == g.Id)
				card.Frame.BackgroundColor3 = isSel and Color3.fromRGB(56, 74, 52) or Color3.fromRGB(42, 40, 38)
				card.SelectBtn.Text = isSel and "✓ TERPILIH" or "PILIH HANTU"
				card.SelectBtn.BackgroundColor3 = isSel and Color3.fromRGB(68, 165, 92) or Color3.fromRGB(72, 76, 86)
			end
		end
	end

	-- Populate 7 Evidence Checkboxes
	for idx, evId in ipairs(EvidenceConfig.Order) do
		local info = EvidenceConfig.ById[evId]
		local btn = Instance.new("TextButton")
		btn.Position = UDim2.fromOffset(10, 38 + (idx - 1) * 44)
		btn.Size = UDim2.new(1, -20, 0, 38)
		btn.BackgroundColor3 = Color3.fromRGB(46, 44, 42)
		btn.Font = Enum.Font.GothamMedium
		btn.TextSize = 13
		btn.TextXAlignment = Enum.TextXAlignment.Left
		btn.TextColor3 = Color3.fromRGB(220, 224, 232)
		btn.Text = "  ☐  " .. info.Name
		btn.Parent = evCol
		Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)
		evButtons[evId] = btn

		btn.MouseButton1Click:Connect(function()
			checkedEvidences[evId] = not checkedEvidences[evId]
			local on = checkedEvidences[evId] == true
			btn.Text = (on and "  ☑  " or "  ☐  ") .. info.Name
			btn.BackgroundColor3 = on and Color3.fromRGB(52, 98, 66) or Color3.fromRGB(46, 44, 42)
			refreshGhostFilter()
		end)
	end

	-- Populate 8 Blair Ghost Cards
	for _, g in ipairs(GhostConfig.List) do
		local card = Instance.new("Frame")
		card.Size = UDim2.new(1, 0, 0, 96)
		card.BackgroundColor3 = Color3.fromRGB(42, 40, 38)
		card.Parent = ghostScroll
		Instance.new("UICorner", card).CornerRadius = UDim.new(0, 8)

		local nameL = Instance.new("TextLabel")
		nameL.Position = UDim2.fromOffset(12, 6)
		nameL.Size = UDim2.fromOffset(220, 24)
		nameL.BackgroundTransparency = 1
		nameL.Font = Enum.Font.GothamBold
		nameL.TextSize = 16
		nameL.TextXAlignment = Enum.TextXAlignment.Left
		nameL.TextColor3 = Color3.fromRGB(255, 225, 145)
		nameL.Text = g.Name
		nameL.Parent = card

		local evNames = {}
		for _, evId in ipairs(g.Evidences) do
			table.insert(evNames, EvidenceConfig.ById[evId].ShortName)
		end
		local evL = Instance.new("TextLabel")
		evL.Position = UDim2.fromOffset(12, 28)
		evL.Size = UDim2.new(1, -135, 0, 20)
		evL.BackgroundTransparency = 1
		evL.Font = Enum.Font.Code
		evL.TextSize = 12
		evL.TextXAlignment = Enum.TextXAlignment.Left
		evL.TextColor3 = Color3.fromRGB(130, 225, 255)
		evL.Text = "Bukti: " .. table.concat(evNames, " • ")
		evL.Parent = card

		local descL = Instance.new("TextLabel")
		descL.Position = UDim2.fromOffset(12, 48)
		descL.Size = UDim2.new(1, -24, 0, 42)
		descL.BackgroundTransparency = 1
		descL.Font = Enum.Font.Gotham
		descL.TextSize = 11
		descL.TextWrapped = true
		descL.TextXAlignment = Enum.TextXAlignment.Left
		descL.TextColor3 = Color3.fromRGB(205, 202, 195)
		descL.Text = g.Strength .. " | " .. g.Weakness
		descL.Parent = card

		local selBtn = Instance.new("TextButton")
		selBtn.Position = UDim2.new(1, -118, 0, 10)
		selBtn.Size = UDim2.fromOffset(106, 28)
		selBtn.BackgroundColor3 = Color3.fromRGB(72, 76, 86)
		selBtn.Font = Enum.Font.GothamBold
		selBtn.TextSize = 11
		selBtn.TextColor3 = Color3.new(1, 1, 1)
		selBtn.Text = "PILIH HANTU"
		selBtn.Parent = card
		Instance.new("UICorner", selBtn).CornerRadius = UDim.new(0, 6)

		selBtn.MouseButton1Click:Connect(function()
			selectedGhostId = g.Id
			footerLbl.Text = "Tebakan Terpilih: " .. g.Name
			submitGuessEv:FireServer(g.Id)
			refreshGhostFilter()
		end)

		ghostCards[g.Id] = { Frame = card, SelectBtn = selBtn }
	end

	-- =====================================================
	-- 3. END-OF-ROUND SUMMARY OVERLAY
	-- =====================================================
	local summary = Instance.new("Frame")
	summary.Name = "ContractSummary"
	summary.AnchorPoint = Vector2.new(0.5, 0.5)
	summary.Position = UDim2.fromScale(0.5, 0.5)
	summary.Size = UDim2.fromOffset(500, 310)
	summary.BackgroundColor3 = Color3.fromRGB(16, 18, 24)
	summary.Visible = false
	summary.Parent = sg
	Instance.new("UICorner", summary).CornerRadius = UDim.new(0, 12)
	local sStroke = Instance.new("UIStroke")
	sStroke.Color = Color3.fromRGB(220, 185, 95)
	sStroke.Thickness = 2
	sStroke.Parent = summary

	local sumTitle = Instance.new("TextLabel")
	sumTitle.Position = UDim2.fromOffset(20, 16)
	sumTitle.Size = UDim2.new(1, -40, 0, 36)
	sumTitle.BackgroundTransparency = 1
	sumTitle.Font = Enum.Font.Antique
	sumTitle.TextSize = 28
	sumTitle.TextColor3 = Color3.fromRGB(255, 225, 130)
	sumTitle.Text = "LAPORAN HASIL KONTRAK"
	sumTitle.Parent = summary

	local sumBody = Instance.new("TextLabel")
	sumBody.Position = UDim2.fromOffset(24, 62)
	sumBody.Size = UDim2.new(1, -48, 0, 225)
	sumBody.BackgroundTransparency = 1
	sumBody.Font = Enum.Font.GothamMedium
	sumBody.TextSize = 15
	sumBody.TextWrapped = true
	sumBody.TextYAlignment = Enum.TextYAlignment.Top
	sumBody.TextXAlignment = Enum.TextXAlignment.Left
	sumBody.TextColor3 = Color3.fromRGB(235, 238, 245)
	sumBody.Text = ""
	sumBody.Parent = summary

	-- Toggle & Button Handlers
	local function toggleJournal()
		journal.Visible = not journal.Visible
	end
	journalBtn.MouseButton1Click:Connect(toggleJournal)
	closeBtn.MouseButton1Click:Connect(function() journal.Visible = false end)
	finishBtn.MouseButton1Click:Connect(function()
		journal.Visible = false
		reqDepEv:FireServer()
	end)

	UserInputService.InputBegan:Connect(function(input, gp)
		if gp then return end
		if input.KeyCode == Enum.KeyCode.J then
			toggleJournal()
		end
	end)

	-- Remote Listeners
	sanityEv.OnClientEvent:Connect(function(data: { MySanity: number, CurrentRoom: string })
		roomLbl.Text = "📍 " .. tostring(data.CurrentRoom or "Outside")
		local s = math.floor((data.MySanity or 100) + 0.5)
		sanityLbl.Text = string.format("SANITY: %d%%", s)
		if s > 65 then
			sanityLbl.TextColor3 = Color3.fromRGB(110, 245, 145)
		elseif s > 35 then
			sanityLbl.TextColor3 = Color3.fromRGB(255, 215, 95)
		else
			sanityLbl.TextColor3 = Color3.fromRGB(255, 80, 80)
		end
	end)

	roundStateEv.OnClientEvent:Connect(function(data: { Phase: string, Message: string? })
		if data.Phase == "INVESTIGATING" then
			summary.Visible = false
			-- Reset checkboxes for new round
			table.clear(checkedEvidences)
			selectedGhostId = nil
			footerLbl.Text = "Tebakan Terpilih: (Belum Ada)"
			for evId, btn in pairs(evButtons) do
				btn.Text = "  ☐  " .. EvidenceConfig.ById[evId :: any].Name
				btn.BackgroundColor3 = Color3.fromRGB(46, 44, 42)
			end
			refreshGhostFilter()
			if data.Message then showToast(data.Message, 7) end
		end
	end)

	roundResultEv.OnClientEvent:Connect(function(data: any)
		journal.Visible = false
		local mine = data.ResultsByPlayer and data.ResultsByPlayer[player.Name]
		local verdict = (mine and mine.Correct) and "✅ BENAR!" or "❌ SALAH"
		local surv = (mine and mine.Survived) and "Selamat (+$50)" or "Gugur ($0)"
		sumBody.Text = string.format(
			"Entitas Sebenarnya : %s\nRuang Favorit      : %s\n3 Bukti Asli       : %s\n\nTebakan Anda       : %s (%s)\nStatus Bertahan    : %s\nHadiah Kontrak     : +$%d\nTotal Saldo        : $%d\n\nKontrak berikutnya dimulai dalam beberapa detik...",
			tostring(data.ActualGhostName),
			tostring(data.FavoriteRoomName),
			table.concat(data.ActualEvidences or {}, ", "),
			mine and tostring(mine.GuessName) or "(Belum Memilih)",
			verdict,
			surv,
			mine and mine.Payout or 0,
			mine and mine.TotalCash or 0
		)
		summary.Visible = true
	end)
end

return JournalUIController
