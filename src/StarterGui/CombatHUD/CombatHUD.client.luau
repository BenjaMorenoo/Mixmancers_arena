--!strict
-- Mira y marca de acierto, dirección del daño recibido, vida, aviso de cada
-- eliminación y los cuatro hechizos con su recarga.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local CombatConfig = require(ReplicatedStorage:WaitForChild("Config"):WaitForChild("CombatConfig"))
local FeelConfig = require(ReplicatedStorage.Config:WaitForChild("FeelConfig"))
local ProgressConfig = require(ReplicatedStorage.Config:WaitForChild("ProgressConfig"))
local SpellConfig = require(ReplicatedStorage.Config:WaitForChild("SpellConfig"))
local Loadout = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Loadout"))
local RoundRules = require(ReplicatedStorage.Shared:WaitForChild("RoundRules"))

local localPlayer = Players.LocalPlayer
local gui = script.Parent
local playerScripts = localPlayer:WaitForChild("PlayerScripts")
local InputController = require(playerScripts:WaitForChild("InputController"))
local Options = require(playerScripts:WaitForChild("Options"))
local SoundController = require(playerScripts:WaitForChild("SoundController"))

local HIT_FLASH_TIME = 0.15
local DAMAGE_MARK_TIME = 1.2
local HIT_COLOR = Color3.fromRGB(255, 70, 60)
local GOLD = Color3.fromRGB(255, 205, 80)
local WHITE = Color3.new(1, 1, 1)
local MARKER_TIME = 0.22
local KILL_MARKER_TIME = 0.5
local BANNER_TIME = 1.8
local EDGE_TIME = 0.5
-- Fracción de la vida total que baja por segundo el resto claro de la barra.
local LOST_HEALTH_SPEED = 0.6
local LOST_HEALTH_DELAY = 0.35
local HEALTH_COLORS = {
	Good = Color3.fromRGB(80, 200, 110),
	Half = Color3.fromRGB(240, 180, 60),
	Low = Color3.fromRGB(235, 70, 60),
}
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

-- Bordes rojos al recibir un golpe, y con poca vida.
local edges: { Frame } = {}
for _, side in {
	{ size = UDim2.fromScale(1, 0.2), position = UDim2.fromScale(0, 0), rotation = 90 },
	{ size = UDim2.fromScale(1, 0.2), position = UDim2.fromScale(0, 0.8), rotation = -90 },
	{ size = UDim2.fromScale(0.14, 1), position = UDim2.fromScale(0, 0), rotation = 0 },
	{ size = UDim2.fromScale(0.14, 1), position = UDim2.fromScale(0.86, 0), rotation = 180 },
} do
	local edge = create("Frame", {
		Name = "HurtEdge",
		Position = side.position,
		Size = side.size,
		BackgroundColor3 = Color3.fromRGB(210, 20, 30),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 0,
		Parent = gui,
	})
	create("UIGradient", {
		Rotation = side.rotation,
		Transparency = NumberSequence.new(0, 1),
		Parent = edge,
	})
	table.insert(edges, edge)
end
local hurtAge = math.huge
local hurtForce = 0

local function updateEdges(dt: number, healthFraction: number)
	hurtAge += dt
	local shown = hurtForce * math.max(0, 1 - hurtAge / EDGE_TIME)
	if healthFraction > 0 and healthFraction <= FeelConfig.LowHealth then
		-- Un latido lento; con destellos reducidos queda fijo.
		local pulse = if Options.values.ReduceFlashes then 0.5 else 0.5 + 0.5 * math.sin(os.clock() * 5)
		shown = math.max(shown, 0.2 + 0.2 * pulse)
	end
	if Options.values.ReduceFlashes then
		shown *= 0.6
	end
	for _, edge in edges do
		edge.BackgroundTransparency = 1 - shown
		edge.Visible = shown > 0.01
	end
end

-- Marca de acierto: cuatro rayas en cruz alrededor de la mira.
local marker = create("Frame", {
	Name = "HitMarker",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(0, 0),
	BackgroundTransparency = 1,
	Visible = false,
	Parent = gui,
})
local markerBars: { { bar: Frame, stroke: UIStroke, direction: Vector2 } } = {}
for index = 1, 4 do
	local angle = 45 + (index - 1) * 90
	local bar = create("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(11, 3),
		Rotation = angle,
		BorderSizePixel = 0,
		Parent = marker,
	})
	local stroke = create("UIStroke", { Color = Color3.new(0, 0, 0), Parent = bar })
	local direction = Vector2.new(math.cos(math.rad(angle)), math.sin(math.rad(angle)))
	table.insert(markerBars, { bar = bar, stroke = stroke, direction = direction })
end
local markerAge = math.huge
local markerTime = MARKER_TIME

local function showMarker(color: Color3, time: number)
	-- El golpe que elimina llega junto con la eliminación: manda la marca mayor.
	if time < markerTime and markerAge < 0.1 then
		return
	end
	markerAge, markerTime = 0, time
	for _, item in markerBars do
		item.bar.BackgroundColor3 = color
	end
end

local function updateMarker(dt: number)
	markerAge += dt
	local progress = markerAge / markerTime
	marker.Visible = progress < 1
	if progress >= 1 then
		return
	end
	local isKill = markerTime == KILL_MARKER_TIME
	-- Se cierra de golpe sobre la mira y se borra.
	local reach = (if isKill then 17 else 13) + 12 * (1 - math.min(1, progress * 4)) ^ 2
	for _, item in markerBars do
		item.bar.Position = UDim2.fromOffset(item.direction.X * reach, item.direction.Y * reach)
		item.bar.Size = UDim2.fromOffset(if isKill then 16 else 11, if isKill then 4 else 3)
		local transparency = math.clamp(progress * 2 - 1, 0, 1)
		item.bar.BackgroundTransparency = transparency
		item.stroke.Transparency = 0.5 + 0.5 * transparency
	end
end

-- "Eliminaste a…", bajo la mira.
local banner = create("Frame", {
	Name = "KillBanner",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.66),
	Size = UDim2.fromOffset(300, 60),
	BackgroundColor3 = Color3.fromRGB(25, 22, 35),
	BorderSizePixel = 0,
	Visible = false,
	Parent = gui,
})
create("UICorner", { CornerRadius = UDim.new(0, 8), Parent = banner })
local bannerScale = create("UIScale", { Parent = banner })
local bannerLabels: { TextLabel } = {}
for index, style in { { 22, WHITE, 28 }, { 15, GOLD, 20 } } do
	table.insert(bannerLabels, create("TextLabel", {
		Position = UDim2.fromOffset(8, 5 + (index - 1) * 28),
		Size = UDim2.new(1, -16, 0, style[3]),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextSize = style[1],
		TextColor3 = style[2],
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = banner,
	}))
end
local bannerAge = math.huge

local function showBanner(title: string, coins: number)
	bannerLabels[1].Text = title
	bannerLabels[2].Text = `+{coins} monedas`
	-- En un teléfono, bajo la mira están los botones: el aviso va arriba.
	banner.Position = UDim2.fromScale(0.5, if gui.AbsoluteSize.Y < 500 then 0.34 else 0.66)
	bannerAge = 0
end

local function updateBanner(dt: number)
	bannerAge += dt
	local progress = bannerAge / BANNER_TIME
	banner.Visible = progress < 1
	if progress < 1 then
		bannerScale.Scale = 1 + 0.5 * (1 - math.min(1, progress * 9)) ^ 2
		local fade = math.clamp(progress * 4 - 3, 0, 1)
		banner.BackgroundTransparency = 0.35 + 0.65 * fade
		for _, label in bannerLabels do
			label.TextTransparency = fade
			label.TextStrokeTransparency = 0.4 + 0.6 * fade
		end
	end
end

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
local healthScale = create("UIScale", { Parent = healthBar })
-- Lo que se acaba de perder queda en claro un momento.
local lostFill = create("Frame", {
	Name = "Lost",
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = Color3.fromRGB(255, 235, 215),
	Parent = healthBar,
})
round(lostFill, UDim.new(0, 8))
local healthFill = create("Frame", {
	Name = "Fill",
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = HEALTH_COLORS.Good,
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

local shownHealth, lostHealth, lostAge = 1, 1, math.huge

-- Sin personaje, por ejemplo al cambiar de zona, la barra se vacía sin avisar golpe.
local function updateHealth(dt: number, fraction: number, hasCharacter: boolean)
	if hasCharacter and fraction < shownHealth - 0.001 then
		-- El tamaño del golpe se nota también en la barra y en los bordes.
		hurtForce = math.clamp(0.35 + (shownHealth - fraction) * 1.5, 0, 0.8)
		hurtAge = 0
		lostAge = 0
	end
	shownHealth = fraction
	lostAge += dt
	if lostAge > LOST_HEALTH_DELAY then
		lostHealth -= LOST_HEALTH_SPEED * dt
	end
	lostHealth = math.max(lostHealth, fraction)
	healthFill.Size = UDim2.fromScale(fraction, 1)
	healthFill.BackgroundColor3 = if fraction <= FeelConfig.LowHealth
		then HEALTH_COLORS.Low
		elseif fraction <= 0.6 then HEALTH_COLORS.Half
		else HEALTH_COLORS.Good
	lostFill.Size = UDim2.fromScale(lostHealth, 1)
	lostFill.Visible = lostHealth > fraction + 0.001
	healthScale.Scale = 1 + 0.12 * math.max(0, 1 - hurtAge / 0.2)
end

-- Hechizos. En celular son botones; en PC y control solo informan.
type Slot = {
	action: string,
	button: TextButton,
	cover: Frame,
	key: TextLabel,
	label: TextLabel,
	scale: UIScale,
	shine: Frame,
	cooldown: number, -- la del cuadro anterior
	spellId: string,
	pressAge: number,
	deniedAge: number,
	readyAge: number,
}
local PRESS_TIME = 0.15
local DENIED_TIME = 0.25
local READY_TIME = 0.35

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
	local shine = create("Frame", {
		Name = "Shine",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = WHITE,
		BackgroundTransparency = 1,
		ZIndex = 3,
		Parent = button,
	})
	round(shine, UDim.new(0, 12))
	table.insert(slots, {
		action = entry.Action,
		button = button,
		cover = cover,
		key = key,
		label = label,
		scale = create("UIScale", { Parent = button }),
		shine = shine,
		cooldown = 0,
		spellId = "",
		pressAge = math.huge,
		deniedAge = math.huge,
		readyAge = math.huge,
	})
end

InputController.onPressed(function(action: string, isAccepted: boolean)
	for _, slot in slots do
		if slot.action == action then
			if isAccepted then
				slot.pressAge = 0
			else
				slot.deniedAge = 0
			end
		end
	end
end)

-- Se hunde al lanzar, tiembla si aún no se puede y brilla al quedar listo.
local function updateSlotFeel(slot: Slot, dt: number, spellId: string, cooldown: number)
	local hasFinished = slot.spellId == spellId and slot.cooldown > 0 and cooldown <= 0
	-- Al cambiar de fase las recargas se borran de golpe: eso no se avisa.
	if hasFinished and slot.cooldown < 0.2 then
		slot.readyAge = 0
		if SpellConfig[spellId].Cooldown >= FeelConfig.ReadySoundCooldown then
			SoundController.playLocal("Ready")
		end
	end
	slot.spellId = spellId
	slot.cooldown = cooldown
	slot.pressAge += dt
	slot.deniedAge += dt
	slot.readyAge += dt
	local press = math.max(0, 1 - slot.pressAge / PRESS_TIME)
	local denied = math.max(0, 1 - slot.deniedAge / DENIED_TIME)
	local ready = math.max(0, 1 - slot.readyAge / READY_TIME)
	slot.scale.Scale = 1 - 0.14 * press + 0.14 * ready ^ 2
	slot.button.Rotation = if denied > 0 then 5 * denied * math.sin(slot.deniedAge * 50) else 0
	slot.shine.BackgroundTransparency = 1 - (if Options.values.ReduceFlashes then 0.25 else 0.6) * ready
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
		if kind ~= "Impact" then
			return
		elseif data.blocked and data.casterId == localPlayer.UserId then
			showMarker(GOLD, MARKER_TIME)
		end
		if data.damage <= 0 then
			return
		end
		if data.casterId == localPlayer.UserId then
			lastHit = os.clock()
			showMarker(WHITE, MARKER_TIME)
		elseif data.victimId == localPlayer.UserId then
			local attacker = Players:GetPlayerByUserId(data.casterId)
			local character = attacker and attacker.Character
			showDamageFrom(data.casterId, if character then character:GetPivot().Position else data.position)
		end
	end
)

-- Las monedas ya las pagó el servidor: aquí solo se muestran.
ReplicatedStorage.Remotes:WaitForChild("RoundEvent").OnClientEvent:Connect(function(kind: string, data: any)
	if kind == "Elimination" and data.killerId == localPlayer.UserId and data.victimId ~= localPlayer.UserId then
		showMarker(HIT_COLOR, KILL_MARKER_TIME)
		showBanner(`Eliminaste a {data.victimName}`, ProgressConfig.Coins.Kill)
	end
end)
local lastAssists = (localPlayer:GetAttribute("Assists") :: number?) or 0
localPlayer:GetAttributeChangedSignal("Assists"):Connect(function()
	local assists = (localPlayer:GetAttribute("Assists") :: number?) or 0
	if assists > lastAssists then
		showBanner("Asistencia", ProgressConfig.Coins.Assist)
	end
	lastAssists = assists
end)

-- La mira se abre un poco al lanzar.
local castAge = math.huge
InputController.onPressed(function(_action: string, isAccepted: boolean)
	if isAccepted then
		castAge = 0
	end
end)

local diedAt: number? = nil

RunService.RenderStepped:Connect(function(dt)
	updateDamageMarks(dt)

	local character = localPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local health = if humanoid then humanoid.Health else 0
	local maxHealth = if humanoid then humanoid.MaxHealth else CombatConfig.MaxHealth
	local healthFraction = math.clamp(health / maxHealth, 0, 1)
	updateHealth(dt, healthFraction, humanoid ~= nil)
	updateEdges(dt, healthFraction)
	updateMarker(dt)
	updateBanner(dt)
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
	castAge += dt
	local size = if isHit then 12 else 6 + 6 * math.max(0, 1 - castAge / 0.2)
	crosshair.Size = UDim2.fromOffset(size, size)

	for _, slot in slots do
		local spellId = Loadout.get(localPlayer, slot.action)
		local spell = SpellConfig[spellId]
		local cooldown = InputController.getCooldown(spellId)
		updateSlotFeel(slot, dt, spellId, cooldown)
		slot.button.BackgroundColor3 = spell.Color
		slot.cover.Size = UDim2.fromScale(1, cooldown / spell.Cooldown)
		slot.label.Text = if cooldown > 0 then string.format("%.1f", cooldown) else spell.ShortName
	end
end)
