--!strict
-- Mira, dirección del daño recibido, vida y los cuatro hechizos con su recarga.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local CombatConfig = require(ReplicatedStorage:WaitForChild("Config"):WaitForChild("CombatConfig"))
local SpellConfig = require(ReplicatedStorage.Config:WaitForChild("SpellConfig"))
local Loadout = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Loadout"))
local RoundRules = require(ReplicatedStorage.Shared:WaitForChild("RoundRules"))

local localPlayer = Players.LocalPlayer
local gui = script.Parent
local InputController = require(localPlayer:WaitForChild("PlayerScripts"):WaitForChild("InputController"))

local HIT_FLASH_TIME = 0.15
local DAMAGE_MARK_TIME = 1.2
local HIT_COLOR = Color3.fromRGB(255, 70, 60)
local DARK = Color3.fromRGB(25, 22, 35)

local function create(className: string, properties: { [string]: any }): any
	local instance = Instance.new(className)
	for name, value in properties do
		(instance :: any)[name] = value
	end
	return instance
end

local function round(parent: Instance, radius: UDim)
	create("UICorner", { CornerRadius = radius, Parent = parent })
end

-- La mira usa la pantalla completa para quedar en el centro exacto. Lo demás va
-- en el área segura, como el botón de salto, para no chocar con él ni quedar
-- bajo la muesca del celular.
local safeGui = create("ScreenGui", {
	Name = "CombatControls",
	ResetOnSpawn = false,
	ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
	Parent = gui.Parent,
})

-- Mira
local crosshair = create("Frame", {
	Name = "Crosshair",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(6, 6),
	BackgroundColor3 = Color3.new(1, 1, 1),
	Parent = gui,
})
round(crosshair, UDim.new(1, 0))
create("UIStroke", { Color = Color3.new(0, 0, 0), Transparency = 0.4, Thickness = 1.5, Parent = crosshair })

-- Una marca por rival, sobre un círculo alrededor de la mira. Se gira el marco
-- entero para llevarla hacia donde está quien hizo el daño.
type DamageMark = { frame: Frame, bar: Frame, source: Vector3, age: number }

local damageMarks: { [number]: DamageMark } = {}

local function showDamageFrom(attackerId: number, source: Vector3)
	local mark = damageMarks[attackerId]
	if not mark then
		local frame = create("Frame", {
			Name = "DamageMark",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(190, 190),
			BackgroundTransparency = 1,
			Parent = gui,
		})
		local bar = create("Frame", {
			Name = "Bar",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromScale(0.5, 0),
			Size = UDim2.fromOffset(64, 9),
			BackgroundColor3 = HIT_COLOR,
			BorderSizePixel = 0,
			Parent = frame,
		})
		round(bar, UDim.new(1, 0))
		mark = { frame = frame, bar = bar, source = source, age = 0 }
		damageMarks[attackerId] = mark
	end
	mark.source = source
	mark.age = 0
end

local function updateDamageMarks(dt: number)
	local cameraCFrame = workspace.CurrentCamera.CFrame
	-- Desde el personaje: la cámara está detrás y confundiría a un rival cercano.
	local character = localPlayer.Character
	local position = if character then character:GetPivot().Position else cameraCFrame.Position
	for attackerId, mark in damageMarks do
		mark.age += dt
		if mark.age >= DAMAGE_MARK_TIME then
			mark.frame:Destroy()
			damageMarks[attackerId] = nil
		else
			local offset = cameraCFrame:VectorToObjectSpace(mark.source - position)
			mark.frame.Rotation = math.deg(math.atan2(offset.X, -offset.Z))
			mark.bar.BackgroundTransparency = 0.1 + 0.9 * (mark.age / DAMAGE_MARK_TIME) ^ 2
		end
	end
end

-- Vida
local healthBar = create("Frame", {
	Name = "Health",
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -24),
	Size = UDim2.new(0.3, 0, 0, 24),
	BackgroundColor3 = DARK,
	BackgroundTransparency = 0.2,
	Parent = safeGui,
})
create("UISizeConstraint", { MaxSize = Vector2.new(320, 24), Parent = healthBar })
round(healthBar, UDim.new(0, 8))
local healthFill = create("Frame", {
	Name = "Fill",
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = Color3.fromRGB(80, 200, 110),
	Parent = healthBar,
})
round(healthFill, UDim.new(0, 8))
local healthText = create("TextLabel", {
	Name = "Value",
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold,
	TextSize = 16,
	TextColor3 = Color3.new(1, 1, 1),
	Parent = healthBar,
})

-- Hechizos. En celular son botones; en PC y control solo informan.
type Slot = { action: string, button: TextButton, cover: Frame, key: TextLabel, label: TextLabel }

local slots: { Slot } = {}
for _, entry in CombatConfig.Loadout do
	local button = create("TextButton", {
		Name = entry.Action,
		AnchorPoint = Vector2.new(1, 1),
		AutoButtonColor = false,
		ClipsDescendants = true,
		Text = "",
		Parent = safeGui,
	})
	local cover = create("Frame", {
		Name = "Cooldown",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		BackgroundColor3 = DARK,
		BackgroundTransparency = 0.3,
		Parent = button,
	})
	local text = {
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextColor3 = Color3.new(1, 1, 1),
		TextStrokeTransparency = 0.5,
		ZIndex = 2,
		Parent = button,
	}
	local key = create("TextLabel", text)
	key.Name = "Key"
	local label = create("TextLabel", text)
	label.Name = "Label"
	round(button, UDim.new(0, 12))
	round(cover, UDim.new(0, 12))
	table.insert(slots, {
		action = entry.Action,
		button = button,
		cover = cover,
		key = key,
		label = label,
	})
end

local deathText = create("TextLabel", {
	Name = "Respawning",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.4),
	Size = UDim2.fromOffset(320, 40),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold,
	TextSize = 26,
	TextColor3 = Color3.new(1, 1, 1),
	TextStrokeTransparency = 0.4,
	Visible = false,
	Parent = gui,
})

-- Tecla o botón de cada acción, para mostrarlo en pantalla.
local KEY_NAMES = {
	[Enum.PreferredInput.KeyboardAndMouse] = {
		PrimaryAttack = "Clic", SecondaryAttack = "Q", Defense = "E", Mobility = "F",
	},
	[Enum.PreferredInput.Gamepad] = {
		PrimaryAttack = "R2", SecondaryAttack = "L2", Defense = "L1", Mobility = "R1",
	},
}

-- Posición (desde la esquina inferior derecha) y tamaño de cada botón táctil.
-- Rodean el botón de salto de Roblox, que cambia de tamaño según la pantalla.
local SMALL_TOUCH = {
	PrimaryAttack = { -115, -30, 96 },
	SecondaryAttack = { -115, -136, 64 },
	Defense = { -189, -136, 64 },
	Mobility = { -28, -110, 64 },
}
local LARGE_TOUCH = {
	PrimaryAttack = { -200, -90, 140 },
	SecondaryAttack = { -200, -242, 88 },
	Defense = { -300, -242, 88 },
	Mobility = { -66, -224, 88 },
}
local SLOT_SIZE = 68
local SLOT_GAP = 8

local function updateLayout()
	local preferred = UserInputService.PreferredInput
	local isTouch = preferred == Enum.PreferredInput.Touch
	local viewport = workspace.CurrentCamera.ViewportSize
	local touch = if math.min(viewport.X, viewport.Y) <= 500 then SMALL_TOUCH else LARGE_TOUCH
	local keys = KEY_NAMES[preferred] or KEY_NAMES[Enum.PreferredInput.KeyboardAndMouse]

	-- En pantallas angostas la fila de hechizos llega al centro: la vida sube.
	local isCramped = not isTouch and viewport.X < 1000
	healthBar.Position = UDim2.new(0.5, 0, 1, if isCramped then -24 - SLOT_SIZE - SLOT_GAP else -24)

	for index, slot in slots do
		local button = slot.button
		if isTouch then
			local place = touch[slot.action]
			button.Position = UDim2.new(1, place[1], 1, place[2])
			button.Size = UDim2.fromOffset(place[3], place[3])
		else
			button.Position = UDim2.new(1, -24 - (#slots - index) * (SLOT_SIZE + SLOT_GAP), 1, -24)
			button.Size = UDim2.fromOffset(SLOT_SIZE, SLOT_SIZE)
		end
		button.Active = isTouch
		button.Interactable = isTouch

		slot.key.Visible = not isTouch
		slot.key.Text = keys[slot.action]
		slot.key.TextSize = 20
		slot.key.Size = UDim2.fromScale(1, 0.62)
		slot.label.TextSize = if isTouch then 14 else 12
		slot.label.Position = UDim2.fromScale(0, if isTouch then 0 else 0.6)
		slot.label.Size = UDim2.fromScale(1, if isTouch then 1 else 0.35)
	end
end

UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(updateLayout)
workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(updateLayout)
updateLayout()

local context = ReplicatedStorage:WaitForChild("Inputs"):WaitForChild("CombatContext")
for _, slot in slots do
	context:WaitForChild(slot.action):WaitForChild("TouchBinding").UIButton = slot.button
end

local lastHit = -math.huge
ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("SpellEffect").OnClientEvent:Connect(
	function(kind: string, data: any)
		if kind ~= "Impact" or data.damage <= 0 then
			return
		end
		if data.casterId == localPlayer.UserId then
			lastHit = os.clock()
		elseif data.victimId == localPlayer.UserId then
			local attacker = Players:GetPlayerByUserId(data.casterId)
			local character = attacker and attacker.Character
			showDamageFrom(data.casterId, if character then character:GetPivot().Position else data.position)
		end
	end
)

local diedAt: number? = nil

RunService.RenderStepped:Connect(function(dt)
	updateDamageMarks(dt)

	local character = localPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local health = if humanoid then humanoid.Health else 0
	local maxHealth = if humanoid then humanoid.MaxHealth else CombatConfig.MaxHealth
	healthFill.Size = UDim2.fromScale(math.clamp(health / maxHealth, 0, 1), 1)
	healthText.Text = `{math.ceil(health)}`

	if humanoid and health <= 0 then
		diedAt = diedAt or os.clock()
		local remaining = CombatConfig.RespawnTime - (os.clock() - (diedAt :: number))
		deathText.Text = `Reapareces en {math.max(1, math.ceil(remaining))}`
	else
		diedAt = nil
	end
	-- El selector y el podio ocupan la pantalla; en celular los botones los tapan.
	safeGui.Enabled = context.Enabled and RoundRules.getPhase() ~= "Results"
	deathText.Visible = diedAt ~= nil and RoundRules.getPhase() == "Round"
	crosshair.Visible = diedAt == nil

	local isHit = os.clock() - lastHit < HIT_FLASH_TIME
	crosshair.BackgroundColor3 = if isHit then HIT_COLOR else Color3.new(1, 1, 1)
	crosshair.Size = if isHit then UDim2.fromOffset(12, 12) else UDim2.fromOffset(6, 6)

	for _, slot in slots do
		local spellId = Loadout.get(localPlayer, slot.action)
		local spell = SpellConfig[spellId]
		local cooldown = InputController.getCooldown(spellId)
		slot.button.BackgroundColor3 = spell.Color
		slot.cover.Size = UDim2.fromScale(1, cooldown / spell.Cooldown)
		slot.label.Text = if cooldown > 0 then string.format("%.1f", cooldown) else spell.ShortName
	end
end)
