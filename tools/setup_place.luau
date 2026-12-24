-- Prepara el lugar de Studio para la etapa 2: remotos, controles, interfaz y
-- arena de bloques grises. Se ejecuta en modo edición, desde la barra de
-- comandos. Se puede repetir: reemplaza solo lo que él mismo crea.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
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
create("RemoteEvent", { Name = "CastSpell", Parent = remotes })
create("RemoteEvent", { Name = "SpellEffect", Parent = remotes })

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

-- Interfaz: el script CombatHUD va dentro y dibuja el resto.
if not StarterGui:FindFirstChild("CombatHUD") then
	create("ScreenGui", {
		Name = "CombatHUD",
		ResetOnSpawn = false,
		ScreenInsets = Enum.ScreenInsets.None,
		Parent = StarterGui,
	})
end

-- Arena de 160 × 160 studs, simétrica. El piso está en Y = 0.
replace(workspace, "Arena")
local arena = create("Folder", { Name = "Arena" })
local function block(name, size, position, shade)
	return create("Part", {
		Name = name,
		Size = size,
		Position = position,
		Color = Color3.fromRGB(shade, shade, shade),
		Material = Enum.Material.SmoothPlastic,
		TopSurface = Enum.SurfaceType.Smooth,
		BottomSurface = Enum.SurfaceType.Smooth,
		Anchored = true,
		Parent = arena,
	})
end

block("Floor", Vector3.new(160, 2, 160), Vector3.new(0, -1, 0), 120)
for _, side in { -1, 1 } do
	block("Boundary", Vector3.new(164, 20, 2), Vector3.new(0, 10, side * 81), 90)
	block("Boundary", Vector3.new(2, 20, 160), Vector3.new(side * 81, 10, 0), 90)
end

block("Center", Vector3.new(24, 5, 24), Vector3.new(0, 2.5, 0), 160)
for turn = 0, 3 do
	local rotation = CFrame.Angles(0, turn * math.pi / 2, 0)
	local function place(name, size, position, shade)
		block(name, size, Vector3.zero, shade).CFrame = rotation * CFrame.new(position)
	end
	place("Step", Vector3.new(8, 1.7, 3), Vector3.new(0, 0.85, 16.5), 140)
	place("Step", Vector3.new(8, 3.4, 3), Vector3.new(0, 1.7, 13.5), 150)
	place("Wall", Vector3.new(16, 9, 2), Vector3.new(0, 4.5, 36), 180)
	place("Pillar", Vector3.new(6, 12, 6), Vector3.new(28, 6, 28), 170)
	place("LowCover", Vector3.new(10, 3.5, 3), Vector3.new(26, 1.75, 54), 150)
	place("LowCover", Vector3.new(10, 3.5, 3), Vector3.new(-26, 1.75, 54), 150)
	place("Wall", Vector3.new(2, 9, 14), Vector3.new(54, 4.5, 54), 180)
end

local spawns = create("Folder", { Name = "Spawns", Parent = arena })
for turn = 0, 3 do
	for _, offset in { -50, 0, 50 } do
		local position = (CFrame.Angles(0, turn * math.pi / 2, 0) * CFrame.new(offset, -0.45, 72)).Position
		create("SpawnLocation", {
			Name = "Spawn",
			Size = Vector3.new(6, 1, 6),
			CFrame = CFrame.lookAt(position, Vector3.new(0, position.Y, 0)),
			Color = Color3.fromRGB(120, 90, 180),
			Material = Enum.Material.SmoothPlastic,
			TopSurface = Enum.SurfaceType.Smooth,
			Anchored = true,
			CanCollide = false,
			Neutral = true,
			Duration = 0, -- la protección la da HealthService
			Parent = spawns,
		})
	end
end
arena.Parent = workspace

print("Mixmancers: lugar preparado para la etapa 2")
