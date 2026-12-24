--!strict
-- Atiende el selector de hechizos del lobby.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CombatConfig = require(ReplicatedStorage.Config.CombatConfig)
local Loadout = require(ReplicatedStorage.Shared.Loadout)
local SpellConfig = require(ReplicatedStorage.Config.SpellConfig)

local LoadoutService = {}

local function select(player: Player, action: unknown, spellId: unknown)
	if type(action) ~= "string" or type(spellId) ~= "string" or player:GetAttribute("Zone") ~= "Lobby" then
		return
	end
	local spell = SpellConfig[spellId]
	local target = nil
	for _, slot in CombatConfig.Loadout do
		if slot.Action == action then
			target = slot
		end
	end
	if not spell or not target or spell.Category ~= target.Category then
		return
	end

	-- Si ya lo lleva en otra acción, las dos se intercambian.
	local previous = Loadout.get(player, action)
	for _, slot in CombatConfig.Loadout do
		if slot.Action ~= action and Loadout.get(player, slot.Action) == spellId then
			player:SetAttribute(Loadout.getAttributeName(slot.Action), previous)
		end
	end
	player:SetAttribute(Loadout.getAttributeName(action), spellId)
end

function LoadoutService.start()
	ReplicatedStorage.Remotes.SelectSpell.OnServerEvent:Connect(select)
end

return LoadoutService
