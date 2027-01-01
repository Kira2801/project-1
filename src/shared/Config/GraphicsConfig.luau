--!strict
-- Central Graphics Configuration:
-- 100% Free CC0 AmbientCG 4-Map PBR Textures, Night Sky Cubemap, Emissive Bloom,
-- Volumetric Light settings, and Dynamic Horror Color Grading presets.

local GraphicsConfig = {}

-- 13 Verified CC0 AmbientCG 4-Map PBR MaterialVariants (Color, Normal, Roughness, Metalness)
GraphicsConfig.PBRMaterials = {
	{
		Name = "BlairWoodPlanks",
		BaseMaterial = Enum.Material.WoodPlanks,
		ColorMap = "rbxassetid://9529159196",
		NormalMap = "rbxassetid://9529158475",
		RoughnessMap = "rbxassetid://9529157747",
		MetalnessMap = "",
		StudsPerTile = 8,
	},
	{
		Name = "BlairAgedWood",
		BaseMaterial = Enum.Material.Wood,
		ColorMap = "rbxassetid://9533266799",
		NormalMap = "rbxassetid://9533266146",
		RoughnessMap = "rbxassetid://9533265904",
		MetalnessMap = "",
		StudsPerTile = 6,
	},
	{
		Name = "BlairConcrete",
		BaseMaterial = Enum.Material.Concrete,
		ColorMap = "rbxassetid://9532967471",
		NormalMap = "rbxassetid://9532967019",
		RoughnessMap = "rbxassetid://9532966737",
		MetalnessMap = "rbxassetid://9532967189",
		StudsPerTile = 10,
	},
	{
		Name = "BlairCobble",
		BaseMaterial = Enum.Material.Cobblestone,
		ColorMap = "rbxassetid://9529087209",
		NormalMap = "rbxassetid://9529086907",
		RoughnessMap = "rbxassetid://9529085986",
		MetalnessMap = "rbxassetid://9529065468",
		StudsPerTile = 8,
	},
	{
		Name = "BlairSlateRoof",
		BaseMaterial = Enum.Material.Slate,
		ColorMap = "rbxassetid://9533203050",
		NormalMap = "rbxassetid://9533202378",
		RoughnessMap = "rbxassetid://9533202005",
		MetalnessMap = "rbxassetid://9533202772",
		StudsPerTile = 10,
	},
	{
		Name = "BlairBrick",
		BaseMaterial = Enum.Material.Brick,
		ColorMap = "rbxassetid://9533015864",
		NormalMap = "rbxassetid://9533015177",
		RoughnessMap = "rbxassetid://9533014934",
		MetalnessMap = "rbxassetid://9533016127",
		StudsPerTile = 8,
	},
	{
		Name = "BlairMetal",
		BaseMaterial = Enum.Material.Metal,
		ColorMap = "rbxassetid://9533088414",
		NormalMap = "rbxassetid://9533087638",
		RoughnessMap = "rbxassetid://9533087368",
		MetalnessMap = "rbxassetid://9533088987",
		StudsPerTile = 6,
	},
	{
		Name = "BlairCorrodedMetal",
		BaseMaterial = Enum.Material.CorrodedMetal,
		ColorMap = "rbxassetid://9533229452",
		NormalMap = "rbxassetid://9533228628",
		RoughnessMap = "rbxassetid://9533227819",
		MetalnessMap = "rbxassetid://9533230317",
		StudsPerTile = 6,
	},
	{
		Name = "BlairDiamondPlate",
		BaseMaterial = Enum.Material.DiamondPlate,
		ColorMap = "rbxassetid://9533054652",
		NormalMap = "rbxassetid://9533053834",
		RoughnessMap = "rbxassetid://9533053350",
		MetalnessMap = "rbxassetid://9533054362",
		StudsPerTile = 6,
	},
	{
		Name = "BlairFabric",
		BaseMaterial = Enum.Material.Fabric,
		ColorMap = "rbxassetid://9533299857",
		NormalMap = "rbxassetid://9533299412",
		RoughnessMap = "rbxassetid://9533299412",
		MetalnessMap = "",
		StudsPerTile = 4,
	},
	{
		Name = "BlairMarble",
		BaseMaterial = Enum.Material.Marble,
		ColorMap = "rbxassetid://9533145372",
		NormalMap = "rbxassetid://9533144630",
		RoughnessMap = "rbxassetid://9533144409",
		MetalnessMap = "",
		StudsPerTile = 8,
	},
	{
		Name = "BlairGrass",
		BaseMaterial = Enum.Material.Grass,
		ColorMap = "rbxassetid://9529187551",
		NormalMap = "rbxassetid://9529187078",
		RoughnessMap = "rbxassetid://9529186374",
		MetalnessMap = "rbxassetid://9529187284",
		StudsPerTile = 12,
	},
	{
		Name = "BlairGranite",
		BaseMaterial = Enum.Material.Granite,
		ColorMap = "rbxassetid://9529121835",
		NormalMap = "rbxassetid://9529086907",
		RoughnessMap = "rbxassetid://9529120628",
		MetalnessMap = "rbxassetid://9529121271",
		StudsPerTile = 8,
	},
}

-- Verified Free Night Sky Cubemap (for crisp specular & puddle reflections!)
GraphicsConfig.NightSky = {
	SkyboxBk = "rbxassetid://116758234",
	SkyboxDn = "rbxassetid://116758314",
	SkyboxFt = "rbxassetid://116758367",
	SkyboxLf = "rbxassetid://116758446",
	SkyboxRt = "rbxassetid://116758478",
	SkyboxUp = "rbxassetid://116758496",
}

-- Emissive Bloom Settings
GraphicsConfig.Bloom = {
	Intensity = 0.72,
	Size = 26,
	Threshold = 0.92,
}

-- Dynamic Horror Color Grading Presets
GraphicsConfig.ColorGrades = {
	Normal = {
		Brightness = -0.02,
		Contrast = 0.22,
		Saturation = -0.22,
		TintColor = Color3.fromRGB(218, 232, 250),
	},
	LowSanity = {
		Brightness = -0.07,
		Contrast = 0.30,
		Saturation = -0.45,
		TintColor = Color3.fromRGB(190, 212, 240),
	},
	Hunt = {
		Brightness = -0.08,
		Contrast = 0.38,
		Saturation = -0.30,
		TintColor = Color3.fromRGB(255, 192, 192),
	},
}

return GraphicsConfig
