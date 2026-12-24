--!strict
-- Entradas de la ronda (Input Action System): Interactuar con E y Martillo con clic.
-- Elige el recurso más cercano para el aviso y envía la solicitud; el servidor la valida.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local partida = ReplicatedStorage:WaitForChild("Partida")
local Config = require(partida:WaitForChild("ConfigRonda"))
local accion = partida:WaitForChild("Accion") :: RemoteEvent
local Animaciones = require(script.Parent:WaitForChild("Animaciones"))
local jugador = Players.LocalPlayer

local Controles = {}
local JUGABLE = { Normal = true, Oculto = true, Frenesi = true }

local function enlazar(contexto: InputContext, nombre: string, teclas: { Enum.KeyCode }, boton: GuiButton): InputAction
	local a = Instance.new("InputAction")
	a.Name = nombre
	a.Type = Enum.InputActionType.Bool
	for _, tecla in teclas do
		local b = Instance.new("InputBinding")
		b.KeyCode = tecla
		b.Parent = a
	end
	local tactil = Instance.new("InputBinding")
	tactil.UIButton = boton
	tactil.Parent = a
	a.Parent = contexto
	return a
end

function Controles.nuevos(rondaId: string, estado: Configuration, interfaz: any)
	local contexto = Instance.new("InputContext")
	contexto.Name = "RondaGranja"
	local interactuar = enlazar(contexto, "Interactuar", { Enum.KeyCode.E, Enum.KeyCode.ButtonX }, interfaz.botonAccion)
	local martillo = enlazar(contexto, "Martillo", { Enum.KeyCode.MouseLeftButton, Enum.KeyCode.ButtonR2 }, interfaz.botonMartillo)
	-- Dentro de la ScreenGui persistente: lo que cuelga suelto de PlayerGui se borra al reaparecer.
	contexto.Parent = interfaz.gui

	local marca = Instance.new("Highlight")
	marca.FillTransparency, marca.OutlineColor = 0.75, Color3.fromRGB(255, 240, 190)
	marca.FillColor = Color3.fromRGB(255, 226, 150)
	marca.DepthMode = Enum.HighlightDepthMode.Occluded
	marca.Enabled = false
	marca.Parent = interfaz.gui

	local objetivo: number? = nil
	local entregar = false
	local espera = 0

	local function jugable(): (Model?, BasePart?)
		local personaje = jugador.Character
		local raiz = personaje and personaje:FindFirstChild("HumanoidRootPart")
		if not personaje or not raiz or not raiz:IsA("BasePart") or not JUGABLE[estado:GetAttribute("Fase")] or personaje:GetAttribute("Aturdido") then
			return nil, nil
		end
		return personaje, raiz
	end

	local function buscar()
		objetivo, entregar = nil, false
		local personaje, raiz = jugable()
		local pieza: BasePart? = nil
		local aviso: string? = nil
		if personaje and raiz then
			local miEquipo = jugador:GetAttribute("TeamId")
			local function distancia(teamId: any): number
				local d = estado:GetAttribute("Deposito_" .. tostring(teamId))
				return if typeof(d) == "Vector3" then (d - raiz.Position).Magnitude else math.huge
			end
			local margen = Config.Alcances.MargenCliente
			if personaje:GetAttribute("Carga") then
				entregar = distancia(miEquipo) <= Config.Alcances.Deposito - margen
				aviso = if entregar then "Guardar en tu base" else nil
			else
				local mejor = Config.Alcances.Recoger - margen
				for _, h in CollectionService:GetTagged("RecursoRonda") do
					if not h:IsA("BasePart") or not h:IsDescendantOf(workspace) then
						continue
					end
					local situacion, suyo = h:GetAttribute("Estado"), h:GetAttribute("Equipo")
					local d = (h.Position - raiz.Position).Magnitude
					if situacion == "Guardado" then
						if suyo == miEquipo or distancia(suyo) > Config.Alcances.Deposito - margen then
							continue
						end
					elseif situacion == "Rodando" and workspace:GetServerTimeNow() < ((h:GetAttribute("SalidaEn") or 0) :: number) then
						continue -- aún está en el nido
					elseif situacion ~= "Suelto" and situacion ~= "Rodando" then
						continue
					end
					if d < mejor or (situacion == "Guardado" and not pieza) then
						mejor, pieza = d, h
						objetivo = h:GetAttribute("RecursoId") :: number
						local clase = tostring(h:GetAttribute("Nombre") or "")
						aviso = (if situacion == "Guardado" then "Robar " else "Recoger ") .. clase
					end
				end
			end
		end
		marca.Adornee, marca.Enabled = pieza, pieza ~= nil
		local enlace = interactuar.PreferredBinding
		local tecla = if enlace and enlace.KeyCode ~= Enum.KeyCode.Unknown then UserInputService:GetStringForKeyCode(enlace.KeyCode) else ""
		interfaz.aviso(aviso, tecla)
	end

	interactuar.Pressed:Connect(function()
		buscar()
		if objetivo or entregar then
			accion:FireServer(rondaId, "Interactuar", objetivo)
		end
	end)
	martillo.Pressed:Connect(function()
		local personaje = jugable()
		local listo = workspace:GetServerTimeNow() >= ((jugador:GetAttribute("RecargaHasta") or 0) :: number)
		if personaje and listo and not personaje:GetAttribute("Carga") then
			Animaciones.golpe(personaje) -- respuesta inmediata; el acierto lo decide el servidor
			accion:FireServer(rondaId, "Golpear")
		end
	end)

	local self = {}
	function self.paso(dt: number)
		espera -= dt
		if espera <= 0 then
			espera = 0.1
			buscar()
		end
	end
	function self.destruir()
		contexto:Destroy()
		marca:Destroy()
	end
	return self
end

return Controles
