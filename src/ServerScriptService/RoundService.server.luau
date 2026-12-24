--!strict
-- Ciclo de la partida: lobby, cuenta regresiva, ronda y resultados. También
-- hace aparecer a los jugadores donde corresponde a cada fase.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CombatConfig = require(ReplicatedStorage.Config.CombatConfig)
local RoundConfig = require(ReplicatedStorage.Config.RoundConfig)
local RoundRules = require(ReplicatedStorage.Shared.RoundRules)
local DataService = require(script.Parent.DataService)
local HealthService = require(script.Parent.HealthService)
local LoadoutService = require(script.Parent.LoadoutService)
local OutfitService = require(script.Parent.OutfitService)
local OwnerService = require(script.Parent.OwnerService)
local ProgressService = require(script.Parent.ProgressService)
local ScoreService = require(script.Parent.ScoreService)
local ShopService = require(script.Parent.ShopService)
local StatsService = require(script.Parent.StatsService)

-- Evita que dos jugadores aparezcan a la vez en el mismo punto.
local SPAWN_RESERVE_TIME = 3
local TICK = 0.1

type Session = {
	loadedZone: RoundRules.Zone?, -- dónde está su personaje, o nil si no tiene
	mustReload: boolean,
}

Players.CharacterAutoLoads = false

local roundState = ReplicatedStorage:WaitForChild("RoundState")
local roundEvent = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("RoundEvent")
local spawnFolders = {
	Lobby = workspace:WaitForChild("Lobby"):WaitForChild("Spawns"),
	Arena = workspace:WaitForChild("Arena"):WaitForChild("Spawns"),
}

-- Solo jugadores que ya terminaron de cargar.
local sessions: { [Player]: Session } = {}
local currentZone: RoundRules.Zone = "Lobby"
local reservedUntil: { [Instance]: number } = {}
local random = Random.new()

-- El punto cuyo rival más cercano está más lejos.
local function chooseSpawn(player: Player, zone: RoundRules.Zone): SpawnLocation
	local now = os.clock()
	local threats: { Vector3 } = {}
	for rival, session in sessions do
		local isThere = rival ~= player and session.loadedZone == zone
		local character = if isThere then HealthService.getLivingCharacter(rival) else nil
		if character then
			table.insert(threats, character:GetPivot().Position)
		end
	end
	for spawnPoint, untilTime in reservedUntil do
		if untilTime > now then
			table.insert(threats, (spawnPoint :: SpawnLocation).Position)
		end
	end

	local spawns = spawnFolders[zone]:GetChildren()
	random:Shuffle(spawns) -- desempata al azar
	local best, bestDistance = spawns[1], -1
	for _, spawnPoint in spawns do
		local nearest = math.huge
		for _, threat in threats do
			nearest = math.min(nearest, ((spawnPoint :: SpawnLocation).Position - threat).Magnitude)
		end
		if nearest > bestDistance then
			best, bestDistance = spawnPoint, nearest
		end
	end

	reservedUntil[best] = now + SPAWN_RESERVE_TIME
	return best :: SpawnLocation
end

-- Espera a que el personaje muera o haya que moverlo a otra zona.
local function watchCharacter(player: Player, session: Session, character: Model, humanoid: Humanoid)
	while player.Parent and not session.mustReload do
		-- Se consulta en vez de usar Died: caer al vacío puede borrar el
		-- personaje sin disparar ese evento.
		local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root or not character:IsDescendantOf(workspace) or root.Position.Y < RoundConfig.VoidHeight then
			HealthService.eliminate(player, true)
			return
		elseif humanoid.Health <= 0 or humanoid.Parent ~= character then
			-- Sin Humanoid no se podría dañarlo.
			HealthService.eliminate(player, false)
			return
		end
		task.wait(TICK)
	end
end

local function runPlayer(player: Player)
	while player.Parent and player.Presence ~= Enum.PlayerPresence.Connected do
		player:GetPropertyChangedSignal("Presence"):Wait()
	end
	if not player.Parent then
		return
	end
	local session: Session = { mustReload = false }
	sessions[player] = session

	while player.Parent do
		-- Quien llega a mitad de la ronda entra directo a la arena.
		local zone = currentZone
		ShopService.refresh(player)
		session.mustReload = false
		session.loadedZone = nil
		player:SetAttribute("Zone", zone)
		player.RespawnLocation = chooseSpawn(player, zone)
		local ok, err = pcall(function()
			player:LoadCharacterAsync()
		end)
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if ok and character and humanoid and player.Parent then
			HealthService.register(player, character, humanoid, zone == "Arena")
			OutfitService.equip(player, character)
			session.loadedZone = zone
			watchCharacter(player, session, character, humanoid)
		elseif player.Parent then
			warn(`No se pudo crear el personaje de {player.Name}: {err}`)
		end

		local respawnAt = os.clock() + CombatConfig.RespawnTime
		while player.Parent and not session.mustReload and os.clock() < respawnAt do
			task.wait(TICK)
		end
	end
end

local function countPlayers(): number
	local count = 0
	for _ in sessions do
		count += 1
	end
	return count
end

local function moveEveryone(zone: RoundRules.Zone)
	currentZone = zone
	for _, session in sessions do
		session.mustReload = true
	end
end

local function waitForCharacters()
	local deadline = os.clock() + RoundConfig.LoadTimeout
	while os.clock() < deadline do
		local areReady = true
		for _, session in sessions do
			if session.mustReload or session.loadedZone ~= currentZone then
				areReady = false
			end
		end
		if areReady then
			return
		end
		task.wait(TICK)
	end
end

-- Sin duración, la fase queda abierta y no muestra tiempo.
local function setPhase(phase: RoundRules.Phase, duration: number?)
	roundState:SetAttribute("EndsAt", if duration then workspace:GetServerTimeNow() + duration else 0)
	roundState:SetAttribute("Phase", phase)
end

local function runLobby()
	setPhase("Lobby")
	local startsAt: number? = nil
	while not startsAt or os.clock() < startsAt do
		if countPlayers() < RoundConfig.MinPlayers then
			if startsAt then
				startsAt = nil
				setPhase("Lobby")
			end
		elseif not startsAt then
			startsAt = os.clock() + RoundConfig.LobbyTime
			setPhase("Lobby", RoundConfig.LobbyTime)
		end
		task.wait(TICK)
	end
end

local function runCountdown()
	ScoreService.reset()
	setPhase("Countdown")
	moveEveryone("Arena")
	waitForCharacters()
	setPhase("Countdown", RoundConfig.CountdownTime)
	task.wait(RoundConfig.CountdownTime)
end

-- Termina por tiempo, por puntaje (ver onEliminated) o si queda un solo jugador.
local function runRound()
	setPhase("Round", RoundConfig.RoundTime)
	local endsAt = os.clock() + RoundConfig.RoundTime
	while RoundRules.getPhase() == "Round" and os.clock() < endsAt and countPlayers() >= RoundConfig.MinPlayers do
		task.wait(TICK)
	end
end

local function runResults()
	setPhase("Results", RoundConfig.ResultsTime)
	local standings = ScoreService.getStandings()
	roundEvent:FireAllClients("Results", standings)
	ProgressService.onRoundEnded(standings)
	StatsService.onRoundEnded()
	task.wait(RoundConfig.ResultsTime)
end

HealthService.onEliminated(function(elimination)
	if RoundRules.getPhase() ~= "Round" then
		return
	end
	if elimination.killer and elimination.creditSpellId then
		StatsService.record(elimination.killer, "Kills", elimination.creditSpellId)
	end
	local isDecided = ScoreService.record(elimination)
	ProgressService.onElimination(elimination)
	roundEvent:FireAllClients("Elimination", {
		victimId = elimination.victim.UserId,
		victimName = elimination.victim.DisplayName,
		killerId = if elimination.killer then elimination.killer.UserId else nil,
		killerName = if elimination.killer then elimination.killer.DisplayName else nil,
		spellId = elimination.spellId,
		fell = elimination.fell,
	})
	if isDecided then
		-- De inmediato, para que nadie más sume.
		setPhase("Results", RoundConfig.ResultsTime)
	end
end)

DataService.start()
ProgressService.start()
LoadoutService.start()
ShopService.start()
OwnerService.start()

Players.PlayerRemoving:Connect(function(player)
	sessions[player] = nil
end)
Players.PlayerAdded:Connect(runPlayer)
for _, player in Players:GetPlayers() do
	task.spawn(runPlayer, player)
end

while true do
	runLobby()
	runCountdown()
	runRound()
	runResults()
	moveEveryone("Lobby")
end
