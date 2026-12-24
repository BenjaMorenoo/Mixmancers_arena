-- Trae los modelos ya subidos a Roblox (los .fbx de models/) y los deja listos
-- para usar. Se ejecuta en modo edición, desde la barra de comandos, antes que
-- setup_art. Se puede repetir.

local InsertService = game:GetService("InsertService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

-- Los que usa el juego mientras corre.
local ASSETS = {
	Wand = 124897634813429,
	WizardHat = 104488990802414,
	Cape = 105407416109573,
	IceLance = 87704503553621,
	ArcaneShield = 106168376256083,
	FireTrailGround = 87965218076024,
	FireTrailFlames = 105790705626621,
	IceTrail = 98606920924762,
	SteamCloud = 96626099829215,
	SteamWisps = 96045238333581,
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
	columna_rota = 129464451993666,
	arco_entero = 131179484851907,
	arco_roto = 137980425985090,
	estante_entero = 127568495400067,
	estante_roto = 123491720390859,
	libros_pila = 71847661819411,
	libro_atril = 118408609137841,
	telescopio_entero = 72903224437898,
	telescopio_caido = 105690294802799,
	cristal_chico = 86107225517755,
	cristal_mediano = 98529253033856,
	cristal_grande = 103190337450478,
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
local tip = Instance.new("Attachment")
tip.Name = "Tip"
tip.Position = Vector3.new(-0.058, 1.325, -0.03)
tip.Parent = assets.Wand
assets.ArcaneShield.DoubleSided = true
-- La apariencia importada no carga bien: se usa su textura directamente.
for _, name in { "ArcaneShield", "FireTrailGround", "FireTrailFlames", "IceTrail", "SteamCloud", "SteamWisps" } do
	local part = assets[name]
	local imported = part:FindFirstChildWhichIsA("SurfaceAppearance")
	part.TextureID = imported.ColorMap
	if name ~= "ArcaneShield" then
		part.Color = Color3.new(1, 1, 1)
		part.CastShadow = false
	end
	imported:Destroy()
end
-- Con algo de transparencia, Roblox respeta la de la textura.
assets.ArcaneShield.Transparency = 0.1
-- El yeso no brilla: con plástico la nube parece un globo.
assets.SteamCloud.Material = Enum.Material.Plaster
assets.SteamWisps.Material = Enum.Material.Plaster
-- La nube no tiene fondo: así también tapa vista desde abajo o desde adentro.
assets.SteamCloud.DoubleSided = true

-- Ajuste de cada prenda respecto al punto del avatar en que la pone OutfitService.
assets.WizardHat:SetAttribute("Offset", CFrame.new(0, -0.25, 0))
assets.Cape:SetAttribute("Offset", CFrame.new(0, 0.95, 0))
