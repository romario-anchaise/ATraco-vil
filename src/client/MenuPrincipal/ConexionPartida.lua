--!strict
-- PUNTO DE CONEXIÓN DE LA PARTIDA.
-- JUGAR lleva a la arena, donde se espera a los demás. El menú lo cierra StarterPlayerScripts.PartidaCliente cuando el
-- servidor confirma la entrada (atributo EnCampo); el aviso de espera es PartidaCliente.EsperaCampo.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ConexionPartida = {}

local partida = ReplicatedStorage:WaitForChild("Partida")
local jugador = game:GetService("Players").LocalPlayer

local function pedir(accion: string): boolean
	local cola = partida:WaitForChild("Cola", 10)
	if not cola or not cola:IsA("RemoteFunction") then
		warn("[ConexionPartida] No existe ReplicatedStorage.Partida.Cola")
		return false
	end
	return cola:InvokeServer(accion) == true
end

function ConexionPartida.entrar(): boolean
	return pedir("Entrar") or jugador:GetAttribute("EnCampo") == true
end

return ConexionPartida
