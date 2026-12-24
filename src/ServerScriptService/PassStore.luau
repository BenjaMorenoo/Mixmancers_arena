--!strict
-- Las tres cosas que la tienda le pide a Roblox sobre los passes. Está aparte para
-- poder simular compras en una prueba.

local MarketplaceService = game:GetService("MarketplaceService")

local PassStore = {}

-- Si puede usar el pass ahora: lo compró o está en su prueba gratuita. Puede
-- fallar, así que se llama con pcall. Roblox guarda el resultado por un rato, así
-- que repetirlo no cuesta.
function PassStore.hasAccess(player: Player, passId: number): boolean
	return MarketplaceService:UserOwnsGamePassAsync(player.UserId, passId)
end

function PassStore.prompt(player: Player, passId: number)
	MarketplaceService:PromptGamePassPurchase(player, passId)
end

function PassStore.onPromptFinished(callback: (Player, number, boolean) -> ())
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(callback :: any)
end

return PassStore
