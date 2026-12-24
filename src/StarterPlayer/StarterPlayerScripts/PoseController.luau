--!strict
-- Animaciones: postura con varita, lanzamientos, victoria y derrota. Cada una
-- es una lista de poses de la parte superior del cuerpo que se mezcla con las
-- de Roblox, así que nunca detiene las piernas. Un golpe además dobla el torso.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FeelConfig = require(ReplicatedStorage:WaitForChild("Config"):WaitForChild("FeelConfig"))
local RoundRules = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("RoundRules"))

-- Giro de cada articulación en grados (X, Y, Z). En los hombros, X sube el brazo
-- hacia adelante; Z positivo lo lleva a la derecha.
type Pose = { [string]: Vector3 }
type Clip = { duration: number, loop: boolean?, fade: number, keys: { { time: number, pose: Pose } } }
type Playing = { clip: Clip, time: number }
type Rig = {
	joints: { [string]: any },
	humanoid: Humanoid,
	animator: Animator,
	hold: number, -- peso de la postura
	cast: Playing?,
	mood: Playing?,
	moodWeight: number,
	flinch: { axis: Vector3, time: number }?,
}

local V = Vector3.new
local JOINTS = {
	"Waist", "Neck", "RightShoulder", "RightElbow", "RightWrist", "LeftShoulder", "LeftElbow", "LeftWrist",
}
-- Parte del golpe que dobla cada articulación.
local FLINCH_JOINTS = { Waist = 1, Neck = 0.6 }
local BLEND_SPEED = 8
-- Más lejos que esto no se calculan poses.
local MAX_DISTANCE = 150

local HOLD: Pose = {
	RightShoulder = V(22, 0, 10),
	RightElbow = V(62, 0, 0),
	RightWrist = V(-20, 0, 0),
}

local CLIPS: { [string]: Clip } = {
	-- Golpe hacia adelante. El hechizo sale a los 0,2 s.
	Fireball = { duration = 0.4, fade = 0.1, keys = {
		{ time = 0, pose = HOLD },
		{ time = 0.12, pose = { Waist = V(0, -22, 0), RightShoulder = V(150, 0, 18), RightElbow = V(70, 0, 0), RightWrist = V(10, 0, 0), LeftShoulder = V(35, 0, -15) } },
		{ time = 0.21, pose = { Waist = V(-10, 24, 0), RightShoulder = V(82, 0, -6), RightElbow = V(8, 0, 0), RightWrist = V(-65, 0, 0), LeftShoulder = V(-30, 0, -15) } },
		{ time = 0.4, pose = HOLD },
	} },
	-- Estocada recta.
	IceLance = { duration = 0.4, fade = 0.1, keys = {
		{ time = 0, pose = HOLD },
		{ time = 0.12, pose = { Waist = V(0, -38, 0), RightShoulder = V(-15, 0, 12), RightElbow = V(105, 0, 0), RightWrist = V(-85, 0, 0), LeftShoulder = V(60, 0, 0) } },
		{ time = 0.2, pose = { Waist = V(-6, 38, 0), RightShoulder = V(88, 0, -20), RightElbow = V(0, 0, 0), RightWrist = V(-88, 0, 0), LeftShoulder = V(-45, 0, -20) } },
		{ time = 0.28, pose = { Waist = V(-6, 38, 0), RightShoulder = V(88, 0, -20), RightElbow = V(0, 0, 0), RightWrist = V(-88, 0, 0), LeftShoulder = V(-45, 0, -20) } },
		{ time = 0.4, pose = HOLD },
	} },
	-- Varita en alto.
	ArcaneShield = { duration = 0.4, fade = 0.1, keys = {
		{ time = 0, pose = HOLD },
		{ time = 0.1, pose = { Waist = V(6, 0, 0), Neck = V(12, 0, 0), RightShoulder = V(172, 0, 8), RightElbow = V(6, 0, 0), RightWrist = V(-80, 0, 0), LeftShoulder = V(20, 0, -40) } },
		{ time = 0.28, pose = { Waist = V(6, 0, 0), Neck = V(12, 0, 0), RightShoulder = V(172, 0, 8), RightElbow = V(6, 0, 0), RightWrist = V(-80, 0, 0), LeftShoulder = V(20, 0, -40) } },
		{ time = 0.4, pose = HOLD },
	} },
	-- Giro rápido.
	Blink = { duration = 0.35, fade = 0.08, keys = {
		{ time = 0, pose = { Waist = V(0, -75, 0), Neck = V(0, 40, 0), RightShoulder = V(70, 0, 60), RightElbow = V(30, 0, 0), LeftShoulder = V(70, 0, 20), LeftElbow = V(60, 0, 0) } },
		{ time = 0.2, pose = { Waist = V(0, 75, 0), Neck = V(0, -40, 0), RightShoulder = V(80, 0, -35), RightElbow = V(40, 0, 0), LeftShoulder = V(20, 0, -70) } },
		{ time = 0.35, pose = HOLD },
	} },
	-- Latigazo desde arriba.
	Lightning = { duration = 0.4, fade = 0.1, keys = {
		{ time = 0, pose = HOLD },
		{ time = 0.12, pose = { Waist = V(8, 0, 0), RightShoulder = V(178, 0, 6), RightElbow = V(25, 0, 0), RightWrist = V(-30, 0, 0), LeftShoulder = V(80, 0, 0) } },
		{ time = 0.2, pose = { Waist = V(-14, 8, 0), RightShoulder = V(88, 0, -4), RightElbow = V(0, 0, 0), RightWrist = V(-88, 0, 0), LeftShoulder = V(-20, 0, -25) } },
		{ time = 0.4, pose = HOLD },
	} },
	-- Barrido de lado a lado.
	Gust = { duration = 0.42, fade = 0.1, keys = {
		{ time = 0, pose = HOLD },
		{ time = 0.12, pose = { Waist = V(0, 40, 0), RightShoulder = V(85, 0, -45), RightElbow = V(50, 0, 0), RightWrist = V(-60, 0, 0) } },
		{ time = 0.24, pose = { Waist = V(0, -40, 0), RightShoulder = V(88, 0, 50), RightElbow = V(5, 0, 0), RightWrist = V(-80, 0, 0), LeftShoulder = V(20, 0, -35) } },
		{ time = 0.42, pose = HOLD },
	} },
	-- Levanta algo pesado con los dos brazos.
	StoneWall = { duration = 0.45, fade = 0.08, keys = {
		{ time = 0, pose = { Waist = V(-28, 0, 0), RightShoulder = V(25, 0, 10), RightElbow = V(15, 0, 0), LeftShoulder = V(25, 0, -10), LeftElbow = V(15, 0, 0) } },
		{ time = 0.2, pose = { Waist = V(10, 0, 0), RightShoulder = V(140, 0, 12), RightElbow = V(20, 0, 0), LeftShoulder = V(140, 0, -12), LeftElbow = V(20, 0, 0) } },
		{ time = 0.45, pose = HOLD },
	} },
	-- Brazos abajo para el impulso.
	AstralLeap = { duration = 0.6, fade = 0.08, keys = {
		{ time = 0, pose = { Waist = V(-15, 0, 0), RightShoulder = V(120, 0, 10), LeftShoulder = V(120, 0, -10) } },
		{ time = 0.15, pose = { Waist = V(8, 0, 0), Neck = V(18, 0, 0), RightShoulder = V(-25, 0, 25), LeftShoulder = V(-25, 0, -25) } },
		{ time = 0.6, pose = HOLD },
	} },
	Victory = { duration = 1.2, loop = true, fade = 0.25, keys = {
		{ time = 0, pose = { Waist = V(6, 0, 0), Neck = V(14, 0, 0), RightShoulder = V(150, 0, 20), RightElbow = V(35, 0, 0), RightWrist = V(-70, 0, 0), LeftShoulder = V(20, 0, -45), LeftElbow = V(95, 0, 0) } },
		{ time = 0.4, pose = { Waist = V(10, 10, 0), Neck = V(18, 0, 0), RightShoulder = V(176, 0, 10), RightElbow = V(0, 0, 0), RightWrist = V(-88, 0, 0), LeftShoulder = V(35, 0, -50), LeftElbow = V(110, 0, 0) } },
		{ time = 1.2, pose = { Waist = V(6, 0, 0), Neck = V(14, 0, 0), RightShoulder = V(150, 0, 20), RightElbow = V(35, 0, 0), RightWrist = V(-70, 0, 0), LeftShoulder = V(20, 0, -45), LeftElbow = V(95, 0, 0) } },
	} },
	Defeat = { duration = 2.4, loop = true, fade = 0.4, keys = {
		{ time = 0, pose = { Waist = V(-24, 0, 0), Neck = V(-28, -10, 0), RightShoulder = V(24, 0, 3), RightElbow = V(8, 0, 0), RightWrist = V(-45, 0, 0), LeftShoulder = V(24, 0, -3), LeftElbow = V(8, 0, 0) } },
		{ time = 1.2, pose = { Waist = V(-29, 0, 0), Neck = V(-32, 10, 0), RightShoulder = V(29, 0, 3), RightElbow = V(8, 0, 0), RightWrist = V(-45, 0, 0), LeftShoulder = V(29, 0, -3), LeftElbow = V(8, 0, 0) } },
		{ time = 2.4, pose = { Waist = V(-24, 0, 0), Neck = V(-28, -10, 0), RightShoulder = V(24, 0, 3), RightElbow = V(8, 0, 0), RightWrist = V(-45, 0, 0), LeftShoulder = V(24, 0, -3), LeftElbow = V(8, 0, 0) } },
	} },
}

local rigs: { [Model]: Rig } = {}

local PoseController = {}

local function getRig(character: Model): Rig?
	local rig = rigs[character]
	if rig then
		return rig
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
	if not humanoid or not animator or humanoid.RigType ~= Enum.HumanoidRigType.R15 then
		return nil
	end
	-- Según el avatar, son Motor6D o AnimationConstraint; ambos usan Transform.
	local joints = {}
	for _, descendant in character:GetDescendants() do
		if descendant:IsA("Motor6D") or descendant:IsA("AnimationConstraint") then
			if table.find(JOINTS, descendant.Name) then
				joints[descendant.Name] = descendant
			end
		end
	end
	for _, name in JOINTS do
		if not joints[name] then
			return nil -- todavía está cargando
		end
	end
	local created: Rig = { joints = joints, humanoid = humanoid, animator = animator, hold = 0, moodWeight = 0 }
	rigs[character] = created
	return created
end

local function toCFrame(degrees: Vector3): CFrame
	return CFrame.fromEulerAnglesYXZ(math.rad(degrees.X), math.rad(degrees.Y), math.rad(degrees.Z))
end

-- Pose de una articulación en ese instante, o nil si el clip no la mueve.
local function sample(clip: Clip, time: number, joint: string): Vector3?
	local previous, following = clip.keys[1], clip.keys[#clip.keys]
	for _, key in clip.keys do
		if key.time <= time then
			previous = key
		else
			following = key
			break
		end
	end
	local from, to = previous.pose[joint], following.pose[joint]
	if not from and not to then
		return nil
	end
	local span = following.time - previous.time
	local alpha = if span > 0 then math.clamp((time - previous.time) / span, 0, 1) else 1
	alpha = alpha * alpha * (3 - 2 * alpha)
	return (from or Vector3.zero):Lerp(to or Vector3.zero, alpha)
end

local function getWeight(playing: Playing): number
	local clip = playing.clip
	return math.clamp(math.min(playing.time, clip.duration - playing.time) / clip.fade, 0, 1)
end

local function moves(clip: Clip, joint: string): boolean
	for _, key in clip.keys do
		if key.pose[joint] then
			return true
		end
	end
	return false
end

-- Reproduce un lanzamiento. Quien lo ve desde fuera lo recibe al salir el
-- hechizo, así que puede empezar más adelante.
function PoseController.cast(character: Model, name: string, startTime: number?)
	local rig = getRig(character)
	if rig and CLIPS[name] then
		rig.cast = { clip = CLIPS[name], time = startTime or 0 }
	end
end

-- Dobla el torso hacia donde va el golpe. Se suma a lo que esté haciendo.
function PoseController.flinch(character: Model, direction: Vector3)
	local rig = getRig(character)
	local push = character:GetPivot():VectorToObjectSpace(direction * Vector3.new(1, 0, 1))
	if rig and push.Magnitude > 0.01 then
		rig.flinch = { axis = Vector3.yAxis:Cross(push).Unit, time = 0 }
	end
end

-- "Victory", "Defeat" o nil para volver a lo normal.
function PoseController.setMood(character: Model, name: string?)
	local rig = getRig(character)
	if rig then
		rig.mood = if name then { clip = CLIPS[name], time = 0 } else nil
	end
end

local function updateRig(character: Model, rig: Rig, dt: number)
	local isAlive = rig.humanoid.Health > 0
	local hasWand = character:FindFirstChild("Wand") ~= nil
	local step = BLEND_SPEED * dt
	rig.hold = math.clamp(rig.hold + (if isAlive and hasWand then step else -step), 0, 1)
	rig.moodWeight = math.clamp(rig.moodWeight + (if rig.mood and isAlive then step / 2 else -step), 0, 1)

	local cast, mood = rig.cast, rig.mood
	if cast then
		cast.time += dt
		if cast.time >= cast.clip.duration or not isAlive then
			rig.cast, cast = nil, nil
		end
	end
	if mood then
		mood.time = (mood.time + dt) % mood.clip.duration
	end
	local flinch = rig.flinch
	if flinch then
		flinch.time += dt
		if flinch.time >= FeelConfig.Flinch.Time or not isAlive then
			rig.flinch, flinch = nil, nil
		end
	end
	-- Sin evaluar, Transform conserva lo del cuadro anterior y se acumularía.
	if rig.animator.EvaluationThrottled then
		return
	end

	for _, name in JOINTS do
		local joint = rig.joints[name]
		local transform: CFrame = joint.Transform
		if HOLD[name] and rig.hold > 0 then
			transform = transform:Lerp(toCFrame(HOLD[name]), rig.hold)
		end
		if mood and rig.moodWeight > 0 then
			local degrees = sample(mood.clip, mood.time, name)
			if degrees then
				transform = transform:Lerp(toCFrame(degrees), rig.moodWeight)
			end
		end
		if cast and moves(cast.clip, name) then
			local degrees = sample(cast.clip, cast.time, name)
			if degrees then
				transform = transform:Lerp(toCFrame(degrees), getWeight(cast))
			end
		end
		if flinch and FLINCH_JOINTS[name] then
			-- Golpe seco y vuelta suave.
			local force = math.min(1, flinch.time / 0.04) * (1 - flinch.time / FeelConfig.Flinch.Time) ^ 2
			local angle = math.rad(FeelConfig.Flinch.Angle) * FLINCH_JOINTS[name] * force
			transform = CFrame.fromAxisAngle(flinch.axis, angle) * transform
		end
		joint.Transform = transform
	end
end

function PoseController.start()
	RunService.PreSimulation:Connect(function(dt)
		local eye = workspace.CurrentCamera.CFrame.Position
		for _, player in Players:GetPlayers() do
			local character = player.Character
			if character and (character:GetPivot().Position - eye).Magnitude <= MAX_DISTANCE then
				local rig = getRig(character)
				if rig then
					updateRig(character, rig, dt)
				end
			end
		end
		for character in rigs do
			if not character:IsDescendantOf(workspace) then
				rigs[character] = nil
			end
		end
	end)

	ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("RoundEvent").OnClientEvent:Connect(
		function(kind: string, standings: any)
			if kind ~= "Results" then
				return
			end
			for _, standing in standings do
				local player = Players:GetPlayerByUserId(standing.userId)
				if player and player.Character then
					local isWinner = standing.place == 1 and standing.kills > 0
					PoseController.setMood(player.Character, if isWinner then "Victory" else "Defeat")
				end
			end
		end
	)
	RoundRules.onPhaseChanged(function(phase)
		if phase ~= "Results" then
			for _, rig in rigs do
				rig.mood = nil
			end
		end
	end)
end

return PoseController
