--!strict
-- Muros de piedra: dónde caben, cuánto aguantan y cuándo se van. Se ponen dentro
-- de la arena o del lobby, así que detienen proyectiles, destellos y cámara como
-- cualquier otra pared.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CombatConfig = require(ReplicatedStorage.Config.CombatConfig)
local SpellConfig = require(ReplicatedStorage.Config.SpellConfig)
local SpellMath = require(ReplicatedStorage.Shared.SpellMath)

local WALL_SIZE = Vector3.new(12, 8, 2)
-- Piedras una al lado de otra: ancho y alto como fracción del muro.
local STONES = { { 0.18, 0.82 }, { 0.22, 1 }, { 0.2, 0.9 }, { 0.22, 0.97 }, { 0.18, 0.78 } }
-- Lo que se entierra, para que no quede un hueco en una rampa.
local SUNK = 1.5
local MIN_DISTANCE = 4
local STEP = 1.5
-- El piso se busca desde esta altura sobre los pies y hasta esta profundidad.
local FLOOR_ABOVE = 6
local FLOOR_DEPTH = 16
-- Color de la piedra a punto de romperse.
local BROKEN_COLOR = Color3.fromRGB(70, 50, 45)

type Wall = { model: Model, health: number, spellId: string }

local HORIZONTAL = Vector3.new(1, 0, 1)
local spellEffect = ReplicatedStorage.Remotes.SpellEffect
local arenaParams = SpellMath.getArenaParams()
local walls: { [Model]: Wall } = {}

local WallService = {}

local function touchesPlayer(cframe: CFrame): boolean
	local characters = {}
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(characters, player.Character)
		end
	end
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = characters
	return #workspace:GetPartBoundsInBox(cframe, WALL_SIZE + Vector3.new(1, 0, 1), params) > 0
end

-- El punto apuntado, o el más cercano antes de él con piso y sin nadie encima.
-- NaN no supera ninguna comparación y queda descartado.
local function findPlace(feet: Vector3, target: Vector3, range: number): CFrame?
	local offset = (target - feet) * HORIZONTAL
	local distance = offset.Magnitude
	if not (distance >= 0.1 and distance <= range * 2) then
		return nil
	end
	local direction = offset / distance
	local travel = math.clamp(distance, MIN_DISTANCE, range + CombatConfig.BlinkTolerance)
	local obstacle = workspace:Raycast(feet + Vector3.new(0, 3, 0), direction * travel, arenaParams)
	if obstacle then
		travel = obstacle.Distance - WALL_SIZE.Z / 2
	end
	while travel >= MIN_DISTANCE do
		local above = feet + direction * travel + Vector3.new(0, FLOOR_ABOVE, 0)
		local floor = workspace:Raycast(above, Vector3.new(0, -FLOOR_DEPTH, 0), arenaParams)
		if floor then
			local center = floor.Position + Vector3.new(0, WALL_SIZE.Y / 2, 0)
			local cframe = CFrame.lookAlong(center, direction)
			if not touchesPlayer(cframe) then
				return cframe
			end
		end
		travel -= STEP
	end
	return nil
end

local function remove(wall: Wall, isBroken: boolean)
	if walls[wall.model] then
		walls[wall.model] = nil
		spellEffect:FireAllClients("WallEnd", {
			spellId = wall.spellId,
			cframe = wall.model:GetPivot(),
			isBroken = isBroken,
		})
		wall.model:Destroy()
	end
end

-- Agrega un modelo de Assets, solo a la vista. Conserva su tamaño: es algo mayor
-- que el muro porque incluye escombros y la parte enterrada. Devuelve si existe.
local function addMesh(model: Model, name: string, cframe: CFrame): boolean
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local source = assets and assets:FindFirstChild(name)
	if not source or not source:IsA("MeshPart") then
		return false
	end
	local mesh = source:Clone()
	mesh.Anchored = true
	mesh.CanCollide = false
	mesh.CanQuery = false
	mesh.CanTouch = false
	mesh:PivotTo(cframe)
	mesh.Parent = model
	return true
end

-- Levanta un muro. Devuelve dónde quedó, o nil si no cabe.
function WallService.raise(character: Model, spellId: string, target: Vector3): CFrame?
	local spell = SpellConfig[spellId]
	local feet = SpellMath.getFeet(character)
	local cframe = feet and findPlace(feet, target, spell.Range)
	if not cframe then
		return nil
	end

	local model = Instance.new("Model")
	model.Name = spellId
	local x = -WALL_SIZE.X / 2
	for index, stone in STONES do
		local width, height = stone[1] * WALL_SIZE.X, stone[2] * WALL_SIZE.Y
		local part = Instance.new("Part")
		part.Name = "Stone"
		part.Anchored = true
		part.Material = Enum.Material.Slate
		part.Color = spell.Color:Lerp(Color3.new(), if index % 2 == 0 then 0.15 else 0.3)
		part.Size = Vector3.new(width, height + SUNK, WALL_SIZE.Z - (index % 2) * 0.4)
		part.CFrame = cframe * CFrame.new(x + width / 2, (height - SUNK - WALL_SIZE.Y) / 2, 0)
		part.Parent = model
		x += width
	end
	model.WorldPivot = cframe
	-- Con modelo, las piedras quedan invisibles y siguen dando la forma que choca.
	if addMesh(model, spellId, cframe) then
		for _, stone in model:GetChildren() do
			if stone.Name == "Stone" then
				(stone :: Part).Transparency = 1
			end
		end
	end
	local owner = Players:GetPlayerFromCharacter(character)
	local isLobby = owner ~= nil and owner:GetAttribute("Zone") == "Lobby"
	model.Parent = if isLobby then workspace.Lobby else workspace.Arena

	local wall = { model = model, health = spell.Health :: number, spellId = spellId }
	walls[model] = wall
	task.delay(spell.Duration :: number, remove, wall, false)
	return cframe
end

-- Daña el muro al que pertenece la pieza. Devuelve si era de uno.
function WallService.hit(part: Instance, damage: number): boolean
	local model = part:FindFirstAncestorOfClass("Model")
	local wall = model and walls[model]
	if not wall then
		return false
	end
	local before = wall.health
	wall.health -= damage
	if wall.health <= 0 then
		remove(wall, true)
	else
		-- El primer golpe que aguanta lo agrieta.
		local whole = wall.model:FindFirstChild(wall.spellId)
		if whole and addMesh(wall.model, wall.spellId .. "Cracked", wall.model:GetPivot()) then
			whole:Destroy()
		end
		for _, stone in wall.model:GetChildren() do
			local piece = stone :: BasePart
			piece.Color = piece.Color:Lerp(BROKEN_COLOR, damage / before)
		end
	end
	return true
end

function WallService.clear()
	for _, wall in table.clone(walls) do
		remove(wall, false)
	end
end

return WallService
