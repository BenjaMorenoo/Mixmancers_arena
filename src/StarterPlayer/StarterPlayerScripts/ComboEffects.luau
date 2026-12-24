--!strict
-- Dibuja los rastros del piso y las nubes de vapor con los modelos de
-- ReplicatedStorage.Assets. La nube es opaca y no depende de partículas, para que
-- tape igual con cualquier calidad gráfica; las partículas solo suavizan su borde.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ComboConfig = require(ReplicatedStorage:WaitForChild("Config"):WaitForChild("ComboConfig"))
local Options = require(script.Parent:WaitForChild("Options"))
local SoundController = require(script.Parent:WaitForChild("SoundController"))

local TRAIL_GROW_TIME = 0.2
local TRAIL_FADE_TIME = 0.5

-- El modelo de la nube mide 12 de radio y es opaco hasta esta fracción de él.
local CLOUD_MODEL_RADIUS = 12
local CORE_SCALE = 0.88
local CLOUD_HEIGHT = 2
local CLOUD_GROW_TIME = 0.25
-- Dentro de la nube no se ve más allá de esta distancia.
local VEIL_DISTANCE = 12
local PARKED = CFrame.new(0, -500, 0)

local SMOKE_TEXTURE = "rbxasset://textures/particles/smoke_main.dds"
local FLAKE_TEXTURE = "rbxasset://textures/particles/sparkles_main.dds"
local STEAM_RATE = 30

-- Cómo se ve el rastro de cada elemento.
type TrailStyle = {
	pieces: { string }, -- modelos de Assets; el último suelta las partículas
	flames: string?, -- el modelo que tiembla como una llama
	light: number, -- brillo; con 0 no alumbra
	spin: number, -- radianes por segundo
	particleSize: number,
	particleSpeed: NumberRange,
	emission: number,
}
local TRAIL_STYLES: { [string]: TrailStyle } = {
	-- Brasas que suben
	Fire = {
		pieces = { "FireTrailGround", "FireTrailFlames" },
		flames = "FireTrailFlames",
		light = 1.5,
		spin = 0,
		particleSize = 0.35,
		particleSpeed = NumberRange.new(3, 6),
		emission = 1,
	},
	-- Copos que flotan sobre la escarcha
	Ice = {
		pieces = { "IceTrail" },
		light = 0,
		spin = 0,
		particleSize = 0.5,
		particleSpeed = NumberRange.new(0.4, 1.2),
		emission = 0.4,
	},
	-- Chispas que saltan
	Lightning = {
		pieces = { "LightningTrail" },
		light = 0.7,
		spin = 0,
		particleSize = 0.45,
		particleSpeed = NumberRange.new(4, 9),
		emission = 1,
	},
	-- Motas que levanta el remolino
	Wind = {
		pieces = { "GustTrail" },
		light = 0,
		spin = -4,
		particleSize = 0.4,
		particleSpeed = NumberRange.new(2, 4),
		emission = 0.4,
	},
}

type Piece = { part: MeshPart, size: Vector3, pivot: CFrame }
type TrailVisual = {
	pieces: { Piece },
	flames: Piece?,
	emitter: ParticleEmitter,
	light: PointLight?,
	element: string,
	origin: CFrame,
	age: number,
}
type CloudVisual = { body: Piece, wisps: Piece, steam: ParticleEmitter }
type Cloud = {
	visual: CloudVisual,
	center: Vector3,
	radius: number,
	duration: number,
	age: number,
	scale: number,
	color: Color3,
}

local localPlayer = Players.LocalPlayer
local folder: Folder
local veil: Part
local trails: { [number]: TrailVisual } = {}
local freeTrails: { [string]: { TrailVisual } } = {}
local clouds: { Cloud } = {}
local freeClouds: { CloudVisual } = {}
local hiddenNames: { [Humanoid]: boolean } = {}

local ComboEffects = {}

local function preparePart(part: BasePart)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.CFrame = PARKED
	part.Parent = folder
end

local function createPiece(name: string): Piece
	local part = ReplicatedStorage:WaitForChild("Assets"):WaitForChild(name):Clone() :: MeshPart
	preparePart(part)
	return { part = part, size = part.Size, pivot = part.PivotOffset }
end

-- Pone la pieza con su origen en `origin`. PivotOffset no crece con el tamaño, así
-- que se escala aquí.
local function placePiece(piece: Piece, origin: CFrame, scale: Vector3)
	piece.part.Size = (piece.size * scale):Max(Vector3.one * 0.05)
	piece.part.CFrame = origin * (CFrame.new(piece.pivot.Position * scale) * piece.pivot.Rotation):Inverse()
end

local function createTrail(element: string): TrailVisual
	local config = ComboConfig.Elements[element]
	local style = TRAIL_STYLES[element]
	local flames: Piece? = nil
	local light: PointLight? = nil
	local pieces: { Piece } = {}
	for _, name in style.pieces do
		local piece = createPiece(name)
		table.insert(pieces, piece)
		if name == style.flames then
			flames = piece
		end
	end
	if style.light > 0 then
		local newLight = Instance.new("PointLight")
		newLight.Color = config.Color
		newLight.Range = 14
		newLight.Enabled = false
		newLight.Parent = pieces[#pieces].part
		light = newLight
	end

	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = FLAKE_TEXTURE
	emitter.Color = ColorSequence.new(config.Color)
	emitter.LightEmission = style.emission
	emitter.Size = NumberSequence.new(style.particleSize, 0)
	emitter.Lifetime = NumberRange.new(0.6, 1.2)
	emitter.Speed = style.particleSpeed
	emitter.EmissionDirection = Enum.NormalId.Top
	emitter.Enabled = false
	emitter.Parent = pieces[#pieces].part

	return {
		pieces = pieces,
		flames = flames,
		emitter = emitter,
		light = light,
		element = element,
		origin = PARKED,
		age = 0,
	}
end

local function removeTrail(trailId: number)
	local trail = trails[trailId]
	if trail then
		trails[trailId] = nil
		for _, piece in trail.pieces do
			piece.part.CFrame = PARKED
		end
		if trail.light then
			trail.light.Enabled = false
		end
		trail.emitter.Enabled = false
		table.insert(freeTrails[trail.element], trail)
	end
end

local function addTrail(trailId: number, element: string, position: Vector3)
	freeTrails[element] = freeTrails[element] or {}
	local trail = table.remove(freeTrails[element]) or createTrail(element)
	trail.age = 0
	trail.emitter.Rate = 22 * Options.values.Particles
	trail.emitter.Enabled = true
	if trail.light then
		trail.light.Enabled = not Options.values.ReduceFlashes
	end
	-- Cada rastro queda girado y a una altura algo distinta: no se ven repetidos ni
	-- parpadean al superponerse.
	trail.origin = CFrame.new(position + Vector3.new(0, 0.02 + (trailId % 8) * 0.01, 0))
		* CFrame.Angles(0, trailId * 2.4, 0)
	trails[trailId] = trail
end

local function createCloud(): CloudVisual
	local body = createPiece("SteamCloud")
	local steam = Instance.new("ParticleEmitter")
	steam.Texture = SMOKE_TEXTURE
	steam.Shape = Enum.ParticleEmitterShape.Sphere
	steam.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	steam.Size = NumberSequence.new(4, 7)
	steam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.3, 0.7),
		NumberSequenceKeypoint.new(1, 1),
	})
	steam.Lifetime = NumberRange.new(0.8, 1.4)
	steam.Speed = NumberRange.new(1, 3)
	steam.Rotation = NumberRange.new(0, 360)
	steam.RotSpeed = NumberRange.new(-25, 25)
	steam.Enabled = false
	steam.Parent = body.part
	return { body = body, wisps = createPiece("SteamWisps"), steam = steam }
end

local function addCloud(comboId: string, position: Vector3)
	local combo = ComboConfig.Combos[comboId]
	local visual = table.remove(freeClouds) or createCloud()
	visual.body.part.Color = combo.Color
	visual.wisps.part.Color = combo.Color
	visual.steam.Rate = STEAM_RATE * Options.values.Particles
	visual.steam.Enabled = true
	SoundController.play(comboId, position)
	table.insert(clouds, {
		visual = visual,
		center = position + Vector3.new(0, CLOUD_HEIGHT, 0),
		radius = combo.Radius,
		duration = combo.Duration,
		age = 0,
		scale = 0,
		color = combo.Color,
	})
end

-- Indica si una nube tapa la vista entre dos puntos.
function ComboEffects.isBlocked(from: Vector3, to: Vector3): boolean
	local segment = to - from
	for _, cloud in clouds do
		local relative = cloud.center - from
		local along = math.clamp(relative:Dot(segment) / math.max(segment:Dot(segment), 1e-6), 0, 1)
		-- La nube no sigue bajo el piso.
		if from.Y + segment.Y * along < cloud.center.Y - CLOUD_HEIGHT - 1 then
			continue
		end
		if (relative - segment * along).Magnitude < cloud.radius * CORE_SCALE * cloud.scale then
			return true
		end
	end
	return false
end

local function updateTrails(dt: number)
	for trailId, trail in trails do
		trail.age += dt
		local remaining = ComboConfig.Trail.Duration - trail.age
		if remaining <= 0 then
			removeTrail(trailId)
			continue
		end
		-- Brota desde el centro y al final se hunde en el piso.
		local grow = math.min(1, trail.age / TRAIL_GROW_TIME)
		local height = grow * math.min(1, remaining / TRAIL_FADE_TIME)
		local width = 0.4 + 0.6 * grow
		local origin = trail.origin * CFrame.Angles(0, trail.age * TRAIL_STYLES[trail.element].spin, 0)
		for _, piece in trail.pieces do
			local flicker = 1
			if piece == trail.flames then
				local time = trail.age * 11 + trailId
				flicker = 1 + 0.13 * math.sin(time) + 0.08 * math.sin(time * 2.3)
			end
			placePiece(piece, origin, Vector3.new(width, height * flicker, width))
		end
		if trail.light then
			trail.light.Brightness = TRAIL_STYLES[trail.element].light * height
		end
	end
end

local function updateClouds(dt: number)
	for index = #clouds, 1, -1 do
		local cloud = clouds[index]
		local visual = cloud.visual
		cloud.age += dt
		local remaining = cloud.duration - cloud.age
		if remaining <= 0 then
			visual.steam.Enabled = false
			visual.body.part.CFrame = PARKED
			visual.wisps.part.CFrame = PARKED
			table.insert(freeClouds, visual)
			table.remove(clouds, index)
			continue
		end
		cloud.scale = math.min(1, cloud.age / CLOUD_GROW_TIME, remaining / CLOUD_GROW_TIME)
		local size = cloud.radius / CLOUD_MODEL_RADIUS * cloud.scale
		-- La nube solo se hincha hacia afuera, para no destapar nada.
		local swell = size * (1.015 + 0.015 * math.sin(cloud.age * 3))
		-- Todo se escala desde el piso.
		local floor = cloud.center - Vector3.new(0, CLOUD_HEIGHT * (1 - cloud.scale), 0)
		placePiece(visual.body, CFrame.new(floor), Vector3.new(swell, size, swell))
		placePiece(visual.wisps, CFrame.new(floor) * CFrame.Angles(0, cloud.age * 0.25, 0), Vector3.one * size)
	end
end

-- Con la cámara dentro de la nube, un velo tapa lo que está lejos.
local function updateVeil()
	local cameraCFrame = workspace.CurrentCamera.CFrame
	for _, cloud in clouds do
		if (cameraCFrame.Position - cloud.center).Magnitude < cloud.radius * cloud.scale then
			veil.Color = cloud.color
			veil.CFrame = cameraCFrame * CFrame.new(0, 0, -VEIL_DISTANCE)
			return
		end
	end
	veil.CFrame = PARKED
end

-- Los nombres sobre la cabeza se ven a través de la nube si no se ocultan.
local function updateNames()
	local eye = workspace.CurrentCamera.CFrame.Position
	for _, player in Players:GetPlayers() do
		local character = if player ~= localPlayer then player.Character else nil
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if character and humanoid then
			local hide = ComboEffects.isBlocked(eye, character:GetPivot().Position)
			if hide and not hiddenNames[humanoid] then
				hiddenNames[humanoid] = true
				humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
			elseif not hide and hiddenNames[humanoid] then
				hiddenNames[humanoid] = nil
				humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.Viewer
			end
		end
	end
	for humanoid in hiddenNames do
		if not humanoid:IsDescendantOf(workspace) then
			hiddenNames[humanoid] = nil
		end
	end
end

function ComboEffects.start()
	folder = Instance.new("Folder")
	folder.Name = "ComboEffects"
	folder.Parent = workspace
	veil = Instance.new("Part")
	veil.Name = "Veil"
	veil.Material = Enum.Material.SmoothPlastic
	preparePart(veil)
	veil.Size = Vector3.new(70, 40, 0.2)

	ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("SpellEffect").OnClientEvent:Connect(
		function(kind: string, data: any)
			if kind == "Trail" then
				addTrail(data.trailId, data.element, data.position)
			elseif kind == "Combo" then
				removeTrail(data.trailId)
				addCloud(data.comboId, data.position)
			end
		end
	)

	-- Después de CameraController, para usar la cámara de este cuadro.
	RunService:BindToRenderStep("ComboEffects", Enum.RenderPriority.Camera.Value + 2, function(dt)
		updateTrails(dt)
		updateClouds(dt)
		updateVeil()
		updateNames()
	end)
end

return ComboEffects
