--!strict
-- Estados temporales de cada personaje: ralentización y escudo arcano.
-- Se guardan por personaje, así que se pierden al reaparecer.

local StarterPlayer = game:GetService("StarterPlayer")

local WEAK_KEYS = { __mode = "k" }

local slows: { [Model]: {} } = setmetatable({}, WEAK_KEYS) :: any
local shieldedUntil: { [Model]: number } = setmetatable({}, WEAK_KEYS) :: any

local StatusService = {}

-- No se acumula: una nueva ralentización solo renueva la duración.
function StatusService.slow(character: Model, fraction: number, duration: number)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	local token = {}
	slows[character] = token
	humanoid.WalkSpeed = StarterPlayer.CharacterWalkSpeed * (1 - fraction)
	task.delay(duration, function()
		if slows[character] == token then
			slows[character] = nil
			humanoid.WalkSpeed = StarterPlayer.CharacterWalkSpeed
		end
	end)
end

function StatusService.shield(character: Model, duration: number)
	shieldedUntil[character] = os.clock() + duration
end

-- Gasta el escudo si está activo. Devuelve si lo estaba.
function StatusService.consumeShield(character: Model): boolean
	local untilTime = shieldedUntil[character]
	shieldedUntil[character] = nil
	return untilTime ~= nil and os.clock() < untilTime
end

return StatusService
