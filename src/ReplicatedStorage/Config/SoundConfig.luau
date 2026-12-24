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
	-- Chispazo
	Lightning = {
		Options = { 9114277757, 9114277402, 9114277338 },
		Choice = 1,
		Volume = 0.7,
		PlaybackSpeed = 1.2,
	},
	-- Soplo
	Gust = {
		Options = { 9120718279, 9120710327, 9120716440 },
		Choice = 1,
		Volume = 0.9,
		PlaybackSpeed = 1,
	},
	-- Rocas, al levantarse y al romperse
	StoneWall = {
		Options = { 9118588165, 9118587494, 9119037874 },
		Choice = 1,
		Volume = 0.9,
		PlaybackSpeed = 0.8,
	},
	-- Zumbido mágico
	AstralLeap = {
		Options = { 9116411491, 9116411556, 9114335861 },
		Choice = 1,
		Volume = 0.7,
		PlaybackSpeed = 1.2,
	},
	-- Campana, al descubrir una mezcla
	Discovery = {
		Options = { 9116224192, 9116394876, 9116394545 },
		Choice = 1,
		Volume = 0.8,
		PlaybackSpeed = 1.3,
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
