--!strict
-- Rastros que dejan los ataques elementales y mezclas entre ellos.
-- Distancias en studs, tiempos en segundos.

export type Element = { DisplayName: string, Icon: string, Color: Color3 }
export type Combo = {
	DisplayName: string,
	Description: string,
	Elements: { string }, -- el orden no importa
	Radius: number,
	Duration: number,
	Color: Color3,
}

local elements: { [string]: Element } = {
	Fire = { DisplayName = "Brasas", Icon = "🔥", Color = Color3.fromRGB(255, 120, 30) },
	Ice = { DisplayName = "Escarcha", Icon = "❄️", Color = Color3.fromRGB(110, 210, 255) },
	-- Todavía no se mezclan con nada: solo dejan su rastro.
	Lightning = { DisplayName = "Electricidad", Icon = "⚡", Color = Color3.fromRGB(235, 255, 80) },
	Wind = { DisplayName = "Viento", Icon = "🌀", Color = Color3.fromRGB(140, 255, 190) },
}

local combos: { [string]: Combo } = {
	Steam = {
		DisplayName = "Vapor",
		Description = "Nube que tapa la visión durante 4 s.",
		Elements = { "Fire", "Ice" },
		Radius = 12,
		Duration = 4,
		Color = Color3.fromRGB(240, 243, 248),
	},
}

return {
	Trail = {
		Radius = 6,
		Duration = 3,
		-- Altura máxima del impacto sobre el piso para dejar rastro.
		MaxDrop = 20,
		-- Un impacto en otro nivel de la arena no toca el rastro.
		MaxHeightDifference = 3,
	},
	Elements = elements,
	Combos = combos,
}
