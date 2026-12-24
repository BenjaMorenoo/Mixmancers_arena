--!strict
-- Calcula y aplica el teletransporte del destello.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CombatConfig = require(ReplicatedStorage.Config.CombatConfig)
local SpellMath = require(ReplicatedStorage.Shared.SpellMath)

-- Los desniveles menores a esta altura se suben, como al caminar.
local STEP_HEIGHT = 2.2
local BODY_HEIGHT = 3.4
-- Más angosto que el cuerpo: un barrido que empieza tocando un muro no lo ve.
local SWEEP_SIZE = Vector3.new(0.8, BODY_HEIGHT, 0.8)
-- Espacio que queda entre el centro del cuerpo y el muro.
local CLEARANCE = 1.2
local MIN_TRAVEL = 1

local arenaParams = SpellMath.getArenaParams()

local BlinkService = {}

-- Desplazamiento permitido hacia el punto pedido, o nil si no es válido o no
-- hay espacio. NaN no supera ninguna comparación y queda descartado.
local function getDisplacement(feet: Vector3, target: Vector3, range: number): Vector3?
	local offset = (target - feet) * Vector3.new(1, 0, 1)
	local distance = offset.Magnitude
	if not (distance >= MIN_TRAVEL and distance <= range * 2) then
		return nil
	end
	local direction = offset / distance
	local travel = math.min(distance, range + CombatConfig.BlinkTolerance)

	local reach = direction * (travel + CLEARANCE)
	local low = feet + Vector3.new(0, STEP_HEIGHT, 0)
	local middle = low + Vector3.new(0, BODY_HEIGHT / 2, 0)
	local hits = {
		workspace:Blockcast(CFrame.lookAlong(middle, direction), SWEEP_SIZE, reach, arenaParams) or false,
		workspace:Raycast(middle, reach, arenaParams) or false,
		workspace:Raycast(low, reach, arenaParams) or false,
	}
	for _, hit in hits do
		if hit then
			local facing = math.max(0.3, -hit.Normal:Dot(direction))
			travel = math.min(travel, hit.Distance - CLEARANCE / facing)
		end
	end
	if travel < MIN_TRAVEL then
		return nil
	end

	local displacement = direction * travel
	local floor = workspace:Raycast(low + displacement, Vector3.new(0, -STEP_HEIGHT, 0), arenaParams)
	local rise = if floor then floor.Position.Y - feet.Y else 0
	return displacement + Vector3.new(0, rise, 0)
end

-- Mueve al personaje. Devuelve el centro del cuerpo antes y después, o nil si
-- no se movió.
function BlinkService.blink(character: Model, target: Vector3, range: number): (Vector3?, Vector3?)
	local feet = SpellMath.getFeet(character)
	local from = SpellMath.getHitboxCenter(character)
	local displacement = feet and getDisplacement(feet, target, range)
	if not from or not displacement then
		return nil, nil
	end
	character:PivotTo(character:GetPivot() + displacement)
	return from, from + displacement
end

return BlinkService
