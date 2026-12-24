--!strict
-- Aviso pequeño mientras se espera en la arena y botón para volver al menú. Solo presenta lo que publica el servidor:
-- Partida.Estado (Cola, Inscritos, Minimo, Maximo, FinCuenta) y los atributos EnCampo, EnCola y SinPareja del jugador.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local partida = ReplicatedStorage:WaitForChild("Partida")
local estado = partida:WaitForChild("Estado") :: Configuration
local jugador = Players.LocalPlayer
local menu = script.Parent.Parent:WaitForChild("MenuPrincipal")

local EsperaCampo = {}
local CREMA, OSCURO = Color3.fromRGB(246, 230, 200), Color3.fromRGB(24, 19, 16)
local AMBAR = Color3.fromRGB(255, 176, 64)
local FUENTE = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Bold)
local CONFIRMAR = 3 -- segundos para pulsar otra vez y salir

local function crear(clase: string, props: { [string]: any }, padre: Instance?): any
	local o = Instance.new(clase)
	for k, v in props do
		(o :: any)[k] = v
	end
	o.Parent = padre
	return o
end

local gui = crear("ScreenGui", { Name = "EsperaCampo", ResetOnSpawn = false, DisplayOrder = 28, Enabled = false }, nil)
local tarjeta = crear("Frame", { Name = "Aviso", BackgroundColor3 = OSCURO, BackgroundTransparency = 0.25, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 4), Size = UDim2.fromOffset(330, 58) }, gui)
crear("UICorner", { CornerRadius = UDim.new(0, 10) }, tarjeta)
crear("UIStroke", { Color = AMBAR, Thickness = 1.5 }, tarjeta)
local function texto(nombre: string, y: number, alto: number, tam: number, color: Color3): TextLabel
	return crear("TextLabel", { Name = nombre, BackgroundTransparency = 1, FontFace = FUENTE, TextSize = tam, TextColor3 = color, TextWrapped = true, Position = UDim2.fromOffset(10, y), Size = UDim2.new(1, -20, 0, alto) }, tarjeta)
end
local titulo = texto("Titulo", 6, 22, 18, AMBAR)
local linea = texto("Linea", 28, 22, 15, CREMA)

local salir = crear("TextButton", { Name = "Salir", Text = "Volver al menú", FontFace = FUENTE, TextSize = 14, TextColor3 = CREMA, BackgroundColor3 = OSCURO, BackgroundTransparency = 0.25, BorderSizePixel = 0,
	Position = UDim2.fromOffset(14, 4), Size = UDim2.fromOffset(130, 44), TextWrapped = true }, gui)
crear("UICorner", { CornerRadius = UDim.new(0, 10) }, salir)
local bordeSalir = crear("UIStroke", { Color = Color3.fromRGB(112, 94, 74), Thickness = 1.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, salir)
gui.Parent = jugador:WaitForChild("PlayerGui")

-- Salir pide dos pulsaciones: un toque sin querer no debe sacar a nadie de su pareja.
local confirmarHasta, saliendo = 0, false
salir.Activated:Connect(function()
	if saliendo then
		return
	end
	if os.clock() > confirmarHasta then
		confirmarHasta = os.clock() + CONFIRMAR
		return
	end
	saliendo, confirmarHasta = true, 0
	local ok, err = pcall(function()
		return (partida:WaitForChild("Cola") :: RemoteFunction):InvokeServer("Salir")
	end)
	if not ok then
		warn("[EsperaCampo] No se pudo salir: " .. tostring(err))
	end
	saliendo = false
end)

local function numero(clave: string, defecto: number): number
	local v = estado:GetAttribute(clave)
	return if type(v) == "number" then v else defecto
end

-- Título, texto y altura del texto del aviso.
local function contenido(): (string, string, number)
	local cola = estado:GetAttribute("Cola")
	local inscritos, minimo = numero("Inscritos", 0), numero("Minimo", 4)
	if cola == "Preparacion" or cola == "Ronda" then
		if jugador:GetAttribute("SinPareja") then
			return "TE QUEDASTE SIN PAREJA", "Éramos un número impar. Esperas aquí y entras primero en la siguiente ronda.", 40
		end
		return "HAY UNA RONDA EN CURSO", "Ya estás inscrito para la siguiente.", 22
	elseif cola == "CuentaAtras" then
		local quedan = math.max(0, math.ceil(numero("FinCuenta", 0) - workspace:GetServerTimeNow()))
		local sobra = if inscritos % 2 == 1 and inscritos < numero("Maximo", 8) then " · falta 1 para otra pareja" else ""
		return `EQUIPOS EN {quedan} s`, `Participantes: {inscritos} de {numero("Maximo", 8)}{sobra}`, 22
	end
	local faltan = math.max(minimo - inscritos, 0)
	return `PARTICIPANTES: {inscritos}`, if faltan == 0 then "Empezamos enseguida" elseif faltan == 1 then "Falta 1 para empezar. Explora el campo." else `Faltan {faltan} para empezar. Explora el campo.`, 22
end

function EsperaCampo.paso()
	local jugando = jugador:GetAttribute("RondaId") ~= nil
	local visible = jugador:GetAttribute("EnCampo") == true and menu:GetAttribute("Abierto") == false
		and not (jugando and estado:GetAttribute("Fase") == "Intro")
	gui.Enabled = visible
	if not visible then
		confirmarHasta = 0
		return
	end
	tarjeta.Visible = not jugando and jugador:GetAttribute("EnCola") == true
	if tarjeta.Visible then
		local t, l, alto = contenido()
		titulo.Text, linea.Text = t, l
		linea.Size = UDim2.new(1, -20, 0, alto)
		tarjeta.Size = UDim2.fromOffset(330, 36 + alto)
	end
	local confirmando = os.clock() < confirmarHasta
	salir.Text = if saliendo then "Saliendo…" elseif confirmando then (if jugando then "¿Dejar la ronda? Pulsa otra vez" else "¿Salir? Pulsa otra vez") else "Volver al menú"
	bordeSalir.Color = if confirmando then AMBAR else Color3.fromRGB(112, 94, 74)
end

return EsperaCampo
