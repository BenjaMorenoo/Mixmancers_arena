--!strict
-- Tiempo, puntaje del líder, monedas, registro de eliminaciones, cuenta
-- regresiva, podio y avisos de mezclas, logros y compras.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local RoundConfig = require(ReplicatedStorage:WaitForChild("Config"):WaitForChild("RoundConfig"))
local ComboConfig = require(ReplicatedStorage.Config:WaitForChild("ComboConfig"))
local CosmeticConfig = require(ReplicatedStorage.Config:WaitForChild("CosmeticConfig"))
local FeelConfig = require(ReplicatedStorage.Config:WaitForChild("FeelConfig"))
local SpellConfig = require(ReplicatedStorage.Config:WaitForChild("SpellConfig"))
local RoundRules = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("RoundRules"))

local localPlayer = Players.LocalPlayer
local gui = script.Parent
local playerScripts = localPlayer:WaitForChild("PlayerScripts")
local CameraFeel = require(playerScripts:WaitForChild("CameraFeel"))
local Haptics = require(playerScripts:WaitForChild("Haptics"))
local SoundController = require(playerScripts:WaitForChild("SoundController"))

local DARK = Color3.fromRGB(25, 22, 35)
local WHITE = Color3.new(1, 1, 1)
local GOLD = Color3.fromRGB(255, 205, 80)
local VIOLET = Color3.fromRGB(120, 90, 180)
local RED = Color3.fromRGB(255, 90, 80)
local MARGIN = 8
local TOP_HEIGHT = 68
local PODIUM_HEIGHT = 274

local FEED_LIMIT = 5
local FEED_TIME = 6
local NOTICE_TIME = 4
-- Orden en pantalla de los tres primeros, y altura del escalón de cada puesto.
local PODIUM = { 2, 1, 3 }
local STEP_HEIGHTS = { 84, 56, 36 }
-- Segundos entre la subida de un puesto y la del siguiente.
local STEP_DELAY = 0.35
local COIN_COUNT_TIME = 0.6
local START_TIME = 0.9
local POP = TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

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
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = parent,
	})
	for name, value in properties do
		label[name] = value
	end
	return label
end

-- Aparece más grande y vuelve a su tamaño.
local function pop(scale: UIScale, from: number)
	scale.Scale = from
	TweenService:Create(scale, POP, { Scale = 1 }):Play()
end

-- Tiempo y líder
local top = create("Frame", {
	Name = "Timer",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, MARGIN),
	Size = UDim2.fromOffset(230, TOP_HEIGHT),
	BackgroundColor3 = DARK,
	BackgroundTransparency = 0.25,
	Parent = gui,
})
round(top, 10)
local timeText = createText(top, 26, {
	Name = "Time",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0.5, 0, 0, 16),
	Size = UDim2.new(1, 0, 0, 32),
})
local timeScale = create("UIScale", { Parent = timeText })
local leaderText = createText(top, 14, {
	Name = "Leader",
	Position = UDim2.fromOffset(6, 30),
	Size = UDim2.new(1, -12, 0, 17),
	TextColor3 = GOLD,
})
local ownText = createText(top, 13, {
	Name = "Own",
	Position = UDim2.fromOffset(6, 47),
	Size = UDim2.new(1, -12, 0, 16),
})

-- Monedas, bajo el botón de opciones. Avisa si los datos no cargaron.
local coins = createText(gui, 13, {
	Name = "Coins",
	Position = UDim2.fromOffset(MARGIN, 100),
	Size = UDim2.fromOffset(112, 26),
	BackgroundColor3 = DARK,
	BackgroundTransparency = 0.25,
	TextColor3 = GOLD,
})
round(coins, 8)
local coinsScale = create("UIScale", { Parent = coins })
local lastCoins = (localPlayer:GetAttribute("Coins") :: number?) or 0
local shownCoins, coinsFrom, coinsAge = lastCoins, lastCoins, math.huge

local function writeCoins()
	local hasFailed = localPlayer:GetAttribute("DataState") == "Failed"
	coins.Text = `{shownCoins} monedas` .. (if hasFailed then "\nsin guardar" else "")
	coins.Size = UDim2.fromOffset(112, if hasFailed then 42 else 26)
end

-- Lo ganado se cuenta en pantalla; un gasto o la carga inicial se ven de una vez.
local function updateCoins()
	local current = (localPlayer:GetAttribute("Coins") :: number?) or 0
	local state = localPlayer:GetAttribute("DataState")
	if current > lastCoins and (state == "Ready" or state == "Failed") then
		coinsFrom, coinsAge = shownCoins, 0
		pop(coinsScale, 1.25)
		SoundController.playLocal("Coin")
	elseif current ~= lastCoins then
		shownCoins, coinsAge = current, math.huge
	end
	lastCoins = current
	writeCoins()
end

local function countCoins(dt: number)
	if coinsAge < COIN_COUNT_TIME then
		coinsAge += dt
		local progress = math.min(1, coinsAge / COIN_COUNT_TIME)
		shownCoins = math.round(coinsFrom + (lastCoins - coinsFrom) * progress)
		writeCoins()
	end
end
localPlayer:GetAttributeChangedSignal("Coins"):Connect(updateCoins)
localPlayer:GetAttributeChangedSignal("DataState"):Connect(updateCoins)
updateCoins()

-- Aviso de algo nuevo: mezcla, logro o compra. Si llegan varios, van uno tras otro.
type Notice = { title: string, name: string, detail: string }
local notice = create("Frame", {
	Name = "Notice",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 84),
	Size = UDim2.fromOffset(300, 92),
	BackgroundColor3 = DARK,
	BackgroundTransparency = 0.15,
	Visible = false,
	Parent = gui,
})
round(notice, 12)
create("UIStroke", { Color = GOLD, Thickness = 2, Parent = notice })
local noticeTitle = createText(notice, 14, {
	Name = "Title",
	Position = UDim2.fromOffset(0, 8),
	Size = UDim2.new(1, 0, 0, 18),
	TextColor3 = GOLD,
})
local noticeName = createText(notice, 26, {
	Name = "ItemName",
	Position = UDim2.fromOffset(8, 26),
	Size = UDim2.new(1, -16, 0, 36),
})
local noticeDetail = createText(notice, 14, {
	Name = "Detail",
	Position = UDim2.fromOffset(0, 64),
	Size = UDim2.new(1, 0, 0, 18),
})
local waitingNotices: { Notice } = {}
local NOTICE_SHOWN = UDim2.new(0.5, 0, 0, 84)
local NOTICE_HIDDEN = UDim2.new(0.5, 0, 0, 30)

local function showNotice(title: string, name: string, detail: string)
	table.insert(waitingNotices, { title = title, name = name, detail = detail })
	if notice.Visible then
		return
	end
	notice.Visible = true
	while #waitingNotices > 0 do
		local item = table.remove(waitingNotices, 1) :: Notice
		noticeTitle.Text, noticeName.Text, noticeDetail.Text = item.title, item.name, item.detail
		notice.Position = NOTICE_HIDDEN
		TweenService:Create(notice, POP, { Position = NOTICE_SHOWN }):Play()
		Haptics.play("Hit")
		local character = localPlayer.Character
		if character then
			SoundController.play("Discovery", character:GetPivot().Position)
		end
		task.wait(NOTICE_TIME)
	end
	notice.Visible = false
end

local function getItemName(itemId: string): string
	return (CosmeticConfig.Sets[itemId] or CosmeticConfig.Cosmetics[itemId]).DisplayName
end

local countdownText = createText(gui, 90, {
	Name = "Countdown",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.3),
	Size = UDim2.fromOffset(600, 100),
	TextStrokeTransparency = 0.4,
	Visible = false,
})
local countdownScale = create("UIScale", { Parent = countdownText })

-- Registro de eliminaciones
local feed = create("Frame", {
	Name = "KillFeed",
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -MARGIN, 0, MARGIN),
	Size = UDim2.new(0.3, 0, 0, 150),
	BackgroundTransparency = 1,
	Parent = gui,
})
create("UISizeConstraint", { MaxSize = Vector2.new(320, 150), Parent = feed })
create("UIListLayout", {
	Padding = UDim.new(0, 4),
	HorizontalAlignment = Enum.HorizontalAlignment.Right,
	SortOrder = Enum.SortOrder.LayoutOrder,
	Parent = feed,
})
local feedEntries: { TextLabel } = {}
local feedCount = 0

local function describe(data: any): string
	if data.fell then
		return if data.killerName
			then `{data.killerName} tiró al vacío a {data.victimName}`
			else `{data.victimName} cayó al vacío`
	elseif data.killerName then
		local spell = data.spellId and SpellConfig[data.spellId]
		return `{data.killerName} eliminó a {data.victimName}` .. (if spell then ` · {spell.ShortName}` else "")
	end
	return `{data.victimName} abandonó la pelea`
end

local function addToFeed(data: any)
	feedCount += 1
	local isOwn = data.killerId == localPlayer.UserId or data.victimId == localPlayer.UserId
	local entry = createText(feed, 13, {
		Name = "Entry",
		LayoutOrder = feedCount,
		Size = UDim2.new(1, 0, 0, 24),
		BackgroundColor3 = if isOwn then VIOLET else DARK,
		BackgroundTransparency = 0.25,
		Text = describe(data),
	})
	create("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8), Parent = entry })
	round(entry, 6)
	-- Entra iluminada, y más si es propia.
	local color = entry.BackgroundColor3
	entry.BackgroundColor3 = color:Lerp(WHITE, if isOwn then 0.7 else 0.35)
	TweenService:Create(entry, TweenInfo.new(0.5), { BackgroundColor3 = color }):Play()
	table.insert(feedEntries, entry)
	if #feedEntries > FEED_LIMIT then
		(table.remove(feedEntries, 1) :: TextLabel):Destroy()
	end
	task.delay(FEED_TIME, function()
		local index = table.find(feedEntries, entry)
		if index then
			table.remove(feedEntries, index)
			entry:Destroy()
		end
	end)
end

-- Podio
local podium = create("Frame", {
	Name = "Podium",
	AnchorPoint = Vector2.new(0.5, 0),
	Size = UDim2.new(0.9, 0, 0, PODIUM_HEIGHT),
	BackgroundColor3 = DARK,
	BackgroundTransparency = 0.1,
	Visible = false,
	Parent = gui,
})
create("UISizeConstraint", { MaxSize = Vector2.new(460, PODIUM_HEIGHT), Parent = podium })
round(podium, 14)
local podiumScale = create("UIScale", { Parent = podium })
local placedScale = 1
-- Al centro, pero siempre bajo el tiempo. Si no cabe, se achica.
local function placePodium()
	local height = gui.AbsoluteSize.Y
	local top = MARGIN * 2 + TOP_HEIGHT
	placedScale = math.clamp((height - top - MARGIN / 2) / PODIUM_HEIGHT, 0.5, 1)
	podiumScale.Scale = placedScale
	local centered = height / 2 + 20 - PODIUM_HEIGHT * placedScale / 2
	podium.Position = UDim2.new(0.5, 0, 0, math.max(top, centered))
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(placePodium)
placePodium()
local podiumTitle = createText(podium, 20, {
	Name = "Title",
	Position = UDim2.fromOffset(12, 8),
	Size = UDim2.new(1, -24, 0, 28),
	TextColor3 = GOLD,
})
local podiumOwn = createText(podium, 14, {
	Name = "Own",
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.new(0, 12, 1, -28),
	Size = UDim2.new(1, -24, 0, 22),
})
local podiumCoins = createText(podium, 14, {
	Name = "Coins",
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.new(0, 12, 1, -6),
	Size = UDim2.new(1, -24, 0, 22),
	TextColor3 = GOLD,
	Text = "",
})
local podiumSteps = create("Frame", {
	Name = "Steps",
	Position = UDim2.fromOffset(12, 40),
	Size = UDim2.new(1, -24, 0, 180),
	BackgroundTransparency = 1,
	ClipsDescendants = true,
	Parent = podium,
})

local function getTitle(standings: { any }): string
	local winners = {}
	for _, standing in standings do
		if standing.place == 1 and standing.kills > 0 then
			table.insert(winners, standing.name)
		end
	end
	if #winners == 0 then
		return "Nadie ganó la ronda"
	elseif #winners == 1 then
		return `¡{winners[1]} gana la ronda!`
	end
	return `Victoria compartida: {table.concat(winners, ", ")}`
end

local function countLabel(count: number, singular: string, plural: string): string
	return `{count} {if count == 1 then singular else plural}`
end

local function showResults(standings: { any })
	podiumSteps:ClearAllChildren()
	podiumTitle.Text = getTitle(standings)
	podiumOwn.Text = ""
	for _, standing in standings do
		if standing.userId == localPlayer.UserId then
			podiumOwn.Text = `Tu puesto: {standing.place}.º · {countLabel(standing.kills, "eliminación", "eliminaciones")} · {countLabel(standing.assists, "asistencia", "asistencias")}`
		end
	end
	for column, index in PODIUM do
		local standing = standings[index]
		if standing then
			local height = STEP_HEIGHTS[standing.place]
			local isWinner = standing.place == 1 and standing.kills > 0
			-- Cada puesto sube desde abajo; el primero, al final.
			local x = 0.5
			local place = create("Frame", {
				Name = "Place",
				Position = UDim2.fromScale((column - 1) / #PODIUM, 1),
				Size = UDim2.fromScale(1 / #PODIUM, 1),
				BackgroundTransparency = 1,
				Parent = podiumSteps,
			})
			local rise = TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0, false, (#PODIUM - index) * STEP_DELAY)
			TweenService:Create(place, rise, { Position = UDim2.fromScale((column - 1) / #PODIUM, 0) }):Play()
			local base = create("Frame", {
				Name = "Step",
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.fromScale(x, 1),
				Size = UDim2.new(0.9, 0, 0, height),
				BackgroundColor3 = if isWinner then GOLD else VIOLET,
				Parent = place,
			})
			round(base, 6)
			createText(base, 24, {
				Size = UDim2.fromScale(1, 1),
				Text = tostring(standing.place),
				TextColor3 = if isWinner then DARK else WHITE,
			})
			createText(place, 13, {
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(x, 0, 1, -height - 2),
				Size = UDim2.new(0.96, 0, 0, 18),
				Text = `{standing.name} · {standing.kills}`,
			})
			local portrait = create("ImageLabel", {
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(x, 0, 1, -height - 22),
				Size = UDim2.fromOffset(64, 64),
				BackgroundColor3 = Color3.fromRGB(60, 55, 80),
				Image = `rbxthumb://type=AvatarHeadShot&id={standing.userId}&w=150&h=150`,
				Parent = place,
			})
			round(portrait, 32)
		end
	end
	podium.Visible = true
	podiumScale.Scale = placedScale * 0.8
	TweenService:Create(podiumScale, POP, { Scale = placedScale }):Play()
end

ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("RoundEvent").OnClientEvent:Connect(
	function(kind: string, data: any)
		if kind == "Elimination" then
			addToFeed(data)
		elseif kind == "Results" then
			showResults(data)
		end
	end
)

local function showCoins(data: any)
	local parts = { `{data.finish} por terminar` }
	for _, item in { { data.kills, "eliminaciones" }, { data.assists, "asistencias" }, { data.win, "ganar" } } do
		if item[1] > 0 then
			table.insert(parts, `{item[1]} por {item[2]}`)
		end
	end
	podiumCoins.Text = `+{data.finish + data.kills + data.assists + data.win} monedas: {table.concat(parts, ", ")}`
end

ReplicatedStorage.Remotes:WaitForChild("ProgressEvent").OnClientEvent:Connect(function(kind: string, data: any)
	if kind == "RoundCoins" then
		showCoins(data)
	elseif kind == "Discovery" then
		local name = ComboConfig.Combos[data.comboId].DisplayName
		showNotice("¡Mezcla descubierta!", name, `+{data.coins} monedas · mírala en el álbum`)
	elseif kind == "Achievement" then
		showNotice("¡Logro cumplido!", getItemName(data.itemId), "Póntelo en la tienda del lobby")
	elseif kind == "Purchase" then
		showNotice("¡Compra lista!", getItemName(data.itemId), "Póntelo en la tienda del lobby")
	end
end)

local function getKills(player: Player): number
	return (player:GetAttribute("Kills") :: number?) or 0
end

local function getLeaderText(): string
	local best, names = 0, {}
	for _, player in Players:GetPlayers() do
		local kills = getKills(player)
		if player:GetAttribute("Zone") ~= "Arena" or kills < best or kills == 0 then
			continue
		elseif kills > best then
			best, names = kills, {}
		end
		table.insert(names, player.DisplayName)
	end
	if best == 0 then
		return `Gana quien llegue a {RoundConfig.KillsToWin}`
	end
	return `Líder: {if #names == 1 then names[1] else `empate de {#names}`} · {best}/{RoundConfig.KillsToWin}`
end

local function formatTime(seconds: number): string
	local whole = math.ceil(seconds)
	return string.format("%d:%02d", whole // 60, whole % 60)
end

local lastTick: number? = nil
local startedAt = -math.huge

RoundRules.onPhaseChanged(function(phase)
	lastTick = nil
	if phase == "Round" and localPlayer:GetAttribute("Zone") == "Arena" then
		startedAt = os.clock()
		pop(countdownScale, 1.6)
		CameraFeel.add(FeelConfig.RoundStart)
		SoundController.playLocal("Countdown", 1.5, 1.5)
		Haptics.play("Kill")
	end
end)

-- Un golpe de campana por segundo en la cuenta regresiva y al final de la ronda.
local function updateTicks(phase: string, remaining: number?)
	local second = if remaining then math.ceil(remaining) else nil
	local isFinal = phase == "Round" and second ~= nil and second <= FeelConfig.FinalSeconds and second > 0
	timeText.TextColor3 = if isFinal then RED else WHITE
	if second == lastTick then
		return
	end
	lastTick = second
	if phase == "Countdown" and second and second > 0 and second <= RoundConfig.CountdownTime then
		pop(countdownScale, 1.6)
		SoundController.playLocal("Countdown")
		Haptics.play("Tap")
	elseif isFinal then
		pop(timeScale, 1.3)
		SoundController.playLocal("Countdown", 1.25, 0.4)
	end
end

local function update(dt: number)
	countCoins(dt)
	local phase = RoundRules.getPhase()
	local remaining = RoundRules.getRemaining()
	local isCountdown = phase == "Countdown"

	updateTicks(phase, remaining)
	local hasStarted = phase == "Round" and os.clock() - startedAt < START_TIME
	countdownText.Visible = hasStarted or (isCountdown and remaining ~= nil)
	countdownText.Text = if hasStarted then "¡A pelear!" else tostring(math.max(1, math.ceil(remaining or 0)))
	if phase ~= "Results" then
		podium.Visible = false
		podiumCoins.Text = ""
	end

	if phase == "Lobby" then
		timeText.Text = if remaining then formatTime(remaining) else "Lobby"
		leaderText.Text = if remaining then "La ronda está por empezar" else "Esperando jugadores"
		ownText.Text = if remaining
			then countLabel(#Players:GetPlayers(), "jugador", "jugadores")
			else `{#Players:GetPlayers()} de {RoundConfig.MinPlayers} para empezar`
	else
		timeText.Text = if isCountdown then "Prepárate" else formatTime(remaining or 0)
		leaderText.Text = getLeaderText()
		ownText.Text = if phase == "Results" then "Vuelta al lobby" else `Tú: {getKills(localPlayer)}`
	end
end

RunService.RenderStepped:Connect(update)
