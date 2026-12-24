--!strict
-- Opciones del jugador: partículas, destellos y sensibilidad. Duran la visita;
-- guardarlas llega con el guardado de datos.

local UserInputService = game:GetService("UserInputService")

export type Values = {
	Particles: number, -- fracción de partículas que se dibuja
	ReduceFlashes: boolean,
	Sensitivity: number, -- multiplica la de cada control
}

local isTouch = UserInputService.PreferredInput == Enum.PreferredInput.Touch

local Options = {
	-- En celular se empieza con menos partículas.
	values = {
		Particles = if isTouch then 0.5 else 1,
		ReduceFlashes = false,
		Sensitivity = 1,
	} :: Values,
}

local callbacks: { () -> () } = {}

function Options.set(name: string, value: any)
	(Options.values :: any)[name] = value
	for _, callback in callbacks do
		callback()
	end
end

function Options.onChanged(callback: () -> ())
	table.insert(callbacks, callback)
end

return Options
