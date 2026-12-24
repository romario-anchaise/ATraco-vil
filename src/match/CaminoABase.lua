--!strict
-- Con los equipos ya formados, cada pareja camina a su base. No se puede recoger, robar ni golpear: la ronda aún no
-- atiende acciones. Termina al agotarse el tiempo o poco después de que lleguen todos; a quien siga fuera se le coloca.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Partida"):WaitForChild("ConfigRonda"))
local MatchController = require(script.Parent.MatchController)
local Personaje = require(script.Parent.Personaje)
local Red = require(script.Parent.Red)

local CaminoABase = {}
local PLANO = Vector3.new(1, 0, 1)

local function enBase(p: any, deposito: BasePart): boolean
	local raiz = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
	return raiz ~= nil and ((raiz.Position - deposito.Position) * PLANO).Magnitude <= Config.Camino.Radio
end

-- Publica el destino de cada equipo y la hora límite. Se llama antes de avisar a los participantes.
function CaminoABase.abrir(ronda: any, mapa: any)
	for teamId in ronda.equipos do
		Red.publicar("Deposito_" .. teamId, mapa.markers.teams[teamId].deposit.Position)
	end
	Red.publicar("FinCamino", workspace:GetServerTimeNow() + Config.segundos(Config.Camino.Caminar))
	Red.publicar("Fase", "IrABase")
end

-- revisar(): recompone las parejas si alguien se fue; false si ya no hay bastantes. Devuelve false si no se puede empezar.
function CaminoABase.ejecutar(ronda: any, mapa: any, revisar: () -> boolean): boolean
	local fin = Red.Estado:GetAttribute("FinCamino") :: number
	local llegaron = false
	while workspace:GetServerTimeNow() < fin do
		if not ronda.activa or not revisar() then
			return false
		end
		local todos = true
		for p, teamId in ronda.participantes do
			-- Marca de equipo; también para quien reaparece por el camino.
			if p.Character and p.Character:GetAttribute("Equipo") ~= teamId and p.Character:FindFirstChild("RightHand") then
				Personaje.preparar(p, teamId)
			end
			todos = todos and enBase(p, mapa.markers.teams[teamId].deposit)
		end
		if todos and not llegaron then
			llegaron = true
			fin = math.min(fin, workspace:GetServerTimeNow() + Config.segundos(Config.Camino.Margen))
			Red.publicar("FinCamino", fin)
		end
		task.wait(0.1)
	end
	if not ronda.activa or not revisar() then
		return false
	end
	local faltan = 0
	for p, teamId in ronda.participantes do
		if not enBase(p, mapa.markers.teams[teamId].deposit) then
			faltan += 1
			task.spawn(function()
				pcall(MatchController.colocar, p)
				faltan -= 1
			end)
		end
	end
	local tope = os.clock() + 5
	while faltan > 0 and os.clock() < tope do
		task.wait()
	end
	return ronda.activa and revisar()
end

return CaminoABase
