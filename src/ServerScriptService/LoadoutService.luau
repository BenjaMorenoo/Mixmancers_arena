--!strict
-- Atiende el selector de hechizos del lobby.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CombatConfig = require(ReplicatedStorage.Config.CombatConfig)
local Loadout = require(ReplicatedStorage.Shared.Loadout)
local SpellConfig = require(ReplicatedStorage.Config.SpellConfig)
local DataService = require(script.Parent.DataService)
local RequestLimiter = require(script.Parent.RequestLimiter)

local canRequest = RequestLimiter.new(10)

local LoadoutService = {}

local function select(player: Player, action: unknown, spellId: unknown)
	if not canRequest(player) or type(action) ~= "string" or type(spellId) ~= "string" then
		return
	elseif player:GetAttribute("Zone") ~= "Lobby" then
		return
	end
	local spell = SpellConfig[spellId]
	local target = nil
	for _, slot in CombatConfig.Loadout do
		if slot.Action == action then
			target = slot
		end
	end
	local current = DataService.get(player)
	if not spell or not target or spell.Category ~= target.Category then
		return
	elseif not current or not DataService.owns(current, spellId) then
		return
	end

	-- Si ya lo lleva en otra acción, las dos se intercambian.
	local previous = Loadout.get(player, action)
	local chosen = {}
	for _, slot in CombatConfig.Loadout do
		local equipped = Loadout.get(player, slot.Action)
		chosen[slot.Action] = if equipped == spellId then previous else equipped
	end
	chosen[action] = spellId
	DataService.update(player, function(data)
		data.Loadout = chosen
	end, "Loadout")
end

function LoadoutService.start()
	ReplicatedStorage.Remotes.SelectSpell.OnServerEvent:Connect(select)
end

return LoadoutService
