-- Viste la arena y el lobby con los modelos y pone la noche. Se ejecuta en modo
-- edición, desde la barra de comandos, después de setup_place y setup_models. Se
-- puede repetir.
--
-- Los bloques de setup_place siguen ahí, invisibles: son los que chocan y frenan
-- hechizos. Los modelos van encima, sin colisión, a la medida de cada bloque.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ServerStorage = game:GetService("ServerStorage")

local pieces = ServerStorage.ArenaPieces
local V = Vector3.new
local STONE = Color3.fromRGB(74, 68, 98)
local CRYSTAL_COLORS = {
	Color3.fromRGB(120, 215, 255),
	Color3.fromRGB(190, 120, 255),
	Color3.fromRGB(255, 130, 220),
}
local art -- carpeta donde van las piezas de la zona en curso

----------------------------------------------------------------------
-- Piezas
----------------------------------------------------------------------

-- Ajusta una pieza a esa caja.
local function place(name, size, cframe)
	local piece = pieces[name]:Clone()
	piece.Size = size
	piece.CFrame = cframe
	piece.Parent = art
	return piece
end

-- Con su base en `cframe`, a la escala dada.
local function stand(name, cframe, scale)
	local piece = pieces[name]:Clone()
	local pivot = piece.PivotOffset
	piece.Size *= scale
	piece.PivotOffset = pivot.Rotation + pivot.Position * scale
	piece:PivotTo(cframe)
	piece.Parent = art
	return piece
end

-- Adorno sin sombra propia, que es lo que más cuesta en celular.
local function adorn(name, cframe, scale)
	local piece = stand(name, cframe, scale or 1)
	piece.CastShadow = false
	return piece
end

-- Relleno liso, para que no se vea a través de las juntas.
local function solid(size, cframe)
	local part = Instance.new("Part")
	part.Name = "Core"
	part.Size = size
	part.CFrame = cframe
	part.Color = STONE
	part.Material = Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Parent = art
end

local function light(parent, color, range, brightness)
	local source = Instance.new("PointLight")
	source.Color = color
	source.Range = range
	source.Brightness = brightness
	source.Parent = parent
end

local function lamp(cframe, range, brightness)
	light(adorn("farol", cframe), CRYSTAL_COLORS[1], range, brightness)
end

-- DecorController lo gira en la pantalla de cada jugador.
local function spin(piece, speed)
	piece:SetAttribute("SpinSpeed", speed)
	CollectionService:AddTag(piece, "Spin")
end

-- Modelo que acompaña a un grupo de bloques, que quedan invisibles.
local function figure(model, name, cframe)
	local old = model:FindFirstChild("Figure")
	if old then
		old:Destroy()
	end
	for _, block in model:GetChildren() do
		if block:IsA("BasePart") then
			block.Transparency = 1
			block.CastShadow = false
		end
	end
	local piece = adorn(name, cframe)
	piece.Name = "Figure"
	piece.Parent = model
end

-- Motas de luz que flotan en toda la zona.
local function motes(size, center, rate)
	local part = Instance.new("Part")
	part.Name = "Motes"
	part.Size = size
	part.Position = center
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Parent = art
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	emitter.Color = ColorSequence.new(CRYSTAL_COLORS[1], CRYSTAL_COLORS[2])
	emitter.LightEmission = 1
	emitter.Size = NumberSequence.new(0.35)
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.3, 0.3),
		NumberSequenceKeypoint.new(0.7, 0.3),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Lifetime = NumberRange.new(6, 9)
	emitter.Speed = NumberRange.new(0.4, 1.2)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Rate = rate
	emitter.Parent = part
end

-- Losas de 1 stud de alto cuya cara de arriba queda en `top`.
local function tiles(size, top, step)
	local columns = math.max(1, math.round(size.X / step))
	local rows = math.max(1, math.round(size.Z / step))
	local tile = V(size.X / columns, 1, size.Z / rows)
	local name = if tile.X > 11 then "piso_16" else "piso_8"
	for column = 1, columns do
		for row = 1, rows do
			local offset = V((column - 0.5) * tile.X - size.X / 2, -0.5, (row - 0.5) * tile.Z - size.Z / 2)
			place(name, tile, top * CFrame.new(offset)).CastShadow = false
		end
	end
end

local function wall(size, cframe)
	if size.Z > size.X then
		size, cframe = V(size.Z, size.Y, size.X), cframe * CFrame.Angles(0, math.pi / 2, 0)
	end
	local columns = math.max(1, math.round(size.X / 14))
	local rows = math.max(1, math.round(size.Y / 9))
	local piece = V(size.X / columns, size.Y / rows, size.Z)
	local name = if piece.X > 11 then "muro_16" else "muro_8"
	for column = 1, columns do
		for row = 1, rows do
			local offset = V((column - 0.5) * piece.X - size.X / 2, (row - 0.5) * piece.Y - size.Y / 2, 0)
			place(name, piece, cframe * CFrame.new(offset))
		end
	end
end

----------------------------------------------------------------------
-- Qué modelo lleva cada bloque, según su nombre
----------------------------------------------------------------------

local function floor(block)
	local size = block.Size
	if size.Y > 1 then
		solid(size - V(0, 0.6, 0), block.CFrame * CFrame.new(0, -0.3, 0))
	end
	tiles(size, block.CFrame * CFrame.new(0, size.Y / 2, 0), if size.X > 20 then 16 else 10)
end

-- Bloque grande: muros por los cuatro lados y losas arriba.
local function tower(block)
	local size, center = block.Size, block.CFrame
	solid(size - V(0.8, 0.8, 0.8), center)
	tiles(size, center * CFrame.new(0, size.Y / 2, 0), 10)
	local height = size.Y - 1
	for _, side in { 1, -1 } do
		wall(V(size.X, height, 1), center * CFrame.new(0, -0.5, side * (size.Z / 2 - 0.5)))
		wall(V(1, height, size.Z), center * CFrame.new(side * (size.X / 2 - 0.5), -0.5, 0))
	end
end

local function plainWall(block)
	wall(block.Size, block.CFrame)
end

-- Dos estantes espalda con espalda, para que haya libros por ambos lados.
local function shelf(block)
	local size = block.Size
	local half = V(size.X, size.Y, size.Z / 2)
	place("estante_entero", half, block.CFrame * CFrame.new(0, 0, size.Z / 4))
	place("estante_entero", half, block.CFrame * CFrame.Angles(0, math.pi, 0) * CFrame.new(0, 0, size.Z / 4))
end

local crystalCount = 0
local function crystal(block)
	crystalCount += 1
	local size = block.Size
	local isBig = size.Y > 10
	local name = if isBig then "cristal_grande" else "cristal_mediano"
	-- Más ancho que el bloque, porque el racimo se angosta hacia arriba.
	local piece = place(name, V(size.X * 1.5, size.Y, size.Z * 1.5), block.CFrame)
	piece.Color = CRYSTAL_COLORS[math.ceil(crystalCount / 2) % #CRYSTAL_COLORS + 1]
	piece.Material = Enum.Material.Glass
	if isBig then
		light(piece, piece.Color, 16, 1.5)
	end
end

local SKINS = {
	Floor = floor,
	Deck = floor,
	HighDeck = floor,
	Gallery = floor,
	Terrace = function(block)
		if block.Size.Y > 1 then
			tower(block)
		else
			floor(block)
		end
	end,
	Lookout = tower,
	Landing = tower,
	Balcony = tower,
	Ramp = function(block)
		-- Medio stud más abajo, para que los pies queden a mitad de cada escalón.
		local cframe = block.CFrame * CFrame.new(0, -0.5, 0) * CFrame.Angles(0, math.pi, 0)
		place(if block.Size.X > 9 then "escalera_16" else "escalera_8", block.Size, cframe)
	end,
	Column = function(block)
		-- El fuste mide menos que la base: así es el fuste el que calza.
		place("columna_entera", block.Size * V(1.5, 1, 1.5), block.CFrame)
	end,
	FallenColumn = function(block)
		local size = block.Size
		place("columna_entera", V(size.Y * 1.3, size.X, size.Z * 1.3), block.CFrame * CFrame.Angles(0, 0, math.pi / 2))
	end,
	Shelf = shelf,
	FallenShelf = shelf,
	Crystal = crystal,
	Ring = plainWall,
	Cover = plainWall,
	LowCover = plainWall,
	Pier = plainWall,
	GalleryPillar = plainWall,
	Wall = plainWall,
	Screen = plainWall,
	Parapet = plainWall,
	SpellSelector = function(block)
		place("libro_atril", block.Size, CFrame.lookAlong(block.Position, V(1, 0, 0)))
	end,
	ShopStand = function(block)
		adorn("puesto_tienda", CFrame.lookAlong(block.Position - V(0, block.Size.Y / 2, 0), V(-1, 0, 0)))
	end,
	-- Hundido un poco: no choca, y así no tapa los pies.
	Spawn = function(block)
		local scale = block.Size.X / 6
		adorn("circulo_aparicion", block.CFrame * CFrame.new(0, 0.45 - 0.2 * scale, 0), scale)
	end,
}

local function dress(model, decorate)
	local old = model:FindFirstChild("Art")
	if old then
		old:Destroy()
	end
	local blocks = {}
	for _, block in model:GetDescendants() do
		if block:IsA("BasePart") and SKINS[block.Name] then
			table.insert(blocks, block)
		end
	end
	art = Instance.new("Folder")
	art.Name = "Art"
	for _, block in blocks do
		block.Transparency = 1
		block.CastShadow = false
		SKINS[block.Name](block)
	end
	decorate()
	art.Parent = model
end

----------------------------------------------------------------------
-- Adornos que no son cobertura
----------------------------------------------------------------------

dress(workspace.Arena, function()
	-- Arcos en las dos bocas del túnel
	for _, side in { 1, -1 } do
		place("arco_entero", V(15, 9.5, 2.5), CFrame.new(side * 17.6, 4.75, 0) * CFrame.Angles(0, math.pi / 2, 0))
	end
	stand("telescopio_entero", CFrame.new(-7, 28, -7) * CFrame.Angles(0, 2.4, 0), 1)
	-- Libros sueltos en la biblioteca
	for index, spot in { V(-52.5, 0, -40), V(-28, 0, -8), V(-53, 0, 12), V(-29, 0, 27) } do
		stand("libros_pila", CFrame.new(spot) * CFrame.Angles(0, index * 1.7, 0), 0.4)
	end
	-- Restos que flotan alrededor
	for _, info in {
		{ V(106, -6, -30), 0.3, "arco_roto" },
		{ V(-108, 2, 34), 2.1, "arco_roto" },
		{ V(-104, -8, -48), 1.2, "columna_rota" },
		{ V(38, -4, -108), 0.8, "telescopio_caido" },
		{ V(-40, 3, 112), 2.7, "estante_roto" },
		{ V(102, 5, 58), 1.9, "columna_rota" },
		{ V(112, 14, 6), 0.9, "arco_entero" },
		{ V(-116, 10, -8), 4.0, "estante_entero" },
		{ V(4, 8, -118), 3.4, "arco_roto" },
		{ V(-78, -2, -104), 5.2, "columna_entera" },
		{ V(44, 10, 116), 0.4, "columna_rota" },
		{ V(-92, 16, 96), 2.4, "libro_atril" },
	} do
		local base = CFrame.new(info[1]) * CFrame.Angles(math.rad(8), info[2], math.rad(-6))
		place("piso_16", V(18, 2, 18), base * CFrame.new(0, -1, 0))
		stand(info[3], base, 1)
		local glow = stand("cristal_mediano", base * CFrame.new(5.5, 0, 5.5), 0.8)
		glow.Color = CRYSTAL_COLORS[2]
		glow.Material = Enum.Material.Glass
	end
	-- Islas y planetas en el horizonte
	for _, info in {
		{ "isla_grande", V(-60, -14, -255), 0.6 },
		{ "isla_mediana", V(235, 4, -70), 2.2 },
		{ "isla_chica", V(-205, 16, 95), 4.1 },
		{ "isla_chica", V(150, 30, -160), 1.1, 0.8 },
		{ "isla_chica", V(165, -16, 120), 3.0 },
		{ "isla_chica", V(-165, -10, -110), 5.3, 0.9 },
		{ "isla_chica", V(60, 34, 190), 0.4, 0.8 },
		{ "isla_mediana", V(-110, 8, 235), 5.0 },
		{ "isla_mediana", V(90, -30, -260), 3.7, 0.9 },
		{ "isla_mediana", V(-290, 40, -40), 0.9 },
		{ "planeta", V(270, 150, -330), 0.5, 2.6 },
		{ "planeta", V(-340, 120, 240), 2.6, 1.6 },
	} do
		local piece = adorn(info[1], CFrame.new(info[2]) * CFrame.Angles(0, info[3], 0), info[4])
		if info[1] == "planeta" then
			spin(piece, 0.03)
		end
	end
	-- Lo que sigue va pegado a muros o es bajo o delgado: que nadie lo confunda con
	-- cobertura, porque los hechizos lo atraviesan.
	for _, block in workspace.Arena.Screens:GetChildren() do
		if block.Name == "Screen" then -- mirando al centro
			adorn("estandarte", block.CFrame * CFrame.new(0, -4.2, -1.02))
		end
	end
	for turn = 0, 3 do
		for _, x in { -25, 25 } do
			lamp(CFrame.Angles(0, turn * math.pi / 2, 0) * CFrame.new(x, 0, 78), 18, 1.2)
		end
	end
	for _, info in {
		-- posición del borde de abajo y dirección a la que mira
		{ V(18.05, 1.9, 12), V(1, 0, 0) },
		{ V(18.05, 1.9, -12), V(1, 0, 0) },
		{ V(-18.05, 1.9, 12), V(-1, 0, 0) },
		{ V(-18.05, 1.9, -12), V(-1, 0, 0) },
		{ V(-4, 1.9, 18.05), V(0, 0, 1) },
		{ V(4, 1.9, -18.05), V(0, 0, -1) },
		{ V(-4.5, 1.9, 61.95), V(0, 0, -1) },
		{ V(4.5, 1.9, 61.95), V(0, 0, -1) },
		{ V(1.5, 1.9, -49.05), V(0, 0, -1) },
		{ V(7, 1.9, -46.95), V(0, 0, 1) },
	} do
		adorn("enredadera", CFrame.lookAlong(info[1], info[2]))
	end
	for index, spot in {
		V(20.5, 0, 16), V(-20.5, 0, -16), V(-9, 0, -45), V(12.5, 0, -50), V(-31, 0, -57), V(33.5, 0, -72),
		V(40, 0, -36), V(59, 0, -39), V(48, 0, -16), V(37, 0, -1), V(57, 0, 3), V(46, 0, 20), V(65, 0, 23),
		V(52, 0, 36), V(-66, 0, 38), V(-48, 0, 37), V(-27, 0, -30), V(-40, 0, 66), V(41, 0, 66),
	} do
		adorn("hongos", CFrame.new(spot) * CFrame.Angles(0, index * 2.3, 0), 0.9 + index % 3 * 0.15)
	end
	adorn("alfombra", CFrame.new(0, 16, 0), 0.75)
	adorn("alfombra", CFrame.new(-40, 0, 27.5), 0.75)
	spin(adorn("planetario", CFrame.new(0, 30, 0), 2), 0.25)
	motes(V(170, 24, 170), V(0, 13, 0), 24)
end)

dress(workspace.Lobby, function()
	local origin = CFrame.new(0, 0, 600)
	for _, side in { 1, -1 } do
		for _, z in { -14, 6, 15 } do
			local name = if side * z == -15 then "estante_roto" else "estante_entero"
			local furniture = stand(name, origin * CFrame.new(side * 30.4, 0, z) * CFrame.Angles(0, side * math.pi / 2, 0), 1)
			furniture.CanCollide = true
		end
	end
	stand("telescopio_entero", origin * CFrame.new(24, 0, -22.5) * CFrame.Angles(0, math.rad(150), 0), 1).CanCollide = true
	stand("libros_pila", origin * CFrame.new(-27, 0, -2), 0.6)
	stand("libros_pila", origin * CFrame.new(27, 0, 11), 0.6)
	for index, spot in { V(-24, 0, -25), V(24, 0, 24), V(-24, 0, 24) } do
		local glow = stand("cristal_mediano", origin * CFrame.new(spot), 1)
		glow.Color = CRYSTAL_COLORS[index]
		glow.Material = Enum.Material.Glass
		light(glow, glow.Color, 16, 0.7)
	end
	-- Los bloques de los muñecos siguen siendo los que reciben los hechizos.
	for _, dummy in workspace.Lobby.Dummies:GetChildren() do
		figure(dummy, "muneco_practica", dummy.Body.CFrame * CFrame.new(0, -dummy.Body.Size.Y / 2, 0))
	end
	-- ShopUI viste las partes invisibles del maniquí; la madera es solo el cuerpo.
	local feet = workspace.Lobby.ShopStand.Position + V(0, workspace.Lobby.ShopStand.Size.Y / 2, 0)
	figure(workspace.Lobby.Mannequin, "maniqui", CFrame.lookAlong(feet, V(-1, 0, 0)))
	-- La pizarra sigue siendo el bloque, donde LobbyUI escribe; el modelo es el marco.
	workspace.Lobby.Leaderboard.Color = Color3.fromRGB(28, 40, 48)
	adorn("pizarra", workspace.Lobby.Leaderboard.CFrame * CFrame.new(0, -5, 0))
	-- Muros
	local back, left, right = CFrame.Angles(0, math.pi, 0), CFrame.Angles(0, -math.pi / 2, 0), CFrame.Angles(0, math.pi / 2, 0)
	for _, info in {
		{ "ventanal", V(-14, 4.5, -29.95), back },
		{ "ventanal", V(0, 4.5, -29.95), back },
		{ "ventanal", V(14, 4.5, -29.95), back },
		{ "ventanal", V(-31.95, 3, -4), left },
		{ "ventanal", V(31.95, 3, -4), right },
		{ "estandarte", V(-7, 6, -29.95), back },
		{ "estandarte", V(7, 6, -29.95), back },
		{ "estandarte", V(-20, 6, 29.95), CFrame.identity },
		{ "estandarte", V(20, 6, 29.95), CFrame.identity },
		{ "estandarte", V(-31.95, 5, -21.5), left },
		{ "estandarte", V(31.95, 5, -21.5), right },
		{ "enredadera", V(-31.95, 12, 10.5), left },
		{ "enredadera", V(31.95, 12, 10.5), right },
		{ "enredadera", V(-31.95, 12, -13), left },
		{ "enredadera", V(31.95, 12, -13), right },
	} do
		adorn(info[1], origin * CFrame.new(info[2]) * info[3])
	end
	-- Piso
	adorn("alfombra", origin * CFrame.new(0, 0, 7))
	adorn("mesa_alquimia", origin * CFrame.new(-14, 0, -28) * back).CanCollide = true
	adorn("caldero", origin * CFrame.new(-7, 0, -27)).CanCollide = true
	for _, side in { 1, -1 } do
		lamp(origin * CFrame.new(side * 10, 0, 7) * CFrame.Angles(0, side * math.pi / 2, 0), 14, 0.5)
		lamp(origin * CFrame.new(side * 21.5, 0, 22) * CFrame.Angles(0, side * math.pi / 4, 0), 14, 0.5)
	end
	for index, spot in { V(-27.5, 0, -24), V(19, 0, -28.5), V(27, 0, 22), V(-22, 0, 27), V(-29, 0, 0.5) } do
		adorn("hongos", origin * CFrame.new(spot) * CFrame.Angles(0, index * 2.3, 0))
	end
	-- Cielo: por encima de los muros
	spin(adorn("planetario", origin * CFrame.new(0, 16, 2), 1.3), 0.25)
	-- Por fuera: la isla que la sostiene y un techo de torre en cada esquina
	adorn("isla_lobby", origin * CFrame.new(0, -2, 0))
	-- Zócalo dentro de los muros: sin él, el pasto se ve por debajo.
	for _, side in { 1, -1 } do
		solid(V(67, 3, 1), origin * CFrame.new(0, -0.5, side * 31))
		solid(V(1, 3, 61), origin * CFrame.new(side * 33, -0.5, 0))
	end
	for _, x in { -32, 32 } do
		for _, z in { -30, 30 } do
			adorn("tejado", origin * CFrame.new(x, 18, z), 1.3)
		end
	end
	for _, info in {
		{ "planeta", V(70, 95, 215), 0.7, 1.6 },
		{ "isla_chica", V(-85, 38, 85), 1.0, 0.9 },
		{ "isla_chica", V(120, 42, 30), 2.7, 1 },
		{ "isla_chica", V(-125, 46, -30), 4.4, 1 },
		{ "isla_mediana", V(20, 62, -190), 0.6, 1 },
	} do
		local piece = adorn(info[1], origin * CFrame.new(info[2]) * CFrame.Angles(0, info[3], 0), info[4])
		if info[1] == "planeta" then
			spin(piece, 0.03)
		end
	end
	motes(V(60, 16, 56), V(0, 9, 600), 8)
end)

----------------------------------------------------------------------
-- Noche violeta. Sin resplandor ni desenfoque, que cuestan en celular.
----------------------------------------------------------------------

Lighting.ClockTime = 0
Lighting.Brightness = 2.5
Lighting.ExposureCompensation = 0.35
Lighting.Ambient = Color3.fromRGB(125, 105, 150)
Lighting.OutdoorAmbient = Color3.fromRGB(145, 122, 175)
for _, effect in Lighting:GetChildren() do
	if effect:IsA("PostEffect") then
		effect.Enabled = false
	end
end
local sky = Lighting:FindFirstChildOfClass("Sky") or Instance.new("Sky", Lighting)
sky.StarCount = 5000
local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere") or Instance.new("Atmosphere", Lighting)
atmosphere.Density = 0.25
atmosphere.Color = Color3.fromRGB(175, 105, 200)
atmosphere.Decay = Color3.fromRGB(110, 50, 140)
atmosphere.Haze = 2
atmosphere.Glare = 0

print("Mixmancers: arena y lobby vestidos")
