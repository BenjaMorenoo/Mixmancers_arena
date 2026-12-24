--!strict
-- Dibuja hechizos y pide su sonido y su animación. Es solo visual: nada de aquí
-- decide daño. Las piezas se reutilizan en vez de crearse en cada lanzamiento.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CosmeticConfig = require(ReplicatedStorage:WaitForChild("Config"):WaitForChild("CosmeticConfig"))
local SpellConfig = require(ReplicatedStorage.Config:WaitForChild("SpellConfig"))
local Cosmetics = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Cosmetics"))
local SpellMath = require(ReplicatedStorage.Shared:WaitForChild("SpellMath"))
local Options = require(script.Parent:WaitForChild("Options"))
local PoseController = require(script.Parent:WaitForChild("PoseController"))
local SoundController = require(script.Parent:WaitForChild("SoundController"))

local FIRE_TEXTURE = "rbxasset://textures/particles/fire_main.dds"
local SMOKE_TEXTURE = "rbxasset://textures/particles/smoke_main.dds"
local SPARK_TEXTURE = "rbxasset://textures/particles/sparkles_main.dds"

local WHITE = Color3.new(1, 1, 1)
local PARKED = CFrame.new(0, -500, 0)
local BALL_SIZE = 1.3
local LANCE_SIZE = Vector3.new(0.81, 0.81, 4.5)
local GUST_SIZE = 2.6
-- Quiebres del rayo a lo largo de su recorrido: posición de lado y de fondo.
local BOLT = { { 0, -3.5 }, { 0.8, -1.4 }, { -0.8, 0.6 }, { 0.6, 2.6 }, { 0, 4.5 } }
local SHIELD_SIZE = 8
local SHIELD_FADE = 0.2
-- Con 0, Roblox ignora las partes transparentes de la textura de runas.
local RUNE_TRANSPARENCY = 0.1
local BURST_SIZE = 5
local BURST_TIME = 0.22
-- El hechizo se dibuja desde la varita y en estos studs se une a su recorrido
-- real, que sale del cuerpo.
local MERGE_DISTANCE = 14
local MAX_TIP_OFFSET = 8
local GHOST_TIME = 0.45
-- Radianes que gira la ráfaga sobre su recorrido por cada stud que avanza.
local GUST_SPIN = 0.25
local SWIRL_TIME = 0.6
local SWIRL_SPIN = 9 -- radianes por segundo
-- Lo que ya avanzó la animación cuando el servidor avisa de un lanzamiento.
local REMOTE_CAST_TIME = 0.14

type Shot = {
	part: BasePart,
	trail: Trail,
	emitters: { ParticleEmitter },
	beams: { Beam },
	light: PointLight,
}
type Flight = {
	shot: Shot,
	spellId: string,
	origin: Vector3,
	direction: Vector3,
	tipOffset: Vector3,
	speed: number,
	travelled: number,
	maxDistance: number,
	hitsWall: boolean,
}
type Burst = { part: Part, age: number, size: number }
type Splash = { place: Attachment, emitters: { [string]: ParticleEmitter }, light: PointLight, busyUntil: number }
type Bubble = { sphere: Part, dome: BasePart?, character: Model, remaining: number }
type Frost = { emitter: ParticleEmitter, remaining: number }
type Charge = { part: Part, character: Model, age: number, duration: number }
type Swirl = { part: MeshPart, size: Vector3, pivot: CFrame, feet: Vector3, age: number }
type Ghost = { model: Model, parts: { Part }, age: number, grows: boolean }

local localPlayer = Players.LocalPlayer
local folder: Folder
local anchor: Part -- sostiene los puntos de partículas
local arenaParams: RaycastParams
local flights: { [string]: Flight } = {}
local bursts: { Burst } = {}
local charges: { Charge } = {}
local ghosts: { Ghost } = {}
local swirls: { Swirl } = {}
local bubbles: { [number]: Bubble } = {}
local frosts: { [Model]: Frost } = {}
local splashes: { Splash } = {}
local freeShots: { [string]: { Shot } } = {}
local freeGlows: { Part } = {}
local freeGhosts: { Ghost } = {}
local freeSwirls: { Swirl } = {}
local freeSpheres: { Part } = {}
local freeDomes: { BasePart } = {}
local freeFrosts: { ParticleEmitter } = {}

local EffectsController = {}

local function prepare(part: BasePart)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.CFrame = PARKED
	part.Parent = folder
end

local function createPart(shape: Enum.PartType, size: Vector3, material: Enum.Material): Part
	local part = Instance.new("Part")
	part.Shape = shape
	part.Size = size
	part.Material = material
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	prepare(part)
	return part
end

-- Copia un modelo de ReplicatedStorage.Assets, o nil si aún no está importado.
local function cloneAsset(name: string): MeshPart?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local source = assets and assets:FindFirstChild(name)
	if source and source:IsA("MeshPart") then
		local copy = source:Clone()
		prepare(copy)
		return copy
	end
	return nil
end

local function createEmitter(parent: Instance, properties: { [string]: any }): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Enabled = false
	for name, value in properties do
		(emitter :: any)[name] = value
	end
	-- La cantidad real depende de la opción de partículas del jugador.
	emitter:SetAttribute("FullRate", emitter.Rate)
	emitter.Parent = parent
	return emitter
end

local function setEmitting(emitter: ParticleEmitter, active: boolean)
	emitter.Rate = (emitter:GetAttribute("FullRate") :: number) * Options.values.Particles
	emitter.Enabled = active
end

local function emit(emitter: ParticleEmitter, count: number)
	emitter:Emit(math.ceil(count * Options.values.Particles))
end

local function fade(from: number, to: number): NumberSequence
	return NumberSequence.new(from, to)
end

----------------------------------------------------------------------
-- Proyectiles
----------------------------------------------------------------------

local function createBolt(part: BasePart, color: Color3): { Beam }
	local beams = {}
	local previous: Attachment? = nil
	for _, point in BOLT do
		local attachment = Instance.new("Attachment")
		attachment.Position = Vector3.new(point[1], point[1] / 2, point[2])
		attachment.Parent = part
		if previous then
			local beam = Instance.new("Beam")
			beam.Attachment0 = previous
			beam.Attachment1 = attachment
			beam.Width0 = 0.7
			beam.Width1 = 0.7
			beam.Segments = 1
			beam.FaceCamera = true
			beam.LightEmission = 1
			beam.Color = ColorSequence.new(color:Lerp(WHITE, 0.3))
			beam.Transparency = NumberSequence.new(0)
			beam.Enabled = false
			beam.Parent = part
			table.insert(beams, beam)
		end
		previous = attachment
	end
	return beams
end

-- Esfera de fuego, lanza de hielo, rayo quebrado y soplo de aire: se distinguen
-- también por forma.
local function createShot(spellId: string): Shot
	local spell = SpellConfig[spellId]
	local part: BasePart
	local emitters = {}
	local beams = {}
	local halfWidth = BALL_SIZE / 2
	if spell.Element == "Ice" then
		halfWidth = 0.25
		part = cloneAsset("IceLance") or createPart(Enum.PartType.Block, LANCE_SIZE, Enum.Material.Neon)
		part.Size = LANCE_SIZE
		part.Material = Enum.Material.Neon
		part.Color = spell.Color:Lerp(WHITE, 0.25)
		-- Niebla fría que se queda atrás
		table.insert(emitters, createEmitter(part, {
			Texture = SMOKE_TEXTURE,
			Color = ColorSequence.new(Color3.fromRGB(215, 245, 255)),
			Transparency = fade(0.55, 1),
			Size = NumberSequence.new(0.8, 2.2),
			Lifetime = NumberRange.new(0.35, 0.6),
			Speed = NumberRange.new(0, 1),
			Rate = 30,
			RotSpeed = NumberRange.new(-60, 60),
			LightEmission = 0.4,
		}))
		table.insert(emitters, createEmitter(part, {
			Texture = SPARK_TEXTURE,
			Color = ColorSequence.new(spell.Color),
			Size = fade(0.35, 0),
			Lifetime = NumberRange.new(0.3, 0.5),
			Speed = NumberRange.new(1, 3),
			SpreadAngle = Vector2.new(180, 180),
			Rate = 20,
			LightEmission = 1,
		}))
	elseif spellId == "Lightning" then
		halfWidth = 0.35
		-- El modelo, si existe en Assets, reemplaza al rayo de líneas.
		local model = cloneAsset(spellId)
		part = model or createPart(Enum.PartType.Block, Vector3.new(0.3, 0.3, 2), Enum.Material.Neon)
		if not model then
			part.Color = spell.Color:Lerp(WHITE, 0.5)
			beams = createBolt(part, spell.Color)
		end
		table.insert(emitters, createEmitter(part, {
			Texture = SPARK_TEXTURE,
			Color = ColorSequence.new(spell.Color),
			Size = fade(0.5, 0),
			Lifetime = NumberRange.new(0.15, 0.3),
			Speed = NumberRange.new(4, 10),
			SpreadAngle = Vector2.new(180, 180),
			Rate = 45,
			LightEmission = 1,
		}))
	elseif spellId == "Gust" then
		halfWidth = GUST_SIZE / 2
		local model = cloneAsset(spellId)
		part = model or createPart(Enum.PartType.Ball, Vector3.one * GUST_SIZE, Enum.Material.ForceField)
		if not model then
			part.Color = spell.Color
		end
		table.insert(emitters, createEmitter(part, {
			Texture = SMOKE_TEXTURE,
			Color = ColorSequence.new(spell.Color:Lerp(WHITE, 0.4)),
			Transparency = fade(0.4, 1),
			Size = NumberSequence.new(2.2, 3.4),
			Lifetime = NumberRange.new(0.25, 0.4),
			Speed = NumberRange.new(1, 4),
			SpreadAngle = Vector2.new(180, 180),
			Rotation = NumberRange.new(0, 360),
			RotSpeed = NumberRange.new(300, 500),
			Rate = 45,
			LightEmission = 0.4,
		}))
	else
		part = createPart(Enum.PartType.Ball, Vector3.one * BALL_SIZE, Enum.Material.Neon)
		part.Color = spell.Color:Lerp(Color3.fromRGB(255, 240, 170), 0.6)
		table.insert(emitters, createEmitter(part, {
			Texture = FIRE_TEXTURE,
			Color = ColorSequence.new(Color3.fromRGB(255, 190, 80), spell.Color),
			Transparency = fade(0.1, 1),
			Size = NumberSequence.new(2, 0.4),
			Lifetime = NumberRange.new(0.15, 0.3),
			Speed = NumberRange.new(0, 2),
			SpreadAngle = Vector2.new(180, 180),
			Rotation = NumberRange.new(0, 360),
			Rate = 55,
			LightEmission = 1,
		}))
		-- Chispas que caen
		table.insert(emitters, createEmitter(part, {
			Texture = SPARK_TEXTURE,
			Color = ColorSequence.new(Color3.fromRGB(255, 220, 120), spell.Color),
			Size = fade(0.4, 0),
			Lifetime = NumberRange.new(0.3, 0.6),
			Speed = NumberRange.new(2, 6),
			SpreadAngle = Vector2.new(180, 180),
			Acceleration = Vector3.new(0, -15, 0),
			Rate = 25,
			LightEmission = 1,
		}))
	end

	local top = Instance.new("Attachment")
	top.Position = Vector3.new(0, halfWidth, 0)
	top.Parent = part
	local bottom = Instance.new("Attachment")
	bottom.Position = Vector3.new(0, -halfWidth, 0)
	bottom.Parent = part
	local trail = Instance.new("Trail")
	trail.Attachment0 = top
	trail.Attachment1 = bottom
	trail.Lifetime = 0.25
	trail.FaceCamera = true
	trail.LightEmission = 1
	trail.WidthScale = NumberSequence.new(1, 0)
	trail.Transparency = fade(0.2, 1)
	trail.Color = ColorSequence.new(spell.Color)
	trail.Enabled = false
	trail.Parent = part

	local light = Instance.new("PointLight")
	light.Range = 12
	light.Brightness = 1.2
	light.Color = spell.Color
	light.Enabled = false
	light.Parent = part
	return { part = part, trail = trail, emitters = emitters, beams = beams, light = light }
end

local function setShotActive(shot: Shot, active: boolean)
	shot.trail.Enabled = active
	shot.light.Enabled = active and not Options.values.ReduceFlashes
	for _, emitter in shot.emitters do
		setEmitting(emitter, active)
	end
	for _, beam in shot.beams do
		beam.Enabled = active
	end
	if not active then
		-- Transparente y no lejos: moverlo ahora arrastraría la estela.
		shot.part.Transparency = 1
	end
end

----------------------------------------------------------------------
-- Estallidos
----------------------------------------------------------------------

local function takeGlow(color: Color3, size: number, position: Vector3): Part
	local part = table.remove(freeGlows) or createPart(Enum.PartType.Ball, Vector3.one, Enum.Material.Neon)
	part.Color = color
	part.Size = Vector3.one * size
	part.Position = position
	part.Transparency = 0.2
	return part
end

local function releaseGlow(part: Part)
	part.CFrame = PARKED
	table.insert(freeGlows, part)
end

local function createSplash(): Splash
	local place = Instance.new("Attachment")
	place.Parent = anchor
	local light = Instance.new("PointLight")
	light.Range = 16
	light.Brightness = 0
	light.Parent = place
	return {
		place = place,
		light = light,
		busyUntil = 0,
		emitters = {
			Sparks = createEmitter(place, {
				Texture = SPARK_TEXTURE,
				Size = fade(0.6, 0),
				Lifetime = NumberRange.new(0.3, 0.7),
				Speed = NumberRange.new(10, 22),
				SpreadAngle = Vector2.new(180, 180),
				Acceleration = Vector3.new(0, -35, 0),
				Drag = 2,
				LightEmission = 1,
			}),
			Flame = createEmitter(place, {
				Texture = FIRE_TEXTURE,
				Transparency = fade(0.1, 1),
				Size = NumberSequence.new(2.5, 0.5),
				Lifetime = NumberRange.new(0.25, 0.45),
				Speed = NumberRange.new(4, 10),
				SpreadAngle = Vector2.new(180, 180),
				Rotation = NumberRange.new(0, 360),
				LightEmission = 1,
			}),
			Mist = createEmitter(place, {
				Texture = SMOKE_TEXTURE,
				Transparency = fade(0.4, 1),
				Size = NumberSequence.new(1.5, 4),
				Lifetime = NumberRange.new(0.5, 0.9),
				Speed = NumberRange.new(3, 7),
				SpreadAngle = Vector2.new(180, 180),
				Rotation = NumberRange.new(0, 360),
				Drag = 3,
				LightEmission = 0.3,
			}),
		},
	}
end

-- Suelta partículas de una vez en un punto. `counts` dice cuántas de cada tipo.
local function splash(position: Vector3, color: Color3, counts: { [string]: number }, brightness: number?)
	local now = os.clock()
	local chosen: Splash? = nil
	for _, item in splashes do
		if item.busyUntil <= now then
			chosen = item
			break
		end
	end
	if not chosen then
		chosen = createSplash()
		table.insert(splashes, chosen :: Splash)
	end
	local item = chosen :: Splash
	item.busyUntil = now + 1 -- lo que vive la partícula más larga
	item.place.WorldPosition = position
	item.light.Color = color
	item.light.Brightness = if Options.values.ReduceFlashes then 0 else brightness or 2
	for kind, count in counts do
		item.emitters[kind].Color = ColorSequence.new(color)
		emit(item.emitters[kind], count)
	end
end

local function burst(position: Vector3, color: Color3, size: number?)
	-- Con destellos reducidos quedan solo las partículas.
	if not Options.values.ReduceFlashes then
		table.insert(bursts, { part = takeGlow(color, 1, position), age = 0, size = size or BURST_SIZE })
	end
end

local function showImpact(spellId: string, position: Vector3)
	local spell = SpellConfig[spellId]
	burst(position, spell.Color)
	if spell.Element == "Ice" then
		splash(position, spell.Color, { Sparks = 22, Mist = 8 })
		SoundController.play(spellId, position, 0.8, 0.8)
	elseif spellId == "Lightning" then
		splash(position, spell.Color, { Sparks = 26 })
		SoundController.play(spellId, position, 0.8, 0.8)
	elseif spellId == "Gust" then
		splash(position, spell.Color, { Mist = 16 }, 0)
		SoundController.play(spellId, position, 1.4, 0.6)
	else
		splash(position, spell.Color, { Sparks = 16, Flame = 14 })
		SoundController.play(spellId, position, 0.7, 0.8)
	end
end

----------------------------------------------------------------------
-- Silueta del destello
----------------------------------------------------------------------

local GHOST_PARTS = {
	{ size = Vector3.new(1.2, 1.2, 1.2), offset = Vector3.new(0, 4.6, 0) },
	{ size = Vector3.new(2, 2, 1), offset = Vector3.new(0, 3, 0) },
	{ size = Vector3.new(0.9, 2, 0.9), offset = Vector3.new(-1.5, 3, 0) },
	{ size = Vector3.new(0.9, 2, 0.9), offset = Vector3.new(1.5, 3, 0) },
	{ size = Vector3.new(0.9, 2, 0.9), offset = Vector3.new(-0.5, 1, 0) },
	{ size = Vector3.new(0.9, 2, 0.9), offset = Vector3.new(0.5, 1, 0) },
}

local function showGhost(center: Vector3, facing: Vector3, color: Color3, grows: boolean)
	local ghost = table.remove(freeGhosts)
	if not ghost then
		local model = Instance.new("Model")
		local parts = {}
		for index, info in GHOST_PARTS do
			local shape = if index == 1 then Enum.PartType.Ball else Enum.PartType.Block
			local part = createPart(shape, info.size, Enum.Material.Neon)
			part.Parent = model
			table.insert(parts, part)
		end
		model.Parent = folder
		ghost = { model = model, parts = parts, age = 0, grows = grows }
	end
	local item = ghost :: Ghost
	item.age = 0
	item.grows = grows
	local base = CFrame.lookAlong(center - Vector3.new(0, 3, 0), facing)
	for index, part in item.parts do
		part.Color = color
		part.CFrame = base * CFrame.new(GHOST_PARTS[index].offset)
	end
	table.insert(ghosts, item)
end

local function showBlink(casterId: number, spellId: string, from: Vector3, to: Vector3)
	local color = SpellConfig[spellId].Color
	local offset = (to - from) * Vector3.new(1, 0, 1)
	local facing = if offset.Magnitude > 0.1 then offset.Unit else Vector3.zAxis
	showGhost(from, facing, color, false)
	showGhost(to, facing, color, true)
	splash(from, color, { Sparks = 14, Mist = 6 })
	splash(to, color, { Sparks = 20 })
	SoundController.play("Blink", from)
	task.delay(0.12, SoundController.play, "BlinkArrive", to)
	local player = Players:GetPlayerByUserId(casterId)
	if player and player.Character then
		PoseController.cast(player.Character, spellId)
	end
end

----------------------------------------------------------------------
-- Muro de piedra y salto astral
----------------------------------------------------------------------

-- Polvo a lo largo de la base del muro.
local function showDust(spellId: string, cframe: CFrame, sparks: number)
	for _, x in { -4, 0, 4 } do
		splash(cframe * Vector3.new(x, -3, 0), SpellConfig[spellId].Color, { Mist = 7, Sparks = sparks }, 0)
	end
end

local function showWall(casterId: number, spellId: string, cframe: CFrame)
	showDust(spellId, cframe, 0)
	SoundController.play(spellId, cframe.Position)
	local player = Players:GetPlayerByUserId(casterId)
	if player and player.Character then
		PoseController.cast(player.Character, spellId)
	end
end

local function showWallEnd(spellId: string, cframe: CFrame, isBroken: boolean)
	showDust(spellId, cframe, if isBroken then 10 else 0)
	SoundController.play(spellId, cframe.Position, 1.3, if isBroken then 1 else 0.5)
end

-- Remolino que sube desde los pies. Devuelve false si falta su modelo.
local function showSwirl(spellId: string, feet: Vector3): boolean
	local swirl = table.remove(freeSwirls)
	if not swirl then
		local part = cloneAsset(spellId)
		if not part then
			return false
		end
		swirl = { part = part, size = part.Size, pivot = part.PivotOffset, feet = feet, age = 0 }
	end
	local item = swirl :: Swirl
	item.feet = feet
	item.age = 0
	table.insert(swirls, item)
	return true
end

local function showLeap(casterId: number, spellId: string, from: Vector3)
	local color = SpellConfig[spellId].Color
	if not showSwirl(spellId, from - Vector3.new(0, 3, 0)) then
		showGhost(from, Vector3.zAxis, color, false)
	end
	splash(from - Vector3.new(0, 2.5, 0), color, { Sparks = 24, Mist = 10 })
	SoundController.play(spellId, from)
	local player = Players:GetPlayerByUserId(casterId)
	if player and player.Character then
		PoseController.cast(player.Character, spellId)
	end
end

----------------------------------------------------------------------
-- Lanzamientos
----------------------------------------------------------------------

local function getKey(casterId: number, castId: number): string
	return `{casterId}:{castId}`
end

local function getCharacter(userId: number): Model?
	local player = Players:GetPlayerByUserId(userId)
	return if player then player.Character else nil
end

-- Punta de la varita, o la mano si no la lleva.
local function getTip(character: Model): Vector3?
	local wand = character:FindFirstChild("Wand")
	local tip = wand and wand:FindFirstChild("Tip")
	if tip and tip:IsA("Attachment") then
		return tip.WorldPosition
	end
	local hand = character:FindFirstChild("RightHand")
	return if hand and hand:IsA("BasePart") then hand.Position else nil
end

local function finish(key: string)
	local flight = flights[key]
	if flight then
		flights[key] = nil
		setShotActive(flight.shot, false)
		freeShots[flight.spellId] = freeShots[flight.spellId] or {}
		table.insert(freeShots[flight.spellId], flight.shot)
	end
end

-- Animación y brillo en la varita mientras dura el lanzamiento propio.
function EffectsController.charge(character: Model, spellId: string)
	local spell = SpellConfig[spellId]
	PoseController.cast(character, spellId)
	table.insert(charges, {
		part = takeGlow(spell.Color, 0.2, getTip(character) or character:GetPivot().Position),
		character = character,
		age = 0,
		duration = spell.CastTime,
	})
end

-- Tono de la estela que eligió quien lanza, o el del hechizo.
local function getTrailColor(casterId: number, spellId: string, colorId: string?): Color3
	local caster = Players:GetPlayerByUserId(casterId)
	local id = colorId or (caster and Cosmetics.getWorn(caster, "SpellColor"))
	local cosmetic = if id then CosmeticConfig.Cosmetics[id] else nil
	return (cosmetic and cosmetic.Color) or SpellConfig[spellId].Color
end

-- `colorId` es para la tienda, que muestra un color sin que nadie lo lleve.
function EffectsController.launch(
	casterId: number,
	castId: number,
	spellId: string,
	origin: Vector3,
	direction: Vector3,
	colorId: string?
)
	local spell = SpellConfig[spellId]
	local key = getKey(casterId, castId)
	finish(key)

	local character = getCharacter(casterId)
	local tip = character and getTip(character)
	local tipOffset = if tip then tip - origin else Vector3.zero
	if tipOffset.Magnitude > MAX_TIP_OFFSET then
		tipOffset = Vector3.zero
	end
	if character and casterId ~= localPlayer.UserId then
		PoseController.cast(character, spellId, REMOTE_CAST_TIME)
	end

	local pool = freeShots[spellId]
	local shot = (pool and table.remove(pool)) or createShot(spellId)
	shot.part:PivotTo(CFrame.lookAlong(origin + tipOffset, direction))
	shot.part.Transparency = 0
	shot.trail:Clear()
	shot.trail.Color = ColorSequence.new(getTrailColor(casterId, spellId, colorId))
	setShotActive(shot, true)
	splash(origin + tipOffset, spell.Color, { Sparks = 6 }, 0)
	SoundController.play(spellId, origin)

	local wall = workspace:Raycast(origin, direction * spell.Range, arenaParams)
	flights[key] = {
		shot = shot,
		spellId = spellId,
		origin = origin,
		direction = direction,
		tipOffset = tipOffset,
		speed = spell.Speed,
		travelled = 0,
		maxDistance = if wall then wall.Distance else spell.Range,
		hitsWall = wall ~= nil,
	}
end

function EffectsController.cancel(casterId: number, castId: number)
	finish(getKey(casterId, castId))
end

----------------------------------------------------------------------
-- Escudo arcano
----------------------------------------------------------------------

local function createDome(): BasePart?
	return table.remove(freeDomes) or cloneAsset("ArcaneShield")
end

-- Burbuja completa, porque protege por todos lados, con las runas al frente.
function EffectsController.shield(casterId: number, character: Model, spellId: string)
	EffectsController.cancelShield(casterId)
	local spell = SpellConfig[spellId]
	local sphere = table.remove(freeSpheres)
		or createPart(Enum.PartType.Ball, Vector3.one * SHIELD_SIZE, Enum.Material.ForceField)
	sphere.Color = spell.Color
	sphere.Transparency = 0
	bubbles[casterId] = {
		sphere = sphere,
		dome = createDome(),
		character = character,
		remaining = spell.Duration or 0,
	}
	PoseController.cast(character, spellId)
	SoundController.play(spellId, character:GetPivot().Position)
end

function EffectsController.cancelShield(casterId: number)
	local bubble = bubbles[casterId]
	if bubble then
		bubbles[casterId] = nil
		bubble.sphere.CFrame = PARKED
		table.insert(freeSpheres, bubble.sphere)
		if bubble.dome then
			bubble.dome.CFrame = PARKED
			table.insert(freeDomes, bubble.dome)
		end
	end
end

-- El escudo anuló un hechizo: se quiebra.
local function breakShield(casterId: number, position: Vector3)
	local color = SpellConfig.ArcaneShield.Color
	local bubble = bubbles[casterId]
	local center = if bubble then SpellMath.getHitboxCenter(bubble.character) else nil
	EffectsController.cancelShield(casterId)
	burst(center or position, color, SHIELD_SIZE * 1.3)
	splash(position, color, { Sparks = 30 })
	splash(center or position, color, { Sparks = 20 })
	SoundController.play("ArcaneShield", position, 1.35)
end

----------------------------------------------------------------------
-- Impactos
----------------------------------------------------------------------

-- Copos sobre un personaje ralentizado. Si ya los tiene, se renuevan.
local function showFrost(character: Model, duration: number)
	local frost = frosts[character]
	if frost then
		frost.remaining = duration
		return
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	local emitter = table.remove(freeFrosts)
		or createEmitter(anchor, {
			Name = "Frost",
			Texture = SPARK_TEXTURE,
			Color = ColorSequence.new(SpellConfig.IceLance.Color),
			Rate = 30,
			Lifetime = NumberRange.new(0.4, 0.8),
			Speed = NumberRange.new(1, 3),
			SpreadAngle = Vector2.new(180, 180),
			Size = fade(0.6, 0),
			LightEmission = 0.6,
		})
	emitter.Parent = root
	setEmitting(emitter, true)
	frosts[character] = { emitter = emitter, remaining = duration }
end

local function onImpact(data: any)
	local key = getKey(data.casterId, data.castId)
	local flight = flights[key]
	local spell = SpellConfig[data.spellId]
	-- Si ya no vuela, chocó antes en esta pantalla y el estallido ya se vio.
	if data.blocked then
		breakShield(data.victimId, data.position)
	elseif flight or data.victimId then
		showImpact(data.spellId, data.position)
	end
	finish(key)

	-- Un muñeco recibe daño, pero no tiene victimId.
	local victim = if data.victimId and data.damage > 0 and spell.Slow then getCharacter(data.victimId) else nil
	if victim then
		showFrost(victim, spell.Slow.Duration)
	end
end

----------------------------------------------------------------------
-- Cada cuadro
----------------------------------------------------------------------

local function updateFlights(dt: number)
	for key, flight in flights do
		flight.travelled += flight.speed * dt
		if flight.travelled >= flight.maxDistance then
			if flight.hitsWall then
				showImpact(flight.spellId, flight.origin + flight.direction * flight.maxDistance)
			end
			finish(key)
		else
			local merge = math.max(0, 1 - flight.travelled / math.min(MERGE_DISTANCE, flight.maxDistance))
			local position = flight.origin + flight.direction * flight.travelled + flight.tipOffset * merge
			local roll = if flight.spellId == "Gust" then flight.travelled * GUST_SPIN else 0
			flight.shot.part:PivotTo(CFrame.lookAlong(position, flight.direction) * CFrame.Angles(0, 0, roll))
		end
	end
end

local function updateBursts(dt: number)
	for index = #bursts, 1, -1 do
		local item = bursts[index]
		item.age += dt
		local progress = item.age / BURST_TIME
		if progress >= 1 then
			releaseGlow(item.part)
			table.remove(bursts, index)
		else
			item.part.Size = Vector3.one * (1 + (item.size - 1) * math.sqrt(progress))
			item.part.Transparency = 0.35 + 0.65 * progress
		end
	end
	for _, item in splashes do
		if item.light.Brightness > 0 then
			item.light.Brightness = math.max(0, item.light.Brightness - 8 * dt)
		end
	end
end

local function updateCharges(dt: number)
	for index = #charges, 1, -1 do
		local item = charges[index]
		item.age += dt
		local tip = getTip(item.character)
		if item.age >= item.duration or not tip then
			releaseGlow(item.part)
			table.remove(charges, index)
		else
			item.part.Position = tip
			item.part.Size = Vector3.one * (0.2 + 0.8 * item.age / item.duration)
		end
	end
end

local function updateGhosts(dt: number)
	for index = #ghosts, 1, -1 do
		local item = ghosts[index]
		item.age += dt
		local progress = item.age / GHOST_TIME
		if progress >= 1 then
			for _, part in item.parts do
				part.CFrame = PARKED
			end
			table.insert(freeGhosts, item)
			table.remove(ghosts, index)
		else
			-- La de llegada se borra antes, para no tapar al personaje.
			local shown = if item.grows then progress * 2 else progress
			for _, part in item.parts do
				part.Transparency = math.min(1, 0.25 + 0.75 * shown)
			end
		end
	end
end

local function updateSwirls(dt: number)
	for index = #swirls, 1, -1 do
		local item = swirls[index]
		item.age += dt
		local progress = item.age / SWIRL_TIME
		if progress >= 1 then
			item.part.CFrame = PARKED
			table.insert(freeSwirls, item)
			table.remove(swirls, index)
		else
			-- Se estira hacia arriba y se cierra hasta desaparecer. PivotOffset no
			-- crece con el tamaño, así que se escala aquí.
			local width = math.min(1, progress * 5) * (1 - progress ^ 3)
			local scale = Vector3.new(width, 0.3 + 1.2 * math.sqrt(progress), width)
			local origin = CFrame.new(item.feet) * CFrame.Angles(0, item.age * SWIRL_SPIN, 0)
			item.part.Size = (item.size * scale):Max(Vector3.one * 0.05)
			item.part.CFrame = origin * (CFrame.new(item.pivot.Position * scale) * item.pivot.Rotation):Inverse()
			item.part.Transparency = math.max(0, progress * 2 - 1)
		end
	end
end

local function updateBubbles(dt: number)
	for casterId, bubble in bubbles do
		bubble.remaining -= dt
		local center = SpellMath.getHitboxCenter(bubble.character)
		if bubble.remaining <= 0 or not center or not bubble.character:IsDescendantOf(workspace) then
			EffectsController.cancelShield(casterId)
		else
			local rotation = bubble.character:GetPivot().Rotation
			bubble.sphere.Position = center
			bubble.sphere.Transparency = 1 - math.min(1, bubble.remaining / SHIELD_FADE)
			if bubble.dome then
				-- El pivote de la media esfera está en el centro del jugador.
				bubble.dome:PivotTo(rotation + center)
				bubble.dome.Transparency = math.max(RUNE_TRANSPARENCY, 1 - bubble.remaining / SHIELD_FADE)
			end
		end
	end
end

local function updateFrosts(dt: number)
	for character, frost in frosts do
		frost.remaining -= dt
		if frost.remaining <= 0 or not character:IsDescendantOf(workspace) then
			frosts[character] = nil
			-- Si el personaje se destruyó, sus copos se fueron con él.
			if pcall(function()
				frost.emitter.Parent = anchor
			end) then
				setEmitting(frost.emitter, false)
				table.insert(freeFrosts, frost.emitter)
			end
		end
	end
end

function EffectsController.start()
	arenaParams = SpellMath.getArenaParams()
	folder = Instance.new("Folder")
	folder.Name = "Effects"
	folder.Parent = workspace
	anchor = createPart(Enum.PartType.Block, Vector3.one, Enum.Material.SmoothPlastic)
	anchor.Name = "Anchor"
	anchor.Transparency = 1

	ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("SpellEffect").OnClientEvent:Connect(
		function(kind: string, data: any)
			if kind == "Launch" then
				-- El propio ya se dibujó al lanzar, sin esperar al servidor.
				if data.casterId ~= localPlayer.UserId then
					EffectsController.launch(data.casterId, data.castId, data.spellId, data.origin, data.direction)
				end
			elseif kind == "Shield" then
				local character = getCharacter(data.casterId)
				if character and data.casterId ~= localPlayer.UserId then
					EffectsController.shield(data.casterId, character, data.spellId)
				end
			elseif kind == "Blink" then
				showBlink(data.casterId, data.spellId, data.from, data.to)
			elseif kind == "Wall" then
				showWall(data.casterId, data.spellId, data.cframe)
			elseif kind == "WallEnd" then
				showWallEnd(data.spellId, data.cframe, data.isBroken)
			elseif kind == "Leap" then
				showLeap(data.casterId, data.spellId, data.from)
			elseif kind == "Impact" then
				onImpact(data)
			end
		end
	)

	RunService.RenderStepped:Connect(function(dt)
		updateFlights(dt)
		updateBursts(dt)
		updateCharges(dt)
		updateGhosts(dt)
		updateSwirls(dt)
		updateBubbles(dt)
		updateFrosts(dt)
	end)
end

return EffectsController
