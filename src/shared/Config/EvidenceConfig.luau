--!strict
-- All 7 authentic evidence types from Blair

export type EvidenceId =
	"EMF5"
	| "Freezing"
	| "Ultraviolet"
	| "GhostWriting"
	| "SpiritBox"
	| "GhostOrb"
	| "SLSAnomaly"

export type EvidenceInfo = {
	Id: EvidenceId,
	Name: string,
	ShortName: string,
	ToolHint: string,
	Description: string,
}

local EvidenceConfig = {}

EvidenceConfig.Order = {
	"EMF5",
	"Freezing",
	"Ultraviolet",
	"GhostWriting",
	"SpiritBox",
	"GhostOrb",
	"SLSAnomaly",
} :: { EvidenceId }

EvidenceConfig.ById = {
	EMF5 = {
		Id = "EMF5",
		Name = "EMF Level 5",
		ShortName = "EMF 5",
		ToolHint = "EMF Reader",
		Description = "Lonjakan radiasi elektromagnetik maksimum (Level 5 merah) di sekitar interaksi hantu.",
	},
	Freezing = {
		Id = "Freezing",
		Name = "Freezing Temperatures",
		ShortName = "Freezing",
		ToolHint = "Thermometer",
		Description = "Suhu ruangan favorit hantu turun drastis hingga 0.0°C atau di bawah titik beku.",
	},
	Ultraviolet = {
		Id = "Ultraviolet",
		Name = "Ultraviolet",
		ShortName = "UV Prints",
		ToolHint = "UV Light",
		Description = "Jejak tangan bercahaya hijau/ungu pada pintu atau saklar saat disinari lampu UV.",
	},
	GhostWriting = {
		Id = "GhostWriting",
		Name = "Ghost Writing",
		ShortName = "Writing",
		ToolHint = "Ghost Writing Book",
		Description = "Tulisan atau coretan misterius yang muncul di dalam buku yang diletakkan di ruang hantu.",
	},
	SpiritBox = {
		Id = "SpiritBox",
		Name = "Spirit Box",
		ShortName = "Spirit Box",
		ToolHint = "Spirit Box",
		Description = "Respons suara/pesan radio saat bertanya di ruangan gelap dekat entitas.",
	},
	GhostOrb = {
		Id = "GhostOrb",
		Name = "Ghost Orbs",
		ShortName = "Ghost Orb",
		ToolHint = "Video Camera",
		Description = "Bola cahaya kecil melayang yang hanya terlihat melalui mode Night Vision Video Camera.",
	},
	SLSAnomaly = {
		Id = "SLSAnomaly",
		Name = "SLS Anomaly",
		ShortName = "SLS",
		ToolHint = "SLS Camera",
		Description = "Siluet figur anomali hijau-merah yang tertangkap pemindai grid SLS Camera.",
	},
} :: { [EvidenceId]: EvidenceInfo }

return EvidenceConfig
