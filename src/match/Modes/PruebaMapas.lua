--!strict
-- Modo del selector de desarrollo: una ronda de recolección en un solo mapa. JUGAR no lo usa.
-- Requiere: reglas que el Config del mapa debe admitir. Tiempos: si falta, se usan los de la granja.
local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("Partida"):WaitForChild("ConfigRonda"))

return {
	ModeId = "PruebaMapas",
	Teams = { "Red", "Yellow", "Blue", "Green" },
	PlayersPerTeam = 2,
	Phases = {
		{ Id = "Granja", MapId = "ArenaGranja", Reglas = "Recoleccion", Requiere = { "Recoleccion", "Martillo", "OcultarContadores", "Frenesi" } },
		{ Id = "Volcan", MapId = "ArenaVolcan", Reglas = "Recoleccion", Requiere = { "Recoleccion", "Martillo" }, Tiempos = Config.TiemposVolcan },
		{ Id = "Pradera", MapId = "ArenaPradera", Reglas = "Recoleccion", Requiere = { "Recoleccion", "Martillo", "OcultarContadores", "Frenesi" } },
	} :: { any },
}
