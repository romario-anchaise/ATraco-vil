--!strict
-- Inicia y cierra fases, elige el mapa de cada una y coloca a los jugadores: en su base o, si esperan, en una zona de espera.
-- El atributo EnCampo del jugador dice que está en la arena (abre o cierra su menú); TeamId, que tiene equipo.
-- La cola, los tiempos y las reglas viven en Cola y en Fases.
local Players = game:GetService("Players")

local Jaula = require(script.Parent.Jaula)
local MapLoader = require(script.Parent.MapLoader)
local Movimiento = require(script.Parent.Movimiento)

local MatchController = {}

type Seat = { teamId: string, index: number }
local mode: any = nil
local phase: any = nil
local seats: { [Player]: Seat } = {}
-- Quienes esperan en la arena. zona: "llegadas" (campo, antes de la ronda) o "miradores" (apartada, durante la ronda).
local esperando: { [Player]: { zona: string, indice: number } } = {}

local function place(player: Player, target: CFrame)
	local character = player.Character
	if not character then
		return
	end
	-- Anclado mientras llega el terreno del destino: si no, caería al retirarse el mapa anterior.
	local anclada = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if anclada then
		anclada.Anchored = true
	end
	pcall(function()
		player:RequestStreamAroundAsync(target.Position, 8)
	end)
	if character.Parent then
		local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
		character:PivotTo(target + Vector3.yAxis * 3.5)
		if root then
			root.Anchored = false
			root.AssemblyLinearVelocity = Vector3.zero
		end
	end
end

-- Lleva al jugador a donde le toca: su base si tiene equipo, o su zona de espera.
function MatchController.colocar(player: Player)
	local map, seat, espera = MapLoader.getActive(), seats[player], esperando[player]
	if not map then
		return
	end
	local team = if seat then map.markers.teams[seat.teamId] else nil
	local punto: BasePart? = if team then team.spawns[seat.index] elseif espera then (map.markers :: any)[espera.zona][espera.indice] else nil
	if punto then
		player:SetAttribute("PerfilLuz", map.config.LightingProfile)
		place(player, punto.CFrame)
		player:SetAttribute("EnArena", if seats[player] or esperando[player] then true else nil)
	end
end

local function freeSeat(teamId: string?): Seat?
	local taken: { [string]: boolean } = {}
	for _, s in seats do
		taken[s.teamId .. s.index] = true
	end
	for index = 1, mode.PlayersPerTeam do
		for _, id in mode.Teams do
			if (not teamId or id == teamId) and not taken[id .. index] then
				return { teamId = id, index = index }
			end
		end
	end
	return nil
end

function MatchController.getPhase(): any
	return phase
end

function MatchController.getMap(): any
	return MapLoader.getActive()
end

-- Nadie en la arena: ni con equipo ni esperando.
function MatchController.vacia(): boolean
	return next(seats) == nil and next(esperando) == nil
end

function MatchController.zona(player: Player): string?
	return if esperando[player] then esperando[player].zona else nil
end

-- Cierra la fase y retira su mapa con todo lo temporal. Los asientos se conservan para la siguiente.
function MatchController.endPhase()
	phase = nil
	MapLoader.unload()
end

local function buscarFase(modeId: string, phaseId: string): (any, any, string)
	local module = script.Parent.Modes:FindFirstChild(modeId)
	if not module then
		return nil, nil, `No existe el modo {modeId}`
	end
	local newMode: any = require(module)
	local newPhase: any = nil
	for _, p in newMode.Phases do
		if p.Id == phaseId then
			newPhase = p
		end
	end
	if not newPhase then
		return nil, nil, `{modeId} no tiene la fase {phaseId}`
	end
	if not newPhase.MapId then
		return nil, nil, `La fase {phaseId} todavía no tiene mapa`
	end
	return newMode, newPhase, ""
end

function MatchController.startPhase(modeId: string, phaseId: string): (boolean, string)
	local newMode, newPhase, err = buscarFase(modeId, phaseId)
	if not newPhase then
		return false, err
	end
	local map, problems = MapLoader.load(newPhase.MapId, modeId, newPhase.Requiere)
	if not map then
		return false, table.concat(problems, "; ")
	end
	mode, phase = newMode, newPhase
	Jaula.preparar(map)
	local function watch(player: Player)
		map.track(player.CharacterAdded:Connect(function()
			task.wait(0.2) -- deja que el motor termine su propia colocación
			if MapLoader.getActive() == map then
				MatchController.colocar(player)
			end
		end))
	end
	map.track(Players.PlayerAdded:Connect(watch))
	local ambiente = map.config.Ambiente
	if ambiente and ambiente.Efecto then
		(require(script.Parent.Efectos[ambiente.Efecto]) :: any).iniciar(map, function()
			return seats
		end)
	end
	-- Red de seguridad: quien salga por debajo del mapa vuelve a su base.
	map.track(task.spawn(function()
		while true do
			task.wait(0.5)
			local dentro: { [any]: any } = table.clone(seats) :: any
			for player, espera in esperando do
				dentro[player] = espera
			end
			for player in dentro do
				local raiz = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
				if raiz and raiz:IsA("BasePart") and not raiz.Anchored and player:GetAttribute("EnArena")
					and raiz.Position.Y < map.config.Zona.AlturaMinima - 6 then
					task.spawn(MatchController.colocar, player)
				end
			end
		end
	end))
	for _, player in Players:GetPlayers() do
		watch(player)
		if seats[player] then
			MatchController.colocar(player)
		end
	end
	for player, espera in table.clone(esperando) do
		if #(map.markers :: any)[espera.zona] > 0 then
			task.spawn(MatchController.colocar, player)
		else
			task.spawn(MatchController.removePlayer, player) -- este mapa no tiene dónde esperar
		end
	end
	return true, ""
end

-- Deja lista la arena de una fase para los jugadores indicados: retira a las visitas y, si el mapa ya está en pie, lo reutiliza.
function MatchController.preparar(modeId: string, phaseId: string, siguen: { [any]: boolean }): (boolean, string)
	local newMode, newPhase, err = buscarFase(modeId, phaseId)
	if not newPhase then
		return false, err
	end
	for player in table.clone(seats) do
		if siguen[player] then
			seats[player] = nil -- se queda donde está hasta recibir equipo
			Movimiento.restaurar(player)
		else
			MatchController.removePlayer(player)
		end
	end
	local map = MapLoader.getActive()
	if phase and map and map.mapId == newPhase.MapId then
		mode, phase = newMode, newPhase
		return true, ""
	end
	return MatchController.startPhase(modeId, phaseId)
end

-- Pone al jugador a esperar en una zona de la arena, sin equipo. Con quieto no lo mueve.
function MatchController.esperar(player: Player, zona: string, quieto: boolean?): boolean
	local map = MapLoader.getActive()
	local puntos: { BasePart } = if map then (map.markers :: any)[zona] else {}
	if #puntos == 0 then
		return false
	end
	local usos = table.create(#puntos, 0)
	for otro, e in esperando do
		if otro ~= player and e.zona == zona and usos[e.indice] then
			usos[e.indice] += 1
		end
	end
	local indice = 1
	for i, n in usos do
		if n < usos[indice] then
			indice = i
		end
	end
	seats[player] = nil
	esperando[player] = { zona = zona, indice = indice }
	player:SetAttribute("TeamId", nil)
	player:SetAttribute("EnCampo", true)
	if not quieto then
		MatchController.colocar(player)
	end
	return true
end

-- Sienta al jugador en un equipo (el primero libre si no se indica) y lo lleva a su base. Con quieto no lo mueve.
function MatchController.addPlayer(player: Player, teamId: string?, quieto: boolean?): (boolean, string)
	if not phase then
		return false, "No hay ninguna fase activa"
	end
	if not seats[player] or (teamId and seats[player].teamId ~= teamId) then
		local seat = freeSeat(teamId)
		if not seat then
			return false, "No quedan plazas"
		end
		seats[player] = seat
		player:SetAttribute("TeamId", seat.teamId)
	end
	esperando[player] = nil
	player:SetAttribute("EnCampo", true)
	if not quieto then
		MatchController.colocar(player)
	end
	return true, ""
end

-- Saca al jugador de la partida y lo devuelve a la granja del menú.
function MatchController.removePlayer(player: Player)
	seats[player], esperando[player] = nil, nil
	player:SetAttribute("EnCampo", nil)
	player:SetAttribute("TeamId", nil)
	player:SetAttribute("PerfilLuz", nil)
	player:SetAttribute("EnArena", nil)
	Movimiento.restaurar(player)
	local spawn = workspace:FindFirstChildWhichIsA("SpawnLocation")
	if spawn and player.Parent then
		place(player, spawn.CFrame)
	end
end

Players.PlayerRemoving:Connect(function(player)
	seats[player], esperando[player] = nil, nil
end)

return MatchController
