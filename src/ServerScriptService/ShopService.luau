--!strict
-- Compras con Robux y cosméticos puestos. El cliente solo pide; el servidor
-- comprueba con Roblox qué passes tiene cada uno.
--
-- Los passes no se guardan en DataService: Roblox ya los recuerda, y así una
-- prueba gratuita o una devolución dejan de valer solas.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CosmeticConfig = require(ReplicatedStorage.Config.CosmeticConfig)
local Cosmetics = require(ReplicatedStorage.Shared.Cosmetics)
local DataService = require(script.Parent.DataService)
local PassStore = require(script.Parent.PassStore)

-- Segundos entre un intento de consultar un pass y el siguiente.
local CHECK_DELAYS = { 2, 5, 15, 30 }
local MAX_REQUESTS_PER_SECOND = 8

local remotes = ReplicatedStorage.Remotes
-- Última consulta de cada pass: una respuesta más vieja se descarta.
local lastCheck: { [Player]: { [string]: {} } } = {}
local requests: { [Player]: { second: number, count: number } } = {}

local ShopService = {}

local function startCheck(player: Player, itemId: string): {}
	local token = {}
	lastCheck[player] = lastCheck[player] or {}
	lastCheck[player][itemId] = token
	return token
end

local function check(player: Player, itemId: string, passId: number)
	local token = startCheck(player, itemId)
	for attempt = 1, #CHECK_DELAYS + 1 do
		local ok, result = pcall(PassStore.hasAccess, player, passId)
		if not player.Parent or (lastCheck[player] or {})[itemId] ~= token then
			return
		elseif ok then
			DataService.setPass(player, itemId, result)
			return
		elseif attempt > #CHECK_DELAYS then
			warn(`No se pudo consultar el pass {itemId} de {player.Name}: {result}`)
			return
		end
		task.wait(CHECK_DELAYS[attempt])
	end
end

-- Consulta todos sus passes, sin esperar. Se llama en cada aparición.
function ShopService.refresh(player: Player)
	for itemId, passId in CosmeticConfig.PassIds do
		if passId ~= 0 then
			task.spawn(check, player, itemId, passId)
		end
	end
end

local function onPromptFinished(player: Player, passId: number, wasPurchased: boolean)
	if not wasPurchased or not player.Parent then
		return
	end
	for itemId, id in CosmeticConfig.PassIds do
		if id ~= 0 and id == passId then
			startCheck(player, itemId) -- anula las consultas en camino
			DataService.setPass(player, itemId, true)
			remotes.ProgressEvent:FireClient(player, "Purchase", { itemId = itemId })
		end
	end
end

-- Regala un cosmético, o las piezas de un conjunto, para siempre. No revisa quién
-- lo pide. Devuelve false si no existe o el jugador ya se fue.
function ShopService.grant(player: Player, itemId: string): boolean
	local pieces = Cosmetics.getPieces(itemId)
	if not pieces or not DataService.get(player) then
		return false
	end
	DataService.update(player, function(data)
		for _, id in pieces do
			data.Cosmetics[id] = true
		end
	end)
	return true
end

-- Pone o quita un cosmético o un conjunto. Devuelve false si no lo tiene completo.
function ShopService.setWorn(player: Player, itemId: string, isWorn: boolean): boolean
	local pieces = Cosmetics.getPieces(itemId)
	if not pieces or not DataService.get(player) then
		return false
	end
	for _, id in pieces do
		if isWorn and not DataService.hasCosmetic(player, id) then
			return false
		end
	end
	for _, id in pieces do
		local slot = CosmeticConfig.Cosmetics[id].Slot
		if isWorn or Cosmetics.getWorn(player, slot) == id then
			DataService.update(player, function(data)
				data.Worn[slot] = if isWorn then id else nil
			end, `Worn_{slot}`)
		end
	end
	return true
end

-- Solo en el lobby y sin pasar del límite de solicitudes.
local function canRequest(player: Player): boolean
	local second = math.floor(os.clock())
	local current = requests[player]
	if not current or current.second ~= second then
		current = { second = second, count = 0 }
		requests[player] = current
	end
	current.count += 1
	return current.count <= MAX_REQUESTS_PER_SECOND and player:GetAttribute("Zone") == "Lobby"
end

local function onBuy(player: Player, itemId: unknown)
	if not player.Parent or not canRequest(player) or type(itemId) ~= "string" then
		return
	end
	local passId = CosmeticConfig.PassIds[itemId]
	local pieces = Cosmetics.getPieces(itemId)
	-- Sin pass creado no hay nada que vender, y lo que ya tiene no se cobra.
	if not passId or passId == 0 or not pieces or Cosmetics.countOwned(player, pieces) == #pieces then
		return
	end
	PassStore.prompt(player, passId)
end

local function onEquip(player: Player, itemId: unknown, isWorn: unknown)
	if player.Parent and canRequest(player) and type(itemId) == "string" and type(isWorn) == "boolean" then
		ShopService.setWorn(player, itemId, isWorn)
	end
end

function ShopService.start()
	PassStore.onPromptFinished(onPromptFinished)
	remotes.BuyCosmetic.OnServerEvent:Connect(onBuy)
	remotes.EquipCosmetic.OnServerEvent:Connect(onEquip)
	DataService.onAwarded(function(player, id)
		remotes.ProgressEvent:FireClient(player, "Achievement", { itemId = id })
	end)
	Players.PlayerRemoving:Connect(function(player)
		lastCheck[player] = nil
		requests[player] = nil
	end)
end

return ShopService
