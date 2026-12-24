--!strict
-- Menú principal de Asalto de Vil sobre la granja real. Todo es local al jugador.
-- Encuadre editable en los Atributos de este script. Destino de JUGAR: módulo ConexionPartida.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local AvatarMenu = require(script:WaitForChild("AvatarMenu"))
local ConexionPartida = require(script:WaitForChild("ConexionPartida"))

-- Estado para otros scripts: Abierto elige el perfil de luz (VistaLuz); Listo, si ya acepta clics.
script:SetAttribute("Listo", false)
script:SetAttribute("Abierto", true)

-- Rastro en la consola de Studio: cuándo se abre el menú y qué lo cierra.
local function anotar(texto: string)
	if RunService:IsStudio() then
		print("[MenuPrincipal] " .. texto)
	end
end

local jugador = Players.LocalPlayer
local playerGui = jugador:WaitForChild("PlayerGui")

local CREMA = Color3.fromRGB(246, 230, 200)
local AMBAR = Color3.fromRGB(196, 116, 18)
local AMBAR_BORDE = Color3.fromRGB(255, 176, 64)
local OSCURO = Color3.fromRGB(24, 19, 16)
local FUENTE = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Bold)
local PASO_CAMARA = "MenuPrincipalCamara"

local function cfg(nombre: string, defecto: number): number
	local v = script:GetAttribute(nombre)
	return if typeof(v) == "number" then v else defecto
end

local function crear(clase: string, props: { [string]: any }, padre: Instance?): any
	local o = Instance.new(clase)
	for k, v in props do
		(o :: any)[k] = v
	end
	o.Parent = padre
	return o
end

---------------------------------------------------------------- interfaz
local fondo = crear("ScreenGui", { Name = "MenuFondo", ResetOnSpawn = false, DisplayOrder = 10, ScreenInsets = Enum.ScreenInsets.None }, playerGui)
local sombra = crear("Frame", { Name = "Sombra", BackgroundColor3 = Color3.fromRGB(6, 6, 9), BorderSizePixel = 0 }, fondo)
local degradado = crear("UIGradient", {}, sombra)
local cortina = crear("ScreenGui", { Name = "MenuFundido", ResetOnSpawn = false, DisplayOrder = 100, ScreenInsets = Enum.ScreenInsets.None }, playerGui)
local negro = crear("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(), BorderSizePixel = 0 }, cortina)

local gui = crear("ScreenGui", { Name = "MenuPrincipal", ResetOnSpawn = false, DisplayOrder = 20, ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, playerGui)
local panel = crear("Frame", { Name = "Panel", BackgroundTransparency = 1 }, gui)

local function texto(props: { [string]: any }, padre: Instance, maximo: number): TextLabel
	local t = crear("TextLabel", { BackgroundTransparency = 1, FontFace = FUENTE, TextColor3 = CREMA, TextScaled = true }, padre)
	for k, v in props do
		t[k] = v
	end
	crear("UITextSizeConstraint", { MaxTextSize = maximo, MinTextSize = 9 }, t)
	return t
end

local titulo = texto({ Name = "Titulo", Text = "ASALTO DE VIL", FontFace = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Heavy) }, panel, 96)
crear("UIStroke", { Color = Color3.fromRGB(30, 18, 10), Thickness = 2, Transparency = 0.35 }, titulo)
local adorno = crear("Frame", { Name = "Adorno", BackgroundTransparency = 1 }, panel)
for i, x in { 0, 0.57 } do
	local linea = crear("Frame", { Size = UDim2.new(0.43, 0, 0, 2), Position = UDim2.fromScale(x, 0.55), BackgroundColor3 = CREMA, BorderSizePixel = 0 }, adorno)
	crear("UIGradient", { Transparency = if i == 1 then NumberSequence.new(1, 0.1) else NumberSequence.new(0.1, 1) }, linea)
end
-- Pequeño granero dibujado con marcos.
local icono = crear("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), SizeConstraint = Enum.SizeConstraint.RelativeYY, BackgroundTransparency = 1 }, adorno)
crear("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromScale(0.56, 0.56), Rotation = 45, BackgroundColor3 = CREMA, BorderSizePixel = 0 }, icono)
crear("Frame", { Position = UDim2.fromScale(0.14, 0.42), Size = UDim2.fromScale(0.72, 0.5), BackgroundColor3 = CREMA, BorderSizePixel = 0 }, icono)
local puerta = crear("Frame", { Position = UDim2.fromScale(0.32, 0.55), Size = UDim2.fromScale(0.36, 0.37), BackgroundColor3 = OSCURO, BorderSizePixel = 0, ClipsDescendants = true }, icono)
for _, r in { 45, -45 } do
	crear("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1.5, 0, 0, 2), Rotation = r, BackgroundColor3 = CREMA, BorderSizePixel = 0 }, puerta)
end

local function boton(nombre: string, etiqueta: string, principal: boolean, padre: Instance): TextButton
	local b = crear("TextButton", {
		Name = nombre, Text = "", AutoButtonColor = false, BorderSizePixel = 0,
		BackgroundColor3 = if principal then AMBAR else OSCURO, BackgroundTransparency = if principal then 0.05 else 0.2,
	}, padre)
	crear("UICorner", { CornerRadius = UDim.new(0, 8) }, b)
	local borde = crear("UIStroke", { Color = if principal then AMBAR_BORDE else Color3.fromRGB(112, 94, 74), Thickness = if principal then 2.5 else 1.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, b)
	texto({ Name = "Texto", Text = etiqueta, Size = UDim2.fromScale(0.86, 0.62), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) }, b, if principal then 44 else 34)
	local color = b.BackgroundColor3
	local function resaltar(si: boolean)
		TweenService:Create(b, TweenInfo.new(0.15), { BackgroundColor3 = if si then color:Lerp(AMBAR_BORDE, if principal then 0.35 else 0.18) else color }):Play()
		TweenService:Create(borde, TweenInfo.new(0.15), { Color = if si or principal then AMBAR_BORDE else Color3.fromRGB(112, 94, 74) }):Play()
	end
	b.MouseEnter:Connect(function() resaltar(true) end)
	b.MouseLeave:Connect(function() resaltar(false) end)
	b.SelectionGained:Connect(function() resaltar(true) end)
	b.SelectionLost:Connect(function() resaltar(false) end)
	return b
end

local principal = crear("Frame", { Name = "Principal", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }, panel)
local bJugar = boton("Jugar", "JUGAR", true, principal)
local bAjustes = boton("Ajustes", "AJUSTES", false, principal)
local bCreditos = boton("Creditos", "CRÉDITOS", false, principal)

local ajustes = crear("Frame", { Name = "PanelAjustes", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Visible = false }, panel)
local bViento = boton("Viento", "", false, ajustes)
local bGestos = boton("Gestos", "", false, ajustes)
local bVolver1 = boton("Volver", "VOLVER", true, ajustes)

local creditos = crear("Frame", { Name = "PanelCreditos", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Visible = false }, panel)
local tarjeta = crear("Frame", { Name = "Tarjeta", BackgroundColor3 = OSCURO, BackgroundTransparency = 0.2, BorderSizePixel = 0 }, creditos)
crear("UICorner", { CornerRadius = UDim.new(0, 8) }, tarjeta)
local tCreditos = texto({ Text = "ASALTO DE VIL", Size = UDim2.fromScale(0.88, 0.8), Position = UDim2.fromScale(0.06, 0.1), TextWrapped = true }, tarjeta, 24)
local bVolver2 = boton("Volver", "VOLVER", true, creditos)

local aviso = texto({ Name = "Aviso", Text = "No se pudo entrar al campo", BackgroundColor3 = OSCURO, BackgroundTransparency = 0, ZIndex = 5, Visible = false }, panel, 24)
crear("UICorner", { CornerRadius = UDim.new(0, 8) }, aviso)
crear("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12), PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6) }, aviso)

local function acomodar()
	local w, h = gui.AbsoluteSize.X, gui.AbsoluteSize.Y
	if w < 1 or h < 1 then
		return
	end
	local vertical = h > w
	local pw = if vertical then math.min(w * 0.82, 440) else math.clamp(w * 0.3, 210, 560)
	local hJ = math.clamp(h * 0.105, 48, 104)
	local hB = math.clamp(h * 0.088, 44, 88)
	local sep = math.clamp(h * 0.03, 8, 30)
	if vertical then
		hJ, hB, sep = 60, 50, 12
	end
	local hT, hA = pw * 0.17, math.clamp(pw * 0.11, 22, 54)
	local cima = hT + hA + sep * 1.4
	local alto = cima + hJ + hB * 2 + sep * 2
	panel.Size = UDim2.fromOffset(pw, alto)
	panel.Position = if vertical then UDim2.fromOffset((w - pw) / 2, h - alto - 28) else UDim2.fromOffset(w * 0.055, math.max((h - alto) / 2, 8))
	titulo.Size, titulo.Position = UDim2.fromOffset(pw, hT), UDim2.new()
	adorno.Size, adorno.Position = UDim2.fromOffset(pw, hA), UDim2.fromOffset(0, hT)
	local function fila(o: GuiObject, y: number, alt: number)
		o.Size, o.Position = UDim2.fromOffset(pw, alt), UDim2.fromOffset(0, y)
	end
	fila(bJugar, cima, hJ)
	fila(bAjustes, cima + hJ + sep, hB)
	fila(bCreditos, cima + hJ + hB + sep * 2, hB)
	fila(bViento, cima, hB)
	fila(bGestos, cima + hB + sep, hB)
	fila(bVolver1, cima + hB * 2 + sep * 2, hJ)
	fila(tarjeta, cima, hB * 2 + sep)
	fila(bVolver2, cima + hB * 2 + sep * 2, hJ)
	fila(aviso, cima + hJ + sep, hB)
	if vertical then
		sombra.AnchorPoint, sombra.Position, sombra.Size = Vector2.new(0, 1), UDim2.fromScale(0, 1), UDim2.fromScale(1, 0.62)
		degradado.Rotation = -90
	else
		sombra.AnchorPoint, sombra.Position, sombra.Size = Vector2.zero, UDim2.new(), UDim2.fromScale(0.62, 1)
		degradado.Rotation = 0
	end
	degradado.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(0.5, 0.55), NumberSequenceKeypoint.new(1, 1),
	})
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(acomodar)
acomodar()

---------------------------------------------------------------- escena
-- La camioneta se gira solo en este cliente mientras dura el menú, para verla en tres cuartos
-- con el granero detrás. Al cerrar vuelve a su sitio exacto. GiroCamioneta = 0 la deja como en el mapa.
local piezasCamioneta: { BasePart } = {}
local sitioCamioneta: { CFrame } = {}

local function buscarSitio(): AvatarMenu.Sitio
	-- Pedir la zona evita que falten piezas por streaming (el jugador aparece a unos 120 studs).
	task.spawn(function()
		pcall(function()
			jugador:RequestStreamAroundAsync(Vector3.new(-60, 4, 111), 8)
		end)
	end)
	local granja = workspace:WaitForChild("GranjaNocturna")
	local camioneta = granja:WaitForChild("CamionetaVieja")
	local cabina = camioneta:WaitForChild("CabinaBaja") :: BasePart
	local morro = camioneta:WaitForChild("Morro") :: BasePart
	local normal = -cabina.CFrame.RightVector
	local frente = (morro.Position - cabina.Position) * Vector3.new(1, 0, 1)
	frente = (frente - normal * frente:Dot(normal)).Unit
	local origen = cabina.Position + normal * (cabina.Size.X / 2) + frente * cfg("AvatarSobrePuerta", 0.1)
	local giro = CFrame.new(origen) * CFrame.Angles(0, math.rad(cfg("GiroCamioneta", 50)), 0) * CFrame.new(-origen)
	local girados: { CFrame } = {}
	for _, d in camioneta:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(piezasCamioneta, d)
			table.insert(sitioCamioneta, d.CFrame)
			table.insert(girados, giro * d.CFrame)
		end
	end
	workspace:BulkMoveTo(piezasCamioneta, girados, Enum.BulkMoveMode.FireCFrameChanged)
	normal, frente = giro:VectorToWorldSpace(normal), giro:VectorToWorldSpace(frente)
	local filtro = RaycastParams.new()
	filtro.FilterType = Enum.RaycastFilterType.Include
	filtro.FilterDescendantsInstances = { workspace.Terrain }
	-- Mientras el terreno llega por streaming, el rayo no toca nada o toca una versión tosca más baja.
	-- Solo vale una medida cercana a la altura conocida del patio (atributo AlturaSuelo).
	local altura = cfg("AlturaSuelo", 0.3)
	local tope = os.clock() + 4
	repeat
		local suelo = workspace:Raycast(origen + normal + Vector3.yAxis * 3, Vector3.yAxis * -12, filtro)
		if suelo and math.abs(suelo.Position.Y - altura) < 0.15 then
			altura = suelo.Position.Y
			break
		end
		task.wait(0.1)
	until os.clock() > tope
	origen = Vector3.new(origen.X, altura, origen.Z)
	local granero = granja:WaitForChild("Granero")
	local riel = granero:FindFirstChild("RielPuerta")
	return {
		origen = origen, normal = normal, frente = frente,
		camara = origen + normal * cfg("CamaraDistancia", 9) + frente * cfg("CamaraHaciaMorro", 11.3) + Vector3.yAxis * cfg("CamaraAltura", 4.6),
		granero = if riel and riel:IsA("BasePart") then riel.Position else (granero :: Model):GetPivot().Position,
	}
end

local sitio = buscarSitio()
local camara = workspace.CurrentCamera
local fovOriginal = camara.FieldOfView

-- Mira de forma que el avatar caiga siempre en el mismo punto de la pantalla, sea cual sea su proporción.
local function encuadre(): (CFrame, number)
	local vp = camara.ViewportSize
	local aspecto = vp.X / math.max(vp.Y, 1)
	local vertical = aspecto < 1
	local fov = if vertical then 68 else cfg("CampoVision", 66)
	local nx = if vertical then 0.6 else cfg("AvatarPantallaX", 0.77)
	local ny = if vertical then 0.31 else cfg("AvatarPantallaY", 0.6)
	local k = math.tan(math.rad(fov / 2))
	local dx, dy = (2 * nx - 1) * k * aspecto, (1 - 2 * ny) * k
	local v = (sitio.origen + sitio.normal * 0.9 + Vector3.yAxis * 2.7 - sitio.camara).Unit
	local largo = math.sqrt(dx * dx + dy * dy + 1)
	local cabeceo = math.asin(math.clamp(largo * v.Y / math.sqrt(1 + dy * dy), -1, 1)) - math.atan(dy)
	local fondoZ = math.cos(cabeceo) - dy * math.sin(cabeceo)
	local giro = math.atan2(-v.X, -v.Z) + math.atan2(dx, fondoZ)
	return CFrame.new(sitio.camara) * CFrame.Angles(0, giro, 0) * CFrame.Angles(cabeceo, 0, 0), fov
end

---------------------------------------------------------------- bloqueo del jugador
local abierto, ocupado = true, true
-- Admite el PlayerModule actual (StarterPlayer, con InputContext) y el clásico (PlayerScripts, con GetControls).
local moduloJugador: Instance? = StarterPlayer:FindFirstChild("PlayerModule")
	or jugador:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule", 5)
local api: any = nil
if moduloJugador then
	local ok, r = pcall(require, moduloJugador :: any)
	api = if ok then r else nil
end
local controles: any = nil
if api and api.GetControls then
	controles = api:GetControls()
end
local contextos: { [InputContext]: boolean } = {}
local vigias: { RBXScriptConnection } = {}
local function bloquear(si: boolean)
	if api and type(api.ControlModule) == "table" then
		api.ControlModule.Enabled = not si
	end
	if controles then
		if si then controles:Disable() else controles:Enable() end
	end
	if si then
		local grupo = moduloJugador and moduloJugador:FindFirstChild("InputContexts")
		for _, c in (if grupo then grupo:GetChildren() else {}) do
			if c:IsA("InputContext") and contextos[c] == nil then
				contextos[c] = c.Enabled
				c.Enabled = false
				-- Si el motor reactiva un contexto (p. ej. al reaparecer), se anota y se vuelve a apagar.
				table.insert(vigias, c:GetPropertyChangedSignal("Enabled"):Connect(function()
					if c.Enabled then
						contextos[c] = true
						c.Enabled = false
					end
				end))
			end
		end
	else
		for _, v in vigias do
			v:Disconnect()
		end
		for c, activo in contextos do
			c.Enabled = activo
		end
	end
end
bloquear(true)
local avisosActivos = ProximityPromptService.Enabled
ProximityPromptService.Enabled = false
local NUCLEO = { Enum.CoreGuiType.PlayerList, Enum.CoreGuiType.Backpack, Enum.CoreGuiType.Health, Enum.CoreGuiType.EmotesMenu }
local nucleoPrevio: { [Enum.CoreGuiType]: boolean } = {}
for _, tipo in NUCLEO do
	nucleoPrevio[tipo] = StarterGui:GetCoreGuiEnabled(tipo)
	StarterGui:SetCoreGuiEnabled(tipo, false)
end
RunService:BindToRenderStep(PASO_CAMARA, Enum.RenderPriority.Camera.Value + 1, function()
	camara = workspace.CurrentCamera
	local cf, fov = encuadre()
	camara.CameraType = Enum.CameraType.Scriptable
	camara.CFrame, camara.FieldOfView, camara.Focus = cf, fov, CFrame.new(sitio.origen)
end)
-- Si el personaje reaparece con el menú abierto, los controles siguen bloqueados.
local reaparicion = jugador.CharacterAdded:Connect(function()
	task.wait()
	if abierto then
		bloquear(true)
	end
end)

---------------------------------------------------------------- avatar
local carpeta = crear("Folder", { Name = "EscenaMenu" }, workspace)
-- Relleno cálido muy tenue, solo mientras el menú está abierto, para que la cara no quede a contraluz.
local soporteLuz = crear("Part", { Name = "LuzMenu", Anchored = true, CanCollide = false, CanTouch = false, CanQuery = false, Transparency = 1, Size = Vector3.one * 0.2,
	Position = sitio.origen + sitio.normal * 6 + sitio.frente * 5 + Vector3.yAxis * 6 }, carpeta)
crear("PointLight", { Color = Color3.fromRGB(255, 190, 120), Brightness = cfg("LuzAvatar", 0.9), Range = 13, Shadows = false }, soporteLuz)

local avatar: any = nil
local gestosActivos = true
task.spawn(function()
	local personaje = jugador.Character or jugador.CharacterAdded:Wait()
	personaje:WaitForChild("HumanoidRootPart")
	local limite = os.clock() + 12
	while abierto and not jugador:HasAppearanceLoaded() and os.clock() < limite do
		task.wait(0.1)
	end
	task.wait(0.3)
	if not abierto then
		return
	end
	local ok, r = pcall(AvatarMenu.crear, jugador.Character or personaje, sitio, carpeta)
	if ok then
		avatar = r
		avatar.gestosActivos = gestosActivos
	else
		warn("[MenuPrincipal] No se pudo crear el avatar del menú: " .. tostring(r))
	end
end)

---------------------------------------------------------------- comportamiento
local function fundir(a: number, t: number)
	local tw = TweenService:Create(negro, TweenInfo.new(t, Enum.EasingStyle.Quad), { BackgroundTransparency = a })
	tw:Play()
	tw.Completed:Wait()
end
local function enfocar(b: GuiButton)
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		GuiService.SelectedObject = b
	end
end
local function mostrar(cual: Frame, foco: GuiButton)
	principal.Visible, ajustes.Visible, creditos.Visible = cual == principal, cual == ajustes, cual == creditos
	aviso.Visible = false
	enfocar(foco)
end

local viento = jugador:WaitForChild("PlayerScripts"):FindFirstChild("AmbienteViento")
-- La base se guarda aparte: si el menú se reabre con viento suave, no se reduce dos veces.
local vientoBase = if viento then (viento:GetAttribute("IntensidadBase") or viento:GetAttribute("IntensidadViento") or 1) :: number else 1
local vientoSuave = viento ~= nil and viento:GetAttribute("IntensidadBase") ~= nil and viento:GetAttribute("IntensidadViento") ~= vientoBase
if viento then
	viento:SetAttribute("IntensidadBase", vientoBase)
end
local function textosAjustes()
	(bViento:FindFirstChild("Texto") :: TextLabel).Text = "VIENTO: " .. (if vientoSuave then "SUAVE" else "NORMAL");
	(bGestos:FindFirstChild("Texto") :: TextLabel).Text = "GESTOS: " .. (if gestosActivos then "SÍ" else "NO")
end
textosAjustes()
bViento.Visible = viento ~= nil

bAjustes.Activated:Connect(function() if not ocupado then mostrar(ajustes, bVolver1) end end)
bCreditos.Activated:Connect(function() if not ocupado then mostrar(creditos, bVolver2) end end)
bVolver1.Activated:Connect(function() mostrar(principal, bAjustes) end)
bVolver2.Activated:Connect(function() mostrar(principal, bCreditos) end)
bViento.Activated:Connect(function()
	vientoSuave = not vientoSuave
	if viento then
		viento:SetAttribute("IntensidadViento", if vientoSuave then vientoBase * 0.4 else vientoBase)
	end
	textosAjustes()
end)
bGestos.Activated:Connect(function()
	gestosActivos = not gestosActivos
	if avatar then
		avatar.gestosActivos = gestosActivos
	end
	textosAjustes()
end)
task.spawn(function()
	local ok, nombre = pcall(function()
		return if game.CreatorType == Enum.CreatorType.User then Players:GetNameFromUserIdAsync(game.CreatorId) else game:GetService("GroupService"):GetGroupInfoAsync(game.CreatorId).Name
	end)
	tCreditos.Text = "ASALTO DE VIL" .. (if ok then "\nCreado por " .. nombre else "") .. "\nHecho en Roblox Studio"
end)

local function cerrar()
	abierto = false
	script:SetAttribute("Listo", false)
	reaparicion:Disconnect()
	RunService:UnbindFromRenderStep(PASO_CAMARA)
	if avatar then
		avatar.destruir()
	end
	carpeta:Destroy()
	fondo:Destroy()
	gui:Destroy()
	workspace:BulkMoveTo(piezasCamioneta, sitioCamioneta, Enum.BulkMoveMode.FireCFrameChanged)
	GuiService.SelectedObject = nil
	for tipo, activo in nucleoPrevio do
		StarterGui:SetCoreGuiEnabled(tipo, activo)
	end
	ProximityPromptService.Enabled = avisosActivos
	camara.FieldOfView = fovOriginal
	camara.CameraType = Enum.CameraType.Custom
	local humanoide = jugador.Character and jugador.Character:FindFirstChildOfClass("Humanoid")
	if humanoide then
		camara.CameraSubject = humanoide
	end
	bloquear(false)
	script:SetAttribute("Abierto", false)
end

local function solicitar(pedido: () -> boolean)
	if ocupado then
		return
	end
	ocupado = true
	aviso.Visible = false
	local ok, listo = pcall(pedido)
	if not ok then
		warn("[MenuPrincipal] ConexionPartida falló: " .. tostring(listo))
	end
	ocupado = false
	if abierto and (not ok or not listo) and principal.Visible then
		aviso.Visible = true
		task.delay(3, function()
			aviso.Visible = false
		end)
	end
end
bJugar.Activated:Connect(function()
	anotar("JUGAR pulsado")
	solicitar(ConexionPartida.entrar)
end)

-- Lo pide PartidaCliente cuando el servidor lleva al jugador a la arena. La pantalla sigue en negro hasta llegar.
local cerrando = false
script:WaitForChild("Cerrar").Event:Connect(function()
	if cerrando or not abierto then
		return
	end
	cerrando = true
	while ocupado do
		task.wait()
	end
	ocupado = true
	anotar("Cerrado: entra en la arena")
	fundir(0, 0.35)
	cerrar()
	local tope = os.clock() + 10
	while not jugador:GetAttribute("EnArena") and os.clock() < tope do
		task.wait()
	end
	task.wait(0.4)
	-- La vista empieza detrás del personaje, hacia donde mira.
	local raiz = jugador.Character and jugador.Character:FindFirstChild("HumanoidRootPart")
	if raiz and raiz:IsA("BasePart") and camara.CameraType == Enum.CameraType.Custom then
		camara.CFrame = CFrame.lookAt(raiz.Position - raiz.CFrame.LookVector * 12 + Vector3.yAxis * 5, raiz.Position + Vector3.yAxis * 1.5)
	end
	fundir(1, 0.45)
	cortina:Destroy()
end)

-- Entrada: espera un momento al avatar, pero nunca bloquea el menú.
local limite = os.clock() + 6
while not avatar and os.clock() < limite do
	task.wait(0.05)
end
task.wait(0.2)
fundir(1, 0.6)
ocupado = false
script:SetAttribute("Listo", true)
anotar("Abierto")
enfocar(bJugar)
