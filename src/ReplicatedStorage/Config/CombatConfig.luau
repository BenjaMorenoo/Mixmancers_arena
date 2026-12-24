--!strict
-- Reglas de combate, cámara y ayuda de apuntado.

return {
	MaxHealth = 100,
	RegenPerSecond = 5,
	RegenDelay = 6,

	RespawnTime = 3,
	SpawnProtection = 2,

	-- Daño mínimo a la víctima, en esa misma vida, para contar una asistencia.
	AssistDamage = 30,
	-- Una caída cuenta para el último rival que hizo daño en este tiempo.
	FallCreditTime = 5,

	-- Igual para todos, sin importar el avatar.
	HitboxSize = Vector3.new(4, 6, 4),
	-- Altura desde los pies de donde sale el hechizo.
	CastHeight = 4,

	-- Hechizo inicial de cada acción, en el orden en que se muestran. Cada una
	-- acepta solo hechizos de su categoría.
	Loadout = {
		{ Action = "PrimaryAttack", DisplayName = "Ataque principal", Category = "Attack", SpellId = "Fireball" },
		{ Action = "SecondaryAttack", DisplayName = "Ataque secundario", Category = "Attack", SpellId = "IceLance" },
		{ Action = "Defense", DisplayName = "Defensa", Category = "Defense", SpellId = "ArcaneShield" },
		{ Action = "Mobility", DisplayName = "Movilidad", Category = "Mobility", SpellId = "Blink" },
	},

	-- Solicitudes de hechizo que el servidor atiende por jugador.
	MaxRequestsPerSecond = 10,
	-- Margen de recarga para compensar variaciones de red.
	CooldownTolerance = 0.1,
	-- Studs extra que admiten el destello y el muro: por la latencia, el servidor
	-- ve al jugador algo más atrás de donde está.
	BlinkTolerance = 4,

	-- Movimientos imposibles, que MovementService corrige. En studs y segundos. Si
	-- corrige a alguien que juega limpio, subir las reservas.
	Movement = {
		SpeedTolerance = 1.25, -- veces la velocidad normal
		TravelReserve = 32, -- cubre 1,6 s de atraso de la red
		ClimbSpeed = 20,
		ClimbReserve = 30,
		MaxAirTime = 3, -- en el aire sin bajar
		ExtraTime = 2, -- cuánto se espera el efecto de un hechizo que mueve
	},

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
