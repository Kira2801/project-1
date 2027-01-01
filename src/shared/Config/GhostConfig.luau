--!strict
-- 8 Iconic Blair Ghost Profiles with exact 3-evidence combinations & distinct hunt/LOS traits

local EvidenceConfig = require(script.Parent.EvidenceConfig)
type EvidenceId = EvidenceConfig.EvidenceId

export type GhostProfile = {
	Id: string,
	Name: string,
	Evidences: { EvidenceId },
	HuntSanityThreshold: number,   -- Average team sanity threshold to start hunting
	BaseHuntSpeed: number,         -- WalkSpeed when roaming during a hunt without LOS
	LOSHuntSpeed: number,          -- WalkSpeed when ghost has Line of Sight on player
	ActivityRate: number,          -- Multiplier for ambient interaction frequency
	DarknessBonus: boolean,        -- Stronger & more aggressive when lights are off (Mare)
	ShyNearPlayers: boolean,       -- Less active when players are close (Shade)
	SilentSteps: boolean,          -- Quieter footsteps/audio cues during hunt (Lament)
	Description: string,
	Strength: string,
	Weakness: string,
}

local GhostConfig = {}

GhostConfig.List = {
	{
		Id = "Demon",
		Name = "Demon",
		Evidences = { "Freezing", "GhostWriting", "SpiritBox" },
		HuntSanityThreshold = 75,
		BaseHuntSpeed = 14.5,
		LOSHuntSpeed = 19.0,
		ActivityRate = 1.45,
		DarknessBonus = false,
		ShyNearPlayers = false,
		SilentSteps = false,
		Description = "Entitas paling agresif yang menyerang jauh lebih cepat dari hantu lain.",
		Strength = "Dapat memulai Hunt saat rata-rata Sanity masih tinggi (75%) dan lebih sering menyerang.",
		Weakness = "Sangat aktif meninggalkan interaksi sehingga ruang favoritnya lebih cepat ditemukan.",
	},
	{
		Id = "Revenant",
		Name = "Revenant",
		Evidences = { "EMF5", "Ultraviolet", "GhostWriting" },
		HuntSanityThreshold = 55,
		BaseHuntSpeed = 8.5,
		LOSHuntSpeed = 23.5,
		ActivityRate = 1.0,
		DarknessBonus = false,
		ShyNearPlayers = false,
		SilentSteps = false,
		Description = "Pemburu mematikan yang kecepatannya berubah ekstrem saat melihat mangsa.",
		Strength = "Melaju sangat cepat begitu mendapatkan Line of Sight (LOS) terhadap pemain.",
		Weakness = "Bergerak sangat lambat saat tidak melihat siapa pun—putus pandangan & bersembunyi!",
	},
	{
		Id = "Spirit",
		Name = "Spirit",
		Evidences = { "Ultraviolet", "GhostWriting", "SpiritBox" },
		HuntSanityThreshold = 50,
		BaseHuntSpeed = 13.5,
		LOSHuntSpeed = 18.0,
		ActivityRate = 1.0,
		DarknessBonus = false,
		ShyNearPlayers = false,
		SilentSteps = false,
		Description = "Hantu klasik paling seimbang tanpa pola ekstrem, namun tetap berbahaya saat Sanity rendah.",
		Strength = "Tidak memiliki pola perilaku aneh yang mudah ditebak tanpa bukti lengkap.",
		Weakness = "Jarang memulai Hunt lebih awal selama Sanity tim dijaga di atas 50%.",
	},
	{
		Id = "Shade",
		Name = "Shade",
		Evidences = { "EMF5", "GhostWriting", "SLSAnomaly" },
		HuntSanityThreshold = 35,
		BaseHuntSpeed = 13.0,
		LOSHuntSpeed = 17.5,
		ActivityRate = 0.65,
		DarknessBonus = false,
		ShyNearPlayers = true,
		SilentSteps = false,
		Description = "Entitas pemalu yang menghindari keramaian dan jarang menampakkan diri.",
		Strength = "Sangat pasif sehingga membutuhkan waktu lebih lama untuk mengumpulkan bukti.",
		Weakness = "Hampir tidak pernah memulai Hunt sebelum Sanity turun di bawah 35%.",
	},
	{
		Id = "Mare",
		Name = "Mare",
		Evidences = { "Freezing", "SpiritBox", "SLSAnomaly" },
		HuntSanityThreshold = 60,
		BaseHuntSpeed = 14.0,
		LOSHuntSpeed = 18.5,
		ActivityRate = 1.25,
		DarknessBonus = true,
		ShyNearPlayers = false,
		SilentSteps = false,
		Description = "Sumber mimpi buruk yang kekuatannya bangkit dalam kegelapan total.",
		Strength = "Gemar mematikan lampu ruangan dan lebih agresif saat ruangan gelap.",
		Weakness = "Menyalakan lampu di ruangan favoritnya menekan peluang Hunt secara signifikan.",
	},
	{
		Id = "Lament",
		Name = "Lament",
		Evidences = { "EMF5", "GhostOrb", "SpiritBox" },
		HuntSanityThreshold = 52,
		BaseHuntSpeed = 13.8,
		LOSHuntSpeed = 16.5,
		ActivityRate = 1.1,
		DarknessBonus = false,
		ShyNearPlayers = false,
		SilentSteps = true,
		Description = "Arwah sunyi yang langkahnya hampir tak terdengar saat memburu mangsa.",
		Strength = "Suara buruannya sangat pelan sehingga sulit dideteksi dari jauh.",
		Weakness = "Kecepatan kejar saat melihat pemain lebih stabil dan tidak melonjak drastis.",
	},
	{
		Id = "Nook",
		Name = "Nook",
		Evidences = { "EMF5", "Freezing", "GhostOrb" },
		HuntSanityThreshold = 55,
		BaseHuntSpeed = 13.5,
		LOSHuntSpeed = 18.5,
		ActivityRate = 1.35,
		DarknessBonus = false,
		ShyNearPlayers = false,
		SilentSteps = false,
		Description = "Entitas pengganggu yang suka memanipulasi benda dan pintu di ruangan penuh perabot.",
		Strength = "Sering memicu interaksi ruangan berturut-turut untuk menguras Sanity.",
		Weakness = "Aktivitas tinggi membuatnya sangat mudah dilacak menggunakan EMF Reader.",
	},
	{
		Id = "Faejkur",
		Name = "Faejkur",
		Evidences = { "EMF5", "Freezing", "GhostWriting" },
		HuntSanityThreshold = 55,
		BaseHuntSpeed = 14.0,
		LOSHuntSpeed = 19.0,
		ActivityRate = 1.2,
		DarknessBonus = false,
		ShyNearPlayers = false,
		SilentSteps = false,
		Description = "Peniru suara licik yang meniru bunyi lingkungan untuk mengecoh penyelidik.",
		Strength = "Memicu suara pintu berderit & gangguan radio untuk memancing pemain mendekat.",
		Weakness = "Meninggalkan tiga bukti fisik yang konsisten (EMF 5, Freezing, Writing).",
	},
} :: { GhostProfile }

GhostConfig.ById = {} :: { [string]: GhostProfile }
for _, g in ipairs(GhostConfig.List) do
	GhostConfig.ById[g.Id] = g
end

function GhostConfig.HasEvidence(ghost: GhostProfile, evidenceId: EvidenceId): boolean
	for _, ev in ipairs(ghost.Evidences) do
		if ev == evidenceId then
			return true
		end
	end
	return false
end

return GhostConfig
