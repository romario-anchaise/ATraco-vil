--!strict
-- Cola de inscritos y ciclo de la partida: EsperaEnCampo -> CuentaAtras -> Preparacion (parejas de camino a su base) ->
-- Ronda -> EsperaEnCampo. Los inscritos esperan dentro de la arena: en el campo o, si hay ronda, en el mirador.
-- La cola sobrevive a la ronda y la arena sigue en pie mientras quede alguien en ella. Cada ronda tiene un id; lo que llegue con otro id se descarta.
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Partida"):WaitForChild("ConfigRonda"))
local CaminoABase = require(script.Parent.CaminoABase)
local Equipos = require(script.Parent.Equipos)
local Jaula = require(script.Parent.Jaula)
local MapLoader = require(script.Parent.MapLoader)
local MatchController = require(script.Parent.MatchController)
local Personaje = require(script.Parent.Personaje)
local Red = require(script.Parent.Red)

local MODO, MODO_PRUEBA = "AsaltoDeVil", "PruebaMapas"
local Cola = {}

export type Ronda = {
	id: string, activa: boolean,
	participantes: { [any]: string }, -- participante -> teamId
	equipos: { [string]: { any } },
	orden: { string }, -- equipos en orden de formación
	recursos: { [string]: any }, -- resultado de cada fase, para la tienda y el combate
	alActuar: ((any, string, number?) -> (boolean, any?))?,
	alSalir: ((any) -> ())?,
	almacen: any, martillo: any,
}

local cola: { any } = {}
local ronda: Ronda? = nil
local estado = "EsperaEnCampo"
local finCuenta = 0
local numero = 0
local pausaHasta = 0
local prueba: string? = nil -- fase de PruebaMapas que se jugará en la siguiente ronda (solo Studio)

-- Parejas que quieran jugar juntas. Lo rellenará el sistema de invitaciones.
Cola.preformadas = {} :: { { any } }

local function publicar()
	Red.publicar("Cola", estado)
	Red.publicar("Inscritos", #cola)
	Red.publicar("Minimo", Config.Cola.Minimo)
	Red.publicar("Maximo", Config.Cola.Maximo)
	Red.publicar("FinCuenta", if estado == "CuentaAtras" then finCuenta else nil)
end

function Cola.rondaActual(): Ronda?
	return ronda
end

function Cola.inscritos(): { any }
	return table.clone(cola)
end

function Cola.estado(): string
	return estado
end

local function enRonda(): boolean
	return estado == "Preparacion" or estado == "Ronda"
end

local function humanos(): number
	local n = 0
	for _, p in cola do
		n += if typeof(p) == "Instance" then 1 else 0
	end
	return n
end

-- Arena donde se espera: la de la primera fase del modo. Si ya está en pie, se reutiliza tal cual.
local function abrirCampo(): boolean
	local fase = (require(script.Parent.Modes[MODO]) :: any).Phases[1]
	local mapa = MatchController.getMap()
	if not MatchController.getPhase() or not mapa or mapa.mapId ~= fase.MapId then
		local ok, err = MatchController.preparar(MODO, fase.Id, {})
		mapa = MatchController.getMap()
		if not ok or not mapa then
			warn("[Cola] No se pudo abrir el campo: " .. err)
			return false
		end
	end
	local muestra = mapa.model:FindFirstChild("PreviewEggs")
	if muestra then
		muestra:ClearAllChildren() -- parecerían recursos que se pueden coger
	end
	return #mapa.markers.llegadas > 0
end

-- Entra en la arena y queda inscrito: en el campo si se espera, en el mirador si ya hay una ronda.
function Cola.inscribir(p: any): boolean
	if not p.Parent or not p.Character or p:GetAttribute("TeamId") then
		return false
	end
	if not enRonda() and not abrirCampo() then
		return false
	end
	local zona = if enRonda() then "miradores" else "llegadas"
	if #(MatchController.getMap().markers :: any)[zona] == 0 then
		return false
	end
	if not table.find(cola, p) then
		table.insert(cola, p)
	end
	p:SetAttribute("EnCola", true)
	publicar()
	task.spawn(MatchController.esperar, p, zona)
	return true
end

function Cola.cancelar(p: any): boolean
	local i = table.find(cola, p)
	if i then
		table.remove(cola, i)
		publicar()
	end
	p:SetAttribute("EnCola", nil)
	p:SetAttribute("SinPareja", nil)
	return i ~= nil
end

-- Vuelve al menú desde cualquier momento. Quienes esperan o juegan siguen igual.
function Cola.salir(p: any): boolean
	if not p:GetAttribute("EnCampo") then
		return false
	end
	Cola.cancelar(p)
	Cola.abandonar(p)
	MatchController.removePlayer(p)
	return true
end

-- Solicitud de un cliente durante la ronda. Se ignora si es de otra ronda o de quien no participa.
function Cola.actuar(p: any, rondaId: any, tipo: any, id: any): (boolean, any?)
	local r = ronda
	if r and r.activa and r.id == rondaId and r.participantes[p] and r.alActuar and type(tipo) == "string" then
		return r.alActuar(p, tipo, if type(id) == "number" then id else nil)
	end
	return false, nil
end

-- El participante deja la ronda; su compañero puede seguir. Sin jugadores, la ronda se cancela.
function Cola.abandonar(p: any)
	local r = ronda
	local teamId = r and r.participantes[p]
	if not r or not teamId then
		return
	end
	if r.alSalir then
		r.alSalir(p)
	end
	r.participantes[p] = nil
	local i = table.find(r.equipos[teamId], p)
	if i then
		table.remove(r.equipos[teamId], i)
	end
	for _, companero in r.equipos[teamId] or {} do
		Red.avisar(companero, "CompaneroSalio")
	end
	Personaje.restaurar(p)
	p:SetAttribute("RondaId", nil)
	p:SetAttribute("Companero", nil)
	for otro in r.participantes do
		if typeof(otro) == "Instance" then
			return
		end
	end
	r.activa = false
end

-- Herramienta de desarrollo: inscribe a estos participantes y juega ya una ronda en un mapa de PruebaMapas.
function Cola.probar(faseId: string, jugadores: { any }): boolean
	if not RunService:IsStudio() or enRonda() then
		return false
	end
	for i = #jugadores, 1, -1 do
		local p = jugadores[i]
		if not table.find(cola, p) then
			table.insert(cola, 1, p)
		end
	end
	prueba, estado, finCuenta = faseId, "CuentaAtras", workspace:GetServerTimeNow()
	publicar()
	return true
end

-- Herramienta de desarrollo: corta la ronda en curso y espera a que se limpie.
function Cola.terminar()
	if ronda then
		ronda.activa = false
	end
	while enRonda() do
		task.wait()
	end
end

local function enParalelo(lista: { any }, tarea: (any) -> ())
	local pendientes = #lista
	for _, p in lista do
		task.spawn(function()
			local ok, err = pcall(tarea, p)
			if not ok then
				warn("[Cola] " .. tostring(err))
			end
			pendientes -= 1
		end)
	end
	local tope = os.clock() + 12
	while pendientes > 0 and os.clock() < tope do
		task.wait()
	end
end

local function limpiarEstado()
	for nombre in Red.Estado:GetAttributes() do
		if nombre:find("^Guardados_") or nombre:find("^Deposito_") then
			Red.publicar(nombre, nil)
		end
	end
	for _, nombre in { "RondaId", "Fase", "InicioFase", "FinFase", "Equipos", "RecursoPlural", "Pista", "ProximoTipo", "ProximoEn", "ProximoPunto", "FrenesiEn", "IntroInicio", "IntroFin", "IntroCombinacion", "FinCamino" } do
		Red.publicar(nombre, nil)
	end
end

-- Da equipo a un participante. RondaId va el último: con él, el cliente abre la interfaz de la ronda.
local function asignar(r: Ronda, p: any, teamId: string)
	r.participantes[p] = teamId
	table.insert(r.equipos[teamId], p)
	MatchController.addPlayer(p, teamId, true)
	for _, uno in r.equipos[teamId] do
		for _, otro in r.equipos[teamId] do
			if uno ~= otro then
				uno:SetAttribute("Companero", otro.DisplayName)
			end
		end
	end
	p:SetAttribute("SinPareja", nil)
	p:SetAttribute("EnCola", nil)
	p:SetAttribute("RondaId", r.id)
end

-- Devuelve a un participante a la cola, por delante de los demás.
local function devolver(r: Ronda, p: any, zona: string, quieto: boolean)
	local teamId = r.participantes[p]
	r.participantes[p] = nil
	local i = table.find(r.equipos[teamId], p)
	if i then
		table.remove(r.equipos[teamId], i)
	end
	Personaje.restaurar(p)
	p:SetAttribute("RondaId", nil)
	p:SetAttribute("Companero", nil)
	p:SetAttribute("EnCola", true)
	table.insert(cola, 1, p)
	task.spawn(MatchController.esperar, p, zona, quieto)
end

-- Antes de empezar, cada pareja debe estar completa. Si alguien se fue, ocupa su sitio el primero que espera o se juntan dos
-- que quedaron solos; quien no encuentra pareja pasa a esperar. Devuelve false si no se llega al mínimo.
local function completar(r: Ronda, porEquipo: number): boolean
	local antes = #r.orden
	local solos: { string } = {}
	for i = #r.orden, 1, -1 do
		local teamId = r.orden[i]
		local lista = r.equipos[teamId]
		if #lista < porEquipo and #cola >= porEquipo - #lista then
			while #lista < porEquipo do
				local p = table.remove(cola, 1)
				asignar(r, p, teamId)
				task.spawn(MatchController.colocar, p)
			end
		elseif #lista == 0 then
			table.remove(r.orden, i)
			r.equipos[teamId] = nil
			Red.publicar("Deposito_" .. teamId, nil)
		elseif #lista < porEquipo then
			table.insert(solos, 1, teamId)
		end
	end
	while #solos >= 2 do
		local destino, origen = solos[1], solos[2]
		local p = r.equipos[origen][1]
		r.equipos[origen] = nil
		table.remove(r.orden, table.find(r.orden, origen) :: number)
		Red.publicar("Deposito_" .. origen, nil)
		Personaje.restaurar(p)
		asignar(r, p, destino)
		table.remove(solos, 2)
		table.remove(solos, 1)
	end
	if (#r.orden - #solos) * porEquipo < Config.Cola.Minimo then
		return false
	end
	for _, teamId in solos do
		local p = r.equipos[teamId][1]
		devolver(r, p, "miradores", false)
		p:SetAttribute("SinPareja", true)
		r.equipos[teamId] = nil
		table.remove(r.orden, table.find(r.orden, teamId) :: number)
		Red.publicar("Deposito_" .. teamId, nil)
	end
	if #r.orden ~= antes then
		Red.publicar("Equipos", table.concat(r.orden, ","))
	end
	publicar()
	return true
end

local function jugar()
	local modoId = if prueba then MODO_PRUEBA else MODO
	local modo: any = require(script.Parent.Modes[modoId])
	local fases: { any } = {}
	for _, fase in modo.Phases do
		if not prueba or fase.Id == prueba then
			table.insert(fases, fase)
		end
	end
	local conCamino = prueba == nil -- la ronda de desarrollo empieza directamente en las bases
	prueba = nil
	local equipos, esperan = Equipos.formar(cola, modo.Teams, modo.PlayersPerTeam, Config.Cola.Maximo, Cola.preformadas)
	if #equipos * modo.PlayersPerTeam < Config.Cola.Minimo then
		estado = "EsperaEnCampo"
		return
	end
	local siguen: { [any]: boolean } = {}
	for _, e in equipos do
		for _, p in e.jugadores do
			siguen[p] = true
		end
	end
	local ok, err = MatchController.preparar(modoId, fases[1].Id, siguen)
	if not ok then
		warn("[Cola] No se pudo iniciar la ronda: " .. err)
		estado, pausaHasta = "EsperaEnCampo", os.clock() + 5
		return
	end
	local mapa = MatchController.getMap()

	numero += 1
	local r: Ronda = {
		id = `{numero}-{HttpService:GenerateGUID(false):sub(1, 8)}`, activa = true,
		participantes = {}, equipos = {}, orden = {}, recursos = {}, alActuar = nil, alSalir = nil, almacen = nil, martillo = nil,
	}
	ronda, cola, estado = r, esperan, if conCamino then "Preparacion" else "Ronda"
	for _, p in esperan do
		task.spawn(MatchController.esperar, p, "miradores")
		-- Conservan su sitio al principio de la cola.
		p:SetAttribute("SinPareja", #equipos * modo.PlayersPerTeam < Config.Cola.Maximo or nil)
	end
	for _, e in equipos do
		r.equipos[e.teamId] = {}
		table.insert(r.orden, e.teamId)
	end
	Red.publicar("RondaId", r.id)
	Red.publicar("Equipos", table.concat(r.orden, ","))
	if conCamino then
		CaminoABase.abrir(r, mapa)
	end
	publicar()
	local fuera: { any } = {} -- a quién hay que llevar ya a la arena
	for _, e in equipos do
		for _, p in e.jugadores do
			if not conCamino or not p:GetAttribute("EnArena") then
				table.insert(fuera, p)
			end
			asignar(r, p, e.teamId)
		end
	end
	local cerrar: (() -> ())? = nil
	local empezo = true

	local bien, fallo = xpcall(function()
		enParalelo(fuera, MatchController.colocar)
		if conCamino then
			empezo = CaminoABase.ejecutar(r, mapa, function(): boolean
				return completar(r, modo.PlayersPerTeam)
			end)
			if not empezo then
				return
			end
			estado = "Ronda"
			publicar()
		end
		for i, fase in fases do
			-- La primera fase sin mapa o sin reglas marca hasta dónde llega el modo hoy.
			local reglas = if fase.Reglas then script.Parent.Fases:FindFirstChild(fase.Reglas) else nil
			if not r.activa or not fase.MapId or not reglas then
				break
			end
			if i > 1 then
				assert(MatchController.startPhase(modoId, fase.Id))
			end
			local modulo: any = require(reglas)
			local suyo, alCerrar = MapLoader.sesion(MatchController.getMap())
			cerrar = alCerrar
			r.recursos[fase.Id] = modulo.ejecutar(r, suyo, fase)
			alCerrar()
		end
	end, debug.traceback)
	if not bien then
		warn("[Cola] La ronda terminó por un error: " .. tostring(fallo))
	end

	-- Cierre. Si no llegó a empezar, los participantes siguen en el campo, los primeros de la cola. Si se jugó, vuelven al menú
	-- con el personaje como estaba. La arena solo se retira si no queda nadie (paso).
	r.activa, r.alActuar, r.alSalir = false, nil, nil
	if cerrar then
		cerrar()
	end
	if not empezo then
		for i = #r.orden, 1, -1 do
			local lista = r.equipos[r.orden[i]]
			for j = #lista, 1, -1 do
				devolver(r, lista[j], "llegadas", true)
			end
		end
	end
	local quedan: { any } = {}
	for p in r.participantes do
		table.insert(quedan, p)
	end
	enParalelo(quedan, function(p)
		Personaje.restaurar(p)
		p:SetAttribute("RondaId", nil)
		p:SetAttribute("Companero", nil)
		MatchController.removePlayer(p)
		if typeof(p) ~= "Instance" then
			p:Destroy()
		end
	end)
	limpiarEstado()
	-- La ronda siguiente empieza con el centro vacío. Quienes jugaron ya salieron; se despeja antes de guardar al animal.
	local enPie = MatchController.getMap()
	if enPie then
		Jaula.cerrar(enPie, MatchController.colocar)
	end
	ronda, estado = nil, "EsperaEnCampo"
	-- Quienes esperaban apartados salen al campo.
	if #cola > 0 and abrirCampo() then
		for _, p in cola do
			if MatchController.zona(p) ~= "llegadas" then
				task.spawn(MatchController.esperar, p, "llegadas")
			end
		end
	end
end

local function paso()
	if estado == "EsperaEnCampo" and MatchController.getPhase() and humanos() == 0 then
		for _, bot in table.clone(cola) do -- participantes simulados sin nadie más esperando
			Cola.cancelar(bot)
			MatchController.removePlayer(bot)
			bot:Destroy()
		end
		if MatchController.vacia() then
			MatchController.endPhase()
		end
	end
	if estado == "EsperaEnCampo" and #cola >= Config.Cola.Minimo and os.clock() >= pausaHasta then
		estado, finCuenta = "CuentaAtras", workspace:GetServerTimeNow() + Config.segundos(Config.Cola.CuentaAtras)
		publicar()
	elseif estado == "CuentaAtras" then
		if #cola < Config.Cola.Minimo then
			estado = "EsperaEnCampo"
			publicar()
		elseif workspace:GetServerTimeNow() >= finCuenta then
			jugar()
			publicar()
		end
	end
end

function Cola.iniciar()
	publicar()
	Players.PlayerRemoving:Connect(function(p)
		Cola.cancelar(p)
		Cola.abandonar(p)
	end)
	task.spawn(function()
		while true do
			paso()
			task.wait(0.1)
		end
	end)
end

return Cola
