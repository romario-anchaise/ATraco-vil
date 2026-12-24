--!strict
-- Prepara al personaje para la ronda y lo deja como estaba al salir: velocidad, salto, martillo y marca de equipo.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Partida"):WaitForChild("ConfigRonda"))
local Martillo = require(script.Parent.Martillo)
local Movimiento = require(script.Parent.Movimiento)

local Personaje = {}

local ETIQUETA = "PersonajeRonda" -- la usan las animaciones del cliente
local TEMPORALES = { "Equipo", "Carga", "Golpe", "Aturdido", "Impacto", "InmuneHasta", "Lugar" }

local function humanoideDe(p: any): (Model?, Humanoid?)
	local personaje: Model? = p.Character
	return personaje, if personaje then personaje:FindFirstChildOfClass("Humanoid") else nil
end

function Personaje.preparar(p: any, teamId: string)
	local personaje, humanoide = humanoideDe(p)
	if not personaje or not humanoide then
		return
	end
	local color = Config.Equipos[teamId].Color
	personaje:SetAttribute("Equipo", teamId)
	CollectionService:AddTag(personaje, ETIQUETA)
	local marca = personaje:FindFirstChild("MarcaEquipo") or Instance.new("Highlight")
	local h = marca :: Highlight
	h.Name = "MarcaEquipo"
	h.FillTransparency, h.OutlineTransparency = 1, 0.15
	h.OutlineColor = color
	h.DepthMode = Enum.HighlightDepthMode.Occluded
	h.Parent = personaje
	Martillo.equipar(personaje, color)
end

function Personaje.restaurar(p: any)
	Movimiento.restaurar(p)
	p:SetAttribute("RecargaHasta", nil)
	local personaje = p.Character
	if personaje then
		Martillo.quitar(personaje)
		local marca = personaje:FindFirstChild("MarcaEquipo")
		if marca then
			marca:Destroy()
		end
		for _, nombre in TEMPORALES do
			personaje:SetAttribute(nombre, nil)
		end
		CollectionService:RemoveTag(personaje, ETIQUETA)
	end
end

return Personaje
