--!strict
-- Menú privado del dueño. Solo pide: OwnerService comprueba quién es y decide.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local CosmeticConfig = require(ReplicatedStorage:WaitForChild("Config"):WaitForChild("CosmeticConfig"))
local Cosmetics = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Cosmetics"))

local localPlayer = Players.LocalPlayer
local gui = script.Parent
local request = gui:WaitForChild("Request") :: RemoteEvent
local inputs = ReplicatedStorage:WaitForChild("Inputs")
local combatContext = inputs:WaitForChild("CombatContext")
local maxCoins = gui:GetAttribute("MaxCoins") :: number

local DARK = Color3.fromRGB(25, 22, 35)
local WHITE = Color3.new(1, 1, 1)
local GOLD = Color3.fromRGB(255, 205, 80)
local GRAY = Color3.fromRGB(170, 165, 185)
local VIOLET = Color3.fromRGB(120, 90, 180)
local CARD = Color3.fromRGB(50, 45, 68)

local AMOUNTS = { 100, 1000, 10000 }
local SECTIONS = {
	{ id = "Set", title = "Conjuntos" },
	{ id = "Wand", title = "Varitas" },
	{ id = "Hat", title = "Sombreros" },
	{ id = "Cape", title = "Capas" },
	{ id = "SpellColor", title = "Colores de hechizo" },
	{ id = "WalkTrail", title = "Estelas al caminar" },
	{ id = "KillEffect", title = "Efectos de eliminación" },
}
local CARD_HEIGHT = 44
local GAP = 8

local function create(className: string, properties: { [string]: any }): any
	local instance = Instance.new(className)
	for name, value in properties do
		(instance :: any)[name] = value
	end
	return instance
end

local function round(parent: Instance, radius: number)
	create("UICorner", { CornerRadius = UDim.new(0, radius), Parent = parent })
end

local function createText(parent: Instance, size: number, properties: { [string]: any }): TextLabel
	local label = create("TextLabel", {
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextSize = size,
		TextColor3 = WHITE,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = parent,
	})
	for name, value in properties do
		label[name] = value
	end
	return label
end

local function createButton(parent: Instance, text: string, properties: { [string]: any }): TextButton
	local button = create("TextButton", {
		BackgroundColor3 = VIOLET,
		Font = Enum.Font.GothamBold,
		TextSize = 14,
		TextColor3 = WHITE,
		Text = text,
		Parent = parent,
	})
	for name, value in properties do
		button[name] = value
	end
	round(button, 8)
	return button
end

-- 1234567 se escribe 1.234.567.
local function formatNumber(value: number): string
	local text = string.format("%d", value)
	local grouped = string.gsub(string.reverse(text), "(%d%d%d)", "%1.")
	return (string.gsub(string.reverse(grouped), "^%.", ""))
end

----------------------------------------------------------------------
-- Botón y panel, a la derecha para que se vea el personaje
----------------------------------------------------------------------
local openButton = createButton(gui, "Mi menú · P", {
	Name = "Open",
	Position = UDim2.fromOffset(128, 60), -- entre Opciones y el tiempo
	Size = UDim2.fromOffset(100, 34),
	BackgroundColor3 = DARK,
	BackgroundTransparency = 0.25,
	TextColor3 = GOLD,
})
local panel = create("Frame", {
	Name = "Panel",
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -8, 0.5, 40), -- bajo el tiempo, también en celular
	Size = UDim2.new(0.52, 0, 1, -100),
	BackgroundColor3 = DARK,
	BackgroundTransparency = 0.05,
	Active = true,
	Visible = false,
	Parent = gui,
})
create("UISizeConstraint", { MaxSize = Vector2.new(440, 520), Parent = panel })
round(panel, 14)
local balance = createText(panel, 16, {
	Name = "Balance",
	Position = UDim2.fromOffset(14, 8),
	Size = UDim2.new(1, -110, 0, 34),
	TextColor3 = GOLD,
})
local closeButton = createButton(panel, "Listo", {
	Name = "Close",
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -10, 0, 8),
	Size = UDim2.fromOffset(72, 34),
})
local list = create("ScrollingFrame", {
	Name = "List",
	Position = UDim2.fromOffset(12, 50),
	Size = UDim2.new(1, -18, 1, -60),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ScrollingDirection = Enum.ScrollingDirection.Y,
	ScrollBarThickness = 6,
	Parent = panel,
})
-- Deja lugar a la barra y al borde de lo que está puesto.
create("UIPadding", {
	PaddingLeft = UDim.new(0, 3),
	PaddingRight = UDim.new(0, 12),
	Parent = list,
})
local nextY = 0

local function addTitle(text: string)
	createText(list, 13, {
		Position = UDim2.fromOffset(0, nextY),
		Size = UDim2.new(1, 0, 0, 20),
		TextColor3 = GRAY,
		Text = text,
	})
	nextY += 24
end

----------------------------------------------------------------------
-- Monedas
----------------------------------------------------------------------
addTitle("Darme monedas")
for index, amount in AMOUNTS do
	local width = 1 / #AMOUNTS
	local button = createButton(list, `+{formatNumber(amount)}`, {
		Name = `Coins{amount}`,
		Position = UDim2.new((index - 1) * width, 0, 0, nextY),
		Size = UDim2.new(width, -6, 0, 36),
	})
	button.Activated:Connect(function()
		request:FireServer("Coins", amount)
	end)
end
nextY += 44
local amountBox = create("TextBox", {
	Name = "Amount",
	Position = UDim2.fromOffset(0, nextY),
	Size = UDim2.new(1, -96, 0, 36),
	BackgroundColor3 = CARD,
	Font = Enum.Font.GothamBold,
	TextSize = 14,
	TextColor3 = WHITE,
	PlaceholderText = "Otra cantidad",
	PlaceholderColor3 = GRAY,
	Text = "",
	ClearTextOnFocus = false,
	Parent = list,
})
round(amountBox, 8)
local giveButton = createButton(list, "Dar", {
	Name = "Give",
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -6, 0, nextY),
	Size = UDim2.fromOffset(82, 36),
})
nextY += 40
local HINT = `Un número entero, de 1 a {formatNumber(maxCoins)}.`
local hint = createText(list, 12, {
	Name = "Hint",
	Position = UDim2.fromOffset(0, nextY),
	Size = UDim2.new(1, 0, 0, 18),
	Font = Enum.Font.Gotham,
	TextColor3 = GRAY,
	Text = HINT,
})
nextY += 28

giveButton.Activated:Connect(function()
	-- Acepta 1.000 y 1 000, pero no 1.5.
	local text = string.gsub(amountBox.Text, "%s", "")
	if string.match(text, "^%d%d?%d?%.%d%d%d$") or string.match(text, "^%d%d?%d?%.%d%d%d%.%d%d%d$") then
		text = string.gsub(text, "%.", "")
	end
	local amount = if string.match(text, "^%d+$") then tonumber(text) else nil
	local isValid = amount ~= nil and amount >= 1 and amount <= maxCoins
	hint.TextColor3 = if isValid then GRAY else GOLD
	if isValid then
		amountBox.Text = ""
		request:FireServer("Coins", amount)
	end
end)

----------------------------------------------------------------------
-- Cosméticos
----------------------------------------------------------------------
type Card = { pieces: { string }, stroke: UIStroke, status: TextLabel }
local cards: { Card } = {}

local function isWorn(pieces: { string }): boolean
	for _, id in pieces do
		if Cosmetics.getWorn(localPlayer, CosmeticConfig.Cosmetics[id].Slot) ~= id then
			return false
		end
	end
	return true
end

local function addCard(id: string, name: string, pieces: { string }, index: number)
	local column, row = (index - 1) % 2, (index - 1) // 2
	local button = createButton(list, "", {
		Name = id,
		Position = UDim2.new(column / 2, 0, 0, nextY + row * (CARD_HEIGHT + GAP)),
		Size = UDim2.new(0.5, -6, 0, CARD_HEIGHT),
		BackgroundColor3 = CARD,
	})
	local stroke = create("UIStroke", {
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = GOLD,
		Thickness = 2,
		Parent = button,
	})
	createText(button, 13, {
		Position = UDim2.fromOffset(8, 5),
		Size = UDim2.new(1, -16, 0, 18),
		Text = name,
	})
	local status = createText(button, 11, {
		Name = "Status",
		Position = UDim2.fromOffset(8, 23),
		Size = UDim2.new(1, -16, 0, 16),
	})
	table.insert(cards, { pieces = pieces, stroke = stroke, status = status })
	button.Activated:Connect(function()
		request:FireServer("Wear", id, not isWorn(pieces))
	end)
end

for _, section in SECTIONS do
	addTitle(section.title)
	local entries: { { id: string, name: string, pieces: { string } } } = {}
	if section.id == "Set" then
		for id, set in CosmeticConfig.Sets do
			table.insert(entries, { id = id, name = set.DisplayName, pieces = set.Pieces })
		end
	else
		for id, cosmetic in CosmeticConfig.Cosmetics do
			if cosmetic.Slot == section.id then
				table.insert(entries, { id = id, name = cosmetic.DisplayName, pieces = { id } })
			end
		end
	end
	table.sort(entries, function(a, b)
		return a.name < b.name
	end)
	for index, entry in entries do
		addCard(entry.id, entry.name, entry.pieces, index)
	end
	nextY += math.ceil(#entries / 2) * (CARD_HEIGHT + GAP) + 6
end
list.CanvasSize = UDim2.fromOffset(0, nextY)

local function update()
	local coins = (localPlayer:GetAttribute("Coins") :: number?) or 0
	local hasFailed = localPlayer:GetAttribute("DataState") == "Failed"
	balance.Text = `{formatNumber(coins)} monedas` .. (if hasFailed then " · sin guardar" else "")
	for _, card in cards do
		local worn = isWorn(card.pieces)
		card.stroke.Enabled = worn
		card.status.Text = if worn then "Puesto · toca para quitar" else "Toca para ponértelo"
		card.status.TextColor3 = if worn then GOLD else GRAY
	end
end

----------------------------------------------------------------------
-- Abrir y cerrar. Como los otros paneles: abierto, no se lanzan hechizos.
----------------------------------------------------------------------
local function setOpen(isOpen: boolean)
	if isOpen == panel.Visible or (isOpen and not combatContext.Enabled) then
		return -- ya está así, o hay otro panel abierto
	end
	panel.Visible = isOpen
	combatContext.Enabled = not isOpen
	ProximityPromptService.Enabled = not isOpen
	hint.TextColor3 = GRAY
	if isOpen then
		update()
	else
		amountBox:ReleaseFocus()
	end
	local usesGamepad = UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
	GuiService.SelectedObject = if isOpen and usesGamepad then closeButton else nil
end

local function toggle()
	setOpen(not panel.Visible)
end

-- La tecla se crea aquí para que no exista en el juego de los demás.
local context = create("InputContext", { Name = "OwnerContext", Priority = 2100 })
local toggleAction = create("InputAction", {
	Name = "ToggleOwnerMenu",
	Type = Enum.InputActionType.Bool,
	Parent = context,
})
create("InputBinding", { Name = "KeyboardBinding", KeyCode = Enum.KeyCode.P, Parent = toggleAction })
context.Parent = inputs
toggleAction.Pressed:Connect(function()
	-- No mientras se escribe en el chat.
	if not UserInputService:GetFocusedTextBox() then
		toggle()
	end
end)
openButton.Activated:Connect(toggle)
closeButton.Activated:Connect(toggle)
localPlayer.AttributeChanged:Connect(function()
	if panel.Visible then
		update()
	end
end)

local function updateHint()
	local isTouch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	openButton.Text = if isTouch then "Mi menú" else "Mi menú · P"
end
UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(updateHint)
updateHint()
