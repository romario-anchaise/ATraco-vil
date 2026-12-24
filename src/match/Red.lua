--!strict
-- Canales de la partida en ReplicatedStorage.Partida.
--   Cola (RemoteFunction): "Entrar" (a la arena, inscrito) | "Salir" (al menú, desde cualquier momento).
--   Accion (RemoteEvent, cliente -> servidor): rondaId, tipo, idHuevo.
--   Evento (RemoteEvent, servidor -> cliente): tipo, datos.
--   Estado (Configuration): atributos públicos de la cola y la ronda. Lo oculto se borra, no se disimula.
local carpeta = game:GetService("ReplicatedStorage"):WaitForChild("Partida")

local function crear(clase: string, nombre: string): any
	local o = Instance.new(clase)
	o.Name = nombre
	o.Parent = carpeta
	return o
end

local Red = {
	Estado = crear("Configuration", "Estado") :: Configuration,
	Accion = crear("RemoteEvent", "Accion") :: RemoteEvent,
	Evento = crear("RemoteEvent", "Evento") :: RemoteEvent,
	Cola = crear("RemoteFunction", "Cola") :: RemoteFunction,
}

function Red.publicar(clave: string, valor: any)
	Red.Estado:SetAttribute(clave, valor)
end

-- Los participantes simulados de DevBots no son instancias: no reciben mensajes.
function Red.avisar(jugador: any, tipo: string, datos: any?)
	if typeof(jugador) == "Instance" and jugador.Parent then
		Red.Evento:FireClient(jugador :: Player, tipo, datos)
	end
end

return Red
