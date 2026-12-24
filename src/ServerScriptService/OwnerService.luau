--!strict
-- Menú privado del dueño del juego: monedas y cualquier cosmético, solo para él.
-- El dueño es la cuenta de Roblox a la que pertenece el juego. El menú y su evento
-- se copian solo en su PlayerGui, que los demás jugadores no reciben; aun así, cada
-- pedido vuelve a comprobar quién lo envía.
--
-- Los cosméticos quedan prestados: valen mientras los lleva puestos y no se
-- mezclan con los ganados ni con los comprados.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local CosmeticConfig = require(ReplicatedStorage.Config.CosmeticConfig)
local Cosmetics = require(ReplicatedStorage.Shared.Cosmetics)
local DataService = require(script.Parent.DataService)
local RequestLimiter = require(script.Parent.RequestLimiter)

local MAX_COINS_PER_REQUEST = 100_000
-- El menú no sube las monedas de aquí; lo ganado jugando no tiene tope.
local MAX_BALANCE = 1_000_000

local canRequest = RequestLimiter.new(10)

local OwnerService = {}

function OwnerService.isOwner(player: Player): boolean
	return game.CreatorType == Enum.CreatorType.User and game.CreatorId > 0 and player.UserId == game.CreatorId
end

local function giveCoins(player: Player, amount: unknown)
	-- NaN e infinito no pasan la comprobación de número entero.
	if type(amount) ~= "number" or amount % 1 ~= 0 or amount < 1 or amount > MAX_COINS_PER_REQUEST then
		return
	end
	DataService.update(player, function(data)
		data.Coins = math.max(data.Coins, math.min(data.Coins + amount, MAX_BALANCE))
	end)
end

local function wear(player: Player, itemId: unknown, isWorn: unknown)
	if type(itemId) ~= "string" or type(isWorn) ~= "boolean" then
		return
	end
	for _, id in Cosmetics.getPieces(itemId) or {} do
		local slot = CosmeticConfig.Cosmetics[id].Slot
		if isWorn or Cosmetics.getWorn(player, slot) == id then
			local worn = if isWorn then id else nil
			-- La misma etiqueta que usa la tienda: vale lo último que se eligió.
			DataService.update(player, function(data)
				data.Worn[slot] = worn
				data.Lent[slot] = worn
			end, `Worn_{slot}`)
		end
	end
end

local function onRequest(player: Player, action: unknown, ...: unknown)
	if not OwnerService.isOwner(player) or not canRequest(player) then
		return
	elseif action == "Coins" then
		giveCoins(player, ...)
	elseif action == "Wear" then
		wear(player, ...)
	end
end

local function giveMenu(player: Player)
	if not OwnerService.isOwner(player) then
		return
	end
	local menu = ServerStorage.OwnerMenu:Clone()
	menu:SetAttribute("MaxCoins", MAX_COINS_PER_REQUEST)
	local request = Instance.new("RemoteEvent")
	request.Name = "Request"
	request.OnServerEvent:Connect(onRequest)
	request.Parent = menu
	menu.Parent = player:WaitForChild("PlayerGui")
end

function OwnerService.start()
	Players.PlayerAdded:Connect(giveMenu)
	for _, player in Players:GetPlayers() do
		task.spawn(giveMenu, player)
	end
end

return OwnerService
