--!strict
-- Señala la base propia con color, nombre e icono. Si la base queda fuera de la vista, la señal se pega al borde de la
-- pantalla y su flecha apunta hacia ella. De camino a la base, además, una franja en el suelo marca la dirección.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Partida"):WaitForChild("ConfigRonda"))
local jugador = Players.LocalPlayer

local SenalBase = {}
local OSCURO, CREMA = Color3.fromRGB(24, 19, 16), Color3.fromRGB(246, 230, 200)
local FUENTE = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Bold)
local ALTURA = 9 -- studs sobre el depósito
local CERCA = 12 -- a menos distancia ya no hace falta

local function crear(clase: string, props: { [string]: any }, padre: Instance?): any
	local o = Instance.new(clase)
	for k, v in props do
		(o :: any)[k] = v
	end
	o.Parent = padre
	return o
end

function SenalBase.nueva(teamId: string)
	local self = {}
	local equipo = Config.Equipos[teamId]
	local color = if equipo then equipo.Color else CREMA
	local gui = crear("ScreenGui", { Name = "SenalBase", ResetOnSpawn = false, DisplayOrder = 26, ScreenInsets = Enum.ScreenInsets.None, Enabled = false }, jugador:WaitForChild("PlayerGui"))
	local grupo = crear("Frame", { Name = "Senal", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(184, 40) }, gui)
	local placa = crear("Frame", { Name = "Placa", BackgroundColor3 = OSCURO, BackgroundTransparency = 0.2, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1) }, grupo)
	crear("UICorner", { CornerRadius = UDim.new(0, 10) }, placa)
	crear("UIStroke", { Color = color, Thickness = 2 }, placa)
	-- Icono: el granero, dibujado con marcos sobre el color del equipo.
	local icono = crear("Frame", { Name = "Icono", BackgroundColor3 = color, BorderSizePixel = 0, Position = UDim2.fromOffset(5, 5), Size = UDim2.fromOffset(30, 30), ClipsDescendants = true }, placa)
	crear("UICorner", { CornerRadius = UDim.new(0, 7) }, icono)
	crear("Frame", { BackgroundColor3 = OSCURO, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.47), Size = UDim2.fromScale(0.44, 0.44), Rotation = 45 }, icono)
	crear("Frame", { BackgroundColor3 = OSCURO, BorderSizePixel = 0, Position = UDim2.fromScale(0.22, 0.47), Size = UDim2.fromScale(0.56, 0.36) }, icono)
	crear("Frame", { BackgroundColor3 = color, BorderSizePixel = 0, Position = UDim2.fromScale(0.39, 0.58), Size = UDim2.fromScale(0.22, 0.25) }, icono)
	local function texto(y: number, tam: number, c: Color3): TextLabel
		return crear("TextLabel", { BackgroundTransparency = 1, FontFace = FUENTE, TextSize = tam, TextColor3 = c, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(42, y), Size = UDim2.new(1, -46, 0, 18) }, placa)
	end
	local nombre = texto(3, 14, color:Lerp(Color3.new(1, 1, 1), 0.35))
	nombre.Name = "Nombre"
	nombre.Text = "TU BASE · " .. (if equipo then equipo.Nombre:upper() else "")
	local metros = texto(19, 13, CREMA)
	metros.Name = "Distancia"
	-- Punta en ángulo (>): un triángulo girado parecería apuntar a tres sitios.
	local flecha = crear("Frame", { Name = "Flecha", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(24, 24) }, grupo)
	for _, lado in { -1, 1 } do
		local trazo = crear("Frame", { BackgroundColor3 = color:Lerp(Color3.new(1, 1, 1), 0.2), BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(12, 12 + lado * 5), Size = UDim2.fromOffset(17, 5), Rotation = -lado * 42 }, flecha)
		crear("UICorner", { CornerRadius = UDim.new(1, 0) }, trazo)
		crear("UIStroke", { Color = OSCURO, Thickness = 1, Transparency = 0.3 }, trazo)
	end

	local ancla = crear("Part", { Name = "DestinoBase", Anchored = true, CanCollide = false, CanTouch = false, CanQuery = false, Transparency = 1, Size = Vector3.one * 0.2 }, workspace)
	local origen = crear("Attachment", { Name = "OrigenGuia" }, ancla)
	local destino = crear("Attachment", {}, ancla)
	local guia = crear("Beam", { Name = "Guia", Attachment0 = origen, Attachment1 = destino, Color = ColorSequence.new(color), LightEmission = 0.6, LightInfluence = 0, Width0 = 0.5, Width1 = 2.2, Segments = 1,
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.15, 0.45), NumberSequenceKeypoint.new(1, 0.25) }), Enabled = false }, ancla)

	-- visible: la interfaz de la ronda se está mostrando. camino: la pareja va hacia su base.
	-- izquierda y arriba: hasta dónde llegan (en AbsolutePosition) la ficha de equipo y los anuncios.
	function self.paso(deposito: any, visible: boolean, camino: boolean, izquierda: number, arriba: number)
		local camara = workspace.CurrentCamera
		local raiz = jugador.Character and jugador.Character:FindFirstChild("HumanoidRootPart")
		local hay = visible and typeof(deposito) == "Vector3" and camara ~= nil and raiz ~= nil and raiz:IsA("BasePart")
		local d = if hay then (raiz.Position - deposito).Magnitude else 0
		gui.Enabled = hay and d > CERCA
		guia.Enabled = gui.Enabled and camino
		if not gui.Enabled then
			return
		end
		metros.Text = `a {math.floor(d)} m`
		if camino then
			local suelo = deposito.Y - 1.7
			ancla.CFrame = CFrame.new(deposito.X, suelo, deposito.Z)
			local hacia = (deposito - raiz.Position) * Vector3.new(1, 0, 1)
			if hacia.Magnitude > 1 then
				-- La franja queda tumbada: su ancho sigue el eje X de los extremos.
				local marco = CFrame.lookAlong(Vector3.zero, hacia.Unit) * CFrame.Angles(0, math.rad(90), 0) * CFrame.Angles(math.rad(90), 0, 0)
				origen.WorldCFrame = marco + Vector3.new(raiz.Position.X, suelo, raiz.Position.Z) + hacia.Unit * 2
				destino.WorldCFrame = marco + Vector3.new(deposito.X, suelo, deposito.Z)
			end
		end
		local pantalla = camara.ViewportSize
		local p = camara:WorldToViewportPoint(deposito + Vector3.yAxis * ALTURA)
		local punto = Vector2.new(p.X, p.Y)
		if p.Z < 0 then
			punto = pantalla - punto
		end
		-- Zona libre: ni la ficha, ni los anuncios, ni el martillo o los controles táctiles.
		local borde = -gui.AbsolutePosition -- lo que ocupan la barra de Roblox y la muesca del teléfono
		local arribaLibre = arriba + borde.Y + 42
		local hastaX = pantalla.X - borde.X - 128
		local desde = Vector2.new(math.min(izquierda + borde.X + 124, hastaX - 8), arribaLibre)
		local hasta = Vector2.new(hastaX, math.max(pantalla.Y * 0.62, arribaLibre + 8))
		local centro = (desde + hasta) / 2
		local rel = punto - centro
		local minimo, maximo = desde - centro, hasta - centro
		local function pasa(v: number, desde: number, hasta: number): number
			return if v < 0 then v / desde else v / hasta
		end
		local exceso = math.max(pasa(rel.X, minimo.X, maximo.X), pasa(rel.Y, minimo.Y, maximo.Y))
		local fuera = p.Z < 0 or exceso > 1
		if fuera then
			rel = if rel.Magnitude < 1 then Vector2.new(0, maximo.Y) else rel / math.max(exceso, 1e-3)
		end
		grupo.Position = UDim2.fromOffset(centro.X + rel.X, centro.Y + rel.Y)
		local falta = punto - (centro + rel)
		local dir = if not fuera then Vector2.yAxis elseif p.Z < 0 or falta.Magnitude < 1 then rel.Unit else falta.Unit
		flecha.Position = UDim2.new(0.5, dir.X * 110, 0.5, dir.Y * 35)
		flecha.Rotation = math.deg(math.atan2(dir.Y, dir.X))
	end
	function self.destruir()
		ancla:Destroy()
		gui:Destroy()
	end
	return self
end

return SenalBase
