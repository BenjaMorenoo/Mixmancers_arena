--!strict
-- Corrige movimientos imposibles. Roblox deja que cada cliente mueva a su
-- personaje, así que uno modificado podría correr de más, teletransportarse o
-- volar. Aquí se lo devuelve al último lugar válido; nunca se expulsa a nadie.
--
-- Cada jugador junta studs para gastar al ritmo de su velocidad, con una reserva:
-- si la red se atrasa y su posición llega de golpe, la reserva lo cubre.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")

local CombatConfig = require(game:GetService("ReplicatedStorage").Config.CombatConfig)
local SpellMath = require(game:GetService("ReplicatedStorage").Shared.SpellMath)
local HealthService = require(script.Parent.HealthService)

local config = CombatConfig.Movement
local HORIZONTAL = Vector3.new(1, 0, 1)
-- Se busca piso en esta caja, desde un poco sobre los pies hasta bajo ellos.
local GROUND_BOX = Vector3.new(4, 3, 4)
local GROUND_OFFSET = Vector3.new(0, -0.5, 0)
-- Bajar esto cuenta como estar cayendo.
local FALL_STEP = 1
-- Segundos entre dos avisos del mismo jugador en el registro del servidor.
local WARN_INTERVAL = 5

type Shift = { offset: Vector3, isApplied: boolean, expiresAt: number }
type State = {
	character: Model,
	root: BasePart,
	valid: CFrame, -- último lugar válido
	checkedAt: number,
	travel: number, -- studs de lado que puede gastar
	climb: number, -- studs hacia arriba que puede gastar
	extraUntil: number,
	shift: Shift?,
	ground: CFrame, -- último lugar válido con piso
	airHeight: number,
	airSince: number,
}

local states: { [Player]: State } = {}
local warnedAt: { [Player]: number } = {}

local MovementService = {}

local function getState(player: Player): State?
	local character = HealthService.getLivingCharacter(player)
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not character or not root or not root:IsA("BasePart") then
		states[player] = nil
		return nil
	end
	local state = states[player]
	if not state or state.character ~= character then
		-- Recién aparecido: donde lo puso el servidor es válido.
		local now = os.clock()
		state = {
			character = character,
			root = root,
			valid = root.CFrame,
			checkedAt = now,
			travel = config.TravelReserve,
			climb = config.ClimbReserve,
			extraUntil = 0,
			ground = root.CFrame,
			airHeight = root.Position.Y,
			airSince = now,
		}
		states[player] = state
	end
	return state
end

local function correct(player: Player, state: State, place: CFrame, reason: string)
	local now = os.clock()
	if now - (warnedAt[player] or -math.huge) >= WARN_INTERVAL then
		warnedAt[player] = now
		warn(`Movimiento corregido a {player.Name}: {reason}`)
	end
	state.character:PivotTo(place)
	state.root.AssemblyLinearVelocity = Vector3.zero
	state.valid = place
	state.airHeight = place.Y
	state.airSince = now
end

local function hasGround(state: State): boolean
	local feet = SpellMath.getFeet(state.character)
	if not feet then
		return true
	end
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { state.character }
	params.RespectCanCollide = true
	params.MaxParts = 1
	return #workspace:GetPartBoundsInBox(CFrame.new(feet + GROUND_OFFSET), GROUND_BOX, params) > 0
end

-- Tras un destello, el servidor puede ver por un momento la posición anterior: el
-- cliente aún no se entera. Ese ir y volver no se cobra.
local function removeShift(state: State, delta: Vector3, now: number): Vector3
	local shift = state.shift
	if not shift then
		return delta
	elseif now >= shift.expiresAt then
		state.shift = nil
		return delta
	end
	local other = if shift.isApplied then delta + shift.offset else delta - shift.offset
	if other.Magnitude < delta.Magnitude then
		shift.isApplied = not shift.isApplied
		return other
	end
	return delta
end

-- Revisa dónde está ahora el jugador y lo corrige si no pudo llegar ahí.
function MovementService.check(player: Player)
	local state = getState(player)
	if not state then
		return
	end
	local now = os.clock()
	local dt = now - state.checkedAt
	state.checkedAt = now
	local hasExtra = now < state.extraUntil
	if not hasExtra or state.travel < config.TravelReserve then
		local speed = StarterPlayer.CharacterWalkSpeed * config.SpeedTolerance
		state.travel = math.min(config.TravelReserve, state.travel + speed * dt)
	end
	if not hasExtra or state.climb < config.ClimbReserve then
		state.climb = math.min(config.ClimbReserve, state.climb + config.ClimbSpeed * dt)
	end

	local current = state.root.CFrame
	local delta = removeShift(state, current.Position - state.valid.Position, now)
	local travelled = (delta * HORIZONTAL).Magnitude
	-- Escrito así, una posición NaN tampoco pasa.
	if not (travelled <= state.travel and delta.Y <= state.climb) then
		correct(player, state, state.valid, string.format("%.0f studs de lado, %.0f hacia arriba", travelled, delta.Y))
		return
	end
	state.travel -= travelled
	state.climb -= math.max(0, delta.Y)
	state.valid = current

	if current.Y < state.airHeight - FALL_STEP then
		state.airHeight = current.Y
		state.airSince = now
	elseif now - state.airSince >= config.MaxAirTime / 4 then
		-- Solo se busca piso de vez en cuando: hace falta para saber si vuela.
		if hasGround(state) then
			state.ground = current
			state.airHeight = current.Y
			state.airSince = now
		elseif now - state.airSince >= config.MaxAirTime then
			correct(player, state, state.ground, "seguía en el aire sin caer")
		end
	end
end

-- El servidor lo movió: un destello.
function MovementService.shift(player: Player, offset: Vector3)
	local state = getState(player)
	if state then
		state.valid += offset
		state.shift = { offset = offset, isApplied = true, expiresAt = os.clock() + config.ExtraTime }
	end
end

-- Un hechizo lo va a mover: studs de más, por un momento, de lado y hacia arriba.
function MovementService.allow(player: Player, travel: number, climb: number)
	local state = getState(player)
	if state then
		state.travel += travel
		state.climb += climb
		state.extraUntil = os.clock() + config.ExtraTime
	end
end

Players.PlayerRemoving:Connect(function(player)
	states[player] = nil
	warnedAt[player] = nil
end)

-- Antes de Heartbeat, donde SpellService mueve los proyectiles.
RunService.PostSimulation:Connect(function()
	for _, player in Players:GetPlayers() do
		MovementService.check(player)
	end
end)

return MovementService
