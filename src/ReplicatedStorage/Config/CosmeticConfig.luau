--!strict
-- Cosméticos y conjuntos de la tienda. Solo cambian la apariencia.

export type Slot = "Wand" | "Hat" | "Cape" | "SpellColor" | "WalkTrail" | "KillEffect"
-- Los totales de DataService que sirven para un logro.
export type Stat = "TotalKills" | "Wins" | "Discoveries"
export type Cosmetic = {
	DisplayName: string,
	Description: string,
	Slot: Slot,
	-- Con logro, se gana jugando y nunca se vende.
	Goal: { Stat: Stat, Amount: number }?,
	Asset: string?, -- modelo en ReplicatedStorage.Assets
	Color: Color3?, -- tono de la estela del hechizo
}
export type Set = { DisplayName: string, Description: string, Pieces: { string } }

-- Número (ID) del pass de cada artículo en Roblox. Es el único lugar donde van.
-- Con 0, el artículo aparece como "Muy pronto" y no se puede comprar.
local passIds: { [string]: number } = {
	SetForest = 0,
	SetAstral = 0,
	WandMoon = 0,
	WandRoot = 0,
	WandAstrolabe = 0,
	HatForest = 0,
	HatAstral = 0,
	CapeForest = 0,
	CapeAstral = 0,
	ColorRuby = 0,
	ColorSapphire = 0,
	TrailFireflies = 0,
	TrailStardust = 0,
	KillConstellation = 0,
	KillPapers = 0,
}

-- En Robux. El precio que se cobra es el del pass: si cambia allá, la tienda
-- muestra ese. Estos valen mientras no se pueda consultar.
local prices: { [string]: number } = {
	Set = 299,
	Wand = 99,
	Hat = 99,
	Cape = 99,
	SpellColor = 49,
	WalkTrail = 79,
	KillEffect = 149,
}

local cosmetics: { [string]: Cosmetic } = {
	WandMoon = {
		DisplayName = "Varita lunar",
		Description = "Un cristal violeta entre los cuernos de una luna.",
		Slot = "Wand",
		Asset = "WandMoon",
	},
	WandRoot = {
		DisplayName = "Varita de raíz",
		Description = "Todavía le salen hojas.",
		Slot = "Wand",
		Asset = "WandRoot",
	},
	WandAstrolabe = {
		DisplayName = "Varita astrolabio",
		Description = "Anillos de bronce que miden las estrellas.",
		Slot = "Wand",
		Asset = "WandAstrolabe",
	},
	WandEmber = {
		DisplayName = "Varita de brasa",
		Description = "Para quien ya ganó muchos duelos.",
		Slot = "Wand",
		Asset = "WandEmber",
		Goal = { Stat = "TotalKills", Amount = 50 },
	},
	HatForest = {
		DisplayName = "Sombrero del bosque",
		Description = "Con hongos en el ala.",
		Slot = "Hat",
		Asset = "HatForest",
	},
	HatAstral = {
		DisplayName = "Sombrero astral",
		Description = "Lunas y estrellas bordadas en oro.",
		Slot = "Hat",
		Asset = "HatAstral",
	},
	CapeForest = {
		DisplayName = "Capa del bosque",
		Description = "Hojas verdes que terminan en otoño.",
		Slot = "Cape",
		Asset = "CapeForest",
	},
	CapeAstral = {
		DisplayName = "Capa astral",
		Description = "Un trozo de cielo nocturno.",
		Slot = "Cape",
		Asset = "CapeAstral",
	},
	-- Lejos de los colores de SpellConfig, para no parecer otro hechizo.
	ColorRuby = {
		DisplayName = "Estela rubí",
		Description = "Tiñe la estela de tus hechizos. El núcleo no cambia.",
		Slot = "SpellColor",
		Color = Color3.fromRGB(235, 0, 70),
	},
	ColorSapphire = {
		DisplayName = "Estela zafiro",
		Description = "Tiñe la estela de tus hechizos. El núcleo no cambia.",
		Slot = "SpellColor",
		Color = Color3.fromRGB(35, 60, 255),
	},
	ColorEmerald = {
		DisplayName = "Estela esmeralda",
		Description = "Tiñe la estela de tus hechizos. El núcleo no cambia.",
		Slot = "SpellColor",
		Color = Color3.fromRGB(0, 170, 45),
		Goal = { Stat = "Wins", Amount = 5 },
	},
	TrailFireflies = {
		DisplayName = "Luciérnagas",
		Description = "Suben despacio desde tus pasos.",
		Slot = "WalkTrail",
	},
	TrailStardust = {
		DisplayName = "Polvo de estrellas",
		Description = "Destellos azules y dorados al caminar.",
		Slot = "WalkTrail",
	},
	TrailChalk = {
		DisplayName = "Polvo de tiza",
		Description = "Recuerdo de las clases de la academia.",
		Slot = "WalkTrail",
		Goal = { Stat = "Discoveries", Amount = 1 },
	},
	KillConstellation = {
		DisplayName = "Constelación",
		Description = "El rival vencido queda dibujado en las estrellas.",
		Slot = "KillEffect",
	},
	KillPapers = {
		DisplayName = "Expediente volando",
		Description = "Los papeles de su expulsión salen por el aire.",
		Slot = "KillEffect",
	},
}

local sets: { [string]: Set } = {
	SetForest = {
		DisplayName = "Conjunto del bosque",
		Description = "Varita de raíz, sombrero, capa y luciérnagas.",
		Pieces = { "WandRoot", "HatForest", "CapeForest", "TrailFireflies" },
	},
	SetAstral = {
		DisplayName = "Conjunto astral",
		Description = "Varita lunar, sombrero, capa y polvo de estrellas.",
		Pieces = { "WandMoon", "HatAstral", "CapeAstral", "TrailStardust" },
	},
}

return {
	PassIds = passIds,
	Prices = prices,
	Cosmetics = cosmetics,
	Sets = sets,
	-- En el orden en que se muestran.
	Slots = { "Wand", "Hat", "Cape", "SpellColor", "WalkTrail", "KillEffect" } :: { Slot },
}
