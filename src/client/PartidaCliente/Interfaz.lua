--!strict
-- Interfaz de la ronda: reloj, contadores, equipo, avisos, martillo, señal del granero y resultado.
-- Solo presenta lo que publica el servidor. Con los contadores ocultos el dato no llega al cliente.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Partida"):WaitForChild("ConfigRonda"))
local Ritmo = require(script.Parent:WaitForChild("Ritmo")) :: any
local SenalBase = require(script.Parent:WaitForChild("SenalBase")) :: any
local jugador = Players.LocalPlayer

local CREMA, OSCURO = Color3.fromRGB(246, 230, 200), Color3.fromRGB(24, 19, 16)
local AMBAR = Color3.fromRGB(255, 176, 64)
local ORO, ROSA = Color3.fromRGB(255, 214, 84), Color3.fromRGB(255, 120, 196)
local LLEGADA = 0.42 -- lo que tarda el recurso en volar al depósito: el contador y la nota lo esperan
local JUNTAR = 2.2 -- segundos en que las entregas seguidas se suman en una sola nota
local FUENTE = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Bold)

local Interfaz = {}

local function crear(clase: string, props: { [string]: any }, padre: Instance?): any
	local o = Instance.new(clase)
	for k, v in props do
		(o :: any)[k] = v
	end
	o.Parent = padre
	return o
end
local function tarjeta(clase: string, props: { [string]: any }, padre: Instance, borde: Color3?): any
	local f = crear(clase, { BackgroundColor3 = OSCURO, BackgroundTransparency = 0.25, BorderSizePixel = 0 }, padre)
	for k, v in props do
		f[k] = v
	end
	crear("UICorner", { CornerRadius = UDim.new(0, 10) }, f)
	crear("UIStroke", { Color = borde or Color3.fromRGB(112, 94, 74), Thickness = 1.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, f)
	return f
end
local function texto(props: { [string]: any }, padre: Instance): TextLabel
	local t = crear("TextLabel", { BackgroundTransparency = 1, FontFace = FUENTE, TextColor3 = CREMA, TextSize = 18, Size = UDim2.fromScale(1, 1) }, padre)
	for k, v in props do
		t[k] = v
	end
	return t
end
local function nombreDe(teamId: any): string
	local e = Config.Equipos[teamId]
	return if e then e.Nombre else ""
end

local ANUNCIOS: { [string]: { string } } = {
	IrABase = { "EQUIPO {equipo}", "{companero}Caminad juntos hasta vuestra base" },
	Preparacion = { "¡PREPARAOS!", "Llevad {recursos} a vuestra base y robad a los demás" },
	Normal = { "¡A RECOLECTAR!", "{pista}" },
	Oculto = { "CONTADORES OCULTOS", "Vuelven con el Frenesí" },
	Frenesi = { "¡FRENESÍ!", "Último minuto: todos corren más" },
}

function Interfaz.nueva(estado: Configuration)
	local self = {}
	local conexiones: { RBXScriptConnection } = {}
	local miEquipo = jugador:GetAttribute("TeamId") or ""
	local color = if Config.Equipos[miEquipo] then Config.Equipos[miEquipo].Color else CREMA
	local gui = crear("ScreenGui", { Name = "RondaGranja", ResetOnSpawn = false, DisplayOrder = 30, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, jugador:WaitForChild("PlayerGui"))
	local escala = crear("UIScale", {}, gui)
	local function ajustar()
		local camara = workspace.CurrentCamera
		local v = if camara then camara.ViewportSize else Vector2.new(1280, 720)
		escala.Scale = math.clamp(math.min(v.X / 1100, v.Y / 680), 0.55, 1.4)
	end
	ajustar()
	if workspace.CurrentCamera then
		table.insert(conexiones, workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(ajustar))
	end

	-- Reloj y contadores
	local reloj = tarjeta("Frame", { Name = "Reloj", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 4), Size = UDim2.fromOffset(128, 46) }, gui, AMBAR)
	local tReloj = texto({ Name = "Texto", TextSize = 32, Text = "3:00" }, reloj)
	local fila = crear("Frame", { Name = "Contadores", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 56), Size = UDim2.fromOffset(560, 34) }, gui)
	crear("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, fila)
	-- Cada contador: cifra mostrada, cifra del servidor, subida pendiente de mostrar y su «+n».
	local contadores: { [string]: any } = {}
	local function crearContadores()
		for i, teamId in string.split((estado:GetAttribute("Equipos") or "") :: string, ",") do
			local e = Config.Equipos[teamId]
			if e and not contadores[teamId] then
				local f = tarjeta("Frame", { Name = teamId, LayoutOrder = i, Size = UDim2.fromOffset(130, 34) }, fila, e.Color)
				if teamId == miEquipo then
					f.BackgroundTransparency = 0.05
				end
				crear("UICorner", { CornerRadius = UDim.new(1, 0) }, crear("Frame", { BackgroundColor3 = e.Color, BorderSizePixel = 0, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 9, 0.5, 0), Size = UDim2.fromOffset(14, 14) }, f))
				texto({ Text = e.Nombre, TextSize = 15, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(29, 0), Size = UDim2.new(1, -60, 1, 0) }, f)
				local valor = texto({ Name = "Valor", TextSize = 21, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.new(0, 34, 1, 0), TextXAlignment = Enum.TextXAlignment.Right }, f)
				local mas = texto({ Name = "Subida", TextSize = 23, TextColor3 = e.Color:Lerp(Color3.new(1, 1, 1), 0.6), TextTransparency = 1, TextStrokeColor3 = Color3.fromRGB(20, 12, 8), AnchorPoint = Vector2.new(1, 0), Size = UDim2.fromOffset(54, 24), TextXAlignment = Enum.TextXAlignment.Right }, f)
				contadores[teamId] = { texto = valor, mas = mas, escala = crear("UIScale", {}, valor), rebote = Ritmo.resorte(), real = nil, visto = nil, aplicar = nil, suma = 0, finMas = 0 }
			end
		end
	end

	-- Equipo y compañero
	local ficha = tarjeta("Frame", { Name = "Equipo", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 14, 0.42, 0), Size = UDim2.fromOffset(196, 66) }, gui, color)
	texto({ Text = "EQUIPO " .. nombreDe(miEquipo):upper(), TextColor3 = color:Lerp(Color3.new(1, 1, 1), 0.25), TextSize = 18, Position = UDim2.fromOffset(12, 8), Size = UDim2.new(1, -20, 0, 22), TextXAlignment = Enum.TextXAlignment.Left }, ficha)
	local tCompanero = texto({ Name = "Companero", TextSize = 14, Position = UDim2.fromOffset(12, 34), Size = UDim2.new(1, -20, 0, 20), TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd }, ficha)
	local function mostrarCompanero()
		tCompanero.Text = "Compañero: " .. tostring(jugador:GetAttribute("Companero") or "—")
	end
	table.insert(conexiones, jugador:GetAttributeChangedSignal("Companero"):Connect(mostrarCompanero))
	mostrarCompanero()

	-- Aviso de interacción y botones
	local cartel = tarjeta("Frame", { Name = "AvisoAccion", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0.84, 0), Size = UDim2.fromOffset(270, 46), Visible = false }, gui, AMBAR)
	local tecla = texto({ Name = "Tecla", TextColor3 = AMBAR, TextSize = 24, Position = UDim2.fromOffset(10, 0), Size = UDim2.new(0, 36, 1, 0) }, cartel)
	local tAviso = texto({ Name = "Texto", TextSize = 19, Position = UDim2.fromOffset(48, 0), Size = UDim2.new(1, -58, 1, 0) }, cartel)
	local botonMartillo = tarjeta("TextButton", { Name = "Martillo", Text = "", AutoButtonColor = false, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -18, 0.8, 0), Size = UDim2.fromOffset(92, 92) }, gui, color)
	local relleno = crear("Frame", { Name = "Recarga", BackgroundColor3 = Color3.new(), BackgroundTransparency = 0.35, BorderSizePixel = 0, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0) }, botonMartillo)
	crear("UICorner", { CornerRadius = UDim.new(0, 10) }, relleno)
	texto({ Text = "MARTILLO", TextSize = 13, Position = UDim2.fromOffset(0, 8), Size = UDim2.new(1, 0, 0, 18), ZIndex = 3 }, botonMartillo)
	local tMartillo = texto({ Name = "Estado", TextSize = 22, Position = UDim2.fromOffset(0, 28), Size = UDim2.new(1, 0, 1, -34), ZIndex = 3 }, botonMartillo)
	local golpeListo = { escala = crear("UIScale", {}, tMartillo), rebote = Ritmo.resorte(), listo = true }
	local tInmune = texto({ Name = "Inmune", TextSize = 15, TextColor3 = Color3.fromRGB(214, 240, 255), TextStrokeTransparency = 0.4, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0, -6), Size = UDim2.fromOffset(130, 20), Visible = false }, botonMartillo)
	local botonAccion = tarjeta("TextButton", { Name = "Accion", Text = "", AutoButtonColor = false, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -124, 0.8, 0), Size = UDim2.fromOffset(92, 92), Visible = false }, gui, AMBAR)
	texto({ Text = "COGER", TextSize = 18 }, botonAccion)
	self.gui, self.botonMartillo, self.botonAccion = gui, botonMartillo, botonAccion

	-- Anuncios grandes y notas cortas
	local anuncio = texto({ Name = "Anuncio", TextSize = 46, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 112), Size = UDim2.fromOffset(700, 56), TextTransparency = 1, TextStrokeTransparency = 1, TextStrokeColor3 = Color3.fromRGB(20, 12, 8) }, gui)
	local detalle = texto({ Name = "Detalle", TextSize = 19, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 168), Size = UDim2.fromOffset(700, 26), TextTransparency = 1, TextStrokeTransparency = 1, TextStrokeColor3 = Color3.fromRGB(20, 12, 8) }, gui)
	local nota = texto({ Name = "Nota", TextSize = 21, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0.74, 0), Size = UDim2.fromOffset(520, 30), TextTransparency = 1, TextStrokeTransparency = 1, TextStrokeColor3 = Color3.fromRGB(20, 12, 8) }, gui)
	local turnos: { [TextLabel]: number } = {}
	local fundidos: { [TextLabel]: Tween } = {}
	local golpes: { [TextLabel]: any } = {}
	for _, t in { anuncio, nota } do
		golpes[t] = { escala = crear("UIScale", {}, t), rebote = Ritmo.resorte() }
	end
	local function destello(t: TextLabel, contenido: string, segundos: number, c: Color3?)
		if fundidos[t] then
			fundidos[t]:Cancel()
		end
		t.Text, t.TextColor3, t.TextTransparency, t.TextStrokeTransparency = contenido, c or CREMA, 0, 0.35
		turnos[t] = (turnos[t] or 0) + 1
		local turno = turnos[t]
		task.delay(segundos, function()
			if turnos[t] == turno and t.Parent then
				fundidos[t] = TweenService:Create(t, TweenInfo.new(0.5), { TextTransparency = 1, TextStrokeTransparency = 1 })
				fundidos[t]:Play()
			end
		end)
	end

	-- Entregas propias y del compañero: las seguidas se suman. Recursos y monedas son cuentas distintas.
	local entrega = { n = 0, oro = 0, monedas = 0, hasta = 0 }
	local function anotarEntrega(d: any)
		local ahora = os.clock()
		if ahora > entrega.hasta then
			entrega.n, entrega.oro, entrega.monedas = 0, 0, 0
		end
		entrega.n += 1
		entrega.oro += if d.tipo == "Dorado" then 1 else 0
		entrega.monedas += d.monedas
		entrega.hasta = ahora + JUNTAR
		local que = if entrega.n == 1 then d.nombre else tostring(estado:GetAttribute("RecursoPlural") or "recursos") .. (if entrega.oro > 0 then ` ({entrega.oro} de oro)` else "")
		destello(nota, `+{entrega.n} {que}  ·  +{entrega.monedas} {if entrega.monedas == 1 then "moneda" else "monedas"}`, JUNTAR, if entrega.oro > 0 then ORO else AMBAR)
		golpes[nota].rebote.velocidad = if d.tipo == "Dorado" then 9 else 4
	end
	local function pasoContador(c: any, n: any, ahora: number, dt: number)
		if n ~= c.real then
			if type(n) == "number" and type(c.real) == "number" and n > c.real then
				c.suma = (if c.aplicar or ahora < c.finMas then c.suma else 0) + n - c.real
				c.aplicar = c.aplicar or ahora + LLEGADA
			else
				c.aplicar, c.finMas = nil, 0
			end
			c.real = n
		end
		if c.aplicar and ahora >= c.aplicar then
			c.aplicar, c.finMas = nil, ahora + 1.2
			c.rebote.velocidad = 7
			c.mas.Text = "+" .. c.suma
		end
		if not c.aplicar then
			c.texto.Text = if n == nil then "?" else tostring(n)
		end
		c.escala.Scale = 1 + Ritmo.seguir(c.rebote, 0, dt, 15, 0.5)
		local k = math.clamp((c.finMas - ahora) / 1.2, 0, 1)
		c.mas.TextTransparency, c.mas.TextStrokeTransparency = 1 - math.min(k * 2.5, 1), 1 - 0.6 * math.min(k * 2.5, 1)
		c.mas.Position = UDim2.new(1, -8, 0, 36 + 6 * k)
	end
	local previa = 0 -- última cifra del 3, 2, 1 del comienzo
	local function pasoComienzo(ahora: number, fase: any, inicio: any)
		local n = if fase == "Preparacion" and type(inicio) == "number" then math.clamp(math.ceil(inicio - ahora), 0, 3) else 0
		if n ~= previa then
			previa = n
			if n > 0 then
				destello(anuncio, tostring(n), 0.7, AMBAR)
				golpes[anuncio].rebote.velocidad = 9
			end
		end
	end
	local cuenta = 0 -- última cifra mostrada de la cuenta atrás del Frenesí
	local function pasoFrenesi(ahora: number, fase: any)
		local en = estado:GetAttribute("FrenesiEn")
		local n = if type(en) == "number" and fase ~= "Frenesi" and ahora < en then math.ceil(en - ahora) else 0
		if n > 3 or n == cuenta then
			return
		end
		cuenta = n
		if n > 0 then
			destello(anuncio, tostring(n), 0.7, ROSA)
			golpes[anuncio].rebote.velocidad = 9
			if n == 3 then
				destello(detalle, "¡Preparaos para correr!", 2.6)
			end
		end
	end

	local senal = SenalBase.nueva(miEquipo)

	local function mostrarFase()
		local fase = estado:GetAttribute("Fase")
		local a = if fase then ANUNCIOS[fase :: string] else nil
		if a then
			local companero = jugador:GetAttribute("Companero")
			local tono = if fase == "Frenesi" then ROSA elseif fase == "IrABase" then color:Lerp(Color3.new(1, 1, 1), 0.3) else CREMA
			destello(anuncio, (a[1]:gsub("{equipo}", nombreDe(miEquipo):upper())), if fase == "IrABase" then 4 else 2.6, tono)
			golpes[anuncio].rebote.velocidad = if fase == "Frenesi" then 11 else 0
			local cambios = { companero = if companero then `Tu pareja es {companero}. ` else "", recursos = tostring(estado:GetAttribute("RecursoPlural") or "recursos"), pista = tostring(estado:GetAttribute("Pista") or "") }
			destello(detalle, (a[2]:gsub("{(%a+)}", cambios)), if fase == "IrABase" then 6 else 3.4)
		end
	end
	table.insert(conexiones, estado:GetAttributeChangedSignal("Fase"):Connect(mostrarFase))
	mostrarFase()

	local function mostrarResultado(datos: any)
		local n = #datos.filas
		local marco = tarjeta("Frame", { Name = "Resultado", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.52), Size = UDim2.fromOffset(560, 190 + n * 40), BackgroundTransparency = 0.08, ZIndex = 10 }, gui, AMBAR)
		local ganan: { string } = {}
		for _, teamId in datos.ganadores do
			table.insert(ganan, nombreDe(teamId))
		end
		local unico = #ganan == 1
		texto({ Name = "Titulo", Text = "FIN DE LA RECOLECCIÓN", TextSize = 28, Position = UDim2.fromOffset(0, 14), Size = UDim2.new(1, 0, 0, 34) }, marco)
		texto({ Name = "Ganador", TextSize = 19, TextColor3 = if unico then Config.Equipos[datos.ganadores[1]].Color:Lerp(Color3.new(1, 1, 1), 0.3) else AMBAR, Position = UDim2.fromOffset(0, 50), Size = UDim2.new(1, 0, 0, 26),
			Text = if unico then `El equipo {ganan[1]} conservó más {datos.plural}` else `Empate a {datos.plural}: ` .. table.concat(ganan, ", ") }, marco)
		for i, f in datos.filas do
			local e = Config.Equipos[f.equipo]
			local y = 84 + (i - 1) * 40
			crear("Frame", { BackgroundColor3 = e.Color, BorderSizePixel = 0, Position = UDim2.fromOffset(28, y + 6), Size = UDim2.fromOffset(18, 18) }, marco)
			texto({ Text = e.Nombre, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(58, y), Size = UDim2.fromOffset(120, 30) }, marco)
			texto({ Name = "Fila_" .. f.equipo, TextSize = 16, TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.fromOffset(170, y), Size = UDim2.new(1, -198, 0, 30),
				Text = `{f.total} {datos.plural}{if f.tipos.Dorado then ` ({f.tipos.Dorado} de oro)` else ""} · {f.monedas} monedas para la tienda` }, marco)
		end
		texto({ Name = "Aclaracion", TextSize = 14, TextWrapped = true, TextColor3 = Color3.fromRGB(206, 190, 164), Position = UDim2.new(0, 28, 1, -92), Size = UDim2.new(1, -56, 0, 44),
			Text = "Esta es una prueba de la fase de recolección. En el modo completo, el ganador se decide en el combate final." }, marco)
		texto({ Text = "Volveréis al menú en unos segundos", TextSize = 14, Position = UDim2.new(0, 0, 1, -38), Size = UDim2.new(1, 0, 0, 24) }, marco)
	end

	function self.evento(tipo: string, datos: any)
		if tipo == "Resultado" then
			mostrarResultado(datos)
		elseif tipo == "Entregado" then
			task.delay(LLEGADA, function()
				if gui.Parent then
					anotarEntrega(datos)
				end
			end)
		elseif tipo == "NosRoban" then
			destello(nota, `¡El equipo {nombreDe(datos)} os roba!`, 2.2, Color3.fromRGB(255, 132, 110))
		elseif tipo == "PerdioHuevo" then
			destello(nota, "¡Se te cayó lo que llevabas!", 1.8, Color3.fromRGB(255, 132, 110))
		elseif tipo == "Aturdido" then
			destello(nota, "¡Te han dado un martillazo!", 1.4, Color3.fromRGB(255, 132, 110))
		elseif tipo == "Acierto" then
			destello(nota, "¡Golpe!", 1, AMBAR)
		elseif tipo == "SinEntrada" then
			destello(nota, "No se pudo mostrar la entrada. La ronda empieza igual.", 4)
		elseif tipo == "CompaneroSalio" then
			tCompanero.Text = "Compañero: salió"
			destello(nota, "Tu compañero salió. Puedes seguir jugando.", 3)
		end
	end

	function self.aviso(contenido: string?, nombreTecla: string)
		cartel.Visible = contenido ~= nil
		tAviso.Text = contenido or ""
		tecla.Text = nombreTecla
		botonAccion.Visible = contenido ~= nil and UserInputService.PreferredInput == Enum.PreferredInput.Touch
	end

	function self.paso(dt: number)
		local ahora = workspace:GetServerTimeNow()
		local fase = estado:GetAttribute("Fase")
		-- De camino a la base todavía no hay nada que contar ni que golpear, y las parejas pueden cambiar.
		local camino = fase == nil or fase == "IrABase"
		fila.Visible, botonMartillo.Visible = not camino, not camino
		if not camino then
			crearContadores()
		end
		local limite = estado:GetAttribute("FinCamino")
		if camino and type(limite) == "number" then
			tReloj.Text = tostring(math.max(0, math.ceil(limite - ahora)))
		end
		local inicio, fin = estado:GetAttribute("InicioFase"), estado:GetAttribute("FinFase")
		if type(inicio) == "number" and type(fin) == "number" and not camino then
			local quedan = math.ceil(math.clamp(fin - ahora, 0, fin - inicio))
			tReloj.Text = if fase == "Preparacion" then tostring(math.max(1, math.ceil(inicio - ahora))) else string.format("%d:%02d", quedan // 60, quedan % 60)
			tReloj.TextColor3 = if fase == "Frenesi" then ROSA else CREMA
		end
		for teamId, c in contadores do
			pasoContador(c, estado:GetAttribute("Guardados_" .. teamId), ahora, dt)
		end
		pasoComienzo(ahora, fase, inicio)
		pasoFrenesi(ahora, fase)
		for _, g in golpes do
			g.escala.Scale = 1 + Ritmo.seguir(g.rebote, 0, dt, 15, 0.5)
		end
		local personaje = jugador.Character
		local falta = ((jugador:GetAttribute("RecargaHasta") or 0) :: number) - ahora
		local cargado = personaje and personaje:GetAttribute("Carga")
		relleno.Size = UDim2.fromScale(1, if cargado then 1 else math.clamp(falta / Config.Martillo.Recarga, 0, 1))
		tMartillo.Text = if cargado then "GUARDADO" elseif falta > 0 then tostring(math.ceil(falta)) else "LISTO"
		tMartillo.TextSize = if cargado then 13 else 22
		local listo = not cargado and falta <= 0
		tMartillo.TextColor3 = if listo then AMBAR else CREMA
		if listo and not golpeListo.listo then
			golpeListo.rebote.velocidad = 7
		end
		golpeListo.listo = listo
		golpeListo.escala.Scale = 1 + Ritmo.seguir(golpeListo.rebote, 0, dt, 15, 0.5)
		local inmune = ((personaje and personaje:GetAttribute("InmuneHasta") or 0) :: number) - ahora
		tInmune.Visible = inmune > 0
		tInmune.Text = `INMUNE {math.ceil(inmune)} s`
		local deposito = estado:GetAttribute("Deposito_" .. tostring(miEquipo))
		senal.paso(deposito, gui.Enabled and gui:FindFirstChild("Resultado") == nil, camino,
			14 + ficha.AbsolutePosition.X + ficha.AbsoluteSize.X, detalle.AbsolutePosition.Y + detalle.AbsoluteSize.Y)
	end

	function self.destruir()
		for _, c in conexiones do
			c:Disconnect()
		end
		senal.destruir()
		gui:Destroy()
	end
	return self
end

return Interfaz
