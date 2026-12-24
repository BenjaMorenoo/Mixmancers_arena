--!strict
-- Sonido de cada hechizo. Para cambiar uno, poner en Choice el número de la
-- opción. Todos son gratis, de Pro Sound Effects y APM Music en la Creator Store:
-- https://create.roblox.com/store/asset/<número>

export type Sound = {
	Options: { number },
	Choice: number,
	Volume: number,
	PlaybackSpeed: number, -- menos de 1 suena más grave y largo
	-- Segundos de silencio al principio del archivo, que se saltan para que suene
	-- justo al ocurrir. Vale para la opción elegida: al cambiarla, volver a medirlo.
	Start: number?,
	Local: boolean?, -- suena igual en todas partes, solo para este jugador
}

local SoundConfig: { [string]: Sound } = {
	-- Fogonazo grave
	Fireball = {
		Options = { 9114446277, 9114444052, 9114446852 },
		Choice = 2,
		Volume = 0.8,
		PlaybackSpeed = 0.75,
		Start = 0.22,
	},
	-- Vidrio agudo
	IceLance = {
		Options = { 9114590297, 9114591515, 9114618930 },
		Choice = 1,
		Volume = 0.6,
		PlaybackSpeed = 1.4,
		Start = 0.77,
	},
	-- Campana corta
	ArcaneShield = {
		Options = { 9116394545, 9116224192, 9116394876 },
		Choice = 2, -- la 1 casi no se oye
		Volume = 0.5,
		PlaybackSpeed = 1,
	},
	-- Succión, al salir
	Blink = {
		Options = { 9125648149, 9125647922, 9125647528 },
		Choice = 2,
		Volume = 0.6,
		PlaybackSpeed = 1.2,
		Start = 0.1,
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
		Start = 0.33,
	},
	-- Rocas, al levantarse y al romperse
	StoneWall = {
		Options = { 9118588165, 9118587494, 9119037874 },
		Choice = 1,
		Volume = 0.9,
		PlaybackSpeed = 0.8,
		Start = 0.07,
	},
	-- Zumbido mágico
	AstralLeap = {
		Options = { 9116411491, 9116411556, 9114335861 },
		Choice = 1,
		Volume = 0.7,
		PlaybackSpeed = 1.2,
		Start = 0.8,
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
		Start = 1,
	},

	-- Avisos: solo los oye el jugador.
	-- Chasquido seco, al acertar
	Hit = {
		Options = { 9113613885, 9113612424 },
		Choice = 1,
		Volume = 1.2,
		PlaybackSpeed = 1.5,
		Start = 0.02,
		Local = true,
	},
	-- Golpe sordo, al recibir daño
	Hurt = {
		Options = { 9113480917, 9113480915 },
		Choice = 1,
		Volume = 0.8,
		PlaybackSpeed = 0.9,
		Start = 0.11,
		Local = true,
	},
	-- El mismo golpe, más grave, al caer
	Death = {
		Options = { 9113480915, 9113480917 },
		Choice = 1,
		Volume = 1,
		PlaybackSpeed = 0.6,
		Start = 0.07,
		Local = true,
	},
	-- Campana, al vencer; sube de tono si son varias seguidas
	Kill = {
		Options = { 9116224192 },
		Choice = 1,
		Volume = 0.6,
		PlaybackSpeed = 1.5,
		Local = true,
	},
	-- Campanita, al ganar monedas
	Coin = {
		Options = { 9116224192 },
		Choice = 1,
		Volume = 0.2,
		PlaybackSpeed = 2.4,
		Local = true,
	},
	-- Campanita, cuando vuelve un hechizo de recarga larga
	Ready = {
		Options = { 9116224192 },
		Choice = 1,
		Volume = 0.12,
		PlaybackSpeed = 2,
		Local = true,
	},
	-- Campana de la cuenta regresiva y de los últimos segundos
	Countdown = {
		Options = { 9116224192 },
		Choice = 1,
		Volume = 0.4,
		PlaybackSpeed = 1,
		Local = true,
	},
	-- Botones de los menús
	Click = {
		Options = { 9113612424, 9113613885 },
		Choice = 1,
		Volume = 1,
		PlaybackSpeed = 1.6,
		Start = 0.02,
		Local = true,
	},
	-- Fanfarria corta, al ganar la ronda
	Victory = {
		Options = { 1844257717, 9039636793 },
		Choice = 1,
		Volume = 0.6,
		PlaybackSpeed = 1,
		Start = 0.12,
		Local = true,
	},
}

return SoundConfig
