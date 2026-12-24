--!strict
-- Geometría que comparten cliente y servidor, para que ambos apunten igual.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CombatConfig = require(ReplicatedStorage:WaitForChild("Config"):WaitForChild("CombatConfig"))

local HALF_HITBOX = CombatConfig.HitboxSize / 2

local SpellMath = {}

-- Punto en el suelo bajo el personaje. nil si le falta alguna parte.
function SpellMath.getFeet(character: Model): Vector3?
	local root = character:FindFirstChild("HumanoidRootPart")
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not root or not root:IsA("BasePart") or not humanoid then
		return nil
	end
	local height = if humanoid.RigType == Enum.HumanoidRigType.R6
		then 3
		else root.Size.Y / 2 + humanoid.HipHeight
	return root.Position - Vector3.new(0, height, 0)
end

function SpellMath.getHitboxCenter(character: Model): Vector3?
	local feet = SpellMath.getFeet(character)
	return if feet then feet + Vector3.new(0, HALF_HITBOX.Y, 0) else nil
end

function SpellMath.getCastOrigin(character: Model): Vector3?
	local feet = SpellMath.getFeet(character)
	return if feet then feet + Vector3.new(0, CombatConfig.CastHeight, 0) else nil
end

-- Fracción (0 a 1) del recorrido en que el segmento entra en la zona de
-- impacto centrada en `center`, o nil si no la toca.
function SpellMath.segmentHitbox(origin: Vector3, displacement: Vector3, center: Vector3): number?
	local relative = origin - center
	local enter, exit = 0, 1
	for _, axis in { "X", "Y", "Z" } do
		local position = (relative :: any)[axis] :: number
		local delta = (displacement :: any)[axis] :: number
		local half = (HALF_HITBOX :: any)[axis] :: number
		if math.abs(delta) < 1e-6 then
			if math.abs(position) > half then
				return nil
			end
		else
			local a = (-half - position) / delta
			local b = (half - position) / delta
			enter = math.max(enter, math.min(a, b))
			exit = math.min(exit, math.max(a, b))
			if enter > exit then
				return nil
			end
		end
	end
	return enter
end

-- Solo el escenario detiene proyectiles y cámara; los jugadores se comprueban
-- aparte con su zona de impacto.
function SpellMath.getArenaParams(): RaycastParams
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace:WaitForChild("Arena"), workspace:WaitForChild("Lobby") }
	params.RespectCanCollide = true
	return params
end

return SpellMath
