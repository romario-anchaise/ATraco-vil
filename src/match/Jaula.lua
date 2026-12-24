--!strict
-- Entrada y salida del animal central: el servidor decide cuándo sube la plataforma con la jaula, cuándo se abre esta y cuándo
-- se guarda todo, y enciende o apaga la barrera invisible. El movimiento lo dibuja cada cliente con la misma hora
-- (PartidaCliente.Entrada); aquí nada se mueve: el suelo del foso, los puentes y las rampas están siempre en su sitio.
-- Publica en Partida.Estado: Jaula ("Oculta" | "Entrando" | "Abierta" | "Guardando") y JaulaDesde, JaulaHasta, el horario del
-- movimiento. Un mapa sin un modelo con la etiqueta ArenaJaula se juega igual, sin nada de esto.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Partida"):WaitForChild("ConfigRonda"))
local Red = require(script.Parent.Red)

local Jaula = {}
local HOLGURA = 3 -- studs alrededor de la jaula que también deben quedar libres al cerrarla
local J = Config.Jaula

local function modelo(mapa: any): Instance?
	for _, m in CollectionService:GetTagged("ArenaJaula") do
		if m:IsDescendantOf(mapa.model) then
			return m
		end
	end
	return nil
end

local function limites(mapa: any): { BasePart }
	local lista: { BasePart } = {}
	local m = modelo(mapa)
	for _, p in (if m then m:GetDescendants() else {}) do
		if p:IsA("BasePart") and p.Name == "LimiteJaula" then
			table.insert(lista, p)
		end
	end
	return lista
end

local function barrera(mapa: any, puesta: boolean)
	for _, p in limites(mapa) do
		p.CanCollide = puesta
	end
end

local function publicar(estado: string?, desde: number?, hasta: number?)
	Red.publicar("JaulaDesde", desde)
	Red.publicar("JaulaHasta", hasta)
	Red.publicar("Jaula", estado)
end

function Jaula.hay(mapa: any): boolean
	return modelo(mapa) ~= nil
end

-- Segundos desde que empieza el temblor hasta que las rutas quedan libres.
function Jaula.duracion(): number
	return Config.segundos(J.Temblor + J.Ascenso + J.Encaje + J.Subida)
end

-- Al cargar un mapa: el animal y su jaula, bajo tierra; el centro, vacío y tapado.
function Jaula.preparar(mapa: any)
	local hay = Jaula.hay(mapa)
	barrera(mapa, true)
	publicar(if hay then "Oculta" else nil)
	mapa.track(function()
		publicar(nil)
	end)
end

-- Programa la entrada. Las rutas quedan libres al completarse. mapa: la vista de la ronda, que cancela la espera si esta acaba.
function Jaula.abrir(mapa: any, desde: number): number
	local hasta = desde + Jaula.duracion()
	publicar("Entrando", desde, hasta)
	mapa.track(task.spawn(function()
		while workspace:GetServerTimeNow() < hasta do
			task.wait()
		end
		barrera(mapa, false)
		publicar("Abierta", desde, hasta)
	end))
	return hasta
end

-- Si la presentación no se pudo programar: el animal en su sitio y las rutas libres, sin animación.
function Jaula.directa(mapa: any)
	if Jaula.hay(mapa) then
		barrera(mapa, false)
		publicar("Abierta")
	end
end

-- El contorno es convexo: está dentro quien queda en el lado interior de todos los tramos.
function Jaula.dentro(mapa: any, punto: Vector3): boolean
	local lista = limites(mapa)
	if #lista == 0 then
		return false
	end
	local centro = Vector3.zero
	for _, p in lista do
		centro += p.Position / #lista
	end
	for _, p in lista do
		local normal = p.CFrame.RightVector
		if normal:Dot(p.Position - centro) < 0 then
			normal = -normal
		end
		if normal:Dot(punto - p.Position) > HOLGURA then
			return false
		end
	end
	return true
end

-- Tras la ronda: saca del centro a quien quede (sacar lo lleva a su sitio y puede ceder el hilo), pone la barrera y guarda la
-- jaula, la plataforma y el animal.
function Jaula.cerrar(mapa: any, sacar: (Player) -> ())
	local estado = Red.Estado:GetAttribute("Jaula")
	if estado ~= "Entrando" and estado ~= "Abierta" then
		return
	end
	local pendientes = 0
	for _, p in Players:GetPlayers() do
		local raiz = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
		if raiz and raiz:IsA("BasePart") and p:GetAttribute("EnCampo") and Jaula.dentro(mapa, raiz.Position) then
			pendientes += 1
			task.spawn(function()
				pcall(sacar, p)
				pendientes -= 1
			end)
		end
	end
	local tope = os.clock() + 5
	while pendientes > 0 and os.clock() < tope do
		task.wait()
	end
	barrera(mapa, true)
	local ahora = workspace:GetServerTimeNow()
	local hasta = ahora + Config.segundos(J.Cierre + J.Descenso + J.Tapar)
	publicar("Guardando", ahora, hasta)
	mapa.track(task.delay(hasta - ahora, function()
		if Red.Estado:GetAttribute("Jaula") == "Guardando" and Red.Estado:GetAttribute("JaulaHasta") == hasta then
			publicar("Oculta")
		end
	end))
end

return Jaula
