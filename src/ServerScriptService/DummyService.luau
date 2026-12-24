--!strict
-- Muñecos del lobby: reciben daño, muestran su vida y se recuperan solos.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CombatConfig = require(ReplicatedStorage.Config.CombatConfig)

local RECOVERY_TIME = 3

local folder = workspace:WaitForChild("Lobby"):WaitForChild("Dummies")
local health: { [Instance]: number } = {}
local lastHit: { [Instance]: {} } = {}

local DummyService = {}

local function setHealth(dummy: Instance, value: number)
	health[dummy] = value
	local label = dummy:FindFirstChild("HealthLabel", true)
	if label and label:IsA("TextLabel") then
		label.Text = `Vida {value}/{CombatConfig.MaxHealth}`
	end
	local fill = dummy:FindFirstChild("HealthFill", true)
	if fill and fill:IsA("Frame") then
		fill.Size = UDim2.fromScale(value / CombatConfig.MaxHealth, 1)
	end
end

-- Devuelve el daño aplicado, o 0 si la pieza no es de un muñeco.
function DummyService.hit(part: Instance, amount: number): number
	local dummy = part:FindFirstAncestorOfClass("Model")
	if not dummy or dummy.Parent ~= folder then
		return 0
	end
	local current = health[dummy] or CombatConfig.MaxHealth
	local applied = math.min(amount, current)
	setHealth(dummy, current - applied)

	local token = {}
	lastHit[dummy] = token
	task.delay(RECOVERY_TIME, function()
		if lastHit[dummy] == token then
			setHealth(dummy, CombatConfig.MaxHealth)
		end
	end)
	return applied
end

return DummyService
