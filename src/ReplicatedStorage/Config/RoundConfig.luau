--!strict
-- Ciclo de la partida. Tiempos en segundos.

return {
	MinPlayers = 2,
	LobbyTime = 20,
	CountdownTime = 3,
	RoundTime = 240,
	ResultsTime = 10,

	KillsToWin = 15,

	-- Bajo esta altura, un personaje cayó al vacío.
	VoidHeight = -40,
	-- La cuenta regresiva espera a que todos aparezcan, pero no más que esto.
	LoadTimeout = 8,
}
