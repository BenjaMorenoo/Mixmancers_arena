--!strict
-- Rastros en el piso y mezclas entre elementos.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ComboConfig = require(ReplicatedStorage.Config.ComboConfig)
local SpellMath = require(ReplicatedStorage.Shared.SpellMath)
local ProgressService = require(script.Parent.ProgressService)

type Trail = { id: number, element: string, position: Vector3, expiresAt: number }

local HORIZONTAL = Vector3.new(1, 0, 1)
-- Se retrocede un poco desde el impacto para no empezar dentro del muro.
local BACK_OFF = 0.5

local spellEffect = ReplicatedStorage.Remotes.SpellEffect
local arenaParams = SpellMath.getArenaParams()
local trails: { Trail } = {}
local lastTrailId = 0

local ComboService = {}

local function findCombo(a: string, b: string): string?
	for comboId, combo in ComboConfig.Combos do
		local first, second = combo.Elements[1], combo.Elements[2]
		if (first == a and second == b) or (first == b and second == a) then
			return comboId
		end
	end
	return nil
end

-- El rastro más cercano que contiene el punto y se mezcla con el elemento.
local function findMixableTrail(element: string, position: Vector3): (number?, string?)
	local bestIndex: number?, bestCombo: string? = nil, nil
	local bestDistance = ComboConfig.Trail.Radius
	for index, trail in trails do
		local offset = position - trail.position
		local distance = (offset * HORIZONTAL).Magnitude
		if distance <= bestDistance and math.abs(offset.Y) <= ComboConfig.Trail.MaxHeightDifference then
			local comboId = findCombo(element, trail.element)
			if comboId then
				bestIndex, bestCombo, bestDistance = index, comboId, distance
			end
		end
	end
	return bestIndex, bestCombo
end

-- Un ataque elemental chocó: mezcla con el rastro que haya debajo o deja el suyo.
function ComboService.onImpact(caster: Player, element: string, position: Vector3, direction: Vector3)
	local now = os.clock()
	for index = #trails, 1, -1 do
		if trails[index].expiresAt <= now then
			table.remove(trails, index)
		end
	end

	local down = Vector3.new(0, -ComboConfig.Trail.MaxDrop, 0)
	local floor = workspace:Raycast(position - direction * BACK_OFF, down, arenaParams)
	if not floor then
		return
	end

	local index, comboId = findMixableTrail(element, floor.Position)
	if index and comboId then
		-- La mezcla consume el rastro y el ataque que la completa no deja otro.
		local trail = table.remove(trails, index) :: Trail
		spellEffect:FireAllClients("Combo", {
			comboId = comboId,
			casterId = caster.UserId,
			trailId = trail.id,
			position = floor.Position,
		})
		ProgressService.onCombo(caster, comboId)
		return
	end

	lastTrailId += 1
	table.insert(trails, {
		id = lastTrailId,
		element = element,
		position = floor.Position,
		expiresAt = now + ComboConfig.Trail.Duration,
	})
	spellEffect:FireAllClients("Trail", {
		trailId = lastTrailId,
		element = element,
		position = floor.Position,
	})
end

-- Olvida los rastros, para que no pasen de una ronda a la siguiente.
function ComboService.clear()
	table.clear(trails)
end

return ComboService
