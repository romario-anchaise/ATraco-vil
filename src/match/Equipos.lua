--!strict
-- Forma los equipos de una ronda. Función pura: no toca jugadores ni mapa.
local Equipos = {}

export type Equipo = { teamId: string, jugadores: { any } }

-- orden: inscritos por orden de llegada.
-- preformadas (opcional): grupos que quieren jugar juntos, p. ej. { { ana, luis } }. Solo cuentan si
-- todos sus miembros están en la cola y el grupo llena un equipo; si no, se tratan como individuales.
-- Devuelve los equipos completos y quienes se quedan esperando, en su orden original.
function Equipos.formar(orden: { any }, colores: { string }, porEquipo: number, maximo: number, preformadas: { { any } }?): ({ Equipo }, { any })
	local grupoDe: { [any]: { any } } = {}
	for _, grupo in preformadas or {} do
		local valido = #grupo == porEquipo
		for _, p in grupo do
			valido = valido and table.find(orden, p) ~= nil and grupoDe[p] == nil
		end
		if valido then
			for _, p in grupo do
				grupoDe[p] = grupo
			end
		end
	end
	local tope = math.min(#colores, math.floor(maximo / porEquipo))
	local equipos: { Equipo } = {}
	local asignado: { [any]: boolean } = {}
	local sueltos: { any } = {}
	local function cerrar(jugadores: { any })
		table.insert(equipos, { teamId = colores[#equipos + 1], jugadores = jugadores })
		for _, p in jugadores do
			asignado[p] = true
		end
	end
	for _, p in orden do
		if #equipos >= tope then
			break
		end
		if asignado[p] then
			continue
		end
		if grupoDe[p] then
			cerrar(table.clone(grupoDe[p]))
		else
			table.insert(sueltos, p)
			if #sueltos == porEquipo then
				cerrar(sueltos)
				sueltos = {}
			end
		end
	end
	local esperan: { any } = {}
	for _, p in orden do
		if not asignado[p] then
			table.insert(esperan, p)
		end
	end
	return equipos, esperan
end

return Equipos
