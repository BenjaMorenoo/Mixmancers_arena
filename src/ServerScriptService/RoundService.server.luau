--!strict
-- Etapa 1: apariciones y reapariciones. El lobby, el tiempo y los resultados
-- llegan en la etapa 3.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CombatConfig = require(ReplicatedStorage.Config.CombatConfig)
local HealthService = require(script.Parent.HealthService)

-- Evita que dos jugadores aparezcan a la vez en el mismo punto.
local SPAWN_RESERVE_TIME = 3

Players.CharacterAutoLoads = false

local spawnFolder = workspace:WaitForChild("Arena"):WaitForChild("Spawns")
local reservedUntil: { [Instance]: number } = {}
local random = Random.new()

-- El punto cuyo rival más cercano está más lejos.
local function chooseSpawn(player: Player): SpawnLocation
	local now = os.clock()
	local threats: { Vector3 } = {}
	for _, rival in Players:GetPlayers() do
		local character = if rival ~= player then HealthService.getLivingCharacter(rival) else nil
		if character then
			table.insert(threats, character:GetPivot().Position)
		end
	end
	for spawnPoint, untilTime in reservedUntil do
		if untilTime > now then
			table.insert(threats, (spawnPoint :: SpawnLocation).Position)
		end
	end

	local spawns = spawnFolder:GetChildren()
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

local function isAlive(character: Model, humanoid: Humanoid): boolean
	return humanoid.Health > 0
		and character:IsDescendantOf(workspace)
		and character:FindFirstChild("HumanoidRootPart") ~= nil
end

local function runPlayer(player: Player)
	while player.Parent and player.Presence ~= Enum.PlayerPresence.Connected do
		player:GetPropertyChangedSignal("Presence"):Wait()
	end

	while player.Parent do
		player.RespawnLocation = chooseSpawn(player)
		local ok, err = pcall(function()
			player:LoadCharacterAsync()
		end)
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if ok and character and humanoid then
			HealthService.register(player, character, humanoid)
			-- Se consulta en vez de usar Died: caer al vacío puede borrar el
			-- personaje sin disparar ese evento.
			while player.Parent and isAlive(character, humanoid) do
				task.wait(0.1)
			end
		elseif player.Parent then
			warn(`No se pudo crear el personaje de {player.Name}: {err}`)
		end
		task.wait(CombatConfig.RespawnTime)
	end
end

Players.PlayerAdded:Connect(runPlayer)
for _, player in Players:GetPlayers() do
	task.spawn(runPlayer, player)
end
