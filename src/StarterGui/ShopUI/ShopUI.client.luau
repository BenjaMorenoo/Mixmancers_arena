--!strict
-- Tienda del lobby. Lo que se toca se prueba al instante en el maniquí, que cada
-- jugador ve vestido a su manera; comprar y ponérselo lo decide el servidor.

local GuiService = game:GetService("GuiService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local CosmeticConfig = require(ReplicatedStorage:WaitForChild("Config"):WaitForChild("CosmeticConfig"))
local Cosmetics = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Cosmetics"))
local Loadout = require(ReplicatedStorage.Shared:WaitForChild("Loadout"))

local localPlayer = Players.LocalPlayer
local gui = script.Parent
local playerScripts = localPlayer:WaitForChild("PlayerScripts")
local CosmeticEffects = require(playerScripts:WaitForChild("CosmeticEffects"))
local EffectsController = require(playerScripts:WaitForChild("EffectsController"))
local combatContext = ReplicatedStorage:WaitForChild("Inputs"):WaitForChild("CombatContext")
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local buyCosmetic = remotes:WaitForChild("BuyCosmetic")
local equipCosmetic = remotes:WaitForChild("EquipCosmetic")
local mannequin = workspace:WaitForChild("Lobby"):WaitForChild("Mannequin") :: Model

local DARK = Color3.fromRGB(25, 22, 35)
local WHITE = Color3.new(1, 1, 1)
local GOLD = Color3.fromRGB(255, 205, 80)
local GRAY = Color3.fromRGB(170, 165, 185)
local VIOLET = Color3.fromRGB(120, 90, 180)
local CARD = Color3.fromRGB(50, 45, 68)
local LOCKED_CARD = Color3.fromRGB(35, 32, 46)

local TABS = {
	{ id = "Set", title = "Conjuntos" },
	{ id = "Wand", title = "Varitas" },
	{ id = "Hat", title = "Sombreros" },
	{ id = "Cape", title = "Capas" },
	{ id = "SpellColor", title = "Colores" },
	{ id = "WalkTrail", title = "Estelas" },
	{ id = "KillEffect", title = "Victorias" },
}
local GOALS = {
	TotalKills = "eliminaciones",
	Wins = "rondas ganadas",
	Discoveries = "mezclas descubiertas",
}
-- Lo que viste el maniquí mientras nadie lo usa.
local SHOWCASE = "SetAstral"
local TURN_SPEED = 0.7 -- radianes por segundo
-- Segundos entre una muestra y la siguiente.
local SHOT_INTERVAL = 1.8
local KILL_INTERVAL = 2.6
local HIDE_INTERVAL = 0.25
local HIDE_RADIUS = 30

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

----------------------------------------------------------------------
-- Artículos
----------------------------------------------------------------------
type Item = {
	id: string,
	tab: string,
	name: string,
	description: string,
	pieces: { string },
	goal: { Stat: string, Amount: number }?,
	price: number,
}

local items: { Item } = {}
for id, set in CosmeticConfig.Sets do
	table.insert(items, {
		id = id,
		tab = "Set",
		name = set.DisplayName,
		description = set.Description,
		pieces = set.Pieces,
		price = CosmeticConfig.Prices.Set,
	})
end
for id, cosmetic in CosmeticConfig.Cosmetics do
	table.insert(items, {
		id = id,
		tab = cosmetic.Slot,
		name = cosmetic.DisplayName,
		description = cosmetic.Description,
		pieces = { id },
		goal = cosmetic.Goal,
		price = CosmeticConfig.Prices[cosmetic.Slot],
	})
end
table.sort(items, function(a, b)
	-- Los de logro, al final.
	if (a.goal == nil) ~= (b.goal == nil) then
		return a.goal == nil
	end
	return a.name < b.name
end)

-- Precio que Roblox le cobra a este jugador, o false si el pass no está a la venta.
local realPrices: { [string]: number | false } = {}
local hasAskedPrices = false

local function isOwned(item: Item): boolean
	return Cosmetics.countOwned(localPlayer, item.pieces) == #item.pieces
end

local function isWorn(item: Item): boolean
	for _, id in item.pieces do
		if Cosmetics.getWorn(localPlayer, CosmeticConfig.Cosmetics[id].Slot) ~= id then
			return false
		end
	end
	return true
end

local function getPrice(item: Item): number?
	local passId = CosmeticConfig.PassIds[item.id]
	local real = realPrices[item.id]
	if item.goal or not passId or passId == 0 or real == false then
		return nil
	end
	return (real or item.price) :: number
end

local function getProgress(goal: { Stat: string, Amount: number }): string
	local value = (localPlayer:GetAttribute(goal.Stat) :: number?) or 0
	return `{math.min(value, goal.Amount)} de {goal.Amount}`
end

local function getStatus(item: Item): (string, Color3)
	if isOwned(item) then
		return if isWorn(item) then "Puesto" else "Tuyo", GOLD
	elseif item.goal then
		return `Logro: {getProgress(item.goal)}`, GRAY
	end
	local price = getPrice(item)
	return if price then `{price} Robux` else `{item.price} Robux · muy pronto`, if price then WHITE else GRAY
end

----------------------------------------------------------------------
-- Panel, a la derecha para dejar ver el maniquí
----------------------------------------------------------------------
local panel = create("Frame", {
	Name = "Shop",
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -8, 0.5, 40), -- bajo el tiempo, también en celular
	Size = UDim2.new(0.52, 0, 1, -100),
	BackgroundColor3 = DARK,
	BackgroundTransparency = 0.05,
	Active = true,
	Visible = false,
	Parent = gui,
})
create("UISizeConstraint", { MaxSize = Vector2.new(440, 480), Parent = panel })
round(panel, 14)
local closeButton = createButton(panel, "Listo", {
	Name = "Close",
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -10, 0, 8),
	Size = UDim2.fromOffset(64, 34),
})
local tabBar = create("ScrollingFrame", {
	Name = "Tabs",
	Position = UDim2.fromOffset(10, 8),
	Size = UDim2.new(1, -92, 0, 40),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	CanvasSize = UDim2.new(),
	AutomaticCanvasSize = Enum.AutomaticSize.X,
	ScrollingDirection = Enum.ScrollingDirection.X,
	ScrollBarThickness = 3,
	Parent = panel,
})
create("UIListLayout", {
	FillDirection = Enum.FillDirection.Horizontal,
	Padding = UDim.new(0, 6),
	SortOrder = Enum.SortOrder.LayoutOrder,
	Parent = tabBar,
})
local grid = create("ScrollingFrame", {
	Name = "Items",
	Position = UDim2.fromOffset(10, 54),
	Size = UDim2.new(1, -20, 1, -138),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	CanvasSize = UDim2.new(),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	ScrollingDirection = Enum.ScrollingDirection.Y,
	ScrollBarThickness = 6,
	Parent = panel,
})
-- Deja lugar al borde de la ficha elegida y a la barra.
create("UIPadding", {
	PaddingLeft = UDim.new(0, 3),
	PaddingTop = UDim.new(0, 3),
	PaddingRight = UDim.new(0, 9),
	PaddingBottom = UDim.new(0, 3),
	Parent = grid,
})
create("UIGridLayout", {
	CellSize = UDim2.new(0.5, -4, 0, 54),
	CellPadding = UDim2.fromOffset(8, 8),
	SortOrder = Enum.SortOrder.LayoutOrder,
	Parent = grid,
})
local detail = createText(panel, 13, {
	Name = "Detail",
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.new(0, 14, 1, -46),
	Size = UDim2.new(1, -28, 0, 34),
	Font = Enum.Font.Gotham,
	TextWrapped = true,
	TextYAlignment = Enum.TextYAlignment.Center,
})
local actionButton = createButton(panel, "", {
	Name = "Action",
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.new(0, 10, 1, -8),
	Size = UDim2.new(1, -20, 0, 34),
})

type Card = { item: Item, button: TextButton, stroke: UIStroke, status: TextLabel }
local cards: { Card } = {}
local tabButtons: { [string]: TextButton } = {}
local selected: Item = items[1]

local function getDetail(item: Item): string
	if item.goal and not isOwned(item) then
		return `{item.description} Se gana jugando: {getProgress(item.goal)} {GOALS[item.goal.Stat]}.`
	end
	local owned = Cosmetics.countOwned(localPlayer, item.pieces)
	if owned > 0 and owned < #item.pieces then
		return `Ya tienes {owned} de sus {#item.pieces} piezas. El precio no baja por eso.`
	end
	return item.description
end

local function getAction(item: Item): (string, boolean)
	if isOwned(item) then
		return if isWorn(item) then "Quitar" else "Ponérmelo", true
	elseif item.goal then
		return "Se gana jugando", false
	end
	local price = getPrice(item)
	return if price then `Comprar por {price} Robux` else "Muy pronto", price ~= nil
end

local function update()
	for _, card in cards do
		card.stroke.Enabled = card.item == selected
		card.button.Visible = card.item.tab == selected.tab
		card.button.BackgroundColor3 = if isOwned(card.item) then CARD else LOCKED_CARD
		card.status.Text, card.status.TextColor3 = getStatus(card.item)
	end
	for tab, button in tabButtons do
		button.BackgroundColor3 = if tab == selected.tab then VIOLET else CARD
	end
	detail.Text = getDetail(selected)
	local text, isActive = getAction(selected)
	actionButton.Text = text
	actionButton.Active = isActive
	actionButton.BackgroundColor3 = if isActive then VIOLET else CARD
	actionButton.TextColor3 = if isActive then WHITE else GRAY
end

----------------------------------------------------------------------
-- Maniquí
----------------------------------------------------------------------
local home = mannequin:GetPivot()
local root = mannequin.PrimaryPart :: BasePart
local center = home.Position
-- Mira de frente a la sala; los tiros de muestra van hacia el fondo.
local front = home.LookVector
local side = home.RightVector
local trying: { [string]: string } = {} -- lo que se prueba, por lugar
local trail: ParticleEmitter? = nil
local turn = 0
local nextShot, nextKill, nextHide = 0, 0, 0
local shotCount = 0

local function getTried(slot: string): string?
	return trying[slot] or Cosmetics.getWorn(localPlayer, slot)
end

local function setTrail(id: string?)
	if trail and trail.Parent then
		(trail.Parent :: Instance):Destroy()
	end
	trail = nil
	if id then
		local created = CosmeticEffects.createWalkTrail(id, root, 3)
		-- Detrás de los talones: al girar dibuja un círculo en vez de quedar entre las piernas.
		local place = created.Parent :: Attachment
		place.Position += Vector3.new(0, 0, 1.8)
		created.Enabled = true
		trail = created
	end
end

local function dressMannequin(getId: (string) -> string?)
	for _, slot in Cosmetics.WearableSlots do
		Cosmetics.dress(mannequin, slot, getId(slot))
	end
	setTrail(getId("WalkTrail"))
end

local function dressShowcase()
	dressMannequin(function(slot)
		for _, id in CosmeticConfig.Sets[SHOWCASE].Pieces do
			if CosmeticConfig.Cosmetics[id].Slot == slot and slot ~= "WalkTrail" then
				return id
			end
		end
		return nil
	end)
end

local function select(item: Item)
	selected = item
	for _, id in item.pieces do
		trying[CosmeticConfig.Cosmetics[id].Slot] = id
	end
	dressMannequin(getTried)
	-- La capa se ve por la espalda.
	turn = if item.tab == "Cape" then math.pi - 0.6 else 0
	nextShot, nextKill = 0, 0
	update()
end

-- Los personajes que están cerca taparían el maniquí. Se ocultan solo en esta
-- pantalla y mientras la tienda está abierta.
local hiddenParts: { [BasePart]: boolean } = {}
local function hideCharacters()
	for _, player in Players:GetPlayers() do
		local character = player.Character
		if character and (character:GetPivot().Position - center).Magnitude < HIDE_RADIUS then
			for _, part in character:GetDescendants() do
				if part:IsA("BasePart") then
					part.LocalTransparencyModifier = 1
					hiddenParts[part] = true
				end
			end
		end
	end
end

local function showCharacters()
	for part in hiddenParts do
		part.LocalTransparencyModifier = 0
	end
	table.clear(hiddenParts)
end

local function showShot()
	shotCount += 1
	local wand = mannequin:FindFirstChild("Wand")
	local tip = wand and wand:FindFirstChild("Tip")
	local origin = if tip and tip:IsA("Attachment") then tip.WorldPosition else center
	EffectsController.launch(0, shotCount, Loadout.get(localPlayer, "PrimaryAttack"), origin, side, trying.SpellColor)
end

local function updatePreview(dt: number)
	local now = os.clock()
	local isColor = selected.tab == "SpellColor"
	if now >= nextHide then
		nextHide = now + HIDE_INTERVAL
		hideCharacters()
	end
	if isColor and now >= nextShot then
		nextShot = now + SHOT_INTERVAL
		showShot()
	elseif selected.tab == "KillEffect" and now >= nextKill then
		nextKill = now + KILL_INTERVAL
		CosmeticEffects.playKill(selected.id, center)
	end

	turn += TURN_SPEED * dt
	local facing = if isColor then CFrame.lookAlong(center, side) else home * CFrame.Angles(0, turn, 0)
	mannequin:PivotTo(facing)

	-- El maniquí queda al centro de la parte libre, a la izquierda del panel.
	local camera = workspace.CurrentCamera
	local viewport = camera.ViewportSize
	local free = math.max(0.3, panel.AbsolutePosition.X / viewport.X)
	local eye, target
	if isColor then
		-- De costado, para ver la estela completa.
		eye, target = center + front * 11 + side * 2 + Vector3.new(0, 2.5, 0), center + side * 5
	else
		eye, target = center + front * 9.5 + Vector3.new(0, 1.5, 0), center + Vector3.new(0, 0.6, 0)
	end
	local view = CFrame.lookAt(eye, target)
	local halfWidth = math.tan(math.rad(camera.FieldOfView / 2)) * viewport.X / viewport.Y * (target - eye).Magnitude
	camera.CFrame = view * CFrame.new(halfWidth * (1 - free), 0, 0)
	camera.Focus = CFrame.new(center)
end

----------------------------------------------------------------------
-- Abrir, cerrar y pedir
----------------------------------------------------------------------
-- Una consulta por pass, la primera vez que se abre.
local function askPrices()
	if hasAskedPrices then
		return
	end
	hasAskedPrices = true
	for id, passId in CosmeticConfig.PassIds do
		if passId ~= 0 then
			task.spawn(function()
				local ok, info = pcall(function()
					return MarketplaceService:GetProductInfoAsync(passId, Enum.InfoType.GamePass)
				end)
				if ok then
					realPrices[id] = if info.IsForSale then info.PriceInRobux or false else false
					update()
				end
			end)
		end
	end
end

local function setOpen(isOpen: boolean)
	if isOpen == panel.Visible or (isOpen and not combatContext.Enabled) then
		return -- ya está así, o hay otro panel abierto
	end
	panel.Visible = isOpen
	combatContext.Enabled = not isOpen
	ProximityPromptService.Enabled = not isOpen
	-- La mira y los botones de hechizo quedarían encima del maniquí.
	for _, name in { "CombatHUD", "CombatControls" } do
		local hud = gui.Parent:FindFirstChild(name)
		if hud then
			hud.Enabled = not isOpen
		end
	end
	if isOpen then
		table.clear(trying)
		select(selected)
		askPrices()
		RunService:BindToRenderStep("ShopPreview", Enum.RenderPriority.Camera.Value + 2, updatePreview)
	else
		RunService:UnbindFromRenderStep("ShopPreview")
		showCharacters()
		mannequin:PivotTo(home)
		dressShowcase()
	end
	local usesGamepad = UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
	GuiService.SelectedObject = if isOpen and usesGamepad then actionButton else nil
end

for index, tab in TABS do
	local button = createButton(tabBar, tab.title, {
		Name = tab.id,
		LayoutOrder = index,
		Size = UDim2.fromOffset(92, 34),
		TextSize = 13,
	})
	tabButtons[tab.id] = button
	button.Activated:Connect(function()
		for _, item in items do
			if item.tab == tab.id then
				select(item)
				break
			end
		end
	end)
end
for index, item in items do
	local button = create("TextButton", { Name = item.id, LayoutOrder = index, Text = "", Parent = grid })
	round(button, 10)
	local stroke = create("UIStroke", {
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = GOLD,
		Thickness = 2,
		Parent = button,
	})
	createText(button, 13, {
		Name = "ItemName",
		Position = UDim2.fromOffset(8, 7),
		Size = UDim2.new(1, -16, 0, 20),
		Text = item.name,
	})
	local status = createText(button, 11, {
		Name = "Status",
		Position = UDim2.fromOffset(8, 28),
		Size = UDim2.new(1, -16, 0, 18),
	})
	table.insert(cards, { item = item, button = button, stroke = stroke, status = status })
	button.Activated:Connect(function()
		select(item)
	end)
end
for _, item in items do
	if item.id == SHOWCASE then
		selected = item
	end
end

actionButton.Activated:Connect(function()
	if isOwned(selected) then
		local wear = not isWorn(selected)
		if not wear then
			-- Lo que se quita deja también de probarse.
			for _, id in selected.pieces do
				trying[CosmeticConfig.Cosmetics[id].Slot] = nil
			end
		end
		equipCosmetic:FireServer(selected.id, wear)
	elseif getPrice(selected) then
		buyCosmetic:FireServer(selected.id)
	end
end)
closeButton.Activated:Connect(function()
	setOpen(false)
end)
UserInputService.InputBegan:Connect(function(input)
	if panel.Visible and input.KeyCode == Enum.KeyCode.ButtonB then
		setOpen(false)
	end
end)
ProximityPromptService.PromptTriggered:Connect(function(prompt)
	if prompt.Name == "ShopPrompt" then
		setOpen(true)
	end
end)
localPlayer.AttributeChanged:Connect(function(name)
	if name == "Zone" then
		setOpen(false)
	elseif panel.Visible then
		update()
		if string.find(name, "^Look_") then
			dressMannequin(getTried)
		end
	end
end)

update()
dressShowcase()
