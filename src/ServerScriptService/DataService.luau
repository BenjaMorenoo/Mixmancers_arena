--!strict
-- Datos que cada jugador conserva entre visitas. El servidor los tiene en
-- memoria y los publica como atributos del jugador, que llegan solos a los
-- clientes: Coins, Wins, TotalKills, Owns_<hechizo>, Found_<mezcla>,
-- Spell_<acción>, Option_<opción>, Has_<cosmético>, Look_<lugar>, Discoveries y
-- DataState.
--
-- Mientras no se logra cargar, se juega con datos provisorios que nunca se
-- guardan. Los cambios quedan anotados y, al cargar, se aplican a los reales.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CombatConfig = require(ReplicatedStorage.Config.CombatConfig)
local CosmeticConfig = require(ReplicatedStorage.Config.CosmeticConfig)
local SpellConfig = require(ReplicatedStorage.Config.SpellConfig)
local Cosmetics = require(ReplicatedStorage.Shared.Cosmetics)
local Loadout = require(ReplicatedStorage.Shared.Loadout)
local ProfileStore = require(script.Parent.ProfileStore)

-- Si otra visita no suelta los datos en este tiempo, su servidor se cayó.
local LOCK_TIMEOUT = 25
local LOCK_RETRY = 3
local MAX_LOAD_DELAY = 30
-- Fallos seguidos antes de avisarle al jugador.
local FAILURES_TO_WARN = 3

export type Data = {
	Coins: number,
	Wins: number,
	TotalKills: number,
	Unlocked: { [string]: boolean },
	Discovered: { [string]: boolean },
	Loadout: { [string]: string },
	Options: { [string]: any },
	Cosmetics: { [string]: boolean }, -- ganados o regalados; los comprados son passes
	Worn: { [string]: string }, -- cosmético elegido para cada lugar
	Lent: { [string]: string }, -- prestado por el menú del dueño, por lugar
}
-- Un cambio comprueba por sí mismo si corresponde: puede aplicarse dos veces,
-- primero a los datos provisorios y después a los reales.
export type Change = (Data) -> ()
type Session = {
	lock: string,
	data: Data,
	isLoaded: boolean,
	isClosed: boolean,
	isSaving: boolean,
	pending: { { tag: string?, change: Change } },
}

local sessions: { [Player]: Session } = {}
-- Artículos cuyo pass tiene cada jugador, según ShopService. No se guardan.
local passes: { [Player]: { [string]: boolean } } = {}
local awardCallbacks: { (Player, string) -> () } = {}
-- Cargas y guardados en curso; el servidor los espera antes de cerrar.
local activeRequests = 0

local DataService = {}

-- Conserva también los campos que esta versión del juego no conoce.
local function createData(saved: any): Data
	local data: any = if saved then table.clone(saved) else {}
	data.Lock = nil
	for _, name in { "Coins", "Wins", "TotalKills" } do
		data[name] = if type(data[name]) == "number" then data[name] else 0
	end
	for _, name in { "Unlocked", "Discovered", "Loadout", "Options", "Cosmetics", "Worn", "Lent" } do
		data[name] = if type(data[name]) == "table" then table.clone(data[name]) else {}
	end
	return data
end

function DataService.owns(data: Data, spellId: string): boolean
	return SpellConfig[spellId].Price == nil or data.Unlocked[spellId] == true
end

local function countDiscoveries(data: Data): number
	local count = 0
	for _ in data.Discovered do
		count += 1
	end
	return count
end

-- Entrega los logros ya cumplidos. Quedan guardados aunque después cambie la meta.
local function award(data: Data): { string }
	local awarded = {}
	for id, cosmetic in CosmeticConfig.Cosmetics do
		local goal = cosmetic.Goal
		if goal and not data.Cosmetics[id] then
			local value = if goal.Stat == "Discoveries" then countDiscoveries(data) else (data :: any)[goal.Stat]
			if value >= goal.Amount then
				data.Cosmetics[id] = true
				table.insert(awarded, id)
			end
		end
	end
	return awarded
end

local function notifyAwards(player: Player, awarded: { string })
	for _, id in awarded do
		for _, callback in awardCallbacks do
			callback(player, id)
		end
	end
end

-- Ganado, regalado, prestado, comprado suelto o dentro de un conjunto.
local function hasCosmetic(player: Player, data: Data, id: string): boolean
	local owned = passes[player] or {}
	if data.Cosmetics[id] or owned[id] then
		return true
	end
	-- Lo prestado deja de valer cuando se lo quita o lo cambia por otro.
	local cosmetic = CosmeticConfig.Cosmetics[id]
	if cosmetic and data.Lent[cosmetic.Slot] == id and data.Worn[cosmetic.Slot] == id then
		return true
	end
	for setId, set in CosmeticConfig.Sets do
		if owned[setId] and table.find(set.Pieces, id) then
			return true
		end
	end
	return false
end

-- Los hechizos elegidos, o los iniciales si alguno ya no es válido.
local function getLoadout(data: Data): { [string]: string }
	local initial, chosen, used = {}, {}, {}
	local isValid = true
	for _, slot in CombatConfig.Loadout do
		local spellId = data.Loadout[slot.Action] or slot.SpellId
		local spell = SpellConfig[spellId]
		initial[slot.Action] = slot.SpellId
		chosen[slot.Action] = spellId
		if not spell or spell.Category ~= slot.Category or used[spellId] or not DataService.owns(data, spellId) then
			isValid = false
		end
		used[spellId] = true
	end
	return if isValid then chosen else initial
end

local function publish(player: Player, session: Session)
	local data = session.data
	player:SetAttribute("Coins", data.Coins)
	player:SetAttribute("Wins", data.Wins)
	player:SetAttribute("TotalKills", data.TotalKills)
	for spellId in SpellConfig do
		player:SetAttribute(`Owns_{spellId}`, DataService.owns(data, spellId))
	end
	for comboId in data.Discovered do
		player:SetAttribute(`Found_{comboId}`, true)
	end
	for action, spellId in getLoadout(data) do
		player:SetAttribute(Loadout.getAttributeName(action), spellId)
	end
	for name, value in data.Options do
		player:SetAttribute(`Option_{name}`, value)
	end
	player:SetAttribute("Discoveries", countDiscoveries(data))
	for id in CosmeticConfig.Cosmetics do
		player:SetAttribute(`Has_{id}`, hasCosmetic(player, data, id))
	end
	-- Lo elegido se recuerda aunque ahora no lo tenga, por ejemplo mientras Roblox
	-- no responde por el pass. Hasta entonces se ve lo básico.
	for _, slot in CosmeticConfig.Slots do
		local id = data.Worn[slot]
		local cosmetic = if id then CosmeticConfig.Cosmetics[id] else nil
		local isValid = cosmetic ~= nil and cosmetic.Slot == slot and hasCosmetic(player, data, id)
		player:SetAttribute(Cosmetics.getLookAttribute(slot), if isValid then id else nil)
	end
end

local function save(player: Player, session: Session, isFinal: boolean)
	activeRequests += 1
	while session.isSaving do
		task.wait()
	end
	session.isSaving = true
	local status, err = ProfileStore.save(player.UserId, session.lock, session.data :: any, isFinal)
	session.isSaving = false
	activeRequests -= 1
	if status ~= "Saved" then
		warn(`No se guardaron los datos de {player.Name}: {err or "los tomó otro servidor"}`)
	end
end

-- Insiste hasta cargar o hasta que el jugador se vaya.
local function load(player: Player, session: Session)
	local startedAt = os.clock()
	local failures = 0
	while not session.isClosed do
		local force = os.clock() - startedAt >= LOCK_TIMEOUT
		activeRequests += 1
		local status, result = ProfileStore.load(player.UserId, session.lock, force)
		activeRequests -= 1
		if status == "Loaded" then
			local data = createData(result)
			for _, item in session.pending do
				item.change(data)
			end
			table.clear(session.pending)
			local awarded = award(data)
			session.data = data
			session.isLoaded = true
			if session.isClosed then
				save(player, session, true) -- se fue mientras cargaba
			else
				publish(player, session)
				player:SetAttribute("DataState", "Ready")
				notifyAwards(player, awarded)
			end
			return
		elseif status == "Locked" then
			task.wait(LOCK_RETRY)
		else
			failures += 1
			if failures == FAILURES_TO_WARN then
				player:SetAttribute("DataState", "Failed")
				warn(`No cargan los datos de {player.Name}; se sigue intentando: {result}`)
			end
			task.wait(math.min(MAX_LOAD_DELAY, 2 ^ (failures - 1)) + math.random())
		end
	end
end

local function open(player: Player)
	if sessions[player] then
		return
	end
	local session: Session = {
		lock = HttpService:GenerateGUID(false),
		data = createData(nil),
		isLoaded = false,
		isClosed = false,
		isSaving = false,
		pending = {},
	}
	sessions[player] = session
	player:SetAttribute("DataState", "Loading")
	publish(player, session)
	load(player, session)
end

local function close(player: Player)
	passes[player] = nil
	local session = sessions[player]
	if not session then
		return
	end
	sessions[player] = nil
	session.isClosed = true
	if session.isLoaded then
		save(player, session, true)
	end
end

-- Datos actuales, solo para leer. nil si el jugador ya se fue.
function DataService.get(player: Player): Data?
	local session = sessions[player]
	return if session then session.data else nil
end

function DataService.hasCosmetic(player: Player, id: string): boolean
	local session = sessions[player]
	return session ~= nil and hasCosmetic(player, session.data, id)
end

-- Si el jugador tiene ahora el pass de un artículo.
function DataService.setPass(player: Player, itemId: string, hasPass: boolean)
	local owned = passes[player] or {}
	if not player.Parent or (owned[itemId] or false) == hasPass then
		return
	end
	owned[itemId] = hasPass
	passes[player] = owned
	local session = sessions[player]
	if session then
		publish(player, session)
	end
end

-- Avisa cuando un jugador cumple un logro y recibe su cosmético.
function DataService.onAwarded(callback: (Player, string) -> ())
	table.insert(awardCallbacks, callback)
end

-- Aplica un cambio. Si aún no cargan los datos, de los cambios con la misma
-- etiqueta se recuerda solo el último.
function DataService.update(player: Player, change: Change, tag: string?)
	local session = sessions[player]
	if not session then
		return
	end
	change(session.data)
	local awarded = award(session.data)
	if not session.isLoaded then
		for index, item in session.pending do
			if tag and item.tag == tag then
				table.remove(session.pending, index)
				break
			end
		end
		table.insert(session.pending, { tag = tag, change = change })
	end
	publish(player, session)
	if session.isLoaded then
		notifyAwards(player, awarded)
	end
end

-- Guarda a todos sin esperar el resultado.
function DataService.saveAll()
	for player, session in sessions do
		if session.isLoaded then
			task.spawn(save, player, session, false)
		end
	end
end

function DataService.start()
	Players.PlayerAdded:Connect(open)
	Players.PlayerRemoving:Connect(close)
	for _, player in Players:GetPlayers() do
		task.spawn(open, player)
	end
	game:BindToClose(function()
		for player in table.clone(sessions) do
			task.spawn(close, player)
		end
		while activeRequests > 0 do
			task.wait()
		end
	end)
end

return DataService
