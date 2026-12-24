--!strict
-- Vida, regeneración y protección al aparecer. Lo usan RoundService y SpellService.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CombatConfig = require(ReplicatedStorage.Config.CombatConfig)

local REGEN_TICK = 0.2

type State = {
	character: Model,
	humanoid: Humanoid,
	lastDamage: number,
	shield: ForceField?,
}

local states: { [Player]: State } = {}

local HealthService = {}

local function getLivingState(player: Player): State?
	local state = states[player]
	if state and state.humanoid.Health > 0 and state.character:IsDescendantOf(workspace) then
		return state
	end
	return nil
end

-- Empieza a llevar la vida de un personaje recién aparecido.
function HealthService.register(player: Player, character: Model, humanoid: Humanoid)
	humanoid.MaxHealth = CombatConfig.MaxHealth
	humanoid.Health = CombatConfig.MaxHealth

	-- El ForceField es la protección y también su señal visible.
	local shield = Instance.new("ForceField")
	shield.Name = "SpawnProtection"
	shield.Parent = character

	states[player] = {
		character = character,
		humanoid = humanoid,
		lastDamage = -math.huge,
		shield = shield,
	}

	task.delay(CombatConfig.SpawnProtection, function()
		shield:Destroy()
	end)
end

function HealthService.getLivingCharacter(player: Player): Model?
	local state = getLivingState(player)
	return if state then state.character else nil
end

function HealthService.removeProtection(player: Player)
	local state = states[player]
	if state and state.shield then
		state.shield:Destroy()
		state.shield = nil
	end
end

function HealthService.isProtected(player: Player): boolean
	local state = getLivingState(player)
	return state ~= nil and state.shield ~= nil and state.shield.Parent ~= nil
end

-- Devuelve el daño aplicado: 0 si está protegido o eliminado.
function HealthService.damage(victim: Player, amount: number): number
	local state = getLivingState(victim)
	if not state or HealthService.isProtected(victim) then
		return 0
	end
	local applied = math.min(amount, state.humanoid.Health)
	state.lastDamage = os.clock()
	state.humanoid.Health -= applied
	return applied
end

Players.PlayerRemoving:Connect(function(player)
	states[player] = nil
end)

task.spawn(function()
	while true do
		local dt = task.wait(REGEN_TICK)
		local now = os.clock()
		for player in states do
			local state = getLivingState(player)
			if state and now - state.lastDamage >= CombatConfig.RegenDelay then
				local humanoid = state.humanoid
				if humanoid.Health < humanoid.MaxHealth then
					humanoid.Health = math.min(humanoid.MaxHealth, humanoid.Health + CombatConfig.RegenPerSecond * dt)
				end
			end
		end
	end
end)

return HealthService
