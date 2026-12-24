--!strict
-- Reglas de combate, cámara y ayuda de apuntado.

return {
	MaxHealth = 100,
	RegenPerSecond = 5,
	RegenDelay = 6,

	RespawnTime = 3,
	SpawnProtection = 2,

	-- Igual para todos, sin importar el avatar.
	HitboxSize = Vector3.new(4, 6, 4),
	-- Altura desde los pies de donde sale el hechizo.
	CastHeight = 4,

	-- Solicitudes de hechizo que el servidor atiende por jugador.
	MaxRequestsPerSecond = 10,
	-- Margen de recarga para compensar variaciones de red.
	CooldownTolerance = 0.1,

	Camera = {
		Height = 5, -- sobre los pies
		ShoulderOffset = Vector3.new(2.25, 0.5, 9), -- derecha, arriba, atrás
		MaxPitch = 75, -- grados
		MouseSensitivity = 0.0035, -- radianes por píxel
		TouchSensitivity = 0.007, -- radianes por píxel
		GamepadSensitivity = 3, -- radianes por segundo
	},

	-- Solo en celular.
	AimAssist = {
		MaxAngle = 6, -- grados entre la mira y el rival
		Strength = 3, -- fracción del error que corrige por segundo
	},
}
