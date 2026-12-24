--!strict
-- Selector de hechizos y tabla de líderes del lobby.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local CombatConfig = require(ReplicatedStorage:WaitForChild("Config"):WaitForChild("CombatConfig"))
local SpellConfig = require(ReplicatedStorage.Config:WaitForChild("SpellConfig"))
local Loadout = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Loadout"))

local localPlayer = Players.LocalPlayer
local gui = script.Parent
local combatContext = ReplicatedStorage:WaitForChild("Inputs"):WaitForChild("CombatContext")
local selectSpell = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("SelectSpell")

local DARK = Color3.fromRGB(25, 22, 35)
local WHITE = Color3.new(1, 1, 1)
local GOLD = Color3.fromRGB(255, 205, 80)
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

----------------------------------------------------------------------
-- Selector de hechizos
----------------------------------------------------------------------
local panel = create("Frame", {
	Name = "SpellSelector",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0.5, 0, 0.5, 32), -- bajo el tiempo, también en celular
	Size = UDim2.new(0.94, 0, 0, 280),
	BackgroundColor3 = DARK,
	BackgroundTransparency = 0.05,
	Active = true,
	Visible = false,
	Parent = gui,
})
create("UISizeConstraint", { MaxSize = Vector2.new(720, 280), Parent = panel })
round(panel, 14)
create("TextLabel", {
	Name = "Title",
	Position = UDim2.fromOffset(16, 8),
	Size = UDim2.new(1, -130, 0, 32),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold,
	TextSize = 20,
	TextColor3 = WHITE,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "Elige tus hechizos",
	Parent = panel,
})
local closeButton = create("TextButton", {
	Name = "Close",
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -12, 0, 8),
	Size = UDim2.fromOffset(90, 36),
	BackgroundColor3 = Color3.fromRGB(120, 90, 180),
	Font = Enum.Font.GothamBold,
	TextSize = 16,
	TextColor3 = WHITE,
	Text = "Listo",
	Parent = panel,
})
round(closeButton, 8)

type Option = { action: string, spellId: string, stroke: UIStroke }
local options: { Option } = {}

local function createOption(column: Frame, order: number, action: string, spellId: string)
	local spell = SpellConfig[spellId]
	local button = create("TextButton", {
		Name = spellId,
		Position = UDim2.fromOffset(0, 24 + (order - 1) * 98),
		Size = UDim2.new(1, 0, 0, 92),
		BackgroundColor3 = Color3.fromRGB(50, 45, 68),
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
	create("TextLabel", {
		Name = "SpellName",
		Position = UDim2.fromOffset(8, 6),
		Size = UDim2.new(1, -16, 0, 20),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextSize = 14,
		TextColor3 = spell.Color,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Text = spell.DisplayName,
		Parent = button,
	})
	create("TextLabel", {
		Name = "Description",
		Position = UDim2.fromOffset(8, 26),
		Size = UDim2.new(1, -16, 1, -30),
		BackgroundTransparency = 1,
		Font = Enum.Font.Gotham,
		TextSize = 12,
		TextColor3 = WHITE,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		Text = `{spell.Description}\nRecarga: {string.gsub(tostring(spell.Cooldown), "%.", ",")} s`,
		Parent = button,
	})
	button.Activated:Connect(function()
		selectSpell:FireServer(action, spellId)
	end)
	table.insert(options, { action = action, spellId = spellId, stroke = stroke })
end

local spellIds = {}
for spellId in SpellConfig do
	table.insert(spellIds, spellId)
end
table.sort(spellIds)

for index, slot in CombatConfig.Loadout do
	local width = 1 / #CombatConfig.Loadout
	local column = create("Frame", {
		Name = slot.Action,
		Position = UDim2.new((index - 1) * width, 8, 0, 48),
		Size = UDim2.new(width, -16, 1, -56),
		BackgroundTransparency = 1,
		Parent = panel,
	})
	create("TextLabel", {
		Name = "SlotName",
		Size = UDim2.new(1, 0, 0, 20),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextSize = 13,
		TextColor3 = WHITE,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Text = slot.DisplayName,
		Parent = column,
	})
	local order = 0
	for _, spellId in spellIds do
		if SpellConfig[spellId].Category == slot.Category then
			order += 1
			createOption(column, order, slot.Action, spellId)
		end
	end
end

local function updateSelection()
	for _, option in options do
		option.stroke.Enabled = Loadout.get(localPlayer, option.action) == option.spellId
	end
end
for _, slot in CombatConfig.Loadout do
	localPlayer:GetAttributeChangedSignal(Loadout.getAttributeName(slot.Action)):Connect(updateSelection)
end
updateSelection()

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
		TextSize = 30,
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
