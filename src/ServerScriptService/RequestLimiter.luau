--!strict
-- Límite de solicitudes por jugador, para que un cliente modificado no recargue
-- al servidor.

local Players = game:GetService("Players")

type Bucket = { tokens: number, last: number }

local RequestLimiter = {}

-- Devuelve una función que dice si se atiende la próxima solicitud del jugador.
-- También descarta las que llegan cuando ya se fue.
function RequestLimiter.new(perSecond: number): (Player) -> boolean
	local buckets: { [Player]: Bucket } = {}
	Players.PlayerRemoving:Connect(function(player)
		buckets[player] = nil
	end)
	return function(player)
		if not player.Parent then
			return false
		end
		local now = os.clock()
		local bucket = buckets[player] or { tokens = perSecond, last = now }
		buckets[player] = bucket
		bucket.tokens = math.min(perSecond, bucket.tokens + (now - bucket.last) * perSecond)
		bucket.last = now
		if bucket.tokens < 1 then
			return false
		end
		bucket.tokens -= 1
		return true
	end
end

return RequestLimiter
