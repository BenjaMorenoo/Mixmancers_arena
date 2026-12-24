--!strict
-- Sacudida, giro y campo de visión de la cámara. CameraController lo suma al final.
-- Nunca corre el centro de la pantalla: rodar, acercarse y cambiar el campo de
-- visión dejan la mira apuntando exactamente al mismo lugar.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FeelConfig = require(ReplicatedStorage:WaitForChild("Config"):WaitForChild("FeelConfig"))
local Options = require(script.Parent:WaitForChild("Options"))

type Feel = { Shake: number?, Fov: number? }

local config = FeelConfig.Camera
local BASE_FOV = 70
local STRAFE_SPEED = 8

local shake = 0
local fov = 0
local strafe = 0
local clock = 0

local CameraFeel = {}

local function getStrength(): number
	return if GuiService.ReducedMotionEnabled then 0 else Options.values.Shake
end

-- `scale` reduce el efecto, por ejemplo según la distancia.
function CameraFeel.add(feel: Feel, scale: number?)
	local amount = scale or 1
	shake = math.min(1, shake + (feel.Shake or 0) * amount)
	fov = math.clamp(fov + (feel.Fov or 0) * amount, -config.MaxFov, config.MaxFov)
end

-- Algo que pasó en `position`: se siente menos cuanto más lejos.
function CameraFeel.addAt(feel: { Shake: number, Distance: number }, position: Vector3)
	local distance = (workspace.CurrentCamera.Focus.Position - position).Magnitude
	if distance < feel.Distance then
		CameraFeel.add(feel, 1 - distance / feel.Distance)
	end
end

-- Avanza un cuadro y devuelve lo que se suma a la cámara. `side` es hacia dónde
-- camina el personaje visto desde ella, de -1 a 1, y `distance` a cuánto está.
function CameraFeel.update(dt: number, side: number, distance: number): (CFrame, number)
	clock += dt * config.ShakeSpeed
	shake = math.max(0, shake - config.ShakeDecay * dt)
	fov *= math.exp(-config.FovReturn * dt)
	strafe += (side - strafe) * (1 - math.exp(-STRAFE_SPEED * dt))

	local strength = getStrength()
	-- Al cuadrado: los golpes chicos apenas se notan y los grandes sí.
	local power = shake * shake * strength
	local roll = math.noise(clock, 0.5) * 2 * config.MaxRoll * power - strafe * config.StrafeRoll * strength
	-- Con un muro detrás, la cámara ya está pegada al personaje.
	local push = math.abs(math.noise(0.5, clock)) * 2 * math.min(config.MaxPush, distance * 0.1) * power
	return CFrame.new(0, 0, -push) * CFrame.Angles(0, 0, math.rad(roll)), BASE_FOV + fov * strength
end

return CameraFeel
