--!strict
-- Lo que se siente al acertar, recibir un golpe, vencer, caer y aterrizar:
-- números, destellos sobre el rival, sacudidas, sonidos y vibración. El servidor
-- ya decidió el resultado; aquí solo se muestra.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ComboConfig = require(ReplicatedStorage:WaitForChild("Config"):WaitForChild("ComboConfig"))
local FeelConfig = require(ReplicatedStorage.Config:WaitForChild("FeelConfig"))
local SpellConfig = require(ReplicatedStorage.Config:WaitForChild("SpellConfig"))
local SpellMath = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("SpellMath"))
local CameraFeel = require(script.Parent:WaitForChild("CameraFeel"))
local ComboEffects = require(script.Parent:WaitForChild("ComboEffects"))
local EffectsController = require(script.Parent:WaitForChild("EffectsController"))
local Haptics = require(script.Parent:WaitForChild("Haptics"))
local Options = require(script.Parent:WaitForChild("Options"))
local PoseController = require(script.Parent:WaitForChild("PoseController"))
local SoundController = require(script.Parent:WaitForChild("SoundController"))

local GOLD = Color3.fromRGB(255, 205, 80)
local WHITE = Color3.new(1, 1, 1)
local DUST = Color3.fromRGB(200, 190, 175)
local STREAK_PITCH = 1.12
local MAX_STREAK = 5

type FloatingText = {
	place: Attachment,
	board: BillboardGui,
	label: TextLabel,
	stroke: UIStroke,
	scale: UIScale,
	age: number,
}
type Flash = { highlight: Highlight, age: number }

local localPlayer = Players.LocalPlayer
local anchor: Part
local texts: { FloatingText } = {}
local freeTexts: { FloatingText } = {}
local flashes: { Flash } = {}
local freeFlashes: { Flash } = {}
local random = Random.new()
local streak = 0
local lastKillAt = -math.huge

local HitFeedback = {}

local function getCharacter(userId: number?): Model?
	local player = if userId then Players:GetPlayerByUserId(userId) else nil
	return if player then player.Character else nil
end

----------------------------------------------------------------------
-- Números y destellos
----------------------------------------------------------------------

local function createText(): FloatingText
	local place = Instance.new("Attachment")
	place.Name = "FloatingText"
	place.Parent = anchor
	local board = Instance.new("BillboardGui")
	board.Adornee = place
	board.AlwaysOnTop = true
	board.LightInfluence = 0
	board.Size = UDim2.fromOffset(200, 60)
	board.Parent = place
	local label = Instance.new("TextLabel")
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, 0.5)
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.Parent = board
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(25, 22, 35)
	stroke.Thickness = 2
	stroke.Parent = label
	local scale = Instance.new("UIScale")
	scale.Parent = label
	return { place = place, board = board, label = label, stroke = stroke, scale = scale, age = 0 }
end

local function releaseText(index: number)
	local item = table.remove(texts, index) :: FloatingText
	item.board.Enabled = false
	table.insert(freeTexts, item)
end

local function showText(position: Vector3, text: string, color: Color3, size: number)
	-- Un rival dentro del vapor no se delata con un número encima.
	if ComboEffects.isBlocked(workspace.CurrentCamera.CFrame.Position, position) then
		return
	end
	if #texts >= FeelConfig.Numbers.Max then
		releaseText(1)
	end
	local item = table.remove(freeTexts) or createText()
	item.age = 0
	item.place.WorldPosition = position + Vector3.new(random:NextNumber(-0.8, 0.8), 1.5, random:NextNumber(-0.8, 0.8))
	item.label.Text = text
	item.label.TextColor3 = color
	item.label.TextSize = size
	item.board.Enabled = true
	table.insert(texts, item)
end

local function updateTexts(dt: number)
	local config = FeelConfig.Numbers
	for index = #texts, 1, -1 do
		local item = texts[index]
		item.age += dt
		local progress = item.age / config.Time
		if progress >= 1 then
			releaseText(index)
			continue
		end
		-- Salta grande, se asienta, sube y al final se borra.
		item.scale.Scale = 1 + 0.7 * (1 - math.min(1, progress * 5)) ^ 2
		item.board.StudsOffsetWorldSpace = Vector3.new(0, config.Rise * (1 - (1 - progress) ^ 2), 0)
		local transparency = math.clamp(progress * 3 - 2, 0, 1)
		item.label.TextTransparency = transparency
		item.stroke.Transparency = transparency
	end
end

-- El rival se ilumina un instante. No se ve a través de muros ni del vapor.
local function flash(character: Model)
	if Options.values.ReduceFlashes or #flashes >= FeelConfig.Flash.Max then
		return
	end
	local item = table.remove(freeFlashes)
	if not item then
		local highlight = Instance.new("Highlight")
		highlight.DepthMode = Enum.HighlightDepthMode.Occluded
		highlight.FillColor = WHITE
		highlight.OutlineTransparency = 1
		highlight.Parent = anchor
		item = { highlight = highlight, age = 0 }
	end
	local shown = item :: Flash
	shown.age = 0
	shown.highlight.FillTransparency = 0.25
	shown.highlight.Adornee = character
	shown.highlight.Enabled = true
	table.insert(flashes, shown)
end

local function updateFlashes(dt: number)
	for index = #flashes, 1, -1 do
		local item = flashes[index]
		item.age += dt
		local progress = item.age / FeelConfig.Flash.Time
		if progress >= 1 then
			item.highlight.Enabled = false
			item.highlight.Adornee = nil
			table.remove(flashes, index)
			table.insert(freeFlashes, item)
		else
			item.highlight.FillTransparency = 0.25 + 0.75 * progress
		end
	end
end

----------------------------------------------------------------------
-- Golpes y eliminaciones
----------------------------------------------------------------------

local function onImpact(data: any)
	local isMine = data.casterId == localPlayer.UserId
	local isMe = data.victimId == localPlayer.UserId
	local damage: number = data.damage
	local victim = getCharacter(data.victimId)

	if victim and damage > 0 then
		local caster = getCharacter(data.casterId)
		local from = if caster then caster:GetPivot().Position else data.position
		PoseController.flinch(victim, victim:GetPivot().Position - from)
	end

	if isMe then
		if data.blocked then
			CameraFeel.add(FeelConfig.ShieldSaved)
			Haptics.play("Hit")
		elseif damage > 0 then
			local hurt = FeelConfig.Hurt
			CameraFeel.add({ Shake = hurt.Shake + hurt.ShakePerDamage * damage })
			SoundController.playLocal("Hurt", random:NextNumber(0.92, 1.08))
			Haptics.play("Hurt")
		end
	elseif isMine then
		if data.blocked then
			showText(data.position, "Bloqueado", GOLD, 20)
		elseif damage > 0 then
			-- Más daño suena más grave y se escribe más grande.
			showText(data.position, tostring(math.max(1, math.round(damage))), SpellConfig[data.spellId].Color, 22 + damage * 0.6)
			SoundController.playLocal("Hit", 1.25 - damage * 0.015)
			Haptics.play("Hit")
			if victim then
				flash(victim)
			end
		end
	else
		CameraFeel.addAt(FeelConfig.NearImpact, data.position)
	end
end

local function onElimination(data: any)
	local victim = getCharacter(data.victimId)
	local center = if victim and not data.fell then SpellMath.getHitboxCenter(victim) else nil
	if center then
		local spell = data.spellId and SpellConfig[data.spellId]
		EffectsController.splash(center, if spell then spell.Color else WHITE, { Sparks = 18, Mist = 8 })
	end

	if data.victimId == localPlayer.UserId then
		CameraFeel.add(FeelConfig.Death)
		SoundController.playLocal("Death")
		Haptics.play("Kill")
	elseif data.killerId == localPlayer.UserId then
		local now = os.clock()
		streak = if now - lastKillAt <= FeelConfig.StreakTime then math.min(streak + 1, MAX_STREAK) else 0
		lastKillAt = now
		CameraFeel.add(FeelConfig.Kill)
		SoundController.playLocal("Kill", STREAK_PITCH ^ streak)
		Haptics.play("Kill")
	end
end

local function onResults(standings: { any })
	for _, standing in standings do
		if standing.place ~= 1 or standing.kills <= 0 then
			continue
		end
		if standing.userId == localPlayer.UserId then
			SoundController.playLocal("Victory")
		end
		-- Chispas doradas sobre quien ganó.
		task.spawn(function()
			for _ = 1, 4 do
				local character = getCharacter(standing.userId)
				local center = character and SpellMath.getHitboxCenter(character)
				if center then
					EffectsController.splash(center + Vector3.new(0, 4, 0), GOLD, { Sparks = 24 }, 1)
				end
				task.wait(0.7)
			end
		end)
	end
end

----------------------------------------------------------------------
-- Aterrizajes propios
----------------------------------------------------------------------

local function watchLandings(character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10)
	local root = character:WaitForChild("HumanoidRootPart", 10)
	if not (humanoid and humanoid:IsA("Humanoid") and root and root:IsA("BasePart")) then
		return
	end
	-- Al tocar el piso la velocidad ya es cero: se recuerda la mayor de la caída.
	local fallSpeed = 0
	local connection: RBXScriptConnection
	connection = RunService.PostSimulation:Connect(function()
		if not character:IsDescendantOf(workspace) then
			connection:Disconnect()
			return
		end
		if humanoid.FloorMaterial == Enum.Material.Air then
			fallSpeed = math.max(fallSpeed, -root.AssemblyLinearVelocity.Y)
			return
		elseif fallSpeed == 0 then
			return
		end
		local config = FeelConfig.Landing
		local speed = math.min(fallSpeed, config.MaxSpeed)
		fallSpeed = 0
		local feet = SpellMath.getFeet(character)
		if speed < config.DustSpeed or not feet or humanoid.Health <= 0 then
			return
		end
		EffectsController.splash(feet + Vector3.new(0, 0.4, 0), DUST, { Mist = math.ceil(speed / 20) }, 0)
		if speed > config.ShakeSpeed then
			local force = (speed - config.ShakeSpeed) / (config.MaxSpeed - config.ShakeSpeed)
			CameraFeel.add({ Shake = config.MaxShake * (0.5 + force / 2), Fov = -2 * force })
			Haptics.play("Hurt")
		end
	end)
end

function HitFeedback.start()
	anchor = Instance.new("Part")
	anchor.Name = "HitFeedback"
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.one
	anchor.Parent = workspace

	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	remotes:WaitForChild("SpellEffect").OnClientEvent:Connect(function(kind: string, data: any)
		if kind == "Impact" then
			onImpact(data)
		elseif kind == "Blink" and data.casterId == localPlayer.UserId then
			CameraFeel.add(FeelConfig.Blink)
			Haptics.play("Tap")
		elseif kind == "Leap" and data.casterId == localPlayer.UserId then
			CameraFeel.add(FeelConfig.Leap)
			Haptics.play("Tap")
		elseif kind == "WallEnd" and data.isBroken then
			CameraFeel.addAt(FeelConfig.WallBreak, data.cframe.Position)
		elseif kind == "Combo" then
			CameraFeel.addAt(FeelConfig.Combo, data.position)
			if data.casterId == localPlayer.UserId then
				-- Antes de que la nube crezca y lo tape.
				local combo = ComboConfig.Combos[data.comboId]
				showText(data.position + Vector3.new(0, 3, 0), `¡{combo.DisplayName}!`, combo.Color, 34)
				Haptics.play("Kill")
			end
		end
	end)
	remotes:WaitForChild("RoundEvent").OnClientEvent:Connect(function(kind: string, data: any)
		if kind == "Elimination" then
			onElimination(data)
		elseif kind == "Results" then
			onResults(data)
		end
	end)

	localPlayer.CharacterAdded:Connect(watchLandings)
	if localPlayer.Character then
		task.spawn(watchLandings, localPlayer.Character)
	end
	RunService.RenderStepped:Connect(function(dt)
		updateTexts(dt)
		updateFlashes(dt)
	end)
end

return HitFeedback
