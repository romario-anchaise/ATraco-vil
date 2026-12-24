--!strict
-- Pone en marcha la cola y conecta las solicitudes de los clientes. El cliente nunca elige equipo ni resultado.
local Cola = require(script.Parent.Cola)
local Red = require(script.Parent.Red)

local ocupados: { [Player]: boolean } = {} -- una solicitud a la vez por jugador
Red.Cola.OnServerInvoke = function(player: Player, accion: any): boolean
	if ocupados[player] then
		return false
	end
	ocupados[player] = true
	local ok, hecho = pcall(function(): boolean
		if accion == "Entrar" then
			return not player:GetAttribute("EnCampo") and Cola.inscribir(player)
		elseif accion == "Salir" then
			return Cola.salir(player)
		end
		return false
	end)
	ocupados[player] = nil
	if not ok then
		warn("[EntradaPartida] " .. tostring(hecho))
	end
	return ok and hecho
end
Red.Accion.OnServerEvent:Connect(function(player: Player, rondaId: any, tipo: any, id: any)
	Cola.actuar(player, rondaId, tipo, id)
end)
Cola.iniciar()
