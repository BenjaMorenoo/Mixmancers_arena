--!strict
-- Agrega varita, sombrero y capa al avatar. Son solo apariencia: no chocan, no
-- pesan y no cambian la zona de impacto.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Cada pieza va unida a un punto que ya trae el avatar R15.
local PIECES = {
	{ name = "Wand", part = "RightHand", attachment = "RightGripAttachment" },
	{ name = "WizardHat", part = "Head", attachment = "HatAttachment" },
	{ name = "Cape", part = "UpperTorso", attachment = "BodyBackAttachment" },
}
-- Accesorios del avatar que ocuparían el mismo lugar.
local REPLACED = { [Enum.AccessoryType.Hat] = true, [Enum.AccessoryType.Back] = true }

local OutfitService = {}

local function removeReplaced(instance: Instance)
	if instance:IsA("Accessory") and REPLACED[instance.AccessoryType] then
		instance:Destroy()
	end
end

function OutfitService.equip(character: Model)
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	if not assets then
		return
	end
	for _, info in PIECES do
		local source = assets:FindFirstChild(info.name)
		local body = character:FindFirstChild(info.part)
		local place = body and body:FindFirstChild(info.attachment)
		if source and source:IsA("MeshPart") and body and body:IsA("BasePart") and place and place:IsA("Attachment") then
			local piece = source:Clone()
			piece.Anchored = false
			piece.CanCollide = false
			piece.CanQuery = false
			piece.CanTouch = false
			piece.Massless = true
			-- `Offset`, en el modelo, dice cómo queda respecto a ese punto.
			local offset = (source:GetAttribute("Offset") :: CFrame?) or CFrame.identity
			piece:PivotTo(body.CFrame * place.CFrame * offset)
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = body
			weld.Part1 = piece
			weld.Parent = piece
			piece.Parent = character
		end
	end
	for _, child in character:GetChildren() do
		removeReplaced(child)
	end
	-- Los accesorios pueden terminar de cargar después.
	character.ChildAdded:Connect(function(child)
		task.defer(removeReplaced, child)
	end)
end

return OutfitService
