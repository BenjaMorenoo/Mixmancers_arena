--!strict
-- Fase de la partida y qué se puede hacer en ella. RoundService escribe los
-- atributos de RoundState; cliente y servidor leen las mismas reglas de aquí.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

export type Phase = "Lobby" | "Countdown" | "Round" | "Results"
export type Zone = "Lobby" | "Arena"

local state = ReplicatedStorage:WaitForChild("RoundState")

local RoundRules = {}

function RoundRules.getPhase(): Phase
	return state:GetAttribute("Phase") :: any
end

-- Segundos que le quedan a la fase, o nil si espera jugadores.
function RoundRules.getRemaining(): number?
	local endsAt = state:GetAttribute("EndsAt") :: number?
	if not endsAt or endsAt == 0 then
		return nil
	end
	return math.max(0, endsAt - workspace:GetServerTimeNow())
end

function RoundRules.onPhaseChanged(callback: (Phase) -> ()): RBXScriptConnection
	return state:GetAttributeChangedSignal("Phase"):Connect(function()
		callback(RoundRules.getPhase())
	end)
end

-- En el lobby se practica siempre; en la arena, solo durante la ronda.
function RoundRules.canCast(player: Player): boolean
	return player:GetAttribute("Zone") == "Lobby" or RoundRules.canFight(player)
end

-- Si puede hacer daño a rivales y recibirlo.
function RoundRules.canFight(player: Player): boolean
	return player:GetAttribute("Zone") == "Arena" and RoundRules.getPhase() == "Round"
end

return RoundRules
