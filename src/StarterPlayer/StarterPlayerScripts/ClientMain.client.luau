--!strict
local StarterGui = game:GetService("StarterGui")

StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)

require(script.Parent:WaitForChild("CameraController")).start()
require(script.Parent:WaitForChild("EffectsController")).start()
require(script.Parent:WaitForChild("ComboEffects")).start()
require(script.Parent:WaitForChild("InputController")).start()
