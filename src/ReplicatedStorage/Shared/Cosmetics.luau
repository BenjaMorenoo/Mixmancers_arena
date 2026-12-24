--!strict
-- Qué cosméticos tiene y lleva cada jugador. DataService lo publica como
-- atributos: Has_<cosmético> y Look_<lugar>. Un "artículo" es un cosmético o un
-- conjunto.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CosmeticConfig = require(ReplicatedStorage:WaitForChild("Config"):WaitForChild("CosmeticConfig"))

-- Cada prenda va unida a un punto que ya trae el avatar R15. `basic` es el modelo
-- de quien no lleva ninguna, y también el nombre de la pieza en el personaje.
local WEARABLES: { [string]: { basic: string, part: string, attachment: string } } = {
	Wand = { basic = "Wand", part = "RightHand", attachment = "RightGripAttachment" },
	Hat = { basic = "WizardHat", part = "Head", attachment = "HatAttachment" },
	Cape = { basic = "Cape", part = "UpperTorso", attachment = "BodyBackAttachment" },
}

local Cosmetics = {
	WearableSlots = { "Wand", "Hat", "Cape" } :: { CosmeticConfig.Slot },
}

function Cosmetics.getLookAttribute(slot: string): string
	return `Look_{slot}`
end

-- Cosméticos que incluye un artículo, o nil si no existe.
function Cosmetics.getPieces(itemId: string): { string }?
	local set = CosmeticConfig.Sets[itemId]
	if set then
		return set.Pieces
	end
	return if CosmeticConfig.Cosmetics[itemId] then { itemId } else nil
end

-- El cosmético que lleva en ese lugar, o nil si usa lo básico.
function Cosmetics.getWorn(player: Player, slot: string): string?
	return player:GetAttribute(Cosmetics.getLookAttribute(slot)) :: string?
end

function Cosmetics.countOwned(player: Player, pieces: { string }): number
	local count = 0
	for _, id in pieces do
		if player:GetAttribute(`Has_{id}`) == true then
			count += 1
		end
	end
	return count
end

-- Pone la prenda en un personaje o maniquí y quita la anterior. Es solo
-- apariencia: no choca, no pesa y no cambia la zona de impacto.
function Cosmetics.dress(body: Model, slot: string, id: string?)
	local info = WEARABLES[slot]
	local cosmetic = if id then CosmeticConfig.Cosmetics[id] else nil
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local source = assets and assets:FindFirstChild((cosmetic and cosmetic.Asset) or info.basic)
	local limb = body:FindFirstChild(info.part)
	local place = limb and limb:FindFirstChild(info.attachment)
	if
		not (source and source:IsA("MeshPart"))
		or not (limb and limb:IsA("BasePart"))
		or not (place and place:IsA("Attachment"))
	then
		return
	end
	for _, child in body:GetChildren() do
		if child.Name == info.basic and child:IsA("MeshPart") then
			child:Destroy()
		end
	end
	local piece = source:Clone()
	piece.Name = info.basic
	piece.Anchored = false
	piece.CanCollide = false
	piece.CanQuery = false
	piece.CanTouch = false
	piece.Massless = true
	-- `Offset`, en el modelo, dice cómo queda respecto a ese punto.
	local offset = (source:GetAttribute("Offset") :: CFrame?) or CFrame.identity
	piece:PivotTo(limb.CFrame * place.CFrame * offset)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = limb
	weld.Part1 = piece
	weld.Parent = piece
	piece.Parent = body
end

return Cosmetics
