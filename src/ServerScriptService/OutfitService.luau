--!strict
-- Viste al avatar con la varita, el sombrero y la capa que eligió el jugador, y
-- los cambia si elige otros.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Cosmetics = require(ReplicatedStorage.Shared.Cosmetics)

-- Accesorios del avatar que ocuparían el mismo lugar.
local REPLACED = { [Enum.AccessoryType.Hat] = true, [Enum.AccessoryType.Back] = true }

local connections: { [Player]: { RBXScriptConnection } } = {}

local OutfitService = {}

local function removeReplaced(instance: Instance)
	if instance:IsA("Accessory") and REPLACED[instance.AccessoryType] then
		instance:Destroy()
	end
end

local function disconnect(player: Player)
	for _, connection in connections[player] or {} do
		connection:Disconnect()
	end
	connections[player] = nil
end

function OutfitService.equip(player: Player, character: Model)
	disconnect(player)
	local list = {}
	for _, slot in Cosmetics.WearableSlots do
		local function dress()
			Cosmetics.dress(character, slot, Cosmetics.getWorn(player, slot))
		end
		dress()
		table.insert(list, player:GetAttributeChangedSignal(Cosmetics.getLookAttribute(slot)):Connect(dress))
	end
	for _, child in character:GetChildren() do
		removeReplaced(child)
	end
	-- Los accesorios pueden terminar de cargar después.
	table.insert(list, character.ChildAdded:Connect(function(child)
		task.defer(removeReplaced, child)
	end))
	connections[player] = list
end

Players.PlayerRemoving:Connect(disconnect)

return OutfitService
