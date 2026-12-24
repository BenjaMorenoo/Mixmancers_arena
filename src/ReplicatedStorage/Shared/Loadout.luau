--!strict
-- Hechizo que cada jugador lleva en cada acción. LoadoutService lo guarda como
-- atributo del jugador; sin atributo, vale el inicial.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CombatConfig = require(ReplicatedStorage:WaitForChild("Config"):WaitForChild("CombatConfig"))

local Loadout = {}

function Loadout.getAttributeName(action: string): string
	return `Spell_{action}`
end

function Loadout.get(player: Player, action: string): string
	local chosen = player:GetAttribute(Loadout.getAttributeName(action))
	if type(chosen) == "string" then
		return chosen
	end
	for _, slot in CombatConfig.Loadout do
		if slot.Action == action then
			return slot.SpellId
		end
	end
	error(`Acción desconocida: {action}`)
end

function Loadout.has(player: Player, spellId: string): boolean
	for _, slot in CombatConfig.Loadout do
		if Loadout.get(player, slot.Action) == spellId then
			return true
		end
	end
	return false
end

return Loadout
