--!strict
-- Valida cada lanzamiento, simula los proyectiles y aplica sus efectos.
-- Del cliente solo se usa el punto al que apunta; el origen y la dirección los
-- calcula el servidor.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CombatConfig = require(ReplicatedStorage.Config.CombatConfig)
local SpellConfig = require(ReplicatedStorage.Config.SpellConfig)
local Loadout = require(ReplicatedStorage.Shared.Loadout)
local RoundRules = require(ReplicatedStorage.Shared.RoundRules)
local SpellMath = require(ReplicatedStorage.Shared.SpellMath)
local BlinkService = require(script.Parent.BlinkService)
local ComboService = require(script.Parent.ComboService)
local DummyService = require(script.Parent.DummyService)
local HealthService = require(script.Parent.HealthService)
local MovementService = require(script.Parent.MovementService)
local StatsService = require(script.Parent.StatsService)
local StatusService = require(script.Parent.StatusService)
local WallService = require(script.Parent.WallService)

-- El punto apuntado se mide desde la cámara, algo más lejos que el alcance.
local AIM_DISTANCE_MARGIN = 20
-- Studs que se le permiten de más a quien empuja la ráfaga o hace un salto
-- astral, sobre lo que mueve el hechizo.
local MOVE_MARGIN = 8

local castSpell = ReplicatedStorage.Remotes.CastSpell
local spellEffect = ReplicatedStorage.Remotes.SpellEffect

type Caster = {
	readyAt: { [string]: number },
	tokens: number,
	lastRequest: number,
}

type Projectile = {
	caster: Player,
	castId: number,
	spellId: string,
	spell: SpellConfig.Spell,
	position: Vector3,
	direction: Vector3,
	remaining: number,
}

local casters: { [Player]: Caster } = {}
local projectiles: { Projectile } = {}
local arenaParams = SpellMath.getArenaParams()

local function getCaster(player: Player): Caster
	local caster = casters[player]
	if not caster then
		caster = { readyAt = {}, tokens = CombatConfig.MaxRequestsPerSecond, lastRequest = os.clock() }
		casters[player] = caster
	end
	return caster
end

local function consumeRequest(caster: Caster, now: number): boolean
	local limit = CombatConfig.MaxRequestsPerSecond
	caster.tokens = math.min(limit, caster.tokens + (now - caster.lastRequest) * limit)
	caster.lastRequest = now
	if caster.tokens < 1 then
		return false
	end
	caster.tokens -= 1
	return true
end

-- Dirección desde el origen real hacia el punto apuntado, o nil si no es válida.
-- NaN no supera ninguna comparación, así que también queda descartado.
local function getDirection(origin: Vector3, aimPoint: Vector3, range: number): Vector3?
	local offset = aimPoint - origin
	local distance = offset.Magnitude
	if distance >= 1 and distance <= range + AIM_DISTANCE_MARGIN then
		return offset / distance
	end
	return nil
end

local function isCastId(value: unknown): boolean
	return type(value) == "number" and value >= 1 and value <= 2 ^ 31 and value % 1 == 0
end

-- Cada función devuelve si el hechizo llegó a lanzarse.
local function launchProjectile(player: Player, character: Model, spellId: string, castId: number, target: Vector3): boolean
	local spell = SpellConfig[spellId]
	local origin = SpellMath.getCastOrigin(character)
	local direction = origin and getDirection(origin, target, spell.Range)
	if not origin or not direction then
		return false
	end
	-- La protección al aparecer se pierde solo al atacar.
	HealthService.removeProtection(player)
	table.insert(projectiles, {
		caster = player,
		castId = castId,
		spellId = spellId,
		spell = spell,
		position = origin,
		direction = direction,
		remaining = spell.Range,
	})
	spellEffect:FireAllClients("Launch", {
		casterId = player.UserId,
		castId = castId,
		spellId = spellId,
		origin = origin,
		direction = direction,
	})
	return true
end

local function raiseShield(player: Player, character: Model, spellId: string): boolean
	StatusService.shield(character, SpellConfig[spellId].Duration :: number)
	spellEffect:FireAllClients("Shield", { casterId = player.UserId, spellId = spellId })
	return true
end

local function blink(player: Player, character: Model, spellId: string, target: Vector3): boolean
	local from, to = BlinkService.blink(character, target, SpellConfig[spellId].Range)
	if not from or not to then
		return false
	end
	MovementService.shift(player, to - from)
	spellEffect:FireAllClients("Blink", { casterId = player.UserId, spellId = spellId, from = from, to = to })
	return true
end

local function raiseWall(player: Player, character: Model, spellId: string, target: Vector3): boolean
	local cframe = WallService.raise(character, spellId, target)
	if not cframe then
		return false
	end
	spellEffect:FireAllClients("Wall", { casterId = player.UserId, spellId = spellId, cframe = cframe })
	return true
end

-- Cada cliente mueve a su personaje, así que el salto lo aplica el suyo al
-- recibir este aviso.
local function leap(player: Player, character: Model, spellId: string): boolean
	MovementService.allow(player, 0, SpellConfig[spellId].Range + MOVE_MARGIN)
	spellEffect:FireAllClients("Leap", {
		casterId = player.UserId,
		spellId = spellId,
		from = SpellMath.getHitboxCenter(character),
	})
	return true
end

-- `target` es el punto apuntado, el destino del destello o el lugar del muro. El
-- escudo y el salto lo ignoran.
castSpell.OnServerEvent:Connect(function(player: Player, spellId: unknown, castId: unknown, target: unknown)
	-- Una solicitud ya en camino puede llegar después de PlayerRemoving.
	if not player.Parent then
		return
	end
	local now = os.clock()
	local caster = getCaster(player)
	if not consumeRequest(caster, now) then
		return
	end
	if type(spellId) ~= "string" or typeof(target) ~= "Vector3" or not isCastId(castId) then
		return
	end
	local spell = SpellConfig[spellId]
	if not spell or not Loadout.has(player, spellId) then
		return
	end

	-- Que nadie lance desde un lugar al que no pudo llegar.
	MovementService.check(player)
	local character = if RoundRules.canCast(player) then HealthService.getLivingCharacter(player) else nil
	local readyAt = caster.readyAt[spellId] or 0
	local wasCast = false
	if character and now >= readyAt - CombatConfig.CooldownTolerance then
		if spell.Kind == "Projectile" then
			wasCast = launchProjectile(player, character, spellId, castId :: number, target)
		elseif spell.Kind == "Shield" then
			wasCast = raiseShield(player, character, spellId)
		elseif spell.Kind == "Blink" then
			wasCast = blink(player, character, spellId, target)
		elseif spell.Kind == "Wall" then
			wasCast = raiseWall(player, character, spellId, target)
		elseif spell.Kind == "Leap" then
			wasCast = leap(player, character, spellId)
		end
	end

	if wasCast then
		-- Se suma desde readyAt para que la tolerancia no acelere el ritmo.
		caster.readyAt[spellId] = math.max(now, readyAt) + spell.Cooldown
		StatsService.record(player, "Uses", spellId)
	else
		spellEffect:FireClient(player, "Rejected", {
			castId = castId,
			spellId = spellId,
			remaining = math.max(0, readyAt - now),
		})
	end
end)

-- Aplica un impacto. Devuelve el daño hecho y si el escudo lo anuló.
local function hitPlayer(victim: Player, projectile: Projectile): (number, boolean)
	local spell = projectile.spell
	local character = HealthService.getLivingCharacter(victim)
	if not character or HealthService.isProtected(victim) then
		return 0, false
	end
	if StatusService.consumeShield(character) then
		return 0, true
	end
	if spell.Slow then
		StatusService.slow(character, spell.Slow.Fraction, spell.Slow.Duration)
	end
	StatsService.record(projectile.caster, "Hits", projectile.spellId)
	local damage = HealthService.damage(victim, spell.Damage, projectile.caster, projectile.spellId)
	if spell.Push then
		-- Lo aplica el cliente de la víctima, que es quien mueve a su personaje.
		local direction = projectile.direction * Vector3.new(1, 0, 1)
		if direction.Magnitude > 0.01 then
			MovementService.allow(victim, spell.Push + MOVE_MARGIN, 0)
			spellEffect:FireClient(victim, "Push", { displacement = direction.Unit * spell.Push })
		end
	end
	return damage, false
end

-- Avanza un proyectil. Devuelve true cuando termina.
local function step(projectile: Projectile, dt: number): boolean
	local distance = math.min(projectile.spell.Speed * dt, projectile.remaining)
	local displacement = projectile.direction * distance
	local origin = projectile.position

	local hitFraction: number? = nil
	local victim: Player? = nil
	local wall = workspace:Raycast(origin, displacement, arenaParams)
	if wall then
		hitFraction = wall.Distance / distance
	end
	-- Fuera de la ronda los proyectiles atraviesan a los demás jugadores.
	local canHurt = RoundRules.canFight(projectile.caster)
	for _, player in if canHurt then Players:GetPlayers() else {} do
		local isRival = player ~= projectile.caster and RoundRules.canFight(player)
		local character = if isRival then HealthService.getLivingCharacter(player) else nil
		local center = character and SpellMath.getHitboxCenter(character)
		local fraction = center and SpellMath.segmentHitbox(origin, displacement, center)
		if fraction and (not hitFraction or fraction < hitFraction) then
			hitFraction = fraction
			victim = player
		end
	end

	if hitFraction then
		local position = origin + displacement * hitFraction
		local damage, blocked = 0, false
		if victim then
			damage, blocked = hitPlayer(victim, projectile)
		elseif wall and not WallService.hit(wall.Instance, projectile.spell.Damage) then
			damage = DummyService.hit(wall.Instance, projectile.spell.Damage)
		end
		spellEffect:FireAllClients("Impact", {
			casterId = projectile.caster.UserId,
			castId = projectile.castId,
			spellId = projectile.spellId,
			position = position,
			victimId = if victim then victim.UserId else nil,
			damage = damage,
			blocked = blocked,
		})
		-- Un hechizo anulado por el escudo no deja rastro ni mezcla.
		if projectile.spell.Element and not blocked then
			ComboService.onImpact(projectile.caster, projectile.spell.Element, position, projectile.direction)
		end
		return true
	end

	projectile.position = origin + displacement
	projectile.remaining -= distance
	return projectile.remaining <= 0
end

RunService.Heartbeat:Connect(function(dt)
	for index = #projectiles, 1, -1 do
		if step(projectiles[index], dt) then
			table.remove(projectiles, index)
		end
	end
end)

-- Nada en vuelo ni en recarga pasa de una fase a la siguiente.
RoundRules.onPhaseChanged(function()
	table.clear(projectiles)
	ComboService.clear()
	WallService.clear()
	for _, caster in casters do
		table.clear(caster.readyAt)
	end
end)

Players.PlayerRemoving:Connect(function(player)
	casters[player] = nil
end)
