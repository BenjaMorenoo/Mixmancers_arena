--!strict
-- Cuánto se siente cada cosa: sacudidas, cámara, números y avisos. Es solo
-- apariencia; nada de aquí cambia daño, recargas ni movimiento.

return {
	-- La cámara solo rueda, se acerca y cambia su campo de visión: el centro de la
	-- pantalla nunca se corre, así que una sacudida no desvía la puntería.
	Camera = {
		MaxRoll = 3.5, -- grados, con la sacudida al máximo
		MaxPush = 0.6, -- studs hacia adelante, con la sacudida al máximo
		ShakeSpeed = 16, -- cambios por segundo
		ShakeDecay = 2.2, -- lo que baja por segundo; la sacudida va de 0 a 1
		StrafeRoll = 0.7, -- grados al caminar de lado
		FovReturn = 9, -- qué tan rápido vuelve el campo de visión
		MaxFov = 12, -- grados que puede cambiar
	},

	-- Shake va de 0 a 1. Fov son grados: positivo abre la vista, negativo la cierra.
	Cast = { Shake = 0.2, Fov = 1.2 },
	Blink = { Shake = 0.1, Fov = 9 },
	Leap = { Shake = 0.2, Fov = 7 },
	Hurt = { Shake = 0.3, ShakePerDamage = 0.015 },
	ShieldSaved = { Shake = 0.45, Fov = -2 },
	Kill = { Shake = 0.45, Fov = -4 },
	Death = { Shake = 0.8, Fov = -5 },
	RoundStart = { Shake = 0, Fov = 6 },
	-- Lo que pasa cerca sacude menos cuanto más lejos está.
	NearImpact = { Shake = 0.45, Distance = 14 },
	Combo = { Shake = 0.6, Distance = 40 },
	WallBreak = { Shake = 0.5, Distance = 25 },

	-- Caídas, en studs por segundo. Un salto normal llega al piso a unos 50.
	Landing = { DustSpeed = 30, ShakeSpeed = 70, MaxSpeed = 140, MaxShake = 0.4 },

	Numbers = { Time = 0.75, Rise = 2.5, Max = 10 },
	Flash = { Time = 0.16, Max = 4 },
	Flinch = { Angle = 16, Time = 0.3 }, -- grados que se dobla quien recibe un golpe

	-- Eliminaciones seguidas en este tiempo suenan cada vez más agudas.
	StreakTime = 8,
	-- Bajo esta fracción de vida, el borde de la pantalla late en rojo.
	LowHealth = 0.3,
	-- Solo suena el aviso de los hechizos con esta recarga o más.
	ReadySoundCooldown = 4,
	-- Últimos segundos de la ronda que se marcan en el reloj.
	FinalSeconds = 10,
}
