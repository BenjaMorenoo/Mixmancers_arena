--!strict
-- Reproduce los sonidos de SoundConfig en un punto del mundo. Cada sonido tiene
-- unas pocas voces que se reutilizan; si faltan, se corta la más antigua.

local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SoundConfig = require(ReplicatedStorage:WaitForChild("Config"):WaitForChild("SoundConfig"))

local MAX_VOICES = 4
-- Volumen según la distancia en studs.
local ATTENUATION = { [0] = 1, [15] = 1, [50] = 0.45, [100] = 0.12, [160] = 0 }

type Voice = { place: Attachment, player: AudioPlayer, startedAt: number }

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
	local emitter = Instance.new("AudioEmitter")
	emitter:SetDistanceAttenuation(ATTENUATION)
	emitter.Parent = place
	local wire = Instance.new("Wire")
	wire.SourceInstance = player
	wire.TargetInstance = emitter
	wire.Parent = place
	place.Parent = holder
	return { place = place, player = player, startedAt = 0 }
end

-- `pitch` y `volume` multiplican los valores de SoundConfig.
function SoundController.play(name: string, position: Vector3, pitch: number?, volume: number?)
	local config = SoundConfig[name]
	local pool = voices[name]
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
	voice.place.WorldPosition = position
	voice.player.PlaybackSpeed = config.PlaybackSpeed * (pitch or 1)
	voice.player.Volume = config.Volume * (volume or 1)
	voice.player.TimePosition = 0
	voice.player:Play()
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
