--!strict
-- Dibuja los rastros del piso y las nubes de vapor. La nube es opaca y no
-- depende de partículas, para que tape igual con cualquier calidad gráfica.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ComboConfig = require(ReplicatedStorage:WaitForChild("Config"):WaitForChild("ComboConfig"))

local TRAIL_THICKNESS = 0.1
local TRAIL_FADE_TIME = 0.5

-- El núcleo tapa la vista; las bolas de alrededor le dan forma de nube.
local CORE_SCALE = 0.88
local PUFF_COUNT = 14
local CLOUD_HEIGHT = 2
local CLOUD_GROW_TIME = 0.25
-- Dentro de la nube no se ve más allá de esta distancia.
local VEIL_DISTANCE = 12
local PARKED = CFrame.new(0, -500, 0)

type TrailVisual = { disc: Part, icon: BillboardGui, label: TextLabel, element: string, age: number }
type Puff = { part: Part, offset: Vector3, size: number }
type Cloud = { puffs: { Puff }, center: Vector3, radius: number, duration: number, age: number, scale: number }

local localPlayer = Players.LocalPlayer
local folder: Folder
local veil: Part
local trails: { [number]: TrailVisual } = {}
local freeTrails: { [string]: { TrailVisual } } = {}
local clouds: { Cloud } = {}
local freeClouds: { { Puff } } = {}
local hiddenNames: { [Humanoid]: boolean } = {}

local ComboEffects = {}

local function createPart(shape: Enum.PartType): Part
	local part = Instance.new("Part")
	part.Shape = shape
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.CFrame = PARKED
	part.Parent = folder
	return part
end

local function createTrail(element: string): TrailVisual
	local config = ComboConfig.Elements[element]
	local diameter = ComboConfig.Trail.Radius * 2
	local disc = createPart(Enum.PartType.Cylinder)
	disc.Size = Vector3.new(TRAIL_THICKNESS, diameter, diameter)
	disc.Color = config.Color

	-- El ícono distingue los rastros sin depender del color.
	local icon = Instance.new("BillboardGui")
	icon.Size = UDim2.fromScale(3.5, 3.5)
	icon.StudsOffset = Vector3.new(0, 2.2, 0)
	icon.LightInfluence = 0
	icon.Adornee = disc
	icon.Parent = disc
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = Color3.fromRGB(25, 22, 35)
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextScaled = true
	label.Text = config.Icon
	label.Parent = icon
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = label
	local border = Instance.new("UIStroke")
	border.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	border.Color = config.Color
	border.Thickness = 2
	border.Parent = label

	return { disc = disc, icon = icon, label = label, element = element, age = 0 }
end

local function removeTrail(trailId: number)
	local trail = trails[trailId]
	if trail then
		trails[trailId] = nil
		trail.disc.CFrame = PARKED
		trail.icon.Enabled = false
		table.insert(freeTrails[trail.element], trail)
	end
end

local function addTrail(trailId: number, element: string, position: Vector3)
	freeTrails[element] = freeTrails[element] or {}
	local trail = table.remove(freeTrails[element]) or createTrail(element)
	trail.age = 0
	trail.icon.Enabled = true
	-- Cada rastro queda a una altura algo distinta para que no parpadeen al
	-- superponerse.
	local height = TRAIL_THICKNESS / 2 + (trailId % 8) * 0.01
	trail.disc.CFrame = CFrame.new(position + Vector3.new(0, height, 0)) * CFrame.Angles(0, 0, math.pi / 2)
	trails[trailId] = trail
end

local function createPuffs(): { Puff }
	local puffs = { { part = createPart(Enum.PartType.Ball), offset = Vector3.zero, size = CORE_SCALE * 2 } }
	-- Espiral de Fibonacci: reparte las bolas de forma pareja en la esfera.
	for index = 1, PUFF_COUNT do
		local y = 1 - (index - 0.5) / PUFF_COUNT * 1.4
		local ring = math.sqrt(1 - y * y)
		local angle = index * 2.4
		local size = 0.55 + (index % 3) * 0.1
		table.insert(puffs, {
			part = createPart(Enum.PartType.Ball),
			offset = Vector3.new(math.cos(angle) * ring, y, math.sin(angle) * ring) * (1 - size / 2),
			size = size,
		})
	end
	return puffs
end

local function addCloud(comboId: string, position: Vector3)
	local combo = ComboConfig.Combos[comboId]
	local puffs = table.remove(freeClouds) or createPuffs()
	for _, puff in puffs do
		puff.part.Color = combo.Color
	end
	table.insert(clouds, {
		puffs = puffs,
		center = position + Vector3.new(0, CLOUD_HEIGHT, 0),
		radius = combo.Radius,
		duration = combo.Duration,
		age = 0,
		scale = 0,
	})
end

-- Indica si una nube tapa la vista entre dos puntos.
function ComboEffects.isBlocked(from: Vector3, to: Vector3): boolean
	local segment = to - from
	for _, cloud in clouds do
		local relative = cloud.center - from
		local along = math.clamp(relative:Dot(segment) / math.max(segment:Dot(segment), 1e-6), 0, 1)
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
		else
			local fade = 1 - math.min(1, remaining / TRAIL_FADE_TIME)
			trail.disc.Transparency = 0.25 + 0.75 * fade
			trail.label.TextTransparency = fade
			trail.label.BackgroundTransparency = 0.2 + 0.8 * fade
		end
	end
end

local function updateClouds(dt: number)
	for index = #clouds, 1, -1 do
		local cloud = clouds[index]
		cloud.age += dt
		local remaining = cloud.duration - cloud.age
		if remaining <= 0 then
			for _, puff in cloud.puffs do
				puff.part.CFrame = PARKED
			end
			table.insert(freeClouds, cloud.puffs)
			table.remove(clouds, index)
			continue
		end
		local scale = math.min(1, cloud.age / CLOUD_GROW_TIME, remaining / CLOUD_GROW_TIME)
		if scale ~= cloud.scale then
			cloud.scale = scale
			for _, puff in cloud.puffs do
				puff.part.Size = Vector3.one * math.max(0.05, puff.size * cloud.radius * scale)
				puff.part.Position = cloud.center + puff.offset * cloud.radius * scale
			end
		end
	end
end

-- Las esferas no se ven desde adentro, así que con la cámara dentro de la nube
-- un velo tapa lo que está lejos.
local function updateVeil()
	local cameraCFrame = workspace.CurrentCamera.CFrame
	for _, cloud in clouds do
		if (cameraCFrame.Position - cloud.center).Magnitude < cloud.radius * cloud.scale then
			veil.Color = cloud.puffs[1].part.Color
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
	veil = createPart(Enum.PartType.Block)
	veil.Name = "Veil"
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
