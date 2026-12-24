--!strict
-- Modo principal. Aquí van las reglas; el mapa solo aporta escenario y marcadores.
-- Cada fase usa su mapa (MapId) y su módulo de reglas (Reglas, en Partida.Fases). La ronda recorre las fases
-- en orden y termina en la primera que no tenga ambos: hoy, tras la recolección de la granja.
-- ArenaVolcan ya existe, pero JUGAR sigue terminando en la granja hasta que se revise: para activarla, copia aquí
-- la fase Volcan de Modes.PruebaMapas.
-- Los colores se reparten en el orden de Teams.
return {
	ModeId = "AsaltoDeVil",
	Teams = { "Red", "Yellow", "Blue", "Green" },
	PlayersPerTeam = 2,
	Phases = {
		{ Id = "Granja", MapId = "ArenaGranja" :: string?, Reglas = "Recoleccion" :: string?,
			Requiere = { "Recoleccion", "Martillo", "OcultarContadores", "Frenesi" } },
		{ Id = "Volcan", MapId = nil :: string?, Reglas = nil :: string? },
		{ Id = "Tienda", MapId = nil :: string?, Reglas = nil :: string? },
		{ Id = "CombateFinal", MapId = nil :: string?, Reglas = nil :: string? },
	},
}
