--!strict
-- Mueve los adornos: gira los que tienen la etiqueta "Spin" y mece a los muñecos
-- de práctica cuando pierden vida. Es solo apariencia, en la pantalla de cada uno;
-- los bloques que reciben los hechizos no se mueven.

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local SPIN_TAG = "Spin" -- la velocidad va en el atributo SpinSpeed, en radianes por segundo
local WOBBLE_TIME = 1.2
local WOBBLE_ANGLE = math.rad(24)
local WOBBLE_SPEED = 13
local WOBBLE_DECAY = 3.5

type Wobble = { home: CFrame, startedAt: number }

local spinHomes: { [PVInstance]: CFrame } = {}
local wobbles: { [PVInstance]: Wobble } = {}

local DecorController = {}

local function addSpin(piece: Instance)
	if piece:IsA("PVInstance") then
		spinHomes[piece] = piece:GetPivot()
	end
end

local function watchDummy(dummy: Instance)
	local figure = dummy:WaitForChild("Figure", 10)
	local fill = dummy:FindFirstChild("HealthFill", true)
	if not (figure and figure:IsA("PVInstance") and fill and fill:IsA("Frame")) then
		return
	end
	local home = figure:GetPivot()
	local last = fill.Size.X.Scale
	fill:GetPropertyChangedSignal("Size"):Connect(function()
		local current = fill.Size.X.Scale
		if current < last then
			wobbles[figure] = { home = home, startedAt = os.clock() }
		end
		last = current
	end)
end

local function update()
	local now = os.clock()
	for piece, home in spinHomes do
		local speed = (piece:GetAttribute("SpinSpeed") :: number?) or 0
		piece:PivotTo(home * CFrame.Angles(0, now * speed % (2 * math.pi), 0))
	end
	for figure, wobble in wobbles do
		local elapsed = now - wobble.startedAt
		if elapsed >= WOBBLE_TIME then
			figure:PivotTo(wobble.home)
			wobbles[figure] = nil
		else
			-- Primero se va hacia atrás, apoyado en su base.
			local angle = WOBBLE_ANGLE * math.exp(-WOBBLE_DECAY * elapsed) * math.sin(WOBBLE_SPEED * elapsed)
			figure:PivotTo(wobble.home * CFrame.Angles(angle, 0, 0))
		end
	end
end

function DecorController.start()
	for _, piece in CollectionService:GetTagged(SPIN_TAG) do
		addSpin(piece)
	end
	CollectionService:GetInstanceAddedSignal(SPIN_TAG):Connect(addSpin)
	CollectionService:GetInstanceRemovedSignal(SPIN_TAG):Connect(function(piece)
		spinHomes[piece :: any] = nil
	end)
	for _, dummy in workspace:WaitForChild("Lobby"):WaitForChild("Dummies"):GetChildren() do
		task.spawn(watchDummy, dummy)
	end
	RunService.PreRender:Connect(update)
end

return DecorController
