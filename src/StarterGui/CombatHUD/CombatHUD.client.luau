--!strict
-- Mira, vida, recarga y botón de ataque para celular.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local CombatConfig = require(ReplicatedStorage:WaitForChild("Config"):WaitForChild("CombatConfig"))
local SpellConfig = require(ReplicatedStorage.Config:WaitForChild("SpellConfig"))

local localPlayer = Players.LocalPlayer
local gui = script.Parent
local InputController = require(localPlayer:WaitForChild("PlayerScripts"):WaitForChild("InputController"))

local SPELL_ID = "Fireball"
local HIT_FLASH_TIME = 0.15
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

-- Hechizo. En celular es el botón de ataque; en PC y control solo informa.
local spellButton = create("TextButton", {
	Name = "PrimaryAttack",
	AnchorPoint = Vector2.new(1, 1),
	BackgroundColor3 = SpellConfig[SPELL_ID].Color,
	AutoButtonColor = false,
	ClipsDescendants = true,
	Text = "",
	Parent = safeGui,
})
local cooldownCover = create("Frame", {
	Name = "Cooldown",
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.fromScale(0, 1),
	BackgroundColor3 = DARK,
	BackgroundTransparency = 0.3,
	Parent = spellButton,
})
local spellText = create("TextLabel", {
	Name = "Label",
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold,
	TextSize = 16,
	TextWrapped = true,
	TextColor3 = Color3.new(1, 1, 1),
	ZIndex = 2,
	Parent = spellButton,
})
round(spellButton, UDim.new(0, 12))
round(cooldownCover, UDim.new(0, 12))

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

local inputLabel = ""

local function updateLayout()
	local preferred = UserInputService.PreferredInput
	local isTouch = preferred == Enum.PreferredInput.Touch
	if isTouch then
		-- Queda a la izquierda del botón de salto de Roblox, que cambia de
		-- tamaño según la pantalla.
		local viewport = workspace.CurrentCamera.ViewportSize
		local isSmall = math.min(viewport.X, viewport.Y) <= 500
		spellButton.Size = if isSmall then UDim2.fromOffset(96, 96) else UDim2.fromOffset(140, 140)
		spellButton.Position = if isSmall then UDim2.new(1, -115, 1, -30) else UDim2.new(1, -200, 1, -90)
		inputLabel = "Fuego"
	else
		spellButton.Size = UDim2.fromOffset(72, 72)
		spellButton.Position = UDim2.new(1, -24, 1, -24)
		inputLabel = if preferred == Enum.PreferredInput.Gamepad then "R2" else "Clic"
	end
	spellButton.Active = isTouch
	spellButton.Interactable = isTouch
end

UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(updateLayout)
workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(updateLayout)
updateLayout()

ReplicatedStorage:WaitForChild("Inputs")
	:WaitForChild("CombatContext")
	:WaitForChild("PrimaryAttack")
	:WaitForChild("TouchBinding").UIButton = spellButton

local lastHit = -math.huge
ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("SpellEffect").OnClientEvent:Connect(
	function(kind: string, data: any)
		if kind == "Impact" and data.casterId == localPlayer.UserId and data.damage > 0 then
			lastHit = os.clock()
		end
	end
)

local diedAt: number? = nil

RunService.RenderStepped:Connect(function()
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
	deathText.Visible = diedAt ~= nil
	crosshair.Visible = diedAt == nil

	local isHit = os.clock() - lastHit < HIT_FLASH_TIME
	crosshair.BackgroundColor3 = if isHit then HIT_COLOR else Color3.new(1, 1, 1)
	crosshair.Size = if isHit then UDim2.fromOffset(12, 12) else UDim2.fromOffset(6, 6)

	local cooldown = InputController.getCooldown(SPELL_ID)
	cooldownCover.Size = UDim2.fromScale(1, cooldown / SpellConfig[SPELL_ID].Cooldown)
	spellText.Text = if cooldown > 0 then string.format("%.1f", cooldown) else inputLabel
end)
