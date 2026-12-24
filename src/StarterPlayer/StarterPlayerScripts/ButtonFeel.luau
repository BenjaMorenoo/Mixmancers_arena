--!strict
-- Todos los botones de los menús se hunden y suenan al tocarlos. Los de hechizos
-- quedan fuera: CombatHUD los anima con su recarga.

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local Haptics = require(script.Parent:WaitForChild("Haptics"))
local SoundController = require(script.Parent:WaitForChild("SoundController"))

local EXCLUDED = { "CombatControls", "TouchGui" }
local PRESSED_SCALE = 0.95
local PRESS = TweenInfo.new(0.06, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local RELEASE = TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

local ButtonFeel = {}

local function setPressed(button: GuiButton, isPressed: boolean)
	local scale = button:FindFirstChild("PressScale") :: UIScale?
	if not scale then
		if not isPressed then
			return
		end
		local created = Instance.new("UIScale")
		created.Name = "PressScale"
		created.Parent = button
		scale = created
	end
	local goal = { Scale = if isPressed then PRESSED_SCALE else 1 }
	TweenService:Create(scale :: UIScale, if isPressed then PRESS else RELEASE, goal):Play()
end

local function connect(instance: Instance)
	if not instance:IsA("GuiButton") then
		return
	end
	for _, name in EXCLUDED do
		if instance:FindFirstAncestor(name) then
			return
		end
	end
	instance.MouseButton1Down:Connect(function()
		setPressed(instance, true)
	end)
	instance.MouseButton1Up:Connect(function()
		setPressed(instance, false)
	end)
	instance.MouseLeave:Connect(function()
		setPressed(instance, false)
	end)
	instance.Activated:Connect(function()
		SoundController.playLocal("Click")
		Haptics.play("Tap")
	end)
end

function ButtonFeel.start()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	playerGui.DescendantAdded:Connect(connect)
	for _, descendant in playerGui:GetDescendants() do
		connect(descendant)
	end
end

return ButtonFeel
