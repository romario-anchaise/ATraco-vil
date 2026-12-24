--!strict
-- Introducción de la partida, solo visual: la pareja camina, un gesto cada uno, el animal llega desde bajo tierra y vuelta
-- a la cámara normal mientras corre el 3, 2, 1. Al animal y su jaula los mueve AmbienteArena; aquí solo se filma.
-- Sigue la hora que publica el servidor (IntroInicio, IntroFin): quien entra tarde se incorpora por donde vaya, y omitirla no adelanta el comienzo.
-- Los avatares son copias locales; los personajes de la pareja se ocultan solo en este cliente mientras dura.
-- Los puntos salen de los marcadores Intro* de cada base; aquí no hay coordenadas.
local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Partida"):WaitForChild("ConfigRonda"))
local Entrada = require(script.Parent:WaitForChild("Entrada")) :: any
local IntroAvatar = require(script.Parent:WaitForChild("IntroAvatar")) :: any
local Ritmo = require(script.Parent:WaitForChild("Ritmo")) :: any
local jugador = Players.LocalPlayer
local menu = script.Parent.Parent:WaitForChild("MenuPrincipal")

local Intro = {}

local PASO = "IntroPartida"
local T = Config.Intro
local J = Config.Jaula
local PARADOS = T.Caminata -- segundo en que la pareja se detiene
local PAREJA = PARADOS + T.Gestos -- segundo en que empieza la llegada del animal, si el mapa la tiene
local VUELTA = 1.1 -- segundos de regreso a la cámara normal, dentro de la cuenta atrás
local ANTES = 0.35 -- la caminata empieza un poco antes del corte, para que no se vea arrancar
local SACUDE = 0.55 -- grados de vibración de la cámara, como mucho; ninguna con movimiento reducido
local MINIMO = 1.5 -- con menos tiempo por delante no merece la pena empezarla
local FUENTE = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Bold)
-- Gesto de cada lugar de la pareja. saludo: además se miran y asienten. El servidor elige y alterna.
local COMBINACIONES = {
	{ gestos = { "adorno", "martillo" }, saludo = false },
	{ gestos = { "martillo", "adorno" }, saludo = false },
	{ gestos = { "adorno", "martillo" }, saludo = true },
}

local function crear(clase: string, props: { [string]: any }, padre: Instance?): any
	local o = Instance.new(clase)
	for k, v in props do
		(o :: any)[k] = v
	end
	o.Parent = padre
	return o
end

-- Marcadores de la base del equipo. nil si el mapa todavía no ha llegado a este cliente.
local function buscarMarcadores(teamId: string): any?
	local activo = workspace:FindFirstChild("ActiveMap")
	local m: any = { paradas = {}, entradas = {} }
	for _, d in (if activo then activo:GetDescendants() else {}) do
		local tipo = d:GetAttribute("MarkerType")
		if tipo == "JaulaCamara" and d:IsA("BasePart") then
			m.JaulaCamara = d.CFrame -- la misma para todos los equipos
		elseif tipo == "ElevadorCentro" and d:IsA("BasePart") then
			m.Centro, m.AltoAnimal = d.Position, d:GetAttribute("AltoAnimal") or 20
		end
		if type(tipo) == "string" and tipo:sub(1, 5) == "Intro" and d:IsA("BasePart") and d.Parent and d.Parent:GetAttribute("TeamId") == teamId then
			if tipo == "IntroParada" then
				m.paradas[d:GetAttribute("Index")] = d.CFrame
			elseif tipo == "IntroEntrada" then
				m.entradas[d:GetAttribute("Index")] = d.CFrame
			else
				m[tipo] = d.CFrame
			end
		end
	end
	if m.paradas[1] and m.paradas[2] and m.entradas[1] and m.entradas[2] and m.IntroCamaraGeneral and m.IntroCamaraCaminata and m.IntroCamaraGestos then
		return m
	end
	return nil
end

local function buscarCompanero(teamId: string): Model?
	for _, o in CollectionService:GetTagged("PersonajeRonda") do
		if o:IsA("Model") and o ~= jugador.Character and o:GetAttribute("Equipo") == teamId and o:IsDescendantOf(workspace) and o:FindFirstChild("HumanoidRootPart") and o:FindFirstChild("Head") then
			return o
		end
	end
	return nil
end

-- Recorrido de la caminata: ritmo constante y frenada suave. Devuelve avance y velocidad, relativos al total.
local function andar(u: number): (number, number)
	local a = 0.78
	local v = 1 / (a + (1 - a) / 2)
	if u <= 0 then
		return 0, 0
	elseif u >= 1 then
		return 1, 0
	elseif u <= a then
		return v * u, v
	end
	local r = u - a
	return v * a + v * (r - r * r / (2 * (1 - a))), v * (1 - r / (1 - a))
end

-- Oculta un personaje en este cliente. Hay que repasarlo en cada fotograma: la cámara del jugador también lo cambia.
local function ocultador(personaje: Model): any
	local piezas: { any }, apagados: { [any]: boolean } = {}, {}
	local humanoide = personaje:FindFirstChildOfClass("Humanoid")
	local nombre = if humanoide then humanoide.DisplayDistanceType else nil
	local vida = if humanoide then humanoide.HealthDisplayType else nil
	local repaso = 0
	local self = {}
	function self.paso(dt: number)
		repaso -= dt
		if repaso <= 0 then
			repaso = 0.25
			table.clear(piezas)
			for _, d in personaje:GetDescendants() do
				if d:IsA("BasePart") or d:IsA("Decal") then
					table.insert(piezas, d)
				elseif d:IsA("ParticleEmitter") or d:IsA("Trail") or d:IsA("Beam") or d:IsA("Light") or d:IsA("Highlight") or d:IsA("BillboardGui") or d:IsA("Fire") or d:IsA("Smoke") or d:IsA("Sparkles") then
					if (d :: any).Enabled then
						apagados[d] = true;
						(d :: any).Enabled = false
					end
				end
			end
		end
		for _, p in piezas do
			p.LocalTransparencyModifier = 1
		end
		if humanoide then
			humanoide.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
			humanoide.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		end
	end
	function self.restaurar()
		for _, p in piezas do
			p.LocalTransparencyModifier = 0
		end
		for d in apagados do
			d.Enabled = true
		end
		if humanoide and nombre and vida then
			humanoide.DisplayDistanceType, humanoide.HealthDisplayType = nombre, vida
		end
	end
	self.paso(0)
	return self
end

function Intro.nueva(estado: Configuration, interfaz: any)
	local self = {}
	local conexiones: { RBXScriptConnection } = {}
	local escena: any = nil
	local omitida, terminada = false, false
	local terminadaDe: any = nil -- horario de la presentación que ya terminó; otro mapa puede traer una nueva
	local FINAL = PAREJA
	-- Duración según lo que haya que presentar. El servidor publica la jaula antes que el horario.
	local function medir()
		local fase = estado:GetAttribute("Jaula")
		FINAL = PAREJA + (if fase == "Entrando" or fase == "Abierta" then Entrada.TOTAL + J.Reaccion else 0)
	end
	local miEquipo = tostring(jugador:GetAttribute("TeamId") or "")

	---------------------------------------------------------------- pantalla
	local gui = crear("ScreenGui", { Name = "IntroPartida", ResetOnSpawn = false, DisplayOrder = 40, Enabled = false, ScreenInsets = Enum.ScreenInsets.None }, jugador:WaitForChild("PlayerGui"))
	local franjas = {}
	for i = 0, 1 do
		franjas[i] = crear("Frame", { Name = "Franja", BackgroundColor3 = Color3.new(), BorderSizePixel = 0, AnchorPoint = Vector2.new(0, i), Position = UDim2.fromScale(0, i), Size = UDim2.fromScale(1, 0.08) }, gui)
	end
	-- Lo que se lee o se pulsa va aparte, dentro del área segura de cada pantalla.
	local seguro = crear("ScreenGui", { Name = "IntroSeguro", ResetOnSpawn = false, DisplayOrder = 41, Enabled = false, ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets }, jugador:WaitForChild("PlayerGui"))
	local cartel = crear("CanvasGroup", { Name = "Pareja", BackgroundTransparency = 1, GroupTransparency = 1, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 20, 1, -14), Size = UDim2.new(0.6, 0, 0, 66) }, seguro)
	crear("UISizeConstraint", { MaxSize = Vector2.new(460, 66) }, cartel)
	local barra = crear("Frame", { BorderSizePixel = 0, Size = UDim2.new(0, 5, 1, 0) }, cartel)
	local function texto(props: { [string]: any }, padre: Instance): TextLabel
		local t = crear("TextLabel", { BackgroundTransparency = 1, FontFace = FUENTE, TextColor3 = Color3.fromRGB(246, 230, 200), TextStrokeColor3 = Color3.fromRGB(20, 12, 8), TextStrokeTransparency = 0.4, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd }, padre)
		for k, v in props do
			t[k] = v
		end
		return t
	end
	local tEquipo = texto({ Name = "Equipo", TextSize = 28, Position = UDim2.fromOffset(16, 2), Size = UDim2.new(1, -16, 0, 34) }, cartel)
	local tNombres = texto({ Name = "Nombres", TextSize = 18, Position = UDim2.fromOffset(16, 38), Size = UDim2.new(1, -16, 0, 24) }, cartel)
	local boton = crear("TextButton", { Name = "Omitir", Text = "Omitir intro", FontFace = FUENTE, TextSize = 18, TextColor3 = Color3.fromRGB(246, 230, 200), BackgroundColor3 = Color3.fromRGB(24, 19, 16), BackgroundTransparency = 0.25,
		AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -16, 1, -14), Size = UDim2.fromOffset(148, 46) }, seguro)
	crear("UICorner", { CornerRadius = UDim.new(0, 10) }, boton)
	crear("UIStroke", { Color = Color3.fromRGB(255, 176, 64), Thickness = 1.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, boton)
	local contexto = crear("InputContext", { Name = "Intro" }, seguro)
	local omitir = crear("InputAction", { Name = "Omitir", Type = Enum.InputActionType.Bool }, contexto)
	crear("InputBinding", { UIButton = boton }, omitir)
	crear("InputBinding", { KeyCode = Enum.KeyCode.ButtonB }, omitir)
	local espera = texto({ Name = "Espera", Visible = false, TextSize = 22, TextXAlignment = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.24), Size = UDim2.new(1, -40, 0, 30) }, seguro)

	---------------------------------------------------------------- cierre
	local function cerrarEscena()
		local e = escena
		escena = nil
		if not e then
			return
		end
		RunService:UnbindFromRenderStep(PASO)
		for _, c in e.conexiones do
			c:Disconnect()
		end
		for _, a in e.actores do
			a.copia.destruir()
		end
		e.carpeta:Destroy()
		for _, o in e.ocultos do
			o.restaurar()
		end
		if e.humanoide.Parent then
			e.humanoide.AutoRotate = e.autoRotar
		end
		GuiService.TouchControlsEnabled = e.tactil
		-- La cámara vuelve a ser la del jugador, detrás de su personaje y a la distancia que tenía.
		local camara = workspace.CurrentCamera
		if camara then
			local final = e.normal()
			camara.CameraType = e.tipo
			camara.FieldOfView = e.fov
			local humanoide = jugador.Character and jugador.Character:FindFirstChildOfClass("Humanoid")
			camara.CameraSubject = humanoide or e.sujeto
			if final then
				camara.CFrame, camara.Focus = final.cf, CFrame.new(final.foco)
			end
		end
	end
	local function terminar()
		terminada, terminadaDe = true, estado:GetAttribute("IntroInicio")
		cerrarEscena()
		gui.Enabled = false
		boton.Visible, cartel.Visible = false, false
		contexto.Enabled = false
	end

	---------------------------------------------------------------- escena
	local function comenzar(m: any, inicio: number, fin: number)
		local personaje = jugador.Character :: Model
		local humanoide = personaje:FindFirstChildOfClass("Humanoid") :: Humanoid
		local raiz = personaje:FindFirstChild("HumanoidRootPart") :: BasePart
		local camara = workspace.CurrentCamera
		local ritmo = FINAL / math.max(fin - inicio, 0.1)
		local distancia = math.clamp((camara.CFrame.Position - camara.Focus.Position).Magnitude, 0.5, 25)
		local carpeta = crear("Folder", { Name = "EscenaIntro" }, workspace)
		local e: any = {
			carpeta = carpeta, actores = {}, ocultos = {}, conexiones = {}, humanoide = humanoide, autoRotar = humanoide.AutoRotate,
			tactil = GuiService.TouchControlsEnabled, fov = camara.FieldOfView, sujeto = camara.CameraSubject,
			tipo = if camara.CameraType == Enum.CameraType.Scriptable then Enum.CameraType.Custom else camara.CameraType,
		}
		escena = e
		-- Vista normal: detrás del personaje, mirando al centro.
		function e.normal(): any?
			local r = jugador.Character and jugador.Character:FindFirstChild("HumanoidRootPart")
			if not r or not r:IsA("BasePart") then
				return nil
			end
			local foco = r.Position + Vector3.yAxis * 1.5
			local mira = CFrame.lookAlong(foco, (r.CFrame.LookVector * Vector3.new(1, 0, 1)).Unit) * CFrame.Angles(math.rad(-14), 0, 0)
			return { foco = foco, cf = mira * CFrame.new(0, 0, distancia), distancia = distancia }
		end
		humanoide.AutoRotate = false
		GuiService.TouchControlsEnabled = false

		local combinacion = COMBINACIONES[(estado:GetAttribute("IntroCombinacion") or 1) :: number] or COMBINACIONES[1]
		local miLugar = (personaje:GetAttribute("Lugar") or 1) :: number
		local function anadir(real: Model, lugar: number)
			local copia = IntroAvatar.crear(real, carpeta)
			copia.colocar(m.entradas[lugar])
			table.insert(e.actores, { real = real, copia = copia, lugar = lugar, gesto = combinacion.gestos[lugar], companero = 0 })
			table.insert(e.ocultos, ocultador(real))
		end
		anadir(personaje, miLugar)
		local function sumarCompanero()
			local otro = buscarCompanero(miEquipo)
			if otro and #e.actores == 1 then
				anadir(otro, if miLugar == 1 then 2 else 1)
				for i, a in e.actores do
					local suyo, ajeno = m.paradas[a.lugar], m.paradas[e.actores[3 - i].lugar]
					a.companero = if suyo.RightVector:Dot(ajeno.Position - suyo.Position) > 0 then -1 else 1
				end
			end
		end
		sumarCompanero()
		local color = if Config.Equipos[miEquipo] then Config.Equipos[miEquipo].Color else Color3.new(1, 1, 1)
		barra.BackgroundColor3 = color
		tEquipo.TextColor3 = color:Lerp(Color3.new(1, 1, 1), 0.25)
		tEquipo.Text = "EQUIPO " .. (if Config.Equipos[miEquipo] then Config.Equipos[miEquipo].Nombre:upper() else "")
		local function nombres()
			local otro = jugador:GetAttribute("Companero")
			tNombres.Text = jugador.DisplayName .. (if #e.actores > 1 and otro then " y " .. tostring(otro) else "")
		end
		nombres()
		gui.Enabled, seguro.Enabled, contexto.Enabled = true, true, true

		local centro = Vector3.zero
		if m.Centro then
			centro = m.Centro -- a ras de suelo: el animal está aún bajo tierra
		else
			centro = m.IntroCamaraGeneral.Position + m.IntroCamaraGeneral.LookVector * 60
		end

		-- Lo que sube la jaula: el plano acompaña el movimiento.
		local altura = 0
		for _, o in CollectionService:GetTagged("ArenaJaula") do
			altura = (o:GetAttribute("Altura") or 0) :: number
		end

		local function reloj(): number
			return (workspace:GetServerTimeNow() - inicio) * ritmo
		end
		-- Si uno se va, muere o reaparece: el compañero desaparece de la escena; con el propio, la escena termina.
		local function vigilar(): boolean
			if jugador.Character ~= personaje or humanoide.Health <= 0 or not raiz.Parent then
				return false
			end
			local b = e.actores[2]
			if b and not b.real:IsDescendantOf(workspace) then
				b.copia.destruir()
				table.remove(e.actores, 2)
				e.actores[1].companero = 0
				nombres()
			end
			return true
		end
		local function mover(dt: number)
			if not vigilar() then
				terminar()
				return
			end
			local t = reloj()
			if #e.actores == 1 and t < PARADOS * 0.4 then
				sumarCompanero() -- llegó tarde a este cliente
				nombres()
			end
			local duracion = T.Caminata + ANTES
			local avance, v = andar((t + ANTES) / duracion)
			for _, a in e.actores do
				local desde, hasta = m.entradas[a.lugar], m.paradas[a.lugar]
				a.copia.colocar(desde:Lerp(hasta, avance))
				if t < -ANTES then
					a.copia.ensayar(t < -ANTES - 0.15, dt)
				end
				a.copia.caminar(v * (hasta.Position - desde.Position).Magnitude / duracion, ritmo, dt)
				a.copia.posar({ gesto = a.gesto, s = t - PARADOS, peso = 1 - Ritmo.suave((t - PAREJA) / (VUELTA * 0.9)), companero = a.companero, saludo = combinacion.saludo })
			end
		end

		-- Cámara. El encuadre se aleja lo necesario para que la pareja quepa a lo alto y a lo ancho.
		local ultima: any = nil
		local function encuadre(t: number): any
			local pantalla = camara.ViewportSize
			local aspecto = pantalla.X / math.max(pantalla.Y, 1)
			if t >= PAREJA and FINAL > PAREJA then
				-- Mira el suelo del centro, sigue a la plataforma, se abre con la jaula y baja a ver cómo reacciona el animal.
				local s = t - PAREJA
				local origen = (m.JaulaCamara or m.IntroCamaraGeneral).Position
				local medio = (m.AltoAnimal or 0) * 0.5
				local llega = Ritmo.suave((s - Entrada.ARRANCA) / (Entrada.ARRIBA - Entrada.ARRANCA))
				local sube = Ritmo.suave((s - Entrada.TENSA + 0.2) / (J.Subida * 0.65)) * (1 - 0.85 * Ritmo.suave((s - Entrada.TENSA - J.Subida * 0.6) / (J.Subida * 0.4 + J.Reaccion * 0.5)))
				local k = Ritmo.suave(s / (FINAL - PAREJA))
				return {
					pos = origen:Lerp(centro + Vector3.yAxis * medio, 0.1 * k),
					foco = centro + Vector3.yAxis * (1.5 + (medio - 1.5) * llega + 0.62 * altura * sube),
					fov = math.clamp(50 * 1.6 / aspecto, 50, 80) - 6 * (1 - llega) + 24 * sube,
				}
			end
			local suelo, alto, ancho = Vector3.zero, 0, 5.4 -- ancho: deja sitio al martillo levantado
			for _, a in e.actores do
				local p = a.copia.modelo.HumanoidRootPart.Position
				suelo += (p - Vector3.yAxis * a.copia.apoyo) / #e.actores
				alto = math.max(alto, a.copia.alto)
			end
			if #e.actores > 1 then
				ancho += (m.paradas[1].Position - m.paradas[2].Position).Magnitude
			end
			local fov = if aspecto < 1 then 60 else 45
			local tan = 2 * math.tan(math.rad(fov / 2))
			local k = Ritmo.suave(t / (T.Caminata + 0.5))
			local foco = suelo + Vector3.yAxis * alto * 0.54
			local pos = m.IntroCamaraCaminata.Position:Lerp(m.IntroCamaraGestos.Position, k)
			local hacia = pos - foco
			local falta = math.max(alto / (0.68 * tan), ancho / (0.86 * tan * aspecto))
			local empuje = 1 - 0.05 * Ritmo.suave((t - PARADOS) / T.Gestos)
			return { pos = foco + hacia.Unit * math.max(hacia.Magnitude, falta) * empuje, foco = foco, fov = fov }
		end
		-- Regreso en arco alrededor de la pareja, para no atravesarla.
		local function regreso(k: number): (CFrame, Vector3, number)
			local final = e.normal()
			local a, b = ultima.pos - ultima.foco, final.cf.Position - final.foco
			local function polares(v: Vector3): (number, number, number)
				return math.atan2(v.X, v.Z), math.asin(math.clamp(v.Unit.Y, -1, 1)), v.Magnitude
			end
			local g1, h1, d1 = polares(a)
			local g2, h2, d2 = polares(b)
			local giro = (g2 - g1 + math.pi) % (2 * math.pi) - math.pi
			local g, h, d = g1 + giro * k, h1 + (h2 - h1) * k + 0.22 * math.sin(k * math.pi), d1 + (d2 - d1) * k
			local foco = ultima.foco:Lerp(final.foco, k)
			local pos = foco + Vector3.new(math.sin(g) * math.cos(h), math.sin(h), math.cos(g) * math.cos(h)) * d
			return CFrame.lookAt(pos, foco), foco, ultima.fov + (e.fov - ultima.fov) * k
		end
		local function filmar(dt: number)
			if not vigilar() then
				terminar()
				return
			end
			for _, o in e.ocultos do
				o.paso(dt)
			end
			camara = workspace.CurrentCamera
			local t = reloj()
			camara.CameraType = Enum.CameraType.Scriptable
			if t < FINAL or not ultima then
				ultima = encuadre(math.min(t, FINAL))
				local vibra = CFrame.identity
				if t > PAREJA and FINAL > PAREJA and not GuiService.ReducedMotionEnabled then
					local a = math.rad(SACUDE * Entrada.temblor(t - PAREJA))
					vibra = CFrame.Angles(a * 2 * math.noise(t * 11, 1.3), a * 2 * math.noise(t * 11, 5.7), a * math.noise(t * 9, 9.1))
				end
				camara.CFrame, camara.Focus, camara.FieldOfView = CFrame.lookAt(ultima.pos, ultima.foco) * vibra, CFrame.new(ultima.foco), ultima.fov
			else
				if FINAL > PAREJA and not e.corte then
					-- Desde el plano de la jaula se corta a la espalda del jugador: volar hasta él cruzaría su base.
					e.corte = true
					local f = e.normal()
					ultima = { foco = f.foco, pos = f.foco + (f.cf.Position - f.foco) * 1.3 + Vector3.yAxis * 2.5, fov = e.fov + 6 }
				end
				local k = (t - FINAL) / VUELTA
				if k >= 1 then
					terminar()
					return
				end
				local cf, foco, fov = regreso(Ritmo.suave(k))
				camara.CFrame, camara.Focus, camara.FieldOfView = cf, CFrame.new(foco), fov
			end
			local cierre = Ritmo.suave((t - FINAL + 0.3) / 0.5)
			for i = 0, 1 do
				franjas[i].Size = UDim2.fromScale(1, 0.08 * (1 - cierre))
			end
			local visto = Ritmo.suave((t - 0.2) / 0.4) * (1 - Ritmo.suave((t - PAREJA + 0.35) / 0.35))
			cartel.GroupTransparency, cartel.Visible = 1 - visto, visto > 0.02
			boton.Visible = t < FINAL - 0.3
		end
		-- Un fallo aquí no debe dejar al jugador sin cámara: se avisa y se sigue con la partida.
		local function protegido(f: (number) -> ()): (number) -> ()
			return function(dt)
				local ok, err = pcall(f, dt)
				if not ok then
					warn("[Intro] Se interrumpe: " .. tostring(err))
					terminar()
					interfaz.evento("SinEntrada")
				end
			end
		end
		table.insert(e.conexiones, RunService.PreSimulation:Connect(protegido(mover)))
		RunService:BindToRenderStep(PASO, Enum.RenderPriority.Camera.Value + 2, protegido(filmar))
	end

	---------------------------------------------------------------- seguimiento
	local function saltar()
		if escena then
			omitida = true
			terminar()
		end
	end
	table.insert(conexiones, omitir.Pressed:Connect(saltar))

	function self.paso()
		local fase = estado:GetAttribute("Fase")
		local inicio, fin = estado:GetAttribute("IntroInicio"), estado:GetAttribute("IntroFin")
		local ahora = workspace:GetServerTimeNow()
		if fase == "Intro" and not escena then
			medir()
			if terminada and type(inicio) == "number" and inicio ~= terminadaDe then
				terminada = false
			end
		end
		if fase == "Intro" and type(inicio) == "number" and type(fin) == "number" and not terminada and not escena and menu:GetAttribute("Abierto") == false then
			local personaje = jugador.Character
			local m = buscarMarcadores(miEquipo)
			if (fin - ahora) * FINAL / math.max(fin - inicio, 0.1) < MINIMO then
				terminar() -- ya no da tiempo: espera como los demás
			elseif m and personaje and personaje:FindFirstChild("HumanoidRootPart") and personaje:FindFirstChild("Head") and personaje:GetAttribute("Lugar") then
				local ok, err = pcall(comenzar, m, inicio, fin)
				if not ok then
					warn("[Intro] No se pudo presentar: " .. tostring(err))
					terminar()
					interfaz.evento("SinEntrada")
				end
			end
		elseif escena and fase ~= "Intro" and fase ~= "Preparacion" then
			terminar()
		end
		-- La interfaz de la ronda vuelve con la cuenta atrás, o antes si se omite.
		local previa = fase == nil or fase == "Intro"
		interfaz.gui.Enabled = not previa or terminada
		espera.Visible = previa and terminada
		if espera.Visible then
			seguro.Enabled = true
			local quedan = if type(fin) == "number" then math.max(0, math.ceil(fin - ahora)) else 0
			espera.Text = `Esperando el inicio común · {quedan} s`
		end
	end
	function self.activa(): boolean
		return escena ~= nil
	end
	function self.omitida(): boolean
		return omitida
	end
	function self.destruir()
		terminar()
		for _, c in conexiones do
			c:Disconnect()
		end
		gui:Destroy()
		seguro:Destroy()
	end
	return self
end

return Intro
