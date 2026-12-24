--!strict
-- Lee los cuatro hechizos, calcula hacia dónde van y pide lanzarlos al servidor.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CombatConfig = require(ReplicatedStorage:WaitForChild("Config"):WaitForChild("CombatConfig"))
local FeelConfig = require(ReplicatedStorage.Config:WaitForChild("FeelConfig"))
local SpellConfig = require(ReplicatedStorage:WaitForChild("Config"):WaitForChild("SpellConfig"))
local Loadout = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Loadout"))
local RoundRules = require(ReplicatedStorage.Shared:WaitForChild("RoundRules"))
local SpellMath = require(ReplicatedStorage.Shared:WaitForChild("SpellMath"))
local CameraFeel = require(script.Parent:WaitForChild("CameraFeel"))
local EffectsController = require(script.Parent:WaitForChild("EffectsController"))
local Haptics = require(script.Parent:WaitForChild("Haptics"))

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
local pressCallbacks: { (string, boolean) -> () } = {}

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

-- Hacia donde camina el personaje; si está quieto, hacia donde mira la cámara.
local function getBlinkTarget(character: Model, range: number): Vector3?
	local feet = SpellMath.getFeet(character)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not feet or not humanoid then
		return nil
	end
	local direction = humanoid.MoveDirection
	if direction.Magnitude < 0.1 then
		direction = workspace.CurrentCamera.CFrame.LookVector * Vector3.new(1, 0, 1)
	end
	return feet + direction.Unit * range
end

-- El piso bajo la mira o, si está más lejos que el alcance, el punto más lejano.
local function getWallTarget(origin: Vector3, range: number): Vector3
	local cameraCFrame = workspace.CurrentCamera.CFrame
	local look = cameraCFrame.LookVector
	local start = cameraCFrame.Position + look * math.max(0, (origin - cameraCFrame.Position):Dot(look))
	local hit = workspace:Raycast(start, look * range, arenaParams)
	if hit and hit.Normal.Y > 0.5 then
		return hit.Position
	end
	return origin + (look * Vector3.new(1, 0, 1)).Unit * range
end

local function request(spellId: string, target: Vector3)
	lastCastId += 1
	castSpell:FireServer(spellId, lastCastId, target)
end

local function notifyPress(action: string, isAccepted: boolean)
	for _, callback in pressCallbacks do
		callback(action, isAccepted)
	end
end

local function cast(action: string, spellId: string)
	local spell = SpellConfig[spellId]
	local character = getLivingCharacter()
	local now = os.clock()
	if not character or GuiService.MenuIsOpen then
		return
	end
	if now < (readyAt[spellId] or 0) or not RoundRules.canCast(localPlayer) then
		notifyPress(action, false)
		return
	end
	readyAt[spellId] = now + spell.Cooldown
	notifyPress(action, true)

	if spell.Kind == "Shield" then
		EffectsController.shield(localPlayer.UserId, character, spellId)
		request(spellId, Vector3.zero)
		return
	elseif spell.Kind == "Blink" then
		-- Solo el servidor mueve al personaje: comprueba muros y distancia.
		local target = getBlinkTarget(character, spell.Range)
		if target then
			request(spellId, target)
		end
		return
	elseif spell.Kind == "Wall" then
		local origin = SpellMath.getCastOrigin(character)
		if origin then
			request(spellId, getWallTarget(origin, spell.Range))
		end
		return
	elseif spell.Kind == "Leap" then
		request(spellId, Vector3.zero)
		return
	end

	EffectsController.charge(character, spellId)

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
	request(spellId, aimPoint)
	EffectsController.launch(localPlayer.UserId, lastCastId, spellId, origin, (aimPoint - origin).Unit)
	CameraFeel.add(FeelConfig.Cast)
	Haptics.play("Tap")
end

-- Avisa cada vez que se pide un hechizo y si se pudo lanzar.
function InputController.onPressed(callback: (string, boolean) -> ())
	table.insert(pressCallbacks, callback)
end

-- Segundos que faltan para poder lanzar de nuevo.
function InputController.getCooldown(spellId: string): number
	return math.max(0, (readyAt[spellId] or 0) - os.clock())
end

function InputController.start()
	arenaParams = SpellMath.getArenaParams()

	local context = ReplicatedStorage:WaitForChild("Inputs"):WaitForChild("CombatContext")
	for _, slot in CombatConfig.Loadout do
		context:WaitForChild(slot.Action).Pressed:Connect(function()
			cast(slot.Action, Loadout.get(localPlayer, slot.Action))
		end)
	end

	-- El servidor hace lo mismo: cada fase empieza sin recargas pendientes.
	RoundRules.onPhaseChanged(function()
		table.clear(readyAt)
	end)

	spellEffect.OnClientEvent:Connect(function(kind: string, data: any)
		if kind == "Rejected" then
			if SpellConfig[data.spellId].Kind == "Shield" then
				EffectsController.cancelShield(localPlayer.UserId)
			else
				EffectsController.cancel(localPlayer.UserId, data.castId)
			end
			readyAt[data.spellId] = os.clock() + data.remaining
		end
	end)
end

return InputController
