--!strict
-- Single shared palette: dark olive, steel gray, warning amber, signal red + neutrals. Models use ONLY these.
local P = {
	Color = {
		Olive = Color3.fromRGB(75, 83, 32),
		DarkOlive = Color3.fromRGB(45, 52, 30),
		Khaki = Color3.fromRGB(150, 138, 100),
		Steel = Color3.fromRGB(96, 104, 110),
		DarkSteel = Color3.fromRGB(50, 55, 60),
		Concrete = Color3.fromRGB(128, 128, 122),
		Asphalt = Color3.fromRGB(38, 40, 42),
		Wood = Color3.fromRGB(110, 80, 52),
		Rust = Color3.fromRGB(122, 64, 38),
		Amber = Color3.fromRGB(235, 160, 30),
		Red = Color3.fromRGB(190, 38, 38),
		White = Color3.fromRGB(220, 220, 215),
		Black = Color3.fromRGB(18, 18, 20),
		Grass = Color3.fromRGB(70, 92, 48),
		Dirt = Color3.fromRGB(96, 78, 56),
		Skin = Color3.fromRGB(150, 138, 120),
		Glow = Color3.fromRGB(90, 200, 220), -- Choir veins accent
		Snow = Color3.fromRGB(226, 232, 238), -- Frostbite
		Ice = Color3.fromRGB(175, 215, 240),
		Bone = Color3.fromRGB(205, 196, 170),
		CivBlue = Color3.fromRGB(58, 84, 120), -- civilian car factory colours (E5)
		CivCream = Color3.fromRGB(196, 186, 160),
		Quarry = Color3.fromRGB(146, 128, 104), -- Ashfall Quarry dust (E15)
		Gravel = Color3.fromRGB(112, 108, 98), -- Military Bunker yard (E21)
		Ash = Color3.fromRGB(88, 86, 72), -- Nuclear Wasteland (E21)
		Toxic = Color3.fromRGB(150, 230, 60),
	},
	Mat = {
		Metal = Enum.Material.Metal,
		Concrete = Enum.Material.Concrete,
		Wood = Enum.Material.Wood,
		Fabric = Enum.Material.Fabric,
		Plastic = Enum.Material.SmoothPlastic,
		Asphalt = Enum.Material.Asphalt,
		Grass = Enum.Material.Grass,
		Rock = Enum.Material.Slate,
		Neon = Enum.Material.Neon,
		Brick = Enum.Material.Brick,
		Snow = Enum.Material.Snow,
		Ice = Enum.Material.Ice,
		Slate = Enum.Material.Slate,
		Quarry = Enum.Material.Ground,
		Gravel = Enum.Material.Pebble,
		Ash = Enum.Material.Ground,
	},
}
return P
