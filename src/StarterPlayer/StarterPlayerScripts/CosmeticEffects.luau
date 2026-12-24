--!strict
-- Dibuja las estelas al caminar y los efectos de eliminación. Son chicos, breves
-- y traslúcidos: no tapan a nadie ni se parecen a un hechizo.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Cosmetics = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Cosmetics"))
local SpellMath = require(ReplicatedStorage.Shared:WaitForChild("SpellMath"))
local Options = require(script.Parent:WaitForChild("Options"))

local SPARK_TEXTURE = "rbxasset://textures/particles/sparkles_main.dds"
local WALK_REFRESH = 0.1
-- Velocidades en studs por segundo: se deja estela al caminar, no al caer.
local MIN_WALK_SPEED = 3
local MAX_FALL_SPEED = 6

local V = Vector3.new

-- Partículas de cada estela, en los pies.
local WALK_TRAILS: { [string]: { [string]: any } } = {
	TrailFireflies = {
		Color = ColorSequence.new(Color3.fromRGB(120, 200, 60)),
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.3, 0.6),
			NumberSequenceKeypoint.new(1, 0),
		}),
		Lifetime = NumberRange.new(1, 1.6),
		Speed = NumberRange.new(0.4, 1.2),
		Acceleration = V(0, 1, 0),
		Rate = 16,
		LightEmission = 0.8,
	},
	TrailStardust = {
		Color = ColorSequence.new(Color3.fromRGB(110, 140, 255), Color3.fromRGB(255, 215, 120)),
		Size = NumberSequence.new(0.55, 0),
		Lifetime = NumberRange.new(0.5, 0.9),
		Speed = NumberRange.new(1, 3),
		Acceleration = V(0, -5, 0),
		RotSpeed = NumberRange.new(-180, 180),
		Rate = 16,
		LightEmission = 1,
	},
	TrailChalk = {
		Color = ColorSequence.new(Color3.fromRGB(235, 230, 215)),
		Size = NumberSequence.new(0.3, 0.1),
		Lifetime = NumberRange.new(0.4, 0.7),
		Speed = NumberRange.new(1, 2),
		Acceleration = V(0, -8, 0),
		Rate = 14,
		LightEmission = 0,
	},
}

type Walker = { id: string, character: Model, emitter: ParticleEmitter }
type KillEffect = { duration: number, create: () -> Instance, update: (any, Vector3, number) -> () }
type Playing = { kind: string, object: Instance, center: Vector3, age: number }

local folder: Folder
local walkers: { [Player]: Walker } = {}
local playing: { Playing } = {}
local freeObjects: { [string]: { Instance } } = {}

local CosmeticEffects = {}

----------------------------------------------------------------------
-- Estelas al caminar
----------------------------------------------------------------------

-- Partículas de esa estela en un punto a `height` studs bajo la pieza.
function CosmeticEffects.createWalkTrail(id: string, part: BasePart, height: number): ParticleEmitter
	local place = Instance.new("Attachment")
	place.Name = "WalkTrail"
	place.Position = V(0, 0.3 - height, 0)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = SPARK_TEXTURE
	emitter.SpreadAngle = Vector2.new(70, 70)
	emitter.Enabled = false
	for name, value in WALK_TRAILS[id] do
		(emitter :: any)[name] = value
	end
	emitter.Rate *= Options.values.Particles
	emitter.Parent = place
	place.Parent = part
	return emitter
end

local function removeWalker(player: Player)
	local walker = walkers[player]
	if walker then
		walkers[player] = nil
		local place = walker.emitter.Parent
		if place then
			place:Destroy()
		end
	end
end

local function updateWalker(player: Player)
	local id = Cosmetics.getWorn(player, "WalkTrail")
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local feet = character and SpellMath.getFeet(character)
	if not id or not character or not feet or not (root and root:IsA("BasePart")) then
		removeWalker(player)
		return
	end
	local walker = walkers[player]
	if not walker or walker.id ~= id or walker.character ~= character or not walker.emitter.Parent then
		removeWalker(player)
		local emitter = CosmeticEffects.createWalkTrail(id, root, root.Position.Y - feet.Y)
		walker = { id = id, character = character, emitter = emitter }
		walkers[player] = walker
	end
	local velocity = root.AssemblyLinearVelocity
	local isWalking = (velocity * V(1, 0, 1)).Magnitude > MIN_WALK_SPEED
	walker.emitter.Enabled = isWalking and math.abs(velocity.Y) < MAX_FALL_SPEED
	walker.emitter.Rate = WALK_TRAILS[id].Rate * Options.values.Particles
end

----------------------------------------------------------------------
-- Efectos de eliminación
----------------------------------------------------------------------

local function createPart(size: Vector3, color: Color3, material: Enum.Material): Part
	local part = Instance.new("Part")
	part.Size = size
	part.Color = color
	part.Material = material
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	return part
end

-- Estrellas de la figura, respecto al centro, y qué pares se unen.
local STARS = {
	V(0, 2.6, 0), V(0, 1.2, 0.3), V(-1.9, 0.6, -0.4), V(1.9, 1, 0.4), V(0, -0.6, 0), V(-1.1, -2.4, 0.5), V(1.2, -2.2, -0.5),
}
local LINES = { { 1, 2 }, { 2, 3 }, { 2, 4 }, { 2, 5 }, { 5, 6 }, { 5, 7 } }
local STAR_COLOR = Color3.fromRGB(255, 225, 150)
local LINE_COLOR = Color3.fromRGB(130, 150, 255)

-- Cada papel sale en su propia dirección; con el ángulo áureo no se juntan.
local PAPERS = 12
local GOLDEN_ANGLE = 2.4

local KILL_EFFECTS: { [string]: KillEffect } = {
	KillConstellation = {
		duration = 1.8,
		create = function()
			local base = createPart(Vector3.one, STAR_COLOR, Enum.Material.Neon)
			base.Transparency = 1
			local places = {}
			for index, position in STARS do
				local place = Instance.new("Attachment")
				place.Position = position
				place.Parent = base
				places[index] = place
				local star = createPart(Vector3.one * 0.4, STAR_COLOR, Enum.Material.Neon)
				star.Name = "Star"
				star.Shape = Enum.PartType.Ball
				star.Parent = base
			end
			for _, pair in LINES do
				local beam = Instance.new("Beam")
				beam.Attachment0 = places[pair[1]]
				beam.Attachment1 = places[pair[2]]
				beam.Width0 = 0.12
				beam.Width1 = 0.12
				beam.Segments = 1
				beam.FaceCamera = true
				beam.LightEmission = 1
				beam.Color = ColorSequence.new(LINE_COLOR)
				beam.Parent = base
			end
			return base
		end,
		-- Sube girando y se apaga en la segunda mitad.
		update = function(base: Part, center: Vector3, progress: number)
			local rise = V(0, 1 + 4 * (1 - (1 - progress) ^ 2), 0)
			local origin = CFrame.new(center + rise) * CFrame.Angles(0, progress * 2, 0)
			local transparency = math.clamp(progress * 2 - 1, 0, 1)
			base.CFrame = origin
			local index = 0
			for _, child in base:GetChildren() do
				if child:IsA("Part") then
					index += 1
					child.Position = origin * STARS[index]
					child.Transparency = transparency
				elseif child:IsA("Beam") then
					child.Transparency = NumberSequence.new(0.2 + 0.8 * transparency)
				end
			end
		end,
	},
	KillPapers = {
		duration = 1.6,
		create = function()
			local model = Instance.new("Model")
			for _ = 1, PAPERS do
				local paper = createPart(V(0.7, 0.04, 0.95), Color3.fromRGB(240, 228, 196), Enum.Material.SmoothPlastic)
				paper.Parent = model
			end
			return model
		end,
		-- Saltan hacia afuera y caen planeando.
		update = function(model: Model, center: Vector3, progress: number)
			for index, paper in model:GetChildren() do
				local angle = index * GOLDEN_ANGLE
				local reach = (1.5 + index % 4) * (1 - (1 - progress) ^ 2)
				local height = (6 + index % 3 * 2) * progress - 9 * progress ^ 2
				local sway = math.sin(progress * 9 + index)
				local position = center + V(math.cos(angle) * reach, height, math.sin(angle) * reach)
				local part = paper :: Part
				part.CFrame = CFrame.new(position) * CFrame.Angles(sway, angle + progress * 5, sway / 2)
				part.Transparency = math.clamp(progress * 3 - 2, 0, 1)
			end
		end,
	},
}

local function advance(item: Playing, dt: number): boolean
	local effect = KILL_EFFECTS[item.kind]
	item.age += dt
	if item.age >= effect.duration then
		return false
	end
	effect.update(item.object, item.center, item.age / effect.duration)
	return true
end

-- `center` es el centro del cuerpo del rival vencido.
function CosmeticEffects.playKill(id: string, center: Vector3)
	local pool = freeObjects[id]
	local object = (pool and table.remove(pool)) or KILL_EFFECTS[id].create()
	local item = { kind = id, object = object, center = center, age = 0 }
	advance(item, 0)
	object.Parent = folder
	table.insert(playing, item)
end

function CosmeticEffects.start()
	folder = Instance.new("Folder")
	folder.Name = "CosmeticEffects"
	folder.Parent = workspace

	RunService.RenderStepped:Connect(function(dt)
		for index = #playing, 1, -1 do
			local item = playing[index]
			if not advance(item, dt) then
				item.object.Parent = nil
				freeObjects[item.kind] = freeObjects[item.kind] or {}
				table.insert(freeObjects[item.kind], item.object)
				table.remove(playing, index)
			end
		end
	end)

	ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("RoundEvent").OnClientEvent:Connect(
		function(kind: string, data: any)
			if kind ~= "Elimination" or data.fell or not data.killerId then
				return
			end
			local killer = Players:GetPlayerByUserId(data.killerId)
			local victim = Players:GetPlayerByUserId(data.victimId)
			local id = killer and Cosmetics.getWorn(killer, "KillEffect")
			local center = victim and victim.Character and SpellMath.getHitboxCenter(victim.Character)
			if id and center then
				CosmeticEffects.playKill(id, center)
			end
		end
	)

	Players.PlayerRemoving:Connect(removeWalker)
	task.spawn(function()
		while true do
			for _, player in Players:GetPlayers() do
				updateWalker(player)
			end
			task.wait(WALK_REFRESH)
		end
	end)
end

return CosmeticEffects
