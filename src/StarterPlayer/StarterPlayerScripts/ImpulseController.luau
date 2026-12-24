--!strict
-- Mueve al personaje propio cuando lo empuja una ráfaga o hace un salto astral.
-- Roblox simula cada personaje en el cliente de su jugador, por eso va aquí.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local SpellConfig = require(ReplicatedStorage:WaitForChild("Config"):WaitForChild("SpellConfig"))

local PUSH_SPEED = 80

local localPlayer = Players.LocalPlayer

local ImpulseController = {}

local function getBody(): (BasePart?, Humanoid?)
	local character = localPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then
		return root, humanoid
	end
	return nil, nil
end

-- Solo empuja de lado: un muro lo detiene y la gravedad sigue igual.
local function push(displacement: Vector3)
	local root = getBody()
	if not root then
		return
	end
	local attachment = Instance.new("Attachment")
	attachment.Name = "PushAttachment"
	attachment.Parent = root
	local velocity = Instance.new("LinearVelocity")
	velocity.Attachment0 = attachment
	velocity.RelativeTo = Enum.ActuatorRelativeTo.World
	velocity.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
	velocity.PrimaryTangentAxis = Vector3.xAxis
	velocity.SecondaryTangentAxis = Vector3.zAxis
	velocity.PlaneVelocity = Vector2.new(displacement.X, displacement.Z).Unit * PUSH_SPEED
	velocity.MaxForce = math.huge
	velocity.Parent = root

	-- Contra un borde, la fuerza lo lanzaría muy alto: no puede subir más rápido
	-- de lo que ya subía.
	local maxRise = math.max(0, root.AssemblyLinearVelocity.Y)
	local remaining = displacement.Magnitude / PUSH_SPEED
	while remaining > 0 and root.Parent do
		remaining -= RunService.PostSimulation:Wait()
		local current = root.AssemblyLinearVelocity
		if current.Y > maxRise then
			root.AssemblyLinearVelocity = Vector3.new(current.X, maxRise, current.Z)
		end
	end
	attachment:Destroy()
	velocity:Destroy()
	if root.Parent then
		root.AssemblyLinearVelocity *= Vector3.yAxis
	end
end

local function leap(height: number)
	local root, humanoid = getBody()
	if not root or not humanoid then
		return
	end
	humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
	RunService.PreSimulation:Wait()
	local speed = math.sqrt(2 * workspace.Gravity * height)
	root.AssemblyLinearVelocity = root.AssemblyLinearVelocity * Vector3.new(1, 0, 1) + Vector3.new(0, speed, 0)
end

function ImpulseController.start()
	ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("SpellEffect").OnClientEvent:Connect(
		function(kind: string, data: any)
			if kind == "Push" then
				push(data.displacement)
			elseif kind == "Leap" and data.casterId == localPlayer.UserId then
				leap(SpellConfig[data.spellId].Range)
			end
		end
	)
end

return ImpulseController
