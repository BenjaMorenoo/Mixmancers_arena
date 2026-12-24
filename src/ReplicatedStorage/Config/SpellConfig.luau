--!strict
-- Valores de cada hechizo. Balancear aquí, sin tocar la lógica.
-- Distancias en studs, tiempos en segundos.

export type Spell = {
	DisplayName: string,
	Damage: number,
	Cooldown: number,
	Range: number,
	Speed: number,
	CastTime: number,
	Color: Color3,
}

local SpellConfig: { [string]: Spell } = {
	Fireball = {
		DisplayName = "Bola de fuego",
		Damage = 20,
		Cooldown = 1.5,
		Range = 120,
		Speed = 90,
		CastTime = 0.2,
		Color = Color3.fromRGB(255, 120, 30),
	},
}

return SpellConfig
