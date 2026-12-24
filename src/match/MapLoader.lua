--!strict
-- Valida, carga y retira mapas. Solo hay una instancia activa, dentro de Workspace.ActiveMap.
-- Localiza los puntos por atributos (MarkerType, TeamId), nunca por coordenadas ni nombres de decoración.
local ServerStorage = game:GetService("ServerStorage")

local MapLoader = {}
-- Marcadores: aparece junto al animal y salta al marcador. Nido: rueda desde el marcador Nest. Crece: brota en el marcador.
local PATRONES = { "Marcadores", "Nido", "Crece" }

export type MapConfig = {
	MapId: string, DisplayName: string, SupportedModes: { string }, LightingProfile: string,
	Teams: { string }, SpawnsPerTeam: number, MinResourceSpawns: number, RequiresTiebreakZone: boolean,
	Animal: { Controlador: string }, -- módulo de StarterPlayerScripts.PartidaCliente.Animales
	Recurso: { Nombre: string, Plural: string, Tipos: { [string]: any } },
	Generacion: { Patron: string, Intervalo: number, Maximo: number }, -- Patron: uno de PATRONES
	Zona: { Radio: number, AlturaMinima: number, AlturaMaxima: number },
	Ambiente: any?, -- efecto ambiental; Efecto es un módulo de Partida.Efectos
	Reglas: { [string]: boolean }, -- qué reglas admite el mapa; lo que falte se considera no admitido
}
export type TeamMarkers = { spawns: { BasePart }, deposit: BasePart, generator: BasePart,
	introParadas: { BasePart }, -- donde espera cada participante el comienzo; vacío si el mapa no tiene introducción
}
export type Markers = { teams: { [string]: TeamMarkers }, resourceSpawns: { BasePart }, tiebreakZone: BasePart?,
	nido: BasePart?, zonasProtegidas: { BasePart },
	llegadas: { BasePart }, -- zona común donde se espera a que haya participantes
	miradores: { BasePart }, -- espera apartada mientras otros juegan
}
export type ActiveMap = {
	mapId: string, model: Model, config: MapConfig, markers: Markers, centro: Vector3,
	-- Carpeta para los objetos temporales de la ronda: se destruye con el mapa.
	runtime: Folder,
	-- Registra una conexión, un hilo, una función o una instancia para cerrarla al retirar el mapa.
	track: (item: any) -> any,
}

local active: ActiveMap? = nil
local cleanup: { any } = {}

local function findTemplate(mapId: string): Model?
	local maps = ServerStorage:FindFirstChild("Maps")
	for _, m in (if maps then maps:GetChildren() else {}) do
		if m:IsA("Model") and m:GetAttribute("MapId") == mapId then
			return m
		end
	end
	return nil
end

local function readMarkers(model: Instance): (Markers, { string })
	local problems: { string } = {}
	local teams: { [string]: any } = {}
	local markers: Markers = { teams = teams, resourceSpawns = {}, tiebreakZone = nil, nido = nil, zonasProtegidas = {}, llegadas = {}, miradores = {} }
	local folder = model:FindFirstChild("Markers")
	for _, p in (if folder then folder:GetDescendants() else {}) do
		local kind = p:GetAttribute("MarkerType")
		if not kind or not p:IsA("BasePart") then
			continue
		end
		if not p.Anchored or p.CanCollide or p.Transparency < 1 then
			table.insert(problems, p:GetFullName() .. " debe estar anclado, invisible y sin colisión")
		end
		if kind == "ResourceSpawn" then
			table.insert(markers.resourceSpawns, p)
		elseif kind == "Nest" then
			markers.nido = p
		elseif kind == "ShelterZone" then
			table.insert(markers.zonasProtegidas, p)
		elseif kind == "Llegada" then
			table.insert(markers.llegadas, p)
		elseif kind == "EsperaRonda" then
			table.insert(markers.miradores, p)
		elseif kind == "JaulaCamara" or kind == "ElevadorCentro" then
			continue -- solo los usan los clientes, para filmar la entrada del animal
		elseif kind == "TiebreakZone" then
			markers.tiebreakZone = p
		else
			local teamId = if p.Parent then p.Parent:GetAttribute("TeamId") else nil
			if type(teamId) ~= "string" then
				table.insert(problems, p:GetFullName() .. " no pertenece a una carpeta con TeamId")
				continue
			end
			local team = teams[teamId] or { spawns = {}, introParadas = {} }
			teams[teamId] = team
			if kind == "PlayerSpawn" then
				table.insert(team.spawns, p)
			elseif kind == "Deposit" then
				team.deposit = p
			elseif kind == "Generator" then
				team.generator = p
			elseif kind == "IntroParada" then
				table.insert(team.introParadas, p)
			end
		end
	end
	local function porIndice(a: BasePart, b: BasePart)
		local ia, ib = a:GetAttribute("Index") :: any, b:GetAttribute("Index") :: any
		return (ia or 0) < (ib or 0)
	end
	table.sort(markers.llegadas, porIndice)
	table.sort(markers.miradores, porIndice)
	for _, team in teams do
		table.sort(team.spawns, porIndice)
		table.sort(team.introParadas, porIndice)
	end
	return markers, problems
end

-- Recurso, generación, zona y reglas de la ficha.
local function validarFicha(config: any, markers: Markers, requiere: { string }?): { string }
	local problems: { string } = {}
	for _, campo in { "Animal", "Recurso", "Generacion", "Zona", "Reglas" } do
		if type(config[campo]) ~= "table" then
			table.insert(problems, `Config.{campo} falta o no es una tabla`)
		end
	end
	if #problems > 0 then
		return problems
	end
	local modelos = ServerStorage:FindFirstChild("Recursos")
	for tipo, datos in config.Recurso.Tipos or {} do
		if not modelos or not modelos:FindFirstChild(tostring(datos.Modelo)) then
			table.insert(problems, `Recurso {tipo}: falta ServerStorage.Recursos.{datos.Modelo}`)
		end
		if type(datos.Valor) ~= "number" or type(datos.Reparto) ~= "number" then
			table.insert(problems, `Recurso {tipo}: faltan Valor o Reparto`)
		end
	end
	local patron = config.Generacion.Patron
	if not table.find(PATRONES, patron) then
		table.insert(problems, `Patrón de generación desconocido: {patron}`)
	elseif #markers.resourceSpawns == 0 then
		table.insert(problems, "Falta al menos un ResourceSpawn")
	end
	if patron == "Nido" and not markers.nido then
		table.insert(problems, "El patrón Nido necesita el marcador Nest")
	end
	local efecto = config.Ambiente and config.Ambiente.Efecto
	if efecto and not script.Parent.Efectos:FindFirstChild(efecto) then
		table.insert(problems, `No existe el efecto ambiental {efecto}`)
	end
	for _, regla in requiere or {} do
		if not config.Reglas[regla] then
			table.insert(problems, `El mapa no admite la regla {regla}`)
		end
	end
	return problems
end

-- Devuelve la lista de problemas; vacía si el mapa se puede activar. Si se indican, comprueba también que admita
-- el modo y las reglas que la fase requiere.
function MapLoader.validate(mapId: string, modeId: string?, requiere: { string }?): { string }
	local template = findTemplate(mapId)
	if not template then
		return { `No hay ningún mapa con MapId "{mapId}" en ServerStorage.Maps` }
	end
	for _, name in { "Geometry", "Markers" } do
		if not template:FindFirstChild(name) then
			return { `Falta la carpeta {name}` }
		end
	end
	local module = template:FindFirstChild("Config")
	if not module or not module:IsA("ModuleScript") then
		return { "Falta el ModuleScript Config" }
	end
	local ok, result = pcall(require, module)
	if not ok or type(result) ~= "table" then
		return { "Config no se pudo leer: " .. tostring(result) }
	end
	local config = result :: MapConfig
	local markers, problems = readMarkers(template)
	if config.MapId ~= mapId then
		table.insert(problems, `Config.MapId ({config.MapId}) no coincide con el atributo MapId ({mapId})`)
	end
	if type(config.SupportedModes) ~= "table" or #config.SupportedModes == 0 then
		table.insert(problems, "Config.SupportedModes está vacío")
	elseif modeId and not table.find(config.SupportedModes, modeId) then
		table.insert(problems, `El mapa no admite el modo {modeId}`)
	end
	for _, teamId in config.Teams or {} do
		local team = markers.teams[teamId]
		if not team then
			table.insert(problems, `Faltan los marcadores del equipo {teamId}`)
			continue
		end
		if #team.spawns ~= config.SpawnsPerTeam then
			table.insert(problems, `{teamId}: hay {#team.spawns} apariciones y se esperan {config.SpawnsPerTeam}`)
		end
		if not team.deposit then
			table.insert(problems, `{teamId}: falta el marcador Deposit`)
		end
		if not team.generator then
			table.insert(problems, `{teamId}: falta el marcador Generator`)
		end
		if #team.introParadas > 0 and #team.introParadas ~= config.SpawnsPerTeam then
			table.insert(problems, `{teamId}: hay {#team.introParadas} IntroParada y se esperan {config.SpawnsPerTeam}, o ninguna`)
		end
	end
	if (#markers.llegadas > 0) ~= (#markers.miradores > 0) then
		table.insert(problems, "Llegada y EsperaRonda van juntos: hay marcadores de uno y no del otro")
	end
	if #markers.resourceSpawns < (config.MinResourceSpawns or 0) then
		table.insert(problems, `Hay {#markers.resourceSpawns} ResourceSpawn y se esperan al menos {config.MinResourceSpawns}`)
	end
	for _, problema in validarFicha(config, markers, requiere) do
		table.insert(problems, problema)
	end
	if config.RequiresTiebreakZone and not markers.tiebreakZone then
		table.insert(problems, "Falta el marcador TiebreakZone")
	end
	return problems
end

function MapLoader.getActive(): ActiveMap?
	return active
end

local function limpiar(items: { any })
	for i = #items, 1, -1 do
		local item = items[i]
		local ok, err = pcall(function()
			if typeof(item) == "RBXScriptConnection" then
				item:Disconnect()
			elseif typeof(item) == "Instance" then
				item:Destroy()
			elseif type(item) == "thread" then
				if coroutine.status(item) ~= "dead" and item ~= coroutine.running() then
					task.cancel(item)
				end
			elseif type(item) == "function" then
				item()
			end
		end)
		if not ok then
			warn("[MapLoader] Error al limpiar: " .. tostring(err))
		end
	end
end

function MapLoader.unload()
	local current = active
	if not current then
		return
	end
	active = nil
	local items = cleanup
	cleanup = {}
	limpiar(items)
	current.model:Destroy()
end

-- El mapa activo visto por una ronda: los mismos marcadores y ficha, con runtime y track propios. cerrar() retira solo lo de
-- la ronda, así la arena sigue en pie para quienes esperan en ella.
function MapLoader.sesion(mapa: ActiveMap): (ActiveMap, () -> ())
	local items: { any } = {}
	local runtime = Instance.new("Folder")
	runtime.Name = "Ronda"
	runtime.Parent = mapa.model
	local suya: any = setmetatable({
		runtime = runtime,
		track = function(item: any): any
			table.insert(items, item)
			return item
		end,
	}, { __index = mapa })
	return suya, function()
		local pendientes = items
		items = {}
		limpiar(pendientes)
		runtime:Destroy()
	end
end

-- Valida y activa el mapa. Si ya había otro, lo retira. Si hay problemas, no cambia nada.
function MapLoader.load(mapId: string, modeId: string?, requiere: { string }?): (ActiveMap?, { string })
	local problems = MapLoader.validate(mapId, modeId, requiere)
	if #problems > 0 then
		return nil, problems
	end
	MapLoader.unload()
	local template = findTemplate(mapId) :: Model
	local container = workspace:FindFirstChild("ActiveMap")
	if not container then
		local folder = Instance.new("Folder")
		folder.Name = "ActiveMap"
		folder.Parent = workspace
		container = folder
	end
	local model = template:Clone()
	local runtime = Instance.new("Folder")
	runtime.Name = "Runtime"
	runtime.Parent = model
	local markers = readMarkers(model)
	-- Centro de la arena: el punto medio de los depósitos.
	local centro, n = Vector3.zero, 0
	for _, team in markers.teams do
		centro += team.deposit.Position
		n += 1
	end
	local map: ActiveMap = {
		mapId = mapId, model = model, config = require((template :: any).Config) :: MapConfig,
		markers = markers, runtime = runtime, centro = centro / math.max(n, 1),
		track = function(item: any): any
			table.insert(cleanup, item)
			return item
		end,
	}
	model.Parent = container
	active = map
	return map, {}
end

return MapLoader
