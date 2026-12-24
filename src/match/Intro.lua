--!strict
-- Introducción de la partida. El servidor solo coloca a los participantes y fija la hora de inicio y de fin; cada cliente
-- presenta la secuencia con ese reloj (PartidaCliente.Intro). Nadie espera a un cliente: quien no la vea, la omita o
-- llegue tarde se encuentra con la misma hora de comienzo.
-- La pareja se presenta una vez por partida y solo si el mapa trae sus marcadores. El animal llega en cada mapa que tenga jaula.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Partida"):WaitForChild("ConfigRonda"))
local Jaula = require(script.Parent.Jaula)
local Red = require(script.Parent.Red)

local Intro = {}
local COMBINACIONES = 3 -- repartos de gestos que conoce el cliente; se alternan de una partida a otra
local numero = 0

-- Lleva a cada participante a su sitio de preparación. Es donde termina la caminata de la copia.
local function colocar(ronda: any, mapa: any)
	for teamId, jugadores in ronda.equipos do
		local paradas = mapa.markers.teams[teamId].introParadas
		for i, p in jugadores do
			local personaje: Model? = p.Character
			local humanoide = personaje and personaje:FindFirstChildOfClass("Humanoid")
			local raiz = personaje and personaje:FindFirstChild("HumanoidRootPart")
			if personaje and humanoide and raiz and raiz:IsA("BasePart") and paradas[i] then
				personaje:SetAttribute("Lugar", i)
				local alto = humanoide.HipHeight + raiz.Size.Y / 2 + (if humanoide.RigType == Enum.HumanoidRigType.R6 then 2 else 0)
				personaje:PivotTo(paradas[i].CFrame + Vector3.yAxis * alto)
				raiz.AssemblyLinearVelocity = Vector3.zero
			end
		end
	end
end

-- Publica el horario de la presentación y programa la entrada del animal. Devuelve la hora de fin, o nil si no hay nada que presentar.
function Intro.abrir(ronda: any, mapa: any): number?
	local conPareja, conJaula = not ronda.introHecha, Jaula.hay(mapa)
	ronda.introHecha = true
	for teamId in ronda.equipos do
		local m = mapa.markers.teams[teamId]
		conPareja = conPareja and #m.introParadas >= #m.spawns
	end
	if not conPareja and not conJaula then
		return nil
	end
	if conPareja then
		colocar(ronda, mapa)
	end
	local T = Config.Intro
	local pareja = Config.segundos(T.Caminata + T.Gestos)
	local inicio = workspace:GetServerTimeNow() + Config.segundos(T.Margen)
	if not conPareja then
		inicio -= pareja -- los clientes entran directamente en la llegada del animal
	end
	local fin = inicio + pareja
	if conJaula then
		fin = Jaula.abrir(mapa, fin) + Config.segundos(Config.Jaula.Reaccion)
	end
	Red.publicar("IntroInicio", inicio)
	Red.publicar("IntroFin", fin)
	Red.publicar("IntroCombinacion", numero % COMBINACIONES + 1) -- también elige la reacción del animal
	numero += 1
	return fin
end

return Intro
