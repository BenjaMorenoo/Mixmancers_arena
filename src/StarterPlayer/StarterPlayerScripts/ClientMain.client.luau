--!strict
local StarterGui = game:GetService("StarterGui")

StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
-- Ocupa el lugar del registro de eliminaciones; la tabla está en el lobby.
StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)

require(script.Parent:WaitForChild("SoundController")).start()
require(script.Parent:WaitForChild("PoseController")).start()
require(script.Parent:WaitForChild("CameraController")).start()
require(script.Parent:WaitForChild("EffectsController")).start()
require(script.Parent:WaitForChild("ComboEffects")).start()
require(script.Parent:WaitForChild("CosmeticEffects")).start()
require(script.Parent:WaitForChild("HitFeedback")).start()
require(script.Parent:WaitForChild("ImpulseController")).start()
require(script.Parent:WaitForChild("DecorController")).start()
require(script.Parent:WaitForChild("InputController")).start()
require(script.Parent:WaitForChild("ButtonFeel")).start()
