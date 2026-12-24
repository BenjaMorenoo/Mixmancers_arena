--!strict
-- Monedas, compras de hechizos, descubrimientos y opciones guardadas. El cliente
-- solo pide; el servidor decide.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local ProgressConfig = require(ReplicatedStorage.Config.ProgressConfig)
local SpellConfig = require(ReplicatedStorage.Config.SpellConfig)
local DataService = require(script.Parent.DataService)
local HealthService = require(script.Parent.HealthService)
local RequestLimiter = require(script.Parent.RequestLimiter)
local ScoreService = require(script.Parent.ScoreService)

local remotes = ReplicatedStorage.Remotes
local COINS = ProgressConfig.Coins
local canRequest = RequestLimiter.new(10)

-- Valores que acepta cada opción. NaN no supera ninguna comparación.
local OPTIONS: { [string]: (any) -> boolean } = {
	Particles = function(value)
		return type(value) == "number" and value >= 0.25 and value <= 1
	end,
	ReduceFlashes = function(value)
		return type(value) == "boolean"
	end,
	Shake = function(value)
		return type(value) == "number" and value >= 0 and value <= 1
	end,
	Sensitivity = function(value)
		return type(value) == "number" and value >= 0.5 and value <= 2
	end,
}

local ProgressService = {}

local function addCoins(player: Player, amount: number)
	DataService.update(player, function(data)
		data.Coins += amount
	end)
end

-- Se pagan al momento: quien se va antes de terminar conserva lo ganado.
function ProgressService.onElimination(elimination: HealthService.Elimination)
	for _, player in elimination.assists do
		addCoins(player, COINS.Assist)
	end
	if elimination.killer then
		DataService.update(elimination.killer, function(data)
			data.Coins += COINS.Kill
			data.TotalKills += 1
		end)
	end
end

-- Paga por terminar y ganar, muestra a cada uno su total y guarda.
function ProgressService.onRoundEnded(standings: { ScoreService.Standing })
	for _, standing in standings do
		local player = Players:GetPlayerByUserId(standing.userId)
		if player then
			local isWinner = ScoreService.isWinner(standing)
			DataService.update(player, function(data)
				data.Coins += COINS.FinishRound
				if isWinner then
					data.Coins += COINS.Win
					data.Wins += 1
				end
			end)
			remotes.ProgressEvent:FireClient(player, "RoundCoins", {
				finish = COINS.FinishRound,
				kills = standing.kills * COINS.Kill,
				assists = standing.assists * COINS.Assist,
				win = if isWinner then COINS.Win else 0,
			})
		end
	end
	DataService.saveAll()
end

-- Alguien completó una mezcla. Solo cuenta la primera vez.
function ProgressService.onCombo(player: Player, comboId: string)
	local current = DataService.get(player)
	if not current or current.Discovered[comboId] then
		return
	end
	DataService.update(player, function(data)
		if not data.Discovered[comboId] then
			data.Discovered[comboId] = true
			data.Coins += COINS.Discovery
		end
	end)
	remotes.ProgressEvent:FireClient(player, "Discovery", { comboId = comboId, coins = COINS.Discovery })
end

local function buy(player: Player, spellId: unknown)
	if not canRequest(player) or type(spellId) ~= "string" or player:GetAttribute("Zone") ~= "Lobby" then
		return
	end
	local spell = SpellConfig[spellId]
	local price = spell and spell.Price
	if not price then
		return
	end
	local function canBuy(data: DataService.Data): boolean
		return not data.Unlocked[spellId] and data.Coins >= price
	end
	local current = DataService.get(player)
	if current and canBuy(current) then
		DataService.update(player, function(data)
			if canBuy(data) then
				data.Coins -= price
				data.Unlocked[spellId] = true
			end
		end)
	end
end

local function setOption(player: Player, name: unknown, value: unknown)
	local isValid = if canRequest(player) and type(name) == "string" then OPTIONS[name] else nil
	if isValid and isValid(value) then
		DataService.update(player, function(data)
			data.Options[name :: string] = value
		end, `Option_{name}`)
	end
end

function ProgressService.start()
	remotes.BuySpell.OnServerEvent:Connect(buy)
	remotes.SetOption.OnServerEvent:Connect(setOption)
end

return ProgressService
