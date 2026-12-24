--!strict
-- Dibuja hechizos. Es solo visual: nada de aquí decide daño.
-- Las piezas se reutilizan en vez de crearse en cada lanzamiento.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local SpellConfig = require(ReplicatedStorage:WaitForChild("Config"):WaitForChild("SpellConfig"))
local SpellMath = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("SpellMath"))

local BALL_SIZE = 1.6
local BURST_SIZE = 6
local BURST_TIME = 0.25

type Ball = Part & { Trail: Trail, Sparks: ParticleEmitter, Glow: PointLight }

type Flight = {
	ball: Ball,
	origin: Vector3,
	direction: Vector3,
	speed: number,
	color: Color3,
	travelled: number,
	maxDistance: number,
	hitsWall: boolean,
}

type Burst = { part: Part, age: number }
type Charge = { part: Part, character: Model, age: number, duration: number }

local localPlayer = Players.LocalPlayer
local folder: Folder
local arenaParams: RaycastParams
local flights: { [string]: Flight } = {}
local bursts: { Burst } = {}
local charges: { Charge } = {}
local freeBalls: { Ball } = {}
local freeGlows: { Part } = {}

local EffectsController = {}

local function createGlow(size: number): Part
	local part = Instance.new("Part")
	part.Shape = Enum.PartType.Ball
	part.Size = Vector3.one * size
	part.Material = Enum.Material.Neon
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.Parent = folder
	return part
end

local function createBall(): Ball
	local part = createGlow(BALL_SIZE)

	local top = Instance.new("Attachment")
	top.Position = Vector3.new(0, BALL_SIZE / 2, 0)
	top.Parent = part
	local bottom = Instance.new("Attachment")
	bottom.Position = Vector3.new(0, -BALL_SIZE / 2, 0)
	bottom.Parent = part

	local trail = Instance.new("Trail")
	trail.Name = "Trail"
	trail.Attachment0 = top
	trail.Attachment1 = bottom
	trail.Lifetime = 0.25
	trail.FaceCamera = true
	trail.LightEmission = 1
	trail.WidthScale = NumberSequence.new(1, 0)
	trail.Transparency = NumberSequence.new(0.2, 1)
	trail.Enabled = false
	trail.Parent = part

	local sparks = Instance.new("ParticleEmitter")
	sparks.Name = "Sparks"
	sparks.Rate = 40
	sparks.Lifetime = NumberRange.new(0.2, 0.45)
	sparks.Speed = NumberRange.new(1, 4)
	sparks.SpreadAngle = Vector2.new(180, 180)
	sparks.Size = NumberSequence.new(0.5, 0)
	sparks.LightEmission = 1
	sparks.Enabled = false
	sparks.Parent = part

	local glow = Instance.new("PointLight")
	glow.Name = "Glow"
	glow.Range = 12
	glow.Brightness = 3
	glow.Enabled = false
	glow.Parent = part

	return part :: any
end

local function setBallActive(ball: Ball, active: boolean)
	ball.Transparency = if active then 0 else 1
	ball.Trail.Enabled = active
	ball.Sparks.Enabled = active
	ball.Glow.Enabled = active
end

local function takeGlow(color: Color3, size: number, position: Vector3): Part
	local part = table.remove(freeGlows) or createGlow(size)
	part.Color = color
	part.Size = Vector3.one * size
	part.Position = position
	part.Transparency = 0.2
	return part
end

local function releaseGlow(part: Part)
	part.Transparency = 1
	table.insert(freeGlows, part)
end

local function burst(position: Vector3, color: Color3)
	table.insert(bursts, { part = takeGlow(color, 1, position), age = 0 })
end

local function getKey(casterId: number, castId: number): string
	return `{casterId}:{castId}`
end

local function finish(key: string)
	local flight = flights[key]
	if flight then
		flights[key] = nil
		setBallActive(flight.ball, false)
		table.insert(freeBalls, flight.ball)
	end
end

-- Brillo en la mano mientras dura el lanzamiento.
function EffectsController.charge(character: Model, spell: SpellConfig.Spell)
	table.insert(charges, {
		part = takeGlow(spell.Color, 0.2, character:GetPivot().Position),
		character = character,
		age = 0,
		duration = spell.CastTime,
	})
end

function EffectsController.launch(
	casterId: number,
	castId: number,
	spell: SpellConfig.Spell,
	origin: Vector3,
	direction: Vector3
)
	local key = getKey(casterId, castId)
	finish(key)

	local ball = table.remove(freeBalls) or createBall()
	ball.Color = spell.Color
	ball.Trail.Color = ColorSequence.new(spell.Color)
	ball.Sparks.Color = ColorSequence.new(spell.Color)
	ball.Glow.Color = spell.Color
	ball.Position = origin
	ball.Trail:Clear()
	setBallActive(ball, true)

	local wall = workspace:Raycast(origin, direction * spell.Range, arenaParams)
	flights[key] = {
		ball = ball,
		origin = origin,
		direction = direction,
		speed = spell.Speed,
		color = spell.Color,
		travelled = 0,
		maxDistance = if wall then wall.Distance else spell.Range,
		hitsWall = wall ~= nil,
	}
end

function EffectsController.cancel(casterId: number, castId: number)
	finish(getKey(casterId, castId))
end

local function onImpact(data: any)
	local key = getKey(data.casterId, data.castId)
	local flight = flights[key]
	-- Si ya no vuela, chocó antes en esta pantalla y el estallido ya se vio.
	if flight or data.victimId then
		burst(data.position, if flight then flight.color else SpellConfig.Fireball.Color)
	end
	finish(key)
end

local function updateFlights(dt: number)
	for key, flight in flights do
		flight.travelled += flight.speed * dt
		if flight.travelled >= flight.maxDistance then
			if flight.hitsWall then
				burst(flight.origin + flight.direction * flight.maxDistance, flight.color)
			end
			finish(key)
		else
			flight.ball.Position = flight.origin + flight.direction * flight.travelled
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
			item.part.Size = Vector3.one * (1 + (BURST_SIZE - 1) * progress)
			item.part.Transparency = 0.2 + 0.8 * progress
		end
	end
end

local function updateCharges(dt: number)
	for index = #charges, 1, -1 do
		local item = charges[index]
		item.age += dt
		local hand = item.character:FindFirstChild("RightHand") or item.character:FindFirstChild("Right Arm")
		if item.age >= item.duration or not hand then
			releaseGlow(item.part)
			table.remove(charges, index)
		else
			item.part.Position = (hand :: BasePart).Position
			item.part.Size = Vector3.one * (0.2 + item.age / item.duration)
		end
	end
end

function EffectsController.start()
	arenaParams = SpellMath.getArenaParams()
	folder = Instance.new("Folder")
	folder.Name = "Effects"
	folder.Parent = workspace

	ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("SpellEffect").OnClientEvent:Connect(
		function(kind: string, data: any)
			if kind == "Launch" then
				-- El propio ya se dibujó al lanzar, sin esperar al servidor.
				if data.casterId ~= localPlayer.UserId then
					local spell = SpellConfig[data.spellId]
					EffectsController.launch(data.casterId, data.castId, spell, data.origin, data.direction)
				end
			elseif kind == "Impact" then
				onImpact(data)
			end
		end
	)

	RunService.RenderStepped:Connect(function(dt)
		updateFlights(dt)
		updateBursts(dt)
		updateCharges(dt)
	end)
end

return EffectsController
