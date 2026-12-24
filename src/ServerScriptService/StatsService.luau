--!strict
-- Cuenta usos, aciertos y eliminaciones de cada hechizo durante las rondas, para
-- balancear. Al terminar cada una los escribe en el registro del servidor y los
-- envía a las estadísticas del juego en Creator Hub (Analytics, Explore).
-- Desde Studio, Roblox no registra los envíos.

local AnalyticsService = game:GetService("AnalyticsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SpellConfig = require(ReplicatedStorage.Config.SpellConfig)
local RoundRules = require(ReplicatedStorage.Shared.RoundRules)

export type Stat = "Uses" | "Hits" | "Kills"
type Counts = { [string]: { [string]: number } } -- por dato y por hechizo

-- Nombre de cada dato en Creator Hub.
local EVENTS: { [string]: string } = {
	Uses = "SpellUses",
	Hits = "SpellHits",
	Kills = "SpellKills",
}

local byPlayer: { [Player]: Counts } = {}
local round: Counts = {}

local StatsService = {}

local function add(counts: Counts, stat: string, spellId: string)
	counts[stat] = counts[stat] or {}
	counts[stat][spellId] = (counts[stat][spellId] or 0) + 1
end

function StatsService.record(player: Player, stat: Stat, spellId: string)
	if RoundRules.getPhase() ~= "Round" then
		return -- la práctica en el lobby no cuenta
	end
	add(round, stat, spellId)
	if player.Parent then
		byPlayer[player] = byPlayer[player] or {}
		add(byPlayer[player], stat, spellId)
	end
end

-- Un envío por jugador, dato y hechizo: Roblox limita cuántos acepta por minuto.
local function send(player: Player)
	local counts = byPlayer[player]
	byPlayer[player] = nil
	for stat, spells in counts or {} do
		for spellId, count in spells do
			local ok, err = pcall(function()
				AnalyticsService:LogCustomEvent(player, EVENTS[stat], count, {
					[Enum.AnalyticsCustomFieldKeys.CustomField01.Name] = spellId,
				})
			end)
			if not ok then
				warn(`No se enviaron las estadísticas: {err}`)
			end
		end
	end
end

local function getCount(stat: Stat, spellId: string): number
	return (round[stat] and round[stat][spellId]) or 0
end

function StatsService.onRoundEnded()
	local spellIds = {}
	for spellId in SpellConfig do
		table.insert(spellIds, spellId)
	end
	table.sort(spellIds, function(a, b)
		local usesA, usesB = getCount("Uses", a), getCount("Uses", b)
		return if usesA ~= usesB then usesA > usesB else a < b
	end)
	local lines = { "Hechizos de la ronda (usos / aciertos / eliminaciones)" }
	for _, id in spellIds do
		local uses, hits, kills = getCount("Uses", id), getCount("Hits", id), getCount("Kills", id)
		table.insert(lines, `{SpellConfig[id].DisplayName}: {uses} / {hits} / {kills}`)
	end
	print(table.concat(lines, "\n"))
	table.clear(round)
	for _, player in Players:GetPlayers() do
		send(player)
	end
end

Players.PlayerRemoving:Connect(send)

return StatsService
