--!strict
-- Reglas y tiempos de la recolección: Intro (solo al empezar la partida) -> Preparacion -> Normal -> Oculto -> Frenesi -> Resultado.
-- Los tiempos salen de la fase y el recurso, de la ficha del mapa. Ocultar y Frenesi son opcionales.
-- Contrato de una fase: ejecutar(ronda, mapa, fase) cede el hilo hasta terminar y devuelve los recursos por equipo,
-- o nil si la ronda se canceló. Mientras dura, atiende ronda.alActuar y ronda.alSalir.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Partida"):WaitForChild("ConfigRonda"))
local Partida = script.Parent.Parent
local Intro = require(Partida.Intro)
local Jaula = require(Partida.Jaula)
local Recursos = require(Partida.Recursos)
local Martillo = require(Partida.Martillo)
local Movimiento = require(Partida.Movimiento)
local Personaje = require(Partida.Personaje)
local Red = require(Partida.Red)

local Recoleccion = {}

-- Los depósitos sin equipo quedan tapados con tablas. Se retiran con el mapa.
local function cerrarDeposito(mapa: any, deposito: BasePart)
	for i, giro in { 0, 24, -24 } do
		local tabla = Instance.new("Part")
		tabla.Name = "DepositoCerrado"
		tabla.Anchored, tabla.CanTouch = true, false
		tabla.Material = if i == 1 then Enum.Material.WoodPlanks else Enum.Material.Wood
		tabla.Color = if i == 1 then Color3.fromRGB(84, 58, 40) else Color3.fromRGB(120, 84, 56)
		tabla.Size = if i == 1 then Vector3.new(10, 0.3, 5) else Vector3.new(10, 0.3, 1)
		tabla.CFrame = deposito.CFrame * CFrame.new(0, if i == 1 then 0.8 else 1.05, 0) * CFrame.Angles(0, math.rad(giro), 0)
		tabla.Parent = mapa.runtime
	end
end

function Recoleccion.ejecutar(ronda: any, mapa: any, fase: any): { [string]: Recursos.Conteo }?
	local T = fase.Tiempos or Config.Tiempos
	local generacion = mapa.config.Generacion
	local participantes: { [any]: string } = ronda.participantes
	local almacen = Recursos.nuevo(ronda.id, mapa)
	local abierta, factor, ocultos = false, 0, false
	local ultima: { [any]: number } = {}
	local martillo: any

	local function refrescar(p: any)
		if participantes[p] then
			Movimiento.poner(p, "Fase", factor)
			Movimiento.poner(p, "Aturdido", if martillo.inmovil(p) then 0 else nil)
			Movimiento.aplicar(p)
		end
	end
	local function refrescarTodos()
		for p in participantes do
			refrescar(p)
		end
	end
	local function publicarConteos()
		for teamId in ronda.equipos do
			Red.publicar("Guardados_" .. teamId, if ocultos then nil else almacen:conteo(teamId).total)
		end
	end
	local function soltar(p: any): boolean
		local hecho = almacen:soltar(p)
		Martillo.mostrar(p.Character, true)
		return hecho
	end
	martillo = Martillo.nuevo({
		mapa = mapa, participantes = participantes, refrescar = refrescar, avisar = Red.avisar, soltar = soltar,
		cargando = function(p: any): boolean
			return almacen:carga(p) ~= nil
		end,
		abierta = function(): boolean
			return abierta and ronda.activa
		end,
	})

	-- Personajes: preparación inicial, muerte y reaparición.
	local function vigilar(p: any)
		local teamId = participantes[p]
		local personaje: Model? = p.Character
		local humanoide = personaje and personaje:FindFirstChildOfClass("Humanoid")
		if not teamId or not humanoide then
			return
		end
		Personaje.preparar(p, teamId)
		refrescar(p)
		mapa.track(humanoide.Died:Connect(function()
			soltar(p)
		end))
	end
	for p in participantes do
		vigilar(p)
		if typeof(p) == "Instance" then
			mapa.track(p.CharacterRemoving:Connect(function()
				soltar(p)
			end))
			mapa.track(p.CharacterAdded:Connect(function(personaje: Model)
				personaje:WaitForChild("Humanoid", 5)
				personaje:WaitForChild("RightHand", 5)
				if p.Character == personaje then
					vigilar(p)
				end
			end))
		end
	end

	-- Solicitudes de los clientes. EntradaPartida ya comprobó ronda y participante.
	ronda.alActuar = function(p: any, tipo: string, id: number?): (boolean, any?)
		local ahora = os.clock()
		if not abierta or not ronda.activa or ahora - (ultima[p] or 0) < 0.08 then
			return false, nil
		end
		ultima[p] = ahora
		local personaje: Model? = p.Character
		local humanoide = personaje and personaje:FindFirstChildOfClass("Humanoid")
		local raiz = personaje and personaje:FindFirstChild("HumanoidRootPart")
		if not humanoide or humanoide.Health <= 0 or not raiz or not raiz:IsA("BasePart") or martillo.inmovil(p) then
			return false, nil
		end
		local teamId = participantes[p]
		if tipo == "Golpear" then
			return martillo.golpear(p), nil
		elseif tipo ~= "Interactuar" then
			return false, nil
		end
		if almacen:carga(p) then
			local ok, clase, clave = almacen:entregar(p, teamId, raiz)
			if ok and clave then
				Martillo.mostrar(personaje, true)
				publicarConteos()
				local aviso = { nombre = clase, tipo = clave, monedas = mapa.config.Recurso.Tipos[clave].Valor }
				for _, companero in ronda.equipos[teamId] do
					-- Con los contadores ocultos solo se entera quien entrega.
					if companero == p or not ocultos then
						Red.avisar(companero, "Entregado", aviso)
					end
				end
			end
			return ok, clase
		end
		if type(id) ~= "number" then
			return false, nil
		end
		local ok, robado = almacen:recoger(p, teamId, raiz, id)
		if ok then
			Martillo.mostrar(personaje, false)
			if robado then
				publicarConteos()
				for _, rival in ronda.equipos[robado] do
					Red.avisar(rival, "NosRoban", teamId)
				end
			end
		end
		return ok, robado
	end
	ronda.alSalir = function(p: any)
		soltar(p)
		martillo.olvidar(p)
		ultima[p] = nil
	end
	ronda.almacen, ronda.martillo = almacen, martillo -- consulta para pruebas y fases siguientes

	-- Mapa: fuera la muestra decorativa y cerrados los depósitos sin equipo.
	local muestra = mapa.model:FindFirstChild("PreviewEggs")
	if muestra then
		muestra:ClearAllChildren()
	end
	for teamId, marcas in mapa.markers.teams do
		if ronda.equipos[teamId] then
			Red.publicar("Deposito_" .. teamId, marcas.deposit.Position)
		else
			cerrarDeposito(mapa, marcas.deposit)
		end
	end

	local function hasta(limite: number, cadaPaso: (() -> ())?): boolean
		while ronda.activa and workspace:GetServerTimeNow() < limite do
			if cadaPaso then
				cadaPaso()
			end
			RunService.Heartbeat:Wait()
		end
		return ronda.activa
	end
	local function anunciar(nombre: string)
		Red.publicar("Fase", nombre)
	end

	-- La introducción solo retrasa el comienzo: el reloj y los recursos cuentan desde inicio, igual para todos.
	-- Si la presentación falla, el animal aparece en su sitio, se avisa y la ronda sigue.
	local programada, finIntro = pcall(Intro.abrir, ronda, mapa)
	if not programada then
		warn("[Recoleccion] La ronda empieza sin presentación: " .. tostring(finIntro))
		finIntro = nil
		Red.publicar("IntroInicio", nil)
		Red.publicar("IntroFin", nil)
		Jaula.directa(mapa)
		for p in participantes do
			Red.avisar(p, "SinEntrada")
		end
	end
	local inicio = (finIntro or workspace:GetServerTimeNow()) + Config.segundos(T.Preparacion)
	Red.publicar("InicioFase", inicio)
	Red.publicar("FinFase", inicio + Config.segundos(T.Final))
	Red.publicar("RecursoPlural", mapa.config.Recurso.Plural)
	Red.publicar("Pista", mapa.config.Recurso.Pista)
	Red.publicar("FrenesiEn", if T.Frenesi then inicio + Config.segundos(T.Frenesi) else nil)
	publicarConteos()
	if finIntro then
		anunciar("Intro")
		if not hasta(finIntro) then
			return nil
		end
	end
	anunciar("Preparacion")

	-- Anuncia el próximo recurso, su hora y su sitio para que el animal se prepare. Un tipo con Anticipo nunca sale sin ese aviso:
	-- si el sitio se libera tarde, espera lo que falte.
	local siguiente, revision = inicio, inicio
	local previsto: string?, previstoEn, sitio: BasePart? = nil, 0, nil
	local function prever()
		local ahora = workspace:GetServerTimeNow()
		local tipo: string?, marcador: BasePart? = almacen:previsto()
		if tipo then
			local anticipo = mapa.config.Recurso.Tipos[tipo].Anticipo
			if anticipo and (previsto ~= tipo or previstoEn ~= siguiente) then
				siguiente = math.max(siguiente, ahora + Config.segundos(anticipo))
			end
			if siguiente >= inicio + Config.segundos(T.Final) then
				tipo = nil
			end
		end
		marcador = if tipo then marcador else nil
		if marcador ~= sitio then
			sitio = marcador
			Red.publicar("ProximoPunto", if marcador then marcador.Position else nil)
		end
		if tipo ~= previsto or (tipo and previstoEn ~= siguiente) then
			previsto, previstoEn = tipo, siguiente
			Red.publicar("ProximoTipo", tipo)
			Red.publicar("ProximoEn", if tipo then siguiente else nil)
		end
	end
	-- Durante el 3, 2, 1 no se anuncia nada: el primer gesto y el primer recurso llegan con la ronda empezada.
	if not hasta(inicio) then
		return nil
	end

	abierta, factor = true, 1
	refrescarTodos()
	anunciar("Normal")
	local function producir()
		local ahora = workspace:GetServerTimeNow()
		prever()
		if ahora >= siguiente then
			siguiente = ahora + Config.segundos(generacion.Intervalo)
			almacen:generar()
		end
		if ahora >= revision then
			revision = ahora + 0.1
			almacen:revisar()
		end
	end
	if T.Ocultar then
		if not hasta(inicio + Config.segundos(T.Ocultar), producir) then
			return nil
		end
		ocultos = true
		publicarConteos()
		anunciar("Oculto")
	end
	if T.Frenesi then
		if not hasta(inicio + Config.segundos(T.Frenesi), producir) then
			return nil
		end
		ocultos, factor = false, Config.VelocidadFrenesi
		publicarConteos()
		refrescarTodos()
		anunciar("Frenesi")
	end
	if not hasta(inicio + Config.segundos(T.Final), producir) then
		return nil
	end

	-- Cierre: a partir de aquí no se acepta ninguna acción y cuenta solo lo guardado.
	abierta, factor = false, 1
	refrescarTodos()
	Red.publicar("ProximoTipo", nil)
	Red.publicar("ProximoEn", nil)
	Red.publicar("ProximoPunto", nil)
	Red.publicar("FrenesiEn", nil)
	local recursos: { [string]: Recursos.Conteo } = {}
	local mejor, ganadores = -1, {} :: { string }
	local filas = {}
	for _, teamId in ronda.orden do
		local c = almacen:conteo(teamId)
		recursos[teamId] = c
		table.insert(filas, {
			equipo = teamId, total = c.total, tipos = c.tipos, monedas = c.valor,
		})
		if c.total > mejor then
			mejor, ganadores = c.total, { teamId }
		elseif c.total == mejor then
			table.insert(ganadores, teamId)
		end
	end
	ocultos = false
	publicarConteos()
	anunciar("Resultado")
	for p in participantes do
		Red.avisar(p, "Resultado", { plural = mapa.config.Recurso.Plural, filas = filas, ganadores = ganadores, segundos = Config.segundos(T.Resultado) })
	end
	hasta(workspace:GetServerTimeNow() + Config.segundos(T.Resultado))
	return recursos
end

return Recoleccion
