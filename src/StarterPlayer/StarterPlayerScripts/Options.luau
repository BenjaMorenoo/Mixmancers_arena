--!strict
-- Opciones del jugador: partículas, destellos, sacudida y sensibilidad. El servidor
-- guarda las que cambia y las devuelve como atributos Option_<nombre>.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

export type Values = {
	Particles: number, -- fracción de partículas que se dibuja
	ReduceFlashes: boolean,
	Shake: number, -- fuerza de la sacudida de cámara; con 0 tampoco vibra
	Sensitivity: number, -- multiplica la de cada control
}

local localPlayer = Players.LocalPlayer
local setOption = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("SetOption")
local isTouch = UserInputService.PreferredInput == Enum.PreferredInput.Touch

local Options = {
	-- En celular se empieza con menos partículas.
	values = {
		Particles = if isTouch then 0.5 else 1,
		ReduceFlashes = false,
		Shake = 1,
		Sensitivity = 1,
	} :: Values,
}

local callbacks: { () -> () } = {}

local function apply(name: string, value: any)
	(Options.values :: any)[name] = value
	for _, callback in callbacks do
		callback()
	end
end

function Options.set(name: string, value: any)
	apply(name, value)
	setOption:FireServer(name, value)
end

function Options.onChanged(callback: () -> ())
	table.insert(callbacks, callback)
end

for name in Options.values :: any do
	local attribute = `Option_{name}`
	local function applySaved()
		local value = localPlayer:GetAttribute(attribute)
		if value ~= nil then
			apply(name, value)
		end
	end
	localPlayer:GetAttributeChangedSignal(attribute):Connect(applySaved)
	applySaved()
end

return Options
