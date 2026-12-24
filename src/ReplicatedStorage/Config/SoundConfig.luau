--!strict
-- Sonido de cada hechizo. Para cambiar uno, poner en Choice el número de la
-- opción. Todos son gratis, de Pro Sound Effects en la Creator Store:
-- https://create.roblox.com/store/asset/<número>

export type Sound = {
	Options: { number },
	Choice: number,
	Volume: number,
	PlaybackSpeed: number, -- menos de 1 suena más grave y largo
}

local SoundConfig: { [string]: Sound } = {
	-- Fogonazo grave
	Fireball = {
		Options = { 9114446277, 9114444052, 9114446852 },
		Choice = 2,
		Volume = 0.8,
		PlaybackSpeed = 0.75,
	},
	-- Vidrio agudo
	IceLance = {
		Options = { 9114590297, 9114591515, 9114618930 },
		Choice = 1,
		Volume = 0.6,
		PlaybackSpeed = 1.4,
	},
	-- Campana corta
	ArcaneShield = {
		Options = { 9116394545, 9116224192, 9116394876 },
		Choice = 1,
		Volume = 0.8,
		PlaybackSpeed = 1,
	},
	-- Succión, al salir
	Blink = {
		Options = { 9125648149, 9125647922, 9125647528 },
		Choice = 2,
		Volume = 0.6,
		PlaybackSpeed = 1.2,
	},
	-- Chasquido, al llegar
	BlinkArrive = {
		Options = { 9113612424, 9113612888, 9113613885 },
		Choice = 1,
		Volume = 0.8,
		PlaybackSpeed = 1,
	},
	-- Siseo largo
	Steam = {
		Options = { 9113079144, 9113073932, 9113073910 },
		Choice = 1,
		Volume = 0.8,
		PlaybackSpeed = 0.9,
	},
}

return SoundConfig
