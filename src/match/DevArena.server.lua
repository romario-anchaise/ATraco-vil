--!strict
-- HERRAMIENTA DE DESARROLLO. Solo funciona en Studio: en el juego publicado no crea nada.
-- Para apagarla también en Studio, pon el atributo Activa de este script en false.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

if not RunService:IsStudio() or script:GetAttribute("Activa") == false then
	return
end

local Cola = require(script.Parent.Cola)
local DevBots = require(script.Parent.DevBots)
local MatchController = require(script.Parent.MatchController)

local remote = Instance.new("RemoteFunction")
remote.Name = "DevArena"
local MODO = "PruebaMapas"

-- Visita sin ronda: carga el mapa si no es el que ya está y sienta al jugador en un equipo.
local function visitar(player: Player, faseId: string): (boolean, string)
	Cola.cancelar(player)
	local actual = MatchController.getPhase()
	if not actual or actual.Id ~= faseId then
		local ok, err = MatchController.startPhase(MODO, faseId) -- recoloca a quien ya estuviera dentro
		if not ok then
			return false, err
		end
	end
	return MatchController.addPlayer(player)
end

remote.OnServerInvoke = function(player: Player, accion: any, mapa: any): (boolean, string)
	local personaje = player.Character
	if not personaje then
		return false, "Tu personaje aún no está listo"
	end
	if accion == "Bots" then
		-- Completa la cola hasta el mínimo con participantes simulados.
		if Cola.rondaActual() then
			return false, "Espera a que termine la ronda"
		end
		if not player:GetAttribute("EnCampo") and not Cola.inscribir(player) then
			return false, "No se pudo entrar al campo"
		end
		while #Cola.inscritos() < 4 do
			Cola.inscribir(DevBots.crear(personaje))
		end
		return true, ""
	elseif accion == "Ronda" then
		-- Ronda en el mapa que se visita, con todos los visitantes; faltan hasta cuatro, se añaden simulados.
		local fase = MatchController.getPhase()
		if Cola.rondaActual() or not fase then
			return false, "Entra antes en un mapa, sin ronda en curso"
		end
		local lista: { any } = {}
		for _, p in game:GetService("Players"):GetPlayers() do
			if p:GetAttribute("EnCampo") then
				table.insert(lista, p)
			end
		end
		while #lista < 4 or #lista % 2 == 1 do
			table.insert(lista, DevBots.crear(personaje))
		end
		return Cola.probar(fase.Id, lista), "No se pudo iniciar la ronda"
	elseif accion == "Entrar" and type(mapa) == "string" then
		if Cola.rondaActual() then
			Cola.terminar()
		end
		return visitar(player, mapa)
	elseif accion == "Salir" then
		return Cola.salir(player), "No estás en un mapa"
	elseif accion == "Recargar" and not Cola.rondaActual() then
		local fase = MatchController.getPhase()
		if fase then
			MatchController.endPhase()
			return MatchController.startPhase(MODO, fase.Id)
		end
	end
	return false, "Acción no disponible ahora"
end
remote.Parent = ReplicatedStorage:WaitForChild("Partida")


-- Gancho de pruebas (solo Studio): mueve a un participante y envía sus acciones por el mismo camino que un cliente.
-- Los participantes se nombran por su Name; un recurso, por su id.
local prueba = Instance.new("BindableFunction")
prueba.Name = "Prueba"
prueba.OnInvoke = function(orden: string, nombre: string?, a: any, b: any): any
	local r = Cola.rondaActual()
	local quien: any = nil
	for _, lista in { Cola.inscritos(), r and r.participantes or {} } :: { any } do
		for k, v in lista do
			local p = if type(k) == "number" then v else k
			if p.Name == nombre then
				quien = p
			end
		end
	end
	if orden == "Resumen" then
		local datos = { estado = Cola.estado(), cola = {}, equipos = {}, recursos = {}, conteos = {}, generados = 0 }
		for _, p in Cola.inscritos() do
			table.insert(datos.cola, p.Name .. ":" .. tostring(MatchController.zona(p)))
		end
		if r then
			for p, equipo in r.participantes do
				datos.equipos[p.Name] = equipo
			end
			if r.almacen then
				datos.generados = r.almacen.generados
				for id, h in r.almacen.lista do
					table.insert(datos.recursos, { id = id, tipo = h.tipo, estado = h.estado, equipo = h.equipo, portador = h.portador and h.portador.Name, pos = r.almacen:posicion(h), hueco = h.hueco })
				end
				for _, equipo in r.orden do
					datos.conteos[equipo] = r.almacen:conteo(equipo)
				end
			end
		end
		return datos
	elseif orden == "Bots" then -- a: cuántos añadir a la cola
		local jugador = game:GetService("Players"):GetPlayers()[1]
		for _ = 1, a do
			Cola.inscribir(DevBots.crear(jugador.Character :: Model))
		end
	elseif orden == "Mover" and quien then
		quien.Character:PivotTo(a)
	elseif orden == "Actuar" and quien and r then
		local ok, extra = Cola.actuar(quien, b or r.id, a.tipo, a.id)
		return ok, if type(extra) == "table" then extra.Name elseif typeof(extra) == "Instance" then extra.Name else extra
	elseif orden == "Abandonar" and quien then
		Cola.abandonar(quien)
		MatchController.removePlayer(quien)
		if typeof(quien) ~= "Instance" then
			quien:Destroy()
		end
	elseif orden == "Cancelar" and quien then
		Cola.cancelar(quien)
		MatchController.removePlayer(quien)
		if typeof(quien) ~= "Instance" then
			quien:Destroy()
		end
	end
	return nil
end
prueba.Parent = script
