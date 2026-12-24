--!strict
-- Velocidad de los participantes. Cada efecto (Fase, Viento, Aturdido...) pone su factor con una clave propia y la
-- velocidad final es la del personaje por el producto de los factores activos. Quitar uno recalcula con el resto.
-- Un factor 0 inmoviliza y también impide saltar.
local CollectionService = game:GetService("CollectionService")

local Movimiento = {}
local VELOZ = "Veloz" -- marca a quien corre más de lo normal; el cliente le dibuja el rastro

type Base = { humanoide: Humanoid, WalkSpeed: number, JumpPower: number, JumpHeight: number }
-- Por participante. Referencias firmes a propósito: con una tabla débil, Luau puede olvidar la velocidad original a
-- mitad de ronda y tomar como normal la de ese momento. restaurar() las suelta.
local bases: { [any]: Base } = {}
local efectos: { [any]: { [string]: number } } = {}

local function humanoideDe(p: any): Humanoid?
	local personaje: Model? = p.Character
	return if personaje then personaje:FindFirstChildOfClass("Humanoid") else nil
end

function Movimiento.factor(p: any): number
	local total = 1
	for _, f in efectos[p] or {} do
		total *= f
	end
	return total
end

function Movimiento.aplicar(p: any)
	local h = humanoideDe(p)
	if not h then
		return
	end
	local base = bases[p]
	if not base or base.humanoide ~= h then
		base = { humanoide = h, WalkSpeed = h.WalkSpeed, JumpPower = h.JumpPower, JumpHeight = h.JumpHeight }
		bases[p] = base
	end
	local f = Movimiento.factor(p)
	h.WalkSpeed = base.WalkSpeed * f
	h.JumpPower = if f > 0 then base.JumpPower else 0
	h.JumpHeight = if f > 0 then base.JumpHeight else 0
	local personaje = h.Parent
	if personaje and f > 1 then
		CollectionService:AddTag(personaje, VELOZ)
	elseif personaje then
		CollectionService:RemoveTag(personaje, VELOZ)
	end
end

-- factor nil (o 1) retira el efecto.
function Movimiento.poner(p: any, clave: string, factor: number?)
	local suyos = efectos[p]
	local nuevo = if factor == 1 then nil else factor
	if (suyos and suyos[clave]) == nuevo then
		return
	end
	if not suyos then
		suyos = {}
		efectos[p] = suyos
	end
	suyos[clave] = nuevo :: any
	Movimiento.aplicar(p)
end

-- Olvida todos los efectos y devuelve al personaje su movimiento original.
function Movimiento.restaurar(p: any)
	efectos[p] = nil
	local h = humanoideDe(p)
	if h and bases[p] and bases[p].humanoide == h then
		Movimiento.aplicar(p)
	end
	bases[p] = nil
end

return Movimiento
