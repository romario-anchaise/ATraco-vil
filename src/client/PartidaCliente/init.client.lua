--!strict
-- Lado cliente de la partida. Sigue los atributos que publica el servidor y no decide nada:
--   EnCampo aparece (JUGAR llevó al jugador a la arena) -> cierra el menú.  Desaparece -> vuelve a abrirlo.
--   RondaId del jugador -> crea la interfaz y los controles de esa ronda, y los retira al cambiar.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local AmbienteArena = require(script:WaitForChild("AmbienteArena"))
local AvisoViento = require(script:WaitForChild("AvisoViento"))
local Animaciones = require(script:WaitForChild("Animaciones"))
local Controles = require(script:WaitForChild("Controles"))
local EsperaCampo = require(script:WaitForChild("EsperaCampo"))
local Interfaz = require(script:WaitForChild("Interfaz"))
local Intro = require(script:WaitForChild("Intro"))

local jugador = Players.LocalPlayer
local partida = ReplicatedStorage:WaitForChild("Partida")
local estado = partida:WaitForChild("Estado") :: Configuration
local evento = partida:WaitForChild("Evento") :: RemoteEvent
local menu = script.Parent:WaitForChild("MenuPrincipal") :: LocalScript
local cerrarMenu = menu:WaitForChild("Cerrar") :: BindableEvent

---------------------------------------------------------------- menú
local tapa = Instance.new("ScreenGui")
tapa.Name = "PartidaCortina"
tapa.ResetOnSpawn = false
tapa.DisplayOrder = 150
tapa.ScreenInsets = Enum.ScreenInsets.None
tapa.Enabled = false
local negro = Instance.new("Frame")
negro.Size = UDim2.fromScale(1, 1)
negro.BackgroundColor3 = Color3.new()
negro.BorderSizePixel = 0
negro.Parent = tapa
tapa.Parent = jugador:WaitForChild("PlayerGui")

local sincronizando = false
local function esperarMenu()
	local tope = os.clock() + 15
	while not menu:GetAttribute("Listo") and os.clock() < tope do
		task.wait()
	end
end
local function sincronizarMenu()
	if sincronizando then
		return
	end
	sincronizando = true
	while true do
		local dentro, abierto = jugador:GetAttribute("EnCampo") == true, menu:GetAttribute("Abierto") ~= false
		if dentro and abierto then
			esperarMenu()
			cerrarMenu:Fire()
			local tope = os.clock() + 5
			while menu:GetAttribute("Abierto") and os.clock() < tope do
				task.wait()
			end
		elseif not dentro and not abierto then
			tapa.Enabled = true
			-- Reactivar el script vuelve a ejecutar el menú desde el principio.
			menu.Enabled = false
			-- Si se salió antes de que terminara el fundido de entrada, su cortina se quedaría puesta.
			local cortina = jugador.PlayerGui:FindFirstChild("MenuFundido")
			if cortina then
				cortina:Destroy()
			end
			menu:SetAttribute("Abierto", true)
			menu:SetAttribute("Listo", false)
			menu.Enabled = true
			esperarMenu()
			tapa.Enabled = false
		else
			break
		end
	end
	sincronizando = false
end
jugador:GetAttributeChangedSignal("EnCampo"):Connect(sincronizarMenu)

---------------------------------------------------------------- ronda
type Sesion = { interfaz: any, controles: any, intro: any }
local sesion: Sesion? = nil
local equipoSesion: any = nil
local function cerrarSesion()
	if sesion then
		sesion.intro.destruir()
		sesion.controles.destruir()
		sesion.interfaz.destruir()
		sesion = nil
	end
end
local function abrirSesion()
	cerrarSesion()
	local rondaId = jugador:GetAttribute("RondaId")
	equipoSesion = jugador:GetAttribute("TeamId")
	if type(rondaId) == "string" and equipoSesion then
		local interfaz = Interfaz.nueva(estado)
		sesion = { interfaz = interfaz, controles = Controles.nuevos(rondaId, estado, interfaz), intro = Intro.nueva(estado, interfaz) }
	end
end
jugador:GetAttributeChangedSignal("RondaId"):Connect(abrirSesion)
-- Antes de empezar, el servidor puede juntar en otra pareja a quien se quedó solo.
jugador:GetAttributeChangedSignal("TeamId"):Connect(function()
	if jugador:GetAttribute("RondaId") and jugador:GetAttribute("TeamId") ~= equipoSesion then
		abrirSesion()
	end
end)
evento.OnClientEvent:Connect(function(tipo: string, datos: any)
	if sesion then
		sesion.interfaz.evento(tipo, datos)
	end
end)

---------------------------------------------------------------- efectos
-- El ambiente vive mientras haya un mapa activo cargado en este cliente.
CollectionService:GetInstanceAddedSignal("ArenaAnimal"):Connect(AmbienteArena.iniciar)
CollectionService:GetInstanceRemovedSignal("ArenaAnimal"):Connect(AmbienteArena.detener)
for _, animal in CollectionService:GetTagged("ArenaAnimal") do
	AmbienteArena.iniciar(animal)
end
Animaciones.iniciar()
AvisoViento.iniciar(estado)

RunService.PreRender:Connect(function(dt)
	AmbienteArena.paso(dt, if jugador:GetAttribute("RondaId") then estado:GetAttribute("Fase") else nil)
	EsperaCampo.paso()
	if sesion then
		sesion.intro.paso()
		sesion.controles.paso(dt)
		sesion.interfaz.paso(dt)
	end
end)

abrirSesion()
sincronizarMenu()
