--!strict
-- Puntaje de la ronda. Se guarda como atributos del jugador, que llegan solos a
-- todos los clientes: Kills, Assists y Deaths son de la ronda; TotalKills y
-- Wins, de la visita (el guardado llega en la etapa 5).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HealthService = require(script.Parent.HealthService)
local RoundConfig = require(ReplicatedStorage.Config.RoundConfig)

export type Standing = {
	userId: number,
	name: string,
	place: number,
	kills: number,
	assists: number,
	deaths: number,
}

local ROUND_STATS = { "Kills", "Assists", "Deaths" }

local ScoreService = {}

local function get(player: Player, stat: string): number
	return (player:GetAttribute(stat) :: number?) or 0
end

local function add(player: Player, stat: string)
	player:SetAttribute(stat, get(player, stat) + 1)
end

function ScoreService.reset()
	for _, player in Players:GetPlayers() do
		for _, stat in ROUND_STATS do
			player:SetAttribute(stat, 0)
		end
	end
end

-- Devuelve si alguien llegó al puntaje que gana la ronda.
function ScoreService.record(elimination: HealthService.Elimination): boolean
	add(elimination.victim, "Deaths")
	for _, player in elimination.assists do
		add(player, "Assists")
	end
	local killer = elimination.killer
	if not killer then
		return false
	end
	add(killer, "Kills")
	add(killer, "TotalKills")
	return get(killer, "Kills") >= RoundConfig.KillsToWin
end

-- Ordenados por eliminaciones. Quienes empatan comparten el puesto.
function ScoreService.getStandings(): { Standing }
	local standings: { Standing } = {}
	for _, player in Players:GetPlayers() do
		if player:GetAttribute("Zone") == "Arena" then
			table.insert(standings, {
				userId = player.UserId,
				name = player.DisplayName,
				place = 1,
				kills = get(player, "Kills"),
				assists = get(player, "Assists"),
				deaths = get(player, "Deaths"),
			})
		end
	end
	table.sort(standings, function(a, b)
		if a.kills ~= b.kills then
			return a.kills > b.kills
		elseif a.assists ~= b.assists then
			return a.assists > b.assists
		elseif a.deaths ~= b.deaths then
			return a.deaths < b.deaths
		end
		return a.userId < b.userId
	end)
	for index, standing in standings do
		local previous = standings[index - 1]
		standing.place = if previous and previous.kills == standing.kills then previous.place else index
	end
	return standings
end

-- Suma la victoria al primer puesto, compartido si hay empate. Una ronda sin
-- eliminaciones no tiene ganador.
function ScoreService.awardWins(standings: { Standing })
	for _, standing in standings do
		local player = Players:GetPlayerByUserId(standing.userId)
		if player and standing.place == 1 and standing.kills > 0 then
			add(player, "Wins")
		end
	end
end

return ScoreService
