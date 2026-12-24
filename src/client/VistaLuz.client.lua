--!strict
-- Aplica el perfil de iluminación de la vista actual, solo en este cliente.
-- Con el menú abierto siempre manda Menu; si no, el perfil que el servidor asigna en PerfilLuz.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local partida = ReplicatedStorage:WaitForChild("Partida")
local LightingProfiles = require(partida:WaitForChild("LightingProfiles"))
local estado = partida:WaitForChild("Estado")
local jugador = Players.LocalPlayer
local menu = script.Parent:WaitForChild("MenuPrincipal")

local actual: string? = nil
local function actualizar()
	local asignado = jugador:GetAttribute("PerfilLuz")
	local perfil = if menu:GetAttribute("Abierto") or type(asignado) ~= "string" then "Menu" else asignado
	-- En Frenesí se usa la variante <perfil>Frenesi, si existe, y se llega a ella con una transición.
	local variante = perfil .. "Frenesi"
	if perfil ~= "Menu" and jugador:GetAttribute("RondaId") and estado:GetAttribute("Fase") == "Frenesi" and LightingProfiles.Profiles[variante] then
		perfil = variante
	end
	if perfil ~= actual then
		local suave = actual ~= nil and actual ~= "Menu" and perfil ~= "Menu"
		actual = perfil
		LightingProfiles.apply(perfil, if suave then 2 else nil)
		script:SetAttribute("Perfil", perfil)
	end
end

menu:GetAttributeChangedSignal("Abierto"):Connect(actualizar)
jugador:GetAttributeChangedSignal("PerfilLuz"):Connect(actualizar)
estado:GetAttributeChangedSignal("Fase"):Connect(actualizar)
actualizar()
