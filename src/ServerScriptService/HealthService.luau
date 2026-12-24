--!strict
-- Vida, regeneración, protección al aparecer y a quién se le debe cada
-- eliminación. Lo usan RoundService y SpellService.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CombatConfig = require(ReplicatedStorage.Config.CombatConfig)

local REGEN_TICK = 0.2

export type Elimination = {
	victim: Player,
	killer: Player?,
	assists: { Player },
	spellId: string?, -- nil si no fue por un hechizo
	creditSpellId: string?, -- el que le dio la eliminación al rival, también en una caída
	fell: boolean,
}

type State = {
	character: Model,
	humanoid: Humanoid,
	lastDamage: number,
	shield: ForceField?,
	damageBy: { [Player]: number },
	lastAttacker: Player?,
	lastSpellId: string?,
	eliminated: boolean,
}

local states: { [Player]: State } = {}
local eliminationCallbacks: { (Elimination) -> () } = {}

local HealthService = {}

local function getLivingState(player: Player): State?
	local state = states[player]
	if state and state.humanoid.Health > 0 and state.character:IsDescendantOf(workspace) then
		return state
	end
	return nil
end

-- Empieza a llevar la vida de un personaje recién aparecido.
function HealthService.register(player: Player, character: Model, humanoid: Humanoid, hasProtection: boolean)
	humanoid.MaxHealth = CombatConfig.MaxHealth
	humanoid.Health = CombatConfig.MaxHealth

	local shield: ForceField? = nil
	if hasProtection then
		-- El ForceField es la protección y también su señal visible.
		local forceField = Instance.new("ForceField")
		forceField.Name = "SpawnProtection"
		forceField.Parent = character
		task.delay(CombatConfig.SpawnProtection, function()
			forceField:Destroy()
		end)
		shield = forceField
	end

	states[player] = {
		character = character,
		humanoid = humanoid,
		lastDamage = -math.huge,
		shield = shield,
		damageBy = {},
		eliminated = false,
	}
end

function HealthService.onEliminated(callback: (Elimination) -> ())
	table.insert(eliminationCallbacks, callback)
end

-- Elimina al personaje actual y reparte el crédito. Repetirlo no hace nada.
function HealthService.eliminate(victim: Player, fell: boolean, killer: Player?, spellId: string?)
	local state = states[victim]
	if not state or state.eliminated then
		return
	end
	state.eliminated = true

	-- Caer, reiniciar el personaje o salir no le quita la eliminación al rival
	-- que acaba de hacer daño.
	local creditSpellId = spellId
	if not killer and os.clock() - state.lastDamage <= CombatConfig.FallCreditTime then
		killer = state.lastAttacker
		creditSpellId = state.lastSpellId
	end
	if killer and not killer.Parent then
		killer = nil
	end
	local assists = {}
	for player, amount in state.damageBy do
		if player ~= killer and player.Parent and amount >= CombatConfig.AssistDamage then
			table.insert(assists, player)
		end
	end

	state.humanoid.Health = 0
	for _, callback in eliminationCallbacks do
		callback({
			victim = victim,
			killer = killer,
			assists = assists,
			spellId = spellId,
			creditSpellId = creditSpellId,
			fell = fell,
		})
	end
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
function HealthService.damage(victim: Player, amount: number, attacker: Player, spellId: string): number
	local state = getLivingState(victim)
	if not state or HealthService.isProtected(victim) then
		return 0
	end
	local applied = math.min(amount, state.humanoid.Health)
	state.lastDamage = os.clock()
	state.lastAttacker = attacker
	state.lastSpellId = spellId
	state.damageBy[attacker] = (state.damageBy[attacker] or 0) + applied
	if applied >= state.humanoid.Health then
		HealthService.eliminate(victim, false, attacker, spellId)
	else
		state.humanoid.Health -= applied
	end
	return applied
end

Players.PlayerRemoving:Connect(function(player)
	HealthService.eliminate(player, false)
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
				else
					-- Un daño ya recuperado no cuenta como asistencia.
					table.clear(state.damageBy)
				end
			end
		end
	end
end)

return HealthService
