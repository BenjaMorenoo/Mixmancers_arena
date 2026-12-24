--!strict
-- Reproduce los sonidos de SoundConfig, en un punto del mundo o solo para este
-- jugador. Cada uno tiene unas pocas voces que se reutilizan; si faltan, se corta
-- la más antigua.

local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SoundConfig = require(ReplicatedStorage:WaitForChild("Config"):WaitForChild("SoundConfig"))

local MAX_VOICES = 4
-- Volumen según la distancia en studs.
local ATTENUATION = { [0] = 1, [15] = 1, [50] = 0.45, [100] = 0.12, [160] = 0 }

type Voice = { place: Attachment, player: AudioPlayer, startedAt: number }

local random = Random.new()
local holder: Part
local voices: { [string]: { Voice } } = {}

local SoundController = {}

local function createVoice(name: string): Voice
	local config = SoundConfig[name]
	local place = Instance.new("Attachment")
	place.Name = name
	local player = Instance.new("AudioPlayer")
	player.Asset = `rbxassetid://{config.Options[config.Choice]}`
	player.Parent = place
	local output: Instance
	if config.Local then
		output = Instance.new("AudioDeviceOutput")
	else
		local emitter = Instance.new("AudioEmitter")
		emitter:SetDistanceAttenuation(ATTENUATION)
		output = emitter
	end
	output.Parent = place
	local wire = Instance.new("Wire")
	wire.SourceInstance = player
	wire.TargetInstance = output
	wire.Parent = place
	place.Parent = holder
	return { place = place, player = player, startedAt = 0 }
end

-- `pitch` y `volume` multiplican los valores de SoundConfig.
local function playVoice(name: string, position: Vector3?, pitch: number?, volume: number?)
	local config = SoundConfig[name]
	local pool = voices[name]
	if not pool then
		return -- la interfaz puede pedir uno antes de start
	end
	local chosen: Voice? = nil
	for _, voice in pool do
		if not voice.player.IsPlaying then
			chosen = voice
			break
		elseif not chosen or voice.startedAt < chosen.startedAt then
			chosen = voice
		end
	end
	if #pool < MAX_VOICES and (not chosen or chosen.player.IsPlaying) then
		chosen = createVoice(name)
		table.insert(pool, chosen :: Voice)
	end
	local voice = chosen :: Voice
	voice.startedAt = os.clock()
	if position then
		voice.place.WorldPosition = position
	end
	voice.player.PlaybackSpeed = config.PlaybackSpeed * (pitch or 1)
	voice.player.Volume = config.Volume * (volume or 1)
	voice.player.TimePosition = config.Start or 0
	voice.player:Play()
end

-- Cada vez suena apenas distinto, para que repetir un hechizo no canse.
function SoundController.play(name: string, position: Vector3, pitch: number?, volume: number?)
	playVoice(name, position, (pitch or 1) * random:NextNumber(0.95, 1.05), volume)
end

-- Para los sonidos con Local en SoundConfig.
function SoundController.playLocal(name: string, pitch: number?, volume: number?)
	playVoice(name, nil, pitch, volume)
end

function SoundController.start()
	holder = Instance.new("Part")
	holder.Name = "Sounds"
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.Transparency = 1
	holder.Size = Vector3.one
	holder.Parent = workspace
	local players = {}
	for name in SoundConfig do
		voices[name] = { createVoice(name) }
		table.insert(players, voices[name][1].player)
	end
	task.spawn(function()
		ContentProvider:PreloadAsync(players)
	end)
end

return SoundController
