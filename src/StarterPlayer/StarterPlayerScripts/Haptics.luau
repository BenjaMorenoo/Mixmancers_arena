--!strict
-- Vibración del celular o del control. Donde no hay motor, no hace nada.

local Options = require(script.Parent:WaitForChild("Options"))

local TYPES: { [string]: Enum.HapticEffectType } = {
	Tap = Enum.HapticEffectType.UIClick, -- botones y lanzamientos
	Hit = Enum.HapticEffectType.UINotification, -- acertar
	Hurt = Enum.HapticEffectType.GameplayCollision, -- recibir un golpe
	Kill = Enum.HapticEffectType.GameplayExplosion, -- vencer o caer
}

local effects: { [string]: HapticEffect } = {}

local Haptics = {}

function Haptics.play(name: string)
	if Options.values.Shake <= 0 then
		return
	end
	local effect = effects[name]
	if not effect then
		effect = Instance.new("HapticEffect")
		effect.Name = name
		effect.Type = TYPES[name]
		effect.Parent = workspace
		effects[name] = effect
	end
	effect:Play()
end

return Haptics
