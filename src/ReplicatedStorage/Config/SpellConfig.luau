--!strict
-- Valores de cada hechizo. Balancear aquí, sin tocar la lógica.
-- Distancias en studs, tiempos en segundos.

export type Spell = {
	DisplayName: string,
	ShortName: string, -- para los botones
	Description: string,
	Category: "Attack" | "Defense" | "Mobility", -- acciones que lo aceptan
	Kind: "Projectile" | "Shield" | "Blink",
	Element: string?, -- rastro que deja; ver ComboConfig
	Damage: number,
	Cooldown: number,
	Range: number,
	Speed: number,
	CastTime: number,
	Duration: number?, -- cuánto dura el escudo
	Slow: { Fraction: number, Duration: number }?,
	Color: Color3,
}

local SpellConfig: { [string]: Spell } = {
	Fireball = {
		DisplayName = "Bola de fuego",
		ShortName = "Fuego",
		Description = "20 de daño. Deja brasas.",
		Category = "Attack",
		Kind = "Projectile",
		Element = "Fire",
		Damage = 20,
		Cooldown = 1.5,
		Range = 120,
		Speed = 90,
		CastTime = 0.2,
		Color = Color3.fromRGB(255, 120, 30),
	},
	IceLance = {
		DisplayName = "Lanza de hielo",
		ShortName = "Hielo",
		Description = "10 de daño. Ralentiza y deja escarcha.",
		Category = "Attack",
		Kind = "Projectile",
		Element = "Ice",
		Damage = 10,
		Cooldown = 5,
		Range = 100,
		Speed = 70,
		CastTime = 0.2,
		Slow = { Fraction = 0.4, Duration = 2 },
		Color = Color3.fromRGB(110, 210, 255),
	},
	-- El escudo y el destello actúan al instante: sirven para reaccionar.
	ArcaneShield = {
		DisplayName = "Escudo arcano",
		ShortName = "Escudo",
		Description = "Anula el próximo hechizo durante 1 s.",
		Category = "Defense",
		Kind = "Shield",
		Damage = 0,
		Cooldown = 8,
		Range = 0,
		Speed = 0,
		CastTime = 0,
		Duration = 1,
		Color = Color3.fromRGB(255, 200, 50),
	},
	Blink = {
		DisplayName = "Destello",
		ShortName = "Destello",
		Description = "Te teletransporta 20 studs.",
		Category = "Mobility",
		Kind = "Blink",
		Damage = 0,
		Cooldown = 6,
		Range = 20,
		Speed = 0,
		CastTime = 0,
		Color = Color3.fromRGB(165, 90, 255),
	},
}

return SpellConfig
