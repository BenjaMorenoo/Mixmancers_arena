--!strict
-- Lee el ataque, calcula hacia dónde apunta la mira y pide lanzar al servidor.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SpellConfig = require(ReplicatedStorage:WaitForChild("Config"):WaitForChild("SpellConfig"))
local SpellMath = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("SpellMath"))
local EffectsController = require(script.Parent:WaitForChild("EffectsController"))

-- Un punto muy cercano haría girar el tiro si el servidor ve al personaje unos
-- studs más atrás, así que se aleja hasta esta distancia.
local MIN_AIM_DISTANCE = 10

local localPlayer = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local castSpell = remotes:WaitForChild("CastSpell")
local spellEffect = remotes:WaitForChild("SpellEffect")

local readyAt: { [string]: number } = {}
local lastCastId = 0
local arenaParams: RaycastParams

local InputController = {}

local function getLivingCharacter(): Model?
	local character = localPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return if humanoid and humanoid.Health > 0 then character else nil
end

-- La cámara está al hombro y el hechizo sale del cuerpo: se busca qué hay bajo
-- la mira y se apunta desde el cuerpo hacia ese punto.
local function getAimPoint(origin: Vector3, range: number): Vector3
	local cameraCFrame = workspace.CurrentCamera.CFrame
	local look = cameraCFrame.LookVector
	-- Se ignora lo que está entre la cámara y el personaje.
	local start = cameraCFrame.Position + look * math.max(0, (origin - cameraCFrame.Position):Dot(look))
	local displacement = look * range

	local fraction = 1
	local wall = workspace:Raycast(start, displacement, arenaParams)
	if wall then
		fraction = wall.Distance / range
	end
	for _, player in Players:GetPlayers() do
		local character = if player ~= localPlayer then player.Character else nil
		local center = character and SpellMath.getHitboxCenter(character)
		local hit = center and SpellMath.segmentHitbox(start, displacement, center)
		if hit then
			fraction = math.min(fraction, hit)
		end
	end

	local direction = start + displacement * fraction - origin
	-- Con un muro pegado al hombro el punto queda de lado; se usa la mira.
	if direction.Magnitude < 0.1 or direction.Unit:Dot(look) < 0.3 then
		return origin + look * range
	end
	return origin + direction.Unit * math.max(direction.Magnitude, MIN_AIM_DISTANCE)
end

local function cast(spellId: string)
	local spell = SpellConfig[spellId]
	local character = getLivingCharacter()
	local now = os.clock()
	if not character or GuiService.MenuIsOpen or now < (readyAt[spellId] or 0) then
		return
	end
	readyAt[spellId] = now + spell.Cooldown
	EffectsController.charge(character, spell)

	-- La solicitud sale al terminar el lanzamiento, con la mira de ese instante,
	-- para que moverse mientras se lanza no desvíe el tiro.
	task.wait(spell.CastTime)
	local origin = if getLivingCharacter() == character then SpellMath.getCastOrigin(character) else nil
	if not origin then
		return
	end
	-- Se envía el punto y no la dirección: por la latencia, el servidor ve al
	-- personaje algo atrás, y así el tiro llega igual a donde estaba la mira.
	local aimPoint = getAimPoint(origin, spell.Range)
	lastCastId += 1
	EffectsController.launch(localPlayer.UserId, lastCastId, spell, origin, (aimPoint - origin).Unit)
	castSpell:FireServer(spellId, aimPoint, lastCastId)
end

-- Segundos que faltan para poder lanzar de nuevo.
function InputController.getCooldown(spellId: string): number
	return math.max(0, (readyAt[spellId] or 0) - os.clock())
end

function InputController.start()
	arenaParams = SpellMath.getArenaParams()

	local context = ReplicatedStorage:WaitForChild("Inputs"):WaitForChild("CombatContext")
	context:WaitForChild("PrimaryAttack").Pressed:Connect(function()
		cast("Fireball")
	end)

	spellEffect.OnClientEvent:Connect(function(kind: string, data: any)
		if kind == "Rejected" then
			EffectsController.cancel(localPlayer.UserId, data.castId)
			readyAt[data.spellId] = os.clock() + data.remaining
		end
	end)
end

return InputController
