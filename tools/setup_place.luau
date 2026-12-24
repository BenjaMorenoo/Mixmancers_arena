-- Prepara el lugar de Studio desde la etapa 3: remotos, controles, interfaz,
-- arena y lobby de bloques grises. Se ejecuta en modo edición, desde la barra de
-- comandos. Se puede repetir: reemplaza solo lo que él mismo crea.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local StarterGui = game:GetService("StarterGui")

local function create(className, properties)
	local instance = Instance.new(className)
	local parent = properties.Parent
	properties.Parent = nil
	for name, value in properties do
		instance[name] = value
	end
	instance.Parent = parent
	return instance
end

local function replace(parent, name)
	local old = parent:FindFirstChild(name)
	if old then
		old:Destroy()
	end
end

Players.CharacterAutoLoads = false

-- Remotos
replace(ReplicatedStorage, "Remotes")
local remotes = create("Folder", { Name = "Remotes", Parent = ReplicatedStorage })
for _, name in {
	"CastSpell", "SpellEffect", "SelectSpell", "RoundEvent", "BuySpell", "SetOption", "ProgressEvent",
	"BuyCosmetic", "EquipCosmetic",
} do
	create("RemoteEvent", { Name = name, Parent = remotes })
end

-- Fase de la partida, en atributos: quien entra tarde también la recibe.
replace(ReplicatedStorage, "RoundState")
local roundState = create("Folder", { Name = "RoundState", Parent = ReplicatedStorage })
roundState:SetAttribute("Phase", "Lobby")
roundState:SetAttribute("EndsAt", 0)

-- Controles
replace(ReplicatedStorage, "Inputs")
local inputs = create("Folder", { Name = "Inputs", Parent = ReplicatedStorage })
local context = create("InputContext", { Name = "CombatContext", Priority = 2000, Parent = inputs })
local function createSpellAction(name, pcBindingName, pcKey, gamepadKey)
	local action = create("InputAction", { Name = name, Type = Enum.InputActionType.Bool, Parent = context })
	create("InputBinding", { Name = pcBindingName, KeyCode = pcKey, Parent = action })
	create("InputBinding", { Name = "GamepadBinding", KeyCode = gamepadKey, Parent = action })
	create("InputBinding", { Name = "TouchBinding", Parent = action }) -- CombatHUD le asigna el botón
end
createSpellAction("PrimaryAttack", "MouseBinding", Enum.KeyCode.MouseLeftButton, Enum.KeyCode.ButtonR2)
createSpellAction("SecondaryAttack", "KeyboardBinding", Enum.KeyCode.Q, Enum.KeyCode.ButtonL2)
createSpellAction("Defense", "KeyboardBinding", Enum.KeyCode.E, Enum.KeyCode.ButtonL1)
createSpellAction("Mobility", "KeyboardBinding", Enum.KeyCode.F, Enum.KeyCode.ButtonR1)
local look = create("InputAction", { Name = "Look", Type = Enum.InputActionType.Direction2D, Parent = context })
create("InputBinding", { Name = "GamepadBinding", KeyCode = Enum.KeyCode.Thumbstick2, Parent = look })
-- Aparte, porque el de combate se apaga con un panel abierto.
local menuContext = create("InputContext", { Name = "MenuContext", Priority = 2100, Parent = inputs })
local toggle = create("InputAction", { Name = "ToggleOptions", Type = Enum.InputActionType.Bool, Parent = menuContext })
create("InputBinding", { Name = "KeyboardBinding", KeyCode = Enum.KeyCode.O, Parent = toggle })
create("InputBinding", { Name = "GamepadBinding", KeyCode = Enum.KeyCode.DPadUp, Parent = toggle })

-- Interfaz: en cada una va el script del mismo nombre, que dibuja el resto.
for name, insets in {
	CombatHUD = Enum.ScreenInsets.None,
	RoundHUD = Enum.ScreenInsets.DeviceSafeInsets,
	LobbyUI = Enum.ScreenInsets.DeviceSafeInsets,
	OptionsUI = Enum.ScreenInsets.DeviceSafeInsets,
	ShopUI = Enum.ScreenInsets.DeviceSafeInsets,
} do
	if not StarterGui:FindFirstChild(name) then
		create("ScreenGui", { Name = name, ResetOnSpawn = false, ScreenInsets = insets, Parent = StarterGui })
	end
end
-- El grimorio y la tienda van sobre el cuadro de monedas, que en un celular queda debajo.
StarterGui.LobbyUI.DisplayOrder = 1
StarterGui.ShopUI.DisplayOrder = 1
-- El menú del dueño no va en StarterGui, que llega a todos: OwnerService lo copia
-- solo a él.
if not ServerStorage:FindFirstChild("OwnerMenu") then
	create("ScreenGui", {
		Name = "OwnerMenu",
		ResetOnSpawn = false,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
		DisplayOrder = 1,
		Parent = ServerStorage,
	})
end

-- Bloques. `parent` es la zona a la que pertenecen.
local function block(parent, name, size, position, shade)
	return create("Part", {
		Name = name,
		Size = size,
		CFrame = if typeof(position) == "CFrame" then position else CFrame.new(position),
		Color = Color3.fromRGB(shade, shade, shade),
		Material = Enum.Material.SmoothPlastic,
		TopSurface = Enum.SurfaceType.Smooth,
		BottomSurface = Enum.SurfaceType.Smooth,
		Anchored = true,
		Parent = parent,
	})
end

-- Rampa que sube desde `low` hacia `uphill`.
local function ramp(parent, low, uphill, width, length, height)
	local center = low + uphill * length / 2 + Vector3.new(0, height / 2, 0)
	return create("WedgePart", {
		Name = "Ramp",
		Size = Vector3.new(width, height, length),
		CFrame = CFrame.lookAlong(center, -uphill),
		Color = Color3.fromRGB(150, 150, 150),
		Material = Enum.Material.SmoothPlastic,
		Anchored = true,
		Parent = parent,
	})
end

local function spawnPoint(parent, cframe, size)
	return create("SpawnLocation", {
		Name = "Spawn",
		Size = Vector3.new(size, 1, size),
		CFrame = cframe - Vector3.new(0, 0.45, 0), -- asoma apenas del piso
		Color = Color3.fromRGB(120, 90, 180),
		Material = Enum.Material.SmoothPlastic,
		TopSurface = Enum.SurfaceType.Smooth,
		Anchored = true,
		CanCollide = false,
		Neutral = true,
		Duration = 0, -- la protección la da HealthService
		Parent = parent,
	})
end

-- Persistente: siempre está completa en el cliente, que la usa para apuntar y
-- para la cámara, aunque el jugador esté en la otra zona.
local function createPlace(name)
	replace(workspace, name)
	return create("Model", { Name = name, ModelStreamingMode = Enum.ModelStreamingMode.Persistent })
end

----------------------------------------------------------------------
-- Arena: Observatorio Quebrado. 160 × 160 studs flotando sobre el vacío.
-- Alturas del piso: 0, 8 y 16. Norte es +Z.
----------------------------------------------------------------------
local arena = createPlace("Arena")
local function zone(name)
	return create("Folder", { Name = name, Parent = arena })
end
local V = Vector3.new

-- Piso, con una grieta al norte que solo se cruza por los puentes o los lados.
local ground = zone("Ground")
block(ground, "Floor", V(160, 4, 124), V(0, -2, -18), 120)
block(ground, "Floor", V(30, 4, 18), V(-65, -2, 53), 120)
block(ground, "Floor", V(30, 4, 18), V(65, -2, 53), 120)
block(ground, "Floor", V(160, 4, 18), V(0, -2, 71), 120)

-- Cúpula central: terraza a 8 con un túnel de este a oeste, y mirador a 16.
local dome = zone("Dome")
block(dome, "Terrace", V(36, 7, 13), V(0, 3.5, 11.5), 160)
block(dome, "Terrace", V(36, 7, 13), V(0, 3.5, -11.5), 160)
block(dome, "Terrace", V(36, 1, 36), V(0, 7.5, 0), 165)
block(dome, "Lookout", V(16, 8, 16), V(0, 12, 0), 175)
for _, side in { 1, -1 } do
	ramp(dome, V(side * 13, 0, side * 34), V(0, 0, -side), 10, 16, 8)
	ramp(dome, V(side * 12, 8, side * -14), V(0, 0, side), 8, 16, 8)
	block(dome, "Landing", V(8, 8, 6), V(side * 12, 12, side * 5), 175)
	block(dome, "LowCover", V(8, 3.5, 2), V(side * -11, 9.75, side * 15), 150)
	for _, other in { 1, -1 } do
		block(dome, "Column", V(2, 10, 2), V(side * 7, 21, other * 7), 190)
	end
end
-- Lo que queda del anillo de la cúpula.
block(dome, "Ring", V(16, 2, 2), V(0, 27, -7), 190)
block(dome, "Ring", V(2, 2, 9), V(-7, 27, -3.5), 190)

-- Puentes rotos. Los de los lados se saltan; el del medio, alto, pide Destello.
local bridges = zone("Bridges")
for _, x in { -30, 30 } do
	block(bridges, "Deck", V(8, 1, 6), V(x, -0.5, 47), 145)
	block(bridges, "Deck", V(8, 1, 6), V(x, -0.5, 59), 145)
	block(bridges, "Cover", V(8, 7, 2), V(x + 8, 3.5, 42), 170)
	block(bridges, "LowCover", V(8, 3.5, 2), V(x - 8, 1.75, 64), 150)
end
block(bridges, "HighDeck", V(8, 1, 30), V(0, 7.5, 33), 145)
block(bridges, "HighDeck", V(8, 1, 4), V(0, 7.5, 60), 145)
block(bridges, "Pier", V(4, 7, 4), V(0, 3.5, 38), 170)
block(bridges, "Balcony", V(16, 8, 8), V(0, 4, 66), 160)
ramp(bridges, V(24, 0, 66), V(-1, 0, 0), 8, 16, 8)
block(bridges, "LowCover", V(2, 3.5, 8), V(-7, 9.75, 66), 150)
block(bridges, "LowCover", V(6, 3.5, 2), V(-22, 1.75, 72), 150)

-- Biblioteca derrumbada: estantes en zigzag y una galería a 8.
local library = zone("Library")
for row = 0, 7 do
	local z = -42 + row * 9
	block(library, "Shelf", V(12, 9, 2), V(if row % 2 == 0 then -46 else -34, 4.5, z), 170)
end
block(library, "FallenShelf", V(10, 9, 2), CFrame.new(-34, 3, -28.5) * CFrame.Angles(math.rad(50), 0, 0), 160)
block(library, "Gallery", V(12, 1, 40), V(-60, 7.5, -10), 165)
ramp(library, V(-60, 0, 26), V(0, 0, -1), 8, 16, 8)
ramp(library, V(-60, 0, -46), V(0, 0, 1), 8, 16, 8)
for _, z in { -24, -10, 4 } do
	block(library, "GalleryPillar", V(8, 7, 2), V(-60, 3.5, z), 170)
end
block(library, "LowCover", V(2, 3.5, 10), V(-55, 9.75, -18), 150)
block(library, "LowCover", V(2, 3.5, 10), V(-65, 9.75, 0), 150)
block(library, "LowCover", V(10, 3.5, 2), V(-42, 1.75, 34), 150)

-- Jardín de cristales: abierto, con un cristal cada pocos pasos.
local garden = zone("Garden")
for index, spot in {
	V(36, 0, -38), V(56, 0, -42), V(45, 0, -20), V(63, 0, -20), V(34, 0, -4),
	V(54, 0, 0), V(43, 0, 17), V(62, 0, 20), V(48, 0, 34),
} do
	local turn = CFrame.Angles(0, index * 1.1, 0)
	local base = CFrame.new(spot) * turn
	block(garden, "Crystal", V(4.5, 12, 4.5), base * CFrame.Angles(math.rad(12), 0, 0) * CFrame.new(0, 4, 0), 200)
	block(garden, "Crystal", V(3, 7, 3), base * CFrame.new(3, 2, 1) * CFrame.Angles(0, 0, math.rad(-25)), 185)
end

-- Patio de entrada, al sur.
local courtyard = zone("Courtyard")
block(courtyard, "Wall", V(14, 8, 2), V(4, 4, -48), 180)
block(courtyard, "LowCover", V(10, 3.5, 3), V(-17, 1.75, -54), 150)
block(courtyard, "LowCover", V(10, 3.5, 3), V(24, 1.75, -58), 150)
block(courtyard, "Column", V(4, 10, 4), V(-30, 5, -62), 170)
block(courtyard, "Column", V(4, 10, 4), V(30, 5, -74), 170)
block(courtyard, "FallenColumn", V(14, 3.5, 3.5), V(-22, 1.75, -74), 150)

-- Apariciones por el borde, tapadas de la vista del mirador.
local spawns = zone("Spawns")
local screens = zone("Screens")
for turn = 0, 3 do
	local rotation = CFrame.Angles(0, turn * math.pi / 2, 0)
	for _, offset in { -50, 0, 50 } do
		local position = (rotation * CFrame.new(offset, 0, 74)).Position
		local facing = CFrame.lookAt(position, Vector3.zero)
		spawnPoint(spawns, facing, 6)
		block(screens, "Parapet", V(12, 3, 1), rotation * CFrame.new(offset, 1.5, 79.5), 140)
		-- Al norte, en el centro, ya lo tapa el balcón.
		if position.Z < 73 or math.abs(position.X) > 1 then
			block(screens, "Screen", V(14, 10, 2), facing * CFrame.new(0, 5, -6), 180)
		end
	end
end
for _, x in { 71, -71 } do
	for _, z in { 71, -71 } do
		block(screens, "Column", V(4, 10, 4), V(x, 5, z), 170)
	end
end
arena.Parent = workspace

----------------------------------------------------------------------
-- Lobby: sala de la academia, lejos de la arena.
----------------------------------------------------------------------
local lobby = createPlace("Lobby")
local origin = V(0, 0, 600)
block(lobby, "Floor", V(64, 4, 60), origin + V(0, -2, 0), 110)
for _, side in { 1, -1 } do
	block(lobby, "Wall", V(68, 18, 2), origin + V(0, 9, side * 31), 95)
	block(lobby, "Wall", V(2, 18, 60), origin + V(side * 33, 9, 0), 95)
	block(lobby, "Column", V(3, 18, 3), origin + V(side * 29, 9, 27), 130)
	block(lobby, "Column", V(3, 18, 3), origin + V(side * 29, 9, -27), 130)
	-- Capa invisible delante de los muros: aleja la cámara de los adornos que cuelgan.
	block(lobby, "Trim", V(64, 18, 1.5), origin + V(0, 9, side * 29.25), 95).Transparency = 1
	block(lobby, "Trim", V(1.5, 18, 60), origin + V(side * 31.25, 9, 0), 95).Transparency = 1
end

local lobbySpawns = create("Folder", { Name = "Spawns", Parent = lobby })
for _, x in { -15, -5, 5, 15 } do
	for _, z in { -22, -14, -6 } do
		spawnPoint(lobbySpawns, CFrame.lookAlong(origin + V(x, 0, z), V(0, 0, 1)), 4)
	end
end

-- LobbyUI dibuja la tabla sobre la cara que mira a la sala.
block(lobby, "Leaderboard", V(24, 8, 0.5), origin + V(0, 13.5, 29.5), 40)

local book = block(lobby, "SpellSelector", V(4, 4, 4), origin + V(-22, 2, -6), 150)
book.Color = Color3.fromRGB(120, 90, 180)
create("ProximityPrompt", {
	Name = "SpellSelectorPrompt",
	ObjectText = "Grimorio",
	ActionText = "Elegir hechizos",
	KeyboardKeyCode = Enum.KeyCode.R, -- la E es del escudo
	GamepadKeyCode = Enum.KeyCode.ButtonX,
	MaxActivationDistance = 12,
	RequiresLineOfSight = false,
	Parent = book,
})

local dummies = create("Folder", { Name = "Dummies", Parent = lobby })
for _, x in { -14, 0, 14 } do
	local dummy = create("Model", { Name = "Dummy", Parent = dummies })
	local body = block(dummy, "Body", V(4, 4.5, 2), origin + V(x, 2.25, 22), 170)
	local head = block(dummy, "Head", V(1.8, 1.5, 1.8), origin + V(x, 5.25, 22), 200)
	dummy.PrimaryPart = body
	local billboard = create("BillboardGui", {
		Name = "HealthDisplay",
		Size = UDim2.fromScale(5.5, 1.5),
		StudsOffset = V(0, 2.65, 0), -- por encima del sombrero
		Parent = head,
	})
	local bar = create("Frame", {
		Name = "HealthBar",
		Position = UDim2.fromScale(0.1, 0.52),
		Size = UDim2.fromScale(0.8, 0.44),
		BackgroundColor3 = Color3.fromRGB(35, 28, 52),
		BorderSizePixel = 0,
		Parent = billboard,
	})
	create("Frame", {
		Name = "HealthFill",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(70, 165, 90),
		BorderSizePixel = 0,
		Parent = bar,
	})
	for _, info in {
		{ "Title", billboard, UDim2.fromScale(1, 0.5), "Muñeco de práctica" },
		{ "HealthLabel", bar, UDim2.fromScale(1, 1), "Vida 100/100" }, -- lo actualiza DummyService
	} do
		create("TextLabel", {
			Name = info[1],
			Size = info[3],
			BackgroundTransparency = 1,
			Font = Enum.Font.GothamBold,
			TextScaled = true,
			TextColor3 = Color3.new(1, 1, 1),
			TextStrokeTransparency = 0.4,
			ZIndex = 2,
			Text = info[4],
			Parent = info[2],
		})
	end
end

-- Tienda: un maniquí sobre una tarima. ShopUI lo viste en la pantalla de cada uno.
local stand = block(lobby, "ShopStand", V(7, 1, 7), origin + V(22, 0.5, 2), 60)
stand.Color = Color3.fromRGB(74, 58, 112)
create("ProximityPrompt", {
	Name = "ShopPrompt",
	ObjectText = "Tienda",
	ActionText = "Probar cosméticos",
	KeyboardKeyCode = Enum.KeyCode.R,
	GamepadKeyCode = Enum.KeyCode.ButtonX,
	MaxActivationDistance = 12,
	RequiresLineOfSight = false,
	Parent = stand,
})
local sign = create("BillboardGui", {
	Name = "Sign",
	Size = UDim2.fromScale(5, 1.2),
	StudsOffset = V(0, 12.6, 0), -- por encima del toldo
	Parent = stand,
})
create("TextLabel", {
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold,
	TextScaled = true,
	TextColor3 = Color3.fromRGB(255, 205, 80),
	TextStrokeTransparency = 0.4,
	Text = "Tienda",
	Parent = sign,
})
-- Lo que choca es este bloque; el maniquí es solo para verse.
block(lobby, "ShopBlocker", V(3, 6, 3), origin + V(22, 4, 2), 60).Transparency = 1
block(lobby, "ShopBlocker", V(0.5, 10, 7), origin + V(25.1, 6, 2), 60).Transparency = 1 -- telón

local mannequin = Players:CreateHumanoidModelFromDescriptionAsync(
	Instance.new("HumanoidDescription"),
	Enum.HumanoidRigType.R15
)
mannequin.Name = "Mannequin"
for _, child in mannequin:GetDescendants() do
	if child:IsA("JointInstance") or child:IsA("Constraint") or child:IsA("NoCollisionConstraint") then
		child:Destroy()
	end
end
for _, child in mannequin:GetChildren() do
	if not child:IsA("BasePart") then
		child:Destroy()
	else
		child.Anchored = true
		child.CanCollide = false
		child.CanQuery = false
		child.CanTouch = false
		child.Color = Color3.fromRGB(205, 165, 110)
	end
end
-- Sin articulaciones, cada parte se pone en su lugar una vez: brazo de la varita
-- en la misma postura que PoseController.
mannequin.HumanoidRootPart.CFrame = CFrame.identity
for _, joint in {
	{ "Root", "HumanoidRootPart", "LowerTorso" },
	{ "Waist", "LowerTorso", "UpperTorso" },
	{ "Neck", "UpperTorso", "Head" },
	{ "RightShoulder", "UpperTorso", "RightUpperArm", V(22, 0, 10) },
	{ "RightElbow", "RightUpperArm", "RightLowerArm", V(62, 0, 0) },
	{ "RightWrist", "RightLowerArm", "RightHand", V(-20, 0, 0) },
	{ "LeftShoulder", "UpperTorso", "LeftUpperArm", V(0, 0, -6) },
	{ "LeftElbow", "LeftUpperArm", "LeftLowerArm" },
	{ "LeftWrist", "LeftLowerArm", "LeftHand" },
	{ "RightHip", "LowerTorso", "RightUpperLeg" },
	{ "RightKnee", "RightUpperLeg", "RightLowerLeg" },
	{ "RightAnkle", "RightLowerLeg", "RightFoot" },
	{ "LeftHip", "LowerTorso", "LeftUpperLeg" },
	{ "LeftKnee", "LeftUpperLeg", "LeftLowerLeg" },
	{ "LeftAnkle", "LeftLowerLeg", "LeftFoot" },
} do
	local from, to = mannequin[joint[2]], mannequin[joint[3]]
	local degrees = joint[4] or V(0, 0, 0)
	local turn = CFrame.fromEulerAnglesYXZ(math.rad(degrees.X), math.rad(degrees.Y), math.rad(degrees.Z))
	local name = `{joint[1]}RigAttachment`
	to.CFrame = from.CFrame * from[name].CFrame * turn * to[name].CFrame:Inverse()
end
mannequin.PrimaryPart = mannequin.HumanoidRootPart
mannequin.PrimaryPart.Transparency = 1
local lowest = math.min(mannequin.LeftFoot.Position.Y - mannequin.LeftFoot.Size.Y / 2, 0)
mannequin:PivotTo(CFrame.lookAlong(origin + V(22, 1 - lowest, 2), V(-1, 0, 0)))
mannequin.Parent = lobby
lobby.Parent = workspace

print("Mixmancers: lugar preparado; faltan setup_models y setup_art")
