--!strict
-- HERRAMIENTA DE DESARROLLO (solo Studio). Panel abajo a la izquierda:
--   GRANJA / VOLCÁN / PRADERA: carga ese mapa y entra a recorrerlo, sin ronda. Durante una ronda, la termina antes.
--   RONDA CON BOTS: juega una ronda en el mapa que se visita; faltan participantes hasta cuatro, se simulan.
--   RECARGAR: vuelve a crear el mapa visitado.  VOLVER AL MENÚ: sale (en una ronda equivale a abandonarla).
--   COMPLETAR COLA CON BOTS: en el menú (entra al campo) o esperando en él, completa hasta cuatro participantes.
-- PartidaCliente abre y cierra el menú; aquí solo se envían las solicitudes.
-- Para ocultarla, pon en false el atributo Activa de este script y el de ServerScriptService.Partida.DevArena.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

if not RunService:IsStudio() or script:GetAttribute("Activa") == false then
	return
end
local remote = ReplicatedStorage:WaitForChild("Partida"):WaitForChild("DevArena", 10) :: RemoteFunction?
if not remote then
	return
end
local jugador = Players.LocalPlayer
local menu = script.Parent:WaitForChild("MenuPrincipal") :: LocalScript

local gui = Instance.new("ScreenGui")
gui.Name = "DevArena"
gui.ResetOnSpawn = false
gui.DisplayOrder = 200
local negro = Instance.new("Frame")
negro.Name = "Cortina"
negro.Size = UDim2.fromScale(3, 3)
negro.Position = UDim2.fromScale(-1, -1)
negro.BackgroundColor3 = Color3.new()
negro.Visible = false
negro.Parent = gui
local lista = Instance.new("Frame")
lista.Name = "Botones"
lista.AnchorPoint = Vector2.new(0, 1)
lista.Position = UDim2.new(0, 8, 1, -6)
lista.Size = UDim2.fromOffset(300, 60)
lista.BackgroundTransparency = 1
lista.Parent = gui
local orden = Instance.new("UIListLayout")
orden.FillDirection = Enum.FillDirection.Horizontal
orden.VerticalAlignment = Enum.VerticalAlignment.Bottom
orden.SortOrder = Enum.SortOrder.LayoutOrder
orden.Padding = UDim.new(0, 4)
orden.Wraps = true
orden.Parent = lista

local NORMAL, ELEGIDO = Color3.fromRGB(38, 20, 64), Color3.fromRGB(112, 62, 190)
local n = 0
local function boton(nombre: string, texto: string, ancho: number): TextButton
	local b = Instance.new("TextButton")
	n += 1
	b.LayoutOrder = n
	b.Name = nombre
	b.Text = texto
	b.Size = UDim2.fromOffset(ancho, 28)
	b.BackgroundColor3 = NORMAL
	b.BackgroundTransparency = 0.15
	b.TextColor3 = Color3.fromRGB(226, 206, 255)
	b.TextSize = 12
	b.Font = Enum.Font.GothamBold
	b.Parent = lista
	return b
end
local MAPAS = { { id = "Granja", texto = "DEV: GRANJA" }, { id = "Volcan", texto = "DEV: VOLCÁN" }, { id = "Pradera", texto = "DEV: PRADERA" } }
local mapas: { [string]: TextButton } = {}
for _, m in MAPAS do
	mapas[m.id] = boton(m.id, m.texto, 97)
end
local ronda = boton("Ronda", "RONDA CON BOTS", 112)
local recargar = boton("Recargar", "RECARGAR", 72)
local volver = boton("Volver", "VOLVER AL MENÚ", 108)
local bots = boton("Bots", "COMPLETAR COLA CON BOTS", 200)

local ocupado = false
local elegido: string? = nil
-- También cuenta si se entró con el botón JUGAR.
local function enArena(): boolean
	return jugador:GetAttribute("EnCampo") == true
end
local function pintar()
	local dentro, jugando = enArena(), jugador:GetAttribute("RondaId") ~= nil
	elegido = if dentro then elegido else nil
	ronda.Visible = dentro and not jugando
	recargar.Visible = dentro and not jugando
	volver.Visible = dentro
	bots.Visible = not dentro or jugador:GetAttribute("EnCola") == true
	for id, b in mapas do
		b.BackgroundColor3 = if dentro and id == elegido then ELEGIDO else NORMAL
	end
end
pintar()
jugador:GetAttributeChangedSignal("EnCampo"):Connect(pintar)
jugador:GetAttributeChangedSignal("EnCola"):Connect(pintar)
jugador:GetAttributeChangedSignal("RondaId"):Connect(pintar)

local function pedir(accion: string, mapa: string?): boolean
	local ok, listo, err = pcall(function()
		return (remote :: RemoteFunction):InvokeServer(accion, mapa)
	end)
	if not ok or not listo then
		warn(`[DevArena] {accion}: {if ok then err else listo}`)
		return false
	end
	return true
end
-- Una solicitud a la vez. La cortina tapa el cambio de mapa cuando ya se está dentro.
local function hacer(cortina: boolean, accion: () -> ())
	if ocupado or (menu:GetAttribute("Abierto") and not menu:GetAttribute("Listo")) then
		return -- otra solicitud en curso, o el menú todavía está entrando
	end
	ocupado = true
	negro.Visible = cortina
	task.wait()
	accion()
	pintar()
	negro.Visible = false
	ocupado = false
end

for id, b in mapas do
	b.Activated:Connect(function()
		hacer(enArena(), function()
			if pedir("Entrar", id) then
				elegido = id
			end
			if negro.Visible then
				task.wait(0.4)
			end
		end)
	end)
end
ronda.Activated:Connect(function()
	hacer(false, function()
		pedir("Ronda")
	end)
end)
recargar.Activated:Connect(function()
	hacer(true, function()
		pedir("Recargar")
		task.wait(0.4)
	end)
end)
volver.Activated:Connect(function()
	hacer(false, function()
		pedir("Salir")
	end)
end)
bots.Activated:Connect(function()
	pedir("Bots")
end)

gui.Parent = jugador:WaitForChild("PlayerGui")
