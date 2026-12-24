--!strict
-- Cámara sobre el hombro con mira al centro y ayuda leve de apuntado en celular.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local CombatConfig = require(ReplicatedStorage:WaitForChild("Config"):WaitForChild("CombatConfig"))
local SpellConfig = require(ReplicatedStorage.Config:WaitForChild("SpellConfig"))
local RoundRules = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("RoundRules"))
local SpellMath = require(ReplicatedStorage.Shared:WaitForChild("SpellMath"))
local CameraFeel = require(script.Parent:WaitForChild("CameraFeel"))
local ComboEffects = require(script.Parent:WaitForChild("ComboEffects"))
local Options = require(script.Parent:WaitForChild("Options"))

local config = CombatConfig.Camera
local localPlayer = Players.LocalPlayer
local gameSettings = UserSettings():GetService("UserGameSettings")

local COLLISION_RADIUS = 0.4
local HIDE_DISTANCE = 3
local LOOK_DEADZONE = 0.12
-- El joystick virtual ocupa la parte izquierda de la pantalla.
local THUMBSTICK_AREA = 0.4

local yaw, pitch = 0, 0
local touchDelta = Vector2.zero
local lookTouches: { [InputObject]: boolean } = {}
local facedCharacter: Model? = nil
local hiddenCharacter: Model? = nil
local arenaParams: RaycastParams
local facing: AlignOrientation? = nil

local CameraController = {}

local function getLookRotation(): CFrame
	return CFrame.fromOrientation(pitch, yaw, 0)
end

local function setHidden(character: Model?)
	if hiddenCharacter == character then
		return
	end
	for model, transparency in { [hiddenCharacter or false] = 0, [character or false] = 1 } :: { [any]: number } do
		if model then
			for _, part in model:GetDescendants() do
				if part:IsA("BasePart") then
					part.LocalTransparencyModifier = transparency
				end
			end
		end
	end
	hiddenCharacter = character
end

local function readInput(dt: number, lookAction: InputAction)
	local delta = Vector2.zero
	if UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter then
		delta += UserInputService:GetMouseDelta() * config.MouseSensitivity * gameSettings.MouseSensitivity
	end
	local stick = lookAction:GetState() :: Vector2
	if stick.Magnitude > LOOK_DEADZONE then
		delta += Vector2.new(stick.X, -stick.Y) * config.GamepadSensitivity * dt
	end
	delta += touchDelta * config.TouchSensitivity
	touchDelta = Vector2.zero
	delta *= Options.values.Sensitivity

	local maxPitch = math.rad(config.MaxPitch)
	yaw = (yaw - delta.X) % (2 * math.pi)
	pitch = math.clamp(pitch - delta.Y, -maxPitch, maxPitch)
end

-- Acerca la mira al rival visible más próximo a ella.
local function applyAimAssist(dt: number, position: Vector3)
	local look = getLookRotation().LookVector
	local bestAngle = math.rad(CombatConfig.AimAssist.MaxAngle)
	local bestOffset: Vector3? = nil
	for _, player in Players:GetPlayers() do
		local isRival = player ~= localPlayer and RoundRules.canFight(player)
		local character = if isRival then player.Character else nil
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local center = character and SpellMath.getHitboxCenter(character)
		if center and humanoid and humanoid.Health > 0 then
			local offset = center - position
			local angle = look:Angle(offset)
			if
				angle < bestAngle
				and offset.Magnitude <= SpellConfig.Fireball.Range
				and not workspace:Raycast(position, offset, arenaParams)
				and not ComboEffects.isBlocked(position, center)
			then
				bestAngle, bestOffset = angle, offset
			end
		end
	end
	if bestOffset then
		local targetPitch, targetYaw = CFrame.lookAt(Vector3.zero, bestOffset):ToOrientation()
		local alpha = 1 - math.exp(-CombatConfig.AimAssist.Strength * dt)
		local yawError = (targetYaw - yaw + math.pi) % (2 * math.pi) - math.pi
		yaw += yawError * alpha
		pitch += (targetPitch - pitch) * alpha
	end
end

-- Gira al personaje hacia la mira. El giro automático de Roblox no sirve: solo sigue
-- a la cámara con el mouse bloqueado al centro, así que falla en celular.
local function faceAim(character: Model)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if not humanoid or not root then
		return
	end
	if not facing or facing.Parent ~= root then
		local attachment = Instance.new("Attachment")
		attachment.Name = "AimAttachment"
		attachment.Parent = root
		local align = Instance.new("AlignOrientation")
		align.Mode = Enum.OrientationAlignmentMode.OneAttachment
		align.Attachment0 = attachment
		align.RigidityEnabled = true
		align.Parent = root
		facing = align
	end
	local align = facing :: AlignOrientation
	humanoid.AutoRotate = false
	align.CFrame = CFrame.fromOrientation(0, yaw, 0)
	align.Enabled = humanoid.Health > 0
end

local function update(dt: number, lookAction: InputAction)
	local camera = workspace.CurrentCamera
	local character = localPlayer.Character
	local feet = character and SpellMath.getFeet(character)

	-- El selector de hechizos apaga los controles de combate y pide el cursor.
	local isFree = GuiService.MenuIsOpen or not (lookAction.Parent :: InputContext).Enabled
	local wantsLock = UserInputService.PreferredInput ~= Enum.PreferredInput.Touch and not isFree
	UserInputService.MouseBehavior = if wantsLock then Enum.MouseBehavior.LockCenter else Enum.MouseBehavior.Default
	UserInputService.MouseIconEnabled = not wantsLock

	if not character or not feet then
		return
	end
	camera.CameraType = Enum.CameraType.Scriptable

	if facedCharacter ~= character then
		-- Al aparecer se mira hacia donde apunta el personaje.
		facedCharacter = character
		local _, startYaw = character:GetPivot():ToOrientation()
		yaw, pitch = startYaw, 0
	end

	readInput(dt, lookAction)
	if UserInputService.PreferredInput == Enum.PreferredInput.Touch then
		applyAimAssist(dt, camera.CFrame.Position)
	end

	local rotation = getLookRotation()
	local pivot = feet + Vector3.new(0, config.Height, 0)
	local offset = rotation:VectorToWorldSpace(config.ShoulderOffset)
	local blocked = workspace:Spherecast(pivot, COLLISION_RADIUS, offset, arenaParams)
	local distance = if blocked then blocked.Distance else offset.Magnitude
	local position = pivot + offset.Unit * distance

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local side = if humanoid then humanoid.MoveDirection:Dot(rotation.RightVector) else 0
	local feel, fieldOfView = CameraFeel.update(dt, side, distance)
	camera.CFrame = (rotation + position) * feel
	camera.FieldOfView = fieldOfView
	camera.Focus = CFrame.new(pivot)
	faceAim(character)
	setHidden(if distance < HIDE_DISTANCE then character else nil)
end

function CameraController.start()
	arenaParams = SpellMath.getArenaParams()
	local lookAction = ReplicatedStorage:WaitForChild("Inputs"):WaitForChild("CombatContext"):WaitForChild("Look")

	UserInputService.TouchStarted:Connect(function(touch, processed)
		if not processed and touch.Position.X > workspace.CurrentCamera.ViewportSize.X * THUMBSTICK_AREA then
			lookTouches[touch] = true
		end
	end)
	UserInputService.TouchMoved:Connect(function(touch)
		if lookTouches[touch] then
			touchDelta += Vector2.new(touch.Delta.X, touch.Delta.Y)
		end
	end)
	UserInputService.TouchEnded:Connect(function(touch)
		lookTouches[touch] = nil
	end)

	RunService:BindToRenderStep("CombatCamera", Enum.RenderPriority.Camera.Value + 1, function(dt)
		update(dt, lookAction)
	end)
end

return CameraController
