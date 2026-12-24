-- Trae los modelos ya subidos a Roblox (los .fbx de models/) y los deja listos
-- para usar. Se ejecuta en modo edición, desde la barra de comandos, antes que
-- setup_art. Se puede repetir.

local InsertService = game:GetService("InsertService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

-- Los que usa el juego mientras corre.
local ASSETS = {
	Wand = 124897634813429,
	WizardHat = 87803788735051,
	Cape = 105407416109573,
	IceLance = 87704503553621,
	ArcaneShield = 106168376256083,
	FireTrailGround = 87965218076024,
	FireTrailFlames = 105790705626621,
	IceTrail = 98606920924762,
	SteamCloud = 96626099829215,
	SteamWisps = 96045238333581,
	-- Hechizos de la tienda
	Lightning = 80158845600667,
	LightningTrail = 135664811607501,
	Gust = 126075987109208,
	GustTrail = 130600258340684,
	StoneWall = 128468021966688,
	StoneWallCracked = 105450776256193,
	AstralLeap = 114411217167986,
	-- Teletransporte del destello: donde estaba y donde llega
	BlinkOut = 97391922105708,
	BlinkIn = 115298464703113,
	-- Cosméticos de la tienda; ver CosmeticConfig
	WandMoon = 113111042790556,
	WandEmber = 118145715940779,
	WandRoot = 73178223553954,
	WandAstrolabe = 74814336798659,
	HatForest = 112500085494396,
	HatAstral = 99809295631777,
	CapeForest = 91183024233285,
	CapeAstral = 108892463880298,
}
-- Las piezas con que setup_art arma la arena y el lobby.
local ARENA_PIECES = {
	muro_8 = 125706417876780,
	muro_16 = 110909022142918,
	piso_8 = 112888168280502,
	piso_16 = 113136116466712,
	escalera_8 = 105983390375908,
	escalera_16 = 120180577195523,
	columna_entera = 113620302200730,
	columna_rota = 117139412978696,
	arco_entero = 131179484851907,
	arco_roto = 125320157503941,
	estante_entero = 127568495400067,
	estante_roto = 116074079295602,
	libros_pila = 71847661819411,
	libro_atril = 118408609137841,
	telescopio_entero = 72903224437898,
	telescopio_caido = 105690294802799,
	cristal_chico = 86107225517755,
	cristal_mediano = 98529253033856,
	cristal_grande = 103190337450478,
	isla_chica = 127218891492525,
	isla_mediana = 114847279371905,
	isla_grande = 97132862218013,
	circulo_aparicion = 140665968362164,
	pizarra = 135367383498513,
	muneco_practica = 96902504174437,
	farol = 112536954666353,
	estandarte = 107526791688018,
	alfombra = 92267002889627,
	mesa_alquimia = 133339279342930,
	caldero = 87396845422518,
	planetario = 76216296274501,
	hongos = 73900917539751,
	enredadera = 88688289835351,
	ventanal = 128651177463218,
	planeta = 98545941806846,
	maniqui = 100178638096952,
	puesto_tienda = 79708001019932,
	tejado = 74099730121662,
	isla_lobby = 73431355013686,
}

local function import(parent, folderName, list)
	local old = parent:FindFirstChild(folderName)
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = folderName
	for name, id in list do
		local container = InsertService:LoadAsset(id)
		local part = container:FindFirstChildWhichIsA("MeshPart", true)
		part.Name = name
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		-- Llegan con el frente en +Z: el pivote guarda el origen y lo corrige.
		part.PivotOffset = CFrame.new(part.PivotOffset.Position) * CFrame.Angles(0, math.pi, 0)
		part.CFrame = CFrame.identity
		part.Material = Enum.Material.SmoothPlastic
		part.Parent = folder
		container:Destroy()
	end
	folder.Parent = parent
	return folder
end

local assets = import(ReplicatedStorage, "Assets", ASSETS)
import(ServerStorage, "ArenaPieces", ARENA_PIECES)

-- Punta de la varita, de donde salen los hechizos a la vista.
for name, position in {
	Wand = Vector3.new(-0.058, 1.325, -0.03),
	WandMoon = Vector3.new(0, 1.325, -0.051),
	WandEmber = Vector3.new(0.002, 1.325, 0.029),
	WandRoot = Vector3.new(0.01, 1.325, 0.072),
	WandAstrolabe = Vector3.new(-0.014, 1.315, 0.009),
} do
	local tip = Instance.new("Attachment")
	tip.Name = "Tip"
	tip.Position = position
	tip.Parent = assets[name]
end
assets.ArcaneShield.DoubleSided = true
-- La apariencia importada no carga bien: se usa su textura directamente.
for _, part in assets:GetChildren() do
	local imported = part:FindFirstChildWhichIsA("SurfaceAppearance")
	if imported then
		part.TextureID = imported.ColorMap
		imported:Destroy()
	end
end
for _, name in {
	"FireTrailGround",
	"FireTrailFlames",
	"IceTrail",
	"SteamCloud",
	"SteamWisps",
	"Lightning",
	"LightningTrail",
	"Gust",
	"GustTrail",
	"AstralLeap",
	"BlinkOut",
	"BlinkIn",
	"StoneWall",
	"StoneWallCracked",
} do
	assets[name].Color = Color3.new(1, 1, 1)
	assets[name].CastShadow = string.find(name, "StoneWall") ~= nil
end
-- Con algo de transparencia, Roblox respeta la de la textura.
assets.ArcaneShield.Transparency = 0.1
-- El yeso no brilla: con plástico la nube parece un globo.
assets.SteamCloud.Material = Enum.Material.Plaster
assets.SteamWisps.Material = Enum.Material.Plaster
-- La nube no tiene fondo: así también tapa vista desde abajo o desde adentro.
assets.SteamCloud.DoubleSided = true

-- Ajuste de cada prenda respecto al punto del avatar en que la pone Cosmetics.dress.
-- Los sombreros van algo arriba y adelante, para que el pelo no los atraviese.
for _, name in { "WizardHat", "HatForest", "HatAstral" } do
	assets[name]:SetAttribute("Offset", CFrame.new(0, -0.05, -0.12))
end
for _, name in { "Cape", "CapeForest", "CapeAstral" } do
	assets[name]:SetAttribute("Offset", CFrame.new(0, 0.95, 0))
end
