--!strict
-- Grimorio del lobby (selector de hechizos, compras y álbum de mezclas) y tabla
-- de líderes.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local CombatConfig = require(ReplicatedStorage:WaitForChild("Config"):WaitForChild("CombatConfig"))
local ComboConfig = require(ReplicatedStorage.Config:WaitForChild("ComboConfig"))
local SpellConfig = require(ReplicatedStorage.Config:WaitForChild("SpellConfig"))
local Loadout = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Loadout"))

local localPlayer = Players.LocalPlayer
local gui = script.Parent
local combatContext = ReplicatedStorage:WaitForChild("Inputs"):WaitForChild("CombatContext")
local selectSpell = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("SelectSpell")
local buySpell = ReplicatedStorage.Remotes:WaitForChild("BuySpell")

local DARK = Color3.fromRGB(25, 22, 35)
local WHITE = Color3.new(1, 1, 1)
local GOLD = Color3.fromRGB(255, 205, 80)
local GRAY = Color3.fromRGB(170, 165, 185)
local VIOLET = Color3.fromRGB(120, 90, 180)
local CARD = Color3.fromRGB(50, 45, 68)
local LOCKED_CARD = Color3.fromRGB(35, 32, 46)
local ROW_HEIGHT = 90
-- Segundos para confirmar una compra con un segundo toque.
local CONFIRM_TIME = 3
local BOARD_ROWS = 6
local BOARD_REFRESH = 1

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
		TextSize = 15,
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

----------------------------------------------------------------------
-- Grimorio
----------------------------------------------------------------------
local panel = create("Frame", {
	Name = "SpellSelector",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0.5, 0, 0.5, 40), -- bajo el tiempo, también en celular
	Size = UDim2.new(0.94, 0, 1, -100),
	BackgroundColor3 = DARK,
	BackgroundTransparency = 0.05,
	Active = true,
	Visible = false,
	Parent = gui,
})
create("UISizeConstraint", { MaxSize = Vector2.new(720, 450), Parent = panel })
round(panel, 14)
local coinsText = createText(panel, 15, {
	Name = "Coins",
	Position = UDim2.fromOffset(224, 8),
	Size = UDim2.new(1, -338, 0, 36),
	TextColor3 = GOLD,
	TextXAlignment = Enum.TextXAlignment.Center,
})
local closeButton = createButton(panel, "Listo", {
	Name = "Close",
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -12, 0, 8),
	Size = UDim2.fromOffset(90, 36),
})

type Page = { tab: TextButton, frame: ScrollingFrame }
local pages: { Page } = {}

local function showPage(shown: Page)
	for _, page in pages do
		page.frame.Visible = page == shown
		page.tab.BackgroundColor3 = if page == shown then VIOLET else CARD
	end
end

local function createPage(name: string, title: string): ScrollingFrame
	local frame = create("ScrollingFrame", {
		Name = name,
		Position = UDim2.fromOffset(0, 52),
		Size = UDim2.new(1, 0, 1, -60),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 6,
		Parent = panel,
	})
	local tab = createButton(panel, title, {
		Name = `{name}Tab`,
		Position = UDim2.fromOffset(12 + #pages * 106, 8),
		Size = UDim2.fromOffset(100, 36),
	})
	local page = { tab = tab, frame = frame }
	table.insert(pages, page)
	tab.Activated:Connect(function()
		showPage(page)
	end)
	return frame
end
local spellsPage = createPage("Spells", "Hechizos")
local albumPage = createPage("Album", "Álbum")

type Option = { action: string, spellId: string, button: TextButton, stroke: UIStroke, status: TextLabel }
local options: { Option } = {}
local confirming: Option? = nil

local function getCoins(): number
	return (localPlayer:GetAttribute("Coins") :: number?) or 0
end

local function owns(spellId: string): boolean
	return SpellConfig[spellId].Price == nil or localPlayer:GetAttribute(`Owns_{spellId}`) == true
end

local function getStatus(option: Option): (string, Color3)
	if owns(option.spellId) then
		return if Loadout.get(localPlayer, option.action) == option.spellId then "Equipado" else "", GOLD
	end
	local price = SpellConfig[option.spellId].Price :: number
	local missing = price - getCoins()
	if missing > 0 then
		return `{price} monedas (faltan {missing})`, GRAY
	elseif confirming == option then
		return `¿Confirmar por {price}?`, WHITE
	end
	return `Comprar: {price} monedas`, GOLD
end

local function update()
	local hasFailed = localPlayer:GetAttribute("DataState") == "Failed"
	coinsText.Text = `{getCoins()} monedas` .. (if hasFailed then " · sin guardar" else "")
	for _, option in options do
		option.stroke.Enabled = Loadout.get(localPlayer, option.action) == option.spellId
		option.button.BackgroundColor3 = if owns(option.spellId) then CARD else LOCKED_CARD
		option.status.Text, option.status.TextColor3 = getStatus(option)
	end
end

local function onOptionActivated(option: Option)
	if owns(option.spellId) then
		selectSpell:FireServer(option.action, option.spellId)
	elseif getCoins() < (SpellConfig[option.spellId].Price :: number) then
		return
	elseif confirming == option then
		confirming = nil
		buySpell:FireServer(option.spellId)
	else
		confirming = option
		task.delay(CONFIRM_TIME, function()
			if confirming == option then
				confirming = nil
				update()
			end
		end)
	end
	update()
end

local function createOption(column: Frame, order: number, action: string, spellId: string)
	local spell = SpellConfig[spellId]
	local button = create("TextButton", {
		Name = spellId,
		Position = UDim2.fromOffset(0, 24 + (order - 1) * ROW_HEIGHT),
		Size = UDim2.new(1, 0, 0, ROW_HEIGHT - 6),
		Text = "",
		Parent = column,
	})
	round(button, 10)
	local stroke = create("UIStroke", {
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = GOLD,
		Thickness = 3,
		Enabled = false,
		Parent = button,
	})
	createText(button, 14, {
		Name = "SpellName",
		Position = UDim2.fromOffset(8, 5),
		Size = UDim2.new(1, -16, 0, 18),
		TextColor3 = spell.Color,
		Text = spell.DisplayName,
	})
	createText(button, 12, {
		Name = "Description",
		Position = UDim2.fromOffset(8, 24),
		Size = UDim2.new(1, -16, 0, 38),
		Font = Enum.Font.Gotham,
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		Text = `{spell.Description}\nRecarga: {string.gsub(tostring(spell.Cooldown), "%.", ",")} s`,
	})
	local status = createText(button, 11, {
		Name = "Status",
		Position = UDim2.fromOffset(8, 64),
		Size = UDim2.new(1, -12, 0, 16),
	})
	local option = { action = action, spellId = spellId, button = button, stroke = stroke, status = status }
	button.Activated:Connect(function()
		onOptionActivated(option)
	end)
	table.insert(options, option)
end

-- Primero los iniciales y después por precio.
local spellIds = {}
for spellId in SpellConfig do
	table.insert(spellIds, spellId)
end
table.sort(spellIds, function(a, b)
	local priceA, priceB = SpellConfig[a].Price or 0, SpellConfig[b].Price or 0
	if priceA ~= priceB then
		return priceA < priceB
	end
	return a < b
end)

for index, slot in CombatConfig.Loadout do
	local width = 1 / #CombatConfig.Loadout
	local column = create("Frame", {
		Name = slot.Action,
		Position = UDim2.new((index - 1) * width, 8, 0, 0),
		Size = UDim2.new(width, -16, 0, 0),
		BackgroundTransparency = 1,
		Parent = spellsPage,
	})
	createText(column, 13, {
		Name = "SlotName",
		Size = UDim2.new(1, 0, 0, 20),
		TextXAlignment = Enum.TextXAlignment.Center,
		Text = slot.DisplayName,
	})
	local order = 0
	for _, spellId in spellIds do
		if SpellConfig[spellId].Category == slot.Category then
			order += 1
			createOption(column, order, slot.Action, spellId)
		end
	end
	column.Size = UDim2.new(width, -16, 0, 24 + order * ROW_HEIGHT)
end

-- Álbum: una ficha por mezcla. Las que faltan no revelan su receta.
local comboIds = {}
for comboId in ComboConfig.Combos do
	table.insert(comboIds, comboId)
end
table.sort(comboIds)

for index, comboId in comboIds do
	local combo = ComboConfig.Combos[comboId]
	local card = create("Frame", {
		Name = comboId,
		Position = UDim2.fromOffset(16, (index - 1) * 84),
		Size = UDim2.new(1, -32, 0, 76),
		Parent = albumPage,
	})
	round(card, 10)
	local name = createText(card, 18, { Position = UDim2.fromOffset(14, 8), Size = UDim2.new(1, -28, 0, 24) })
	local recipe = createText(card, 13, { Position = UDim2.fromOffset(14, 32), Size = UDim2.new(1, -28, 0, 18) })
	local description = createText(card, 13, {
		Position = UDim2.fromOffset(14, 50),
		Size = UDim2.new(1, -28, 0, 18),
		Font = Enum.Font.Gotham,
	})
	local function updateCard()
		local isFound = localPlayer:GetAttribute(`Found_{comboId}`) == true
		local first, second = ComboConfig.Elements[combo.Elements[1]], ComboConfig.Elements[combo.Elements[2]]
		card.BackgroundColor3 = if isFound then CARD else LOCKED_CARD
		name.Text = if isFound then combo.DisplayName else "???"
		name.TextColor3 = if isFound then combo.Color else GRAY
		recipe.Text = if isFound then `{first.DisplayName} + {second.DisplayName}` else "Mezcla sin descubrir"
		recipe.TextColor3 = if isFound then GOLD else GRAY
		description.Text = if isFound
			then combo.Description
			else "Impacta con un elemento sobre el rastro de otro."
	end
	localPlayer:GetAttributeChangedSignal(`Found_{comboId}`):Connect(updateCard)
	updateCard()
end

showPage(pages[1])
localPlayer.AttributeChanged:Connect(update)
update()

-- Mientras está abierto no se lanzan hechizos y CameraController suelta el cursor.
local function setOpen(isOpen: boolean)
	panel.Visible = isOpen
	combatContext.Enabled = not isOpen
	local usesGamepad = UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
	GuiService.SelectedObject = if isOpen and usesGamepad then closeButton else nil
end

closeButton.Activated:Connect(function()
	setOpen(false)
end)
UserInputService.InputBegan:Connect(function(input)
	if panel.Visible and input.KeyCode == Enum.KeyCode.ButtonB then
		setOpen(false)
	end
end)
ProximityPromptService.PromptTriggered:Connect(function(prompt)
	if prompt.Name == "SpellSelectorPrompt" then
		setOpen(not panel.Visible)
	end
end)
localPlayer:GetAttributeChangedSignal("Zone"):Connect(function()
	if panel.Visible then
		setOpen(false)
	end
end)

----------------------------------------------------------------------
-- Tabla de líderes, dibujada sobre la pared del lobby
----------------------------------------------------------------------
local board = create("SurfaceGui", {
	Name = "Leaderboard",
	Adornee = workspace:WaitForChild("Lobby"):WaitForChild("Leaderboard"),
	Face = Enum.NormalId.Front,
	SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud,
	PixelsPerStud = 40,
	ResetOnSpawn = false,
	Parent = gui.Parent,
})

local function createCell(row: number, x: number, width: number, alignment: Enum.TextXAlignment): TextLabel
	return create("TextLabel", {
		Position = UDim2.fromScale(x, row / (BOARD_ROWS + 1)),
		Size = UDim2.fromScale(width, 1 / (BOARD_ROWS + 1)),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextSize = 36,
		TextColor3 = if row == 0 then GOLD else WHITE,
		TextXAlignment = alignment,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Text = "",
		Parent = board,
	})
end

local rows = {}
for row = 0, BOARD_ROWS do
	rows[row] = {
		name = createCell(row, 0.04, 0.44, Enum.TextXAlignment.Left),
		wins = createCell(row, 0.48, 0.2, Enum.TextXAlignment.Center),
		kills = createCell(row, 0.68, 0.28, Enum.TextXAlignment.Center),
	}
end
rows[0].name.Text = "Líderes del servidor"
rows[0].wins.Text = "Victorias"
rows[0].kills.Text = "Eliminaciones"

local function getStat(player: Player, stat: string): number
	return (player:GetAttribute(stat) :: number?) or 0
end

local function updateBoard()
	local players = Players:GetPlayers()
	table.sort(players, function(a, b)
		local winsA, winsB = getStat(a, "Wins"), getStat(b, "Wins")
		if winsA ~= winsB then
			return winsA > winsB
		end
		local killsA, killsB = getStat(a, "TotalKills"), getStat(b, "TotalKills")
		if killsA ~= killsB then
			return killsA > killsB
		end
		return a.UserId < b.UserId
	end)
	for row = 1, BOARD_ROWS do
		local player = players[row]
		rows[row].name.Text = if player then `{row}. {player.DisplayName}` else ""
		rows[row].wins.Text = if player then tostring(getStat(player, "Wins")) else ""
		rows[row].kills.Text = if player then tostring(getStat(player, "TotalKills")) else ""
	end
end

while true do
	updateBoard()
	task.wait(BOARD_REFRESH)
end
