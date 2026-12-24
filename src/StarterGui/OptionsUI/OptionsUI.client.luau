--!strict
-- Panel de opciones: partículas, destellos, sacudida y sensibilidad.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Options = require(Players.LocalPlayer:WaitForChild("PlayerScripts"):WaitForChild("Options"))

local gui = script.Parent
local inputs = ReplicatedStorage:WaitForChild("Inputs")
local combatContext = inputs:WaitForChild("CombatContext")
local toggleAction = inputs:WaitForChild("MenuContext"):WaitForChild("ToggleOptions")

local DARK = Color3.fromRGB(25, 22, 35)
local WHITE = Color3.new(1, 1, 1)
local VIOLET = Color3.fromRGB(120, 90, 180)
local GOLD = Color3.fromRGB(255, 205, 80)
local ROW_HEIGHT = 58

local ROWS = {
	{ option = "Particles", title = "Partículas", choices = { { "Pocas", 0.25 }, { "Medias", 0.5 }, { "Todas", 1 } } },
	{ option = "ReduceFlashes", title = "Destellos", choices = { { "Reducidos", true }, { "Normales", false } } },
	{ option = "Shake", title = "Sacudida y vibración", choices = { { "No", 0 }, { "Suave", 0.5 }, { "Normal", 1 } } },
	{
		option = "Sensitivity",
		title = "Sensibilidad",
		choices = { { "0,5", 0.5 }, { "0,75", 0.75 }, { "1", 1 }, { "1,5", 1.5 }, { "2", 2 } },
	},
}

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

local openButton = createButton(gui, "Opciones", {
	Name = "Open",
	Position = UDim2.fromOffset(8, 60), -- bajo los botones de Roblox
	Size = UDim2.fromOffset(112, 34),
	BackgroundColor3 = DARK,
	BackgroundTransparency = 0.25,
})

local panel = create("Frame", {
	Name = "Panel",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.new(0.94, 0, 0, 64 + #ROWS * ROW_HEIGHT),
	BackgroundColor3 = DARK,
	BackgroundTransparency = 0.05,
	Active = true,
	Visible = false,
	Parent = gui,
})
create("UISizeConstraint", { MaxSize = Vector2.new(440, math.huge), Parent = panel })
round(panel, 14)
create("TextLabel", {
	Name = "Title",
	Position = UDim2.fromOffset(16, 10),
	Size = UDim2.new(1, -130, 0, 32),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold,
	TextSize = 20,
	TextColor3 = WHITE,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "Opciones",
	Parent = panel,
})
local closeButton = createButton(panel, "Listo", {
	Name = "Close",
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -12, 0, 10),
	Size = UDim2.fromOffset(90, 34),
})

local strokes: { { stroke: UIStroke, option: string, value: any } } = {}
for index, row in ROWS do
	local frame = create("Frame", {
		Name = row.option,
		Position = UDim2.fromOffset(16, 52 + (index - 1) * ROW_HEIGHT),
		Size = UDim2.new(1, -32, 0, ROW_HEIGHT - 8),
		BackgroundTransparency = 1,
		Parent = panel,
	})
	create("TextLabel", {
		Size = UDim2.new(1, 0, 0, 16),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextSize = 13,
		TextColor3 = WHITE,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = row.title,
		Parent = frame,
	})
	for column, choice in row.choices do
		local width = 1 / #row.choices
		local button = createButton(frame, choice[1] :: string, {
			Position = UDim2.new((column - 1) * width, 2, 0, 19),
			Size = UDim2.new(width, -6, 0, 28),
			BackgroundColor3 = Color3.fromRGB(50, 45, 68),
		})
		local stroke = create("UIStroke", {
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			Color = GOLD,
			Thickness = 2,
			Parent = button,
		})
		table.insert(strokes, { stroke = stroke, option = row.option, value = choice[2] })
		button.Activated:Connect(function()
			Options.set(row.option, choice[2])
		end)
	end
end

local function updateSelection()
	for _, item in strokes do
		item.stroke.Enabled = (Options.values :: any)[item.option] == item.value
	end
end
Options.onChanged(updateSelection)
updateSelection()

-- Igual que el selector de hechizos: abierto, no se lanza y se suelta el cursor.
local function setOpen(isOpen: boolean)
	if isOpen and not combatContext.Enabled then
		return -- el selector de hechizos ya está abierto
	end
	panel.Visible = isOpen
	combatContext.Enabled = not isOpen
	ProximityPromptService.Enabled = not isOpen
	local usesGamepad = UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
	GuiService.SelectedObject = if isOpen and usesGamepad then closeButton else nil
end

local function toggle()
	setOpen(not panel.Visible)
end
openButton.Activated:Connect(toggle)
closeButton.Activated:Connect(toggle)
toggleAction.Pressed:Connect(toggle)

local function updateHint()
	local preferred = UserInputService.PreferredInput
	openButton.Text = if preferred == Enum.PreferredInput.Touch
		then "Opciones"
		elseif preferred == Enum.PreferredInput.Gamepad then "Opciones · ▲"
		else "Opciones · O"
end
UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(updateHint)
updateHint()
