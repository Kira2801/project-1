--!strict
-- All 9 Investigation Tools available from the Investigation Van

export type EquipmentInfo = {
	Id: string,
	Name: string,
	SlotOrder: number,
	Color: Color3,
	AccentColor: Color3,
	Description: string,
	UsageHint: string,
	Consumable: boolean?,
	Placeable: boolean?,
}

local EquipmentConfig = {}

EquipmentConfig.List = {
	{
		Id = "Flashlight",
		Name = "Flashlight",
		SlotOrder = 1,
		Color = Color3.fromRGB(48, 52, 58),
		AccentColor = Color3.fromRGB(255, 240, 200),
		Description = "Senter LED utama untuk menerangi lorong gelap rumah.",
		UsageHint = "Klik Kiri / F untuk menyalakan/mematikan senter",
	},
	{
		Id = "EMFReader",
		Name = "EMF Reader",
		SlotOrder = 2,
		Color = Color3.fromRGB(58, 62, 68),
		AccentColor = Color3.fromRGB(70, 235, 110),
		Description = "Mendeteksi aktivitas elektromagnetik Level 1–5 di dekat interaksi hantu.",
		UsageHint = "Pegang di ruangan berhantu; pantau bar LED hingga Level 5",
	},
	{
		Id = "Thermometer",
		Name = "Thermometer",
		SlotOrder = 3,
		Color = Color3.fromRGB(215, 218, 224),
		AccentColor = Color3.fromRGB(95, 205, 255),
		Description = "Mengukur suhu ruangan (°C) untuk melacak Ruang Favorit & Freezing Temp.",
		UsageHint = "Amati suhu di HUD; ≤ 0.0°C menandakan bukti Freezing",
	},
	{
		Id = "SpiritBox",
		Name = "Spirit Box",
		SlotOrder = 4,
		Color = Color3.fromRGB(36, 40, 46),
		AccentColor = Color3.fromRGB(255, 165, 65),
		Description = "Radio pemindai frekuensi untuk berkomunikasi dengan entitas di ruangan gelap.",
		UsageHint = "Matikan lampu ruang hantu lalu Klik Kiri untuk bertanya",
	},
	{
		Id = "UVLight",
		Name = "UV Light",
		SlotOrder = 5,
		Color = Color3.fromRGB(44, 38, 62),
		AccentColor = Color3.fromRGB(168, 92, 255),
		Description = "Senter sinar ultraviolet yang menampakkan jejak tangan hantu di pintu/dinding.",
		UsageHint = "Arahkan sinar UV ke pintu/saklar yang baru disentuh hantu",
	},
	{
		Id = "GhostBook",
		Name = "Ghost Writing Book",
		SlotOrder = 6,
		Color = Color3.fromRGB(122, 52, 42),
		AccentColor = Color3.fromRGB(235, 220, 185),
		Description = "Buku tulis kosong yang diletakkan di ruang hantu untuk memancing tulisan gaib.",
		UsageHint = "Klik Kiri di ruang favorit hantu untuk meletakkan buku",
		Placeable = true,
	},
	{
		Id = "VideoCamera",
		Name = "Video Camera",
		SlotOrder = 7,
		Color = Color3.fromRGB(42, 46, 52),
		AccentColor = Color3.fromRGB(115, 255, 165),
		Description = "Kamera mode Night Vision untuk melihat Ghost Orbs yang tak kasat mata.",
		UsageHint = "Pegang & klik untuk aktifkan Night Vision guna mencari Ghost Orb",
	},
	{
		Id = "SLSCamera",
		Name = "SLS Camera",
		SlotOrder = 8,
		Color = Color3.fromRGB(52, 56, 62),
		AccentColor = Color3.fromRGB(255, 72, 72),
		Description = "Pemindai grid inframerah untuk menangkap siluet anomali SLS.",
		UsageHint = "Arahkan di ruang favorit hantu untuk memindai siluet SLS",
	},
	{
		Id = "SanitySoda",
		Name = "Sanity Soda",
		SlotOrder = 9,
		Color = Color3.fromRGB(45, 155, 215),
		AccentColor = Color3.fromRGB(170, 235, 255),
		Description = "Minuman penenang yang memulihkan +35% Sanity secara instan.",
		UsageHint = "Klik Kiri untuk meminum & memulihkan Sanity (+35%)",
		Consumable = true,
	},
} :: { EquipmentInfo }

EquipmentConfig.ById = {} :: { [string]: EquipmentInfo }
for _, eq in ipairs(EquipmentConfig.List) do
	EquipmentConfig.ById[eq.Id] = eq
end

return EquipmentConfig
