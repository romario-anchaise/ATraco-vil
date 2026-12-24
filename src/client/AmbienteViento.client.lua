--!strict
-- Controlador local de viento decorativo de GranjaNocturna.
-- Ajusta los valores en los Atributos de este script (también en vivo durante Play).
-- Para sumar o quitar elementos usa las etiquetas VientoPasto, VientoCopa y VientoFarol.
-- Las piezas VientoFarol necesitan además el atributo PivoteLocal (Vector3).
local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local jugador = Players.LocalPlayer
local estado = ReplicatedStorage:WaitForChild("Partida"):WaitForChild("Estado")

type Item = {
	part: BasePart, tipo: string, base: CFrame, pivote: CFrame, relativo: CFrame,
	avance: number, fase: number, ritmo: number, extension: number, escala: number,
	eje: Vector3, luz: Attachment?, luzBase: CFrame?,
}
type Rafaga = { inicio: number, fuerza: number }

local RECORRIDO_INICIO = -110 -- borde del patio por donde entra la ráfaga (studs sobre el eje del viento)
local ENTERRADO = 0.1 -- parte de la mata que ya queda bajo tierra

local function cfg(nombre: string, defecto: number): number
	local v = script:GetAttribute(nombre)
	return if typeof(v) == "number" then v else defecto
end

local dirAttr = script:GetAttribute("DireccionViento")
local dir = if typeof(dirAttr) == "Vector3" then dirAttr * Vector3.new(1, 0, 1) else Vector3.xAxis
dir = if dir.Magnitude > 0.01 then dir.Unit else Vector3.xAxis
local ejeViento = Vector3.yAxis:Cross(dir)

local items: { [BasePart]: Item } = {}
local activos: { Item } = {}
local rafagas: { Rafaga } = {}
local azar = Random.new()

local function registrar(inst: Instance, tipo: string)
	if not inst:IsA("BasePart") or items[inst] or not inst:IsDescendantOf(workspace) then
		return
	end
	local base = inst.CFrame
	local size = inst.Size
	local punto: Vector3
	local eje = ejeViento
	if tipo == "Pasto" then
		-- Cada brizna gira sobre su propia base. En las uniones el centro visible es ExtentsCFrame.
		local centro = if inst:IsA("PartOperation") then inst.ExtentsCFrame else base
		punto = centro:PointToWorldSpace(Vector3.new(0, ENTERRADO - size.Y / 2, 0))
	elseif tipo == "Copa" then
		punto = base.Position - Vector3.new(0, size.Y * 0.3, 0)
	else
		local localPivote = inst:GetAttribute("PivoteLocal")
		if typeof(localPivote) ~= "Vector3" then
			return
		end
		punto = base:PointToWorldSpace(localPivote)
	end
	local pivote = CFrame.new(punto)
	local extension = math.abs(base.RightVector:Dot(dir)) * size.X / 2 + math.abs(base.LookVector:Dot(dir)) * size.Z / 2
	-- La semilla sale de la posición: vecinos parecidos, nunca idénticos.
	local fase = (math.noise(punto.X * 0.37, punto.Z * 0.37, 3.1) + 0.5) * math.pi * 2
	if tipo == "Pasto" then
		fase += math.noise(punto.X * 4.3, punto.Z * 4.3, 7.7) * 1.4
	end
	local luz = inst:FindFirstChild("PuntoLuz")
	local luzAdjunta = if luz and luz:IsA("Attachment") then luz else nil
	items[inst] = {
		part = inst, tipo = tipo, base = base, pivote = pivote, relativo = pivote:Inverse() * base,
		-- Cada escenario mide el recorrido desde su propio centro (la arena está en x = 3000).
		avance = (punto - Vector3.new(math.round(punto.X / 1000) * 1000, 0, math.round(punto.Z / 1000) * 1000)):Dot(dir), fase = fase, ritmo = 1 + math.sin(fase * 3) * 0.14,
		extension = extension, escala = math.clamp(1.2 / math.max(extension, 0.1), 0.65, 1),
		eje = eje, luz = luzAdjunta, luzBase = if luzAdjunta then luzAdjunta.WorldCFrame else nil,
	}
end

local function restaurar(item: Item)
	item.part.CFrame = item.base
	if item.luz and item.luzBase then
		item.luz.WorldCFrame = item.luzBase
	end
end

for _, tipo in { "Pasto", "Copa", "Farol" } do
	local etiqueta = "Viento" .. tipo
	CollectionService:GetInstanceAddedSignal(etiqueta):Connect(function(inst)
		registrar(inst, tipo)
	end)
	-- Al salir por streaming se devuelve la pose original para no acumular desvíos.
	CollectionService:GetInstanceRemovedSignal(etiqueta):Connect(function(inst)
		local item = items[inst :: BasePart]
		if item then
			items[item.part] = nil
			local i = table.find(activos, item)
			if i then
				table.remove(activos, i)
			end
			restaurar(item)
		end
	end)
	for _, inst in CollectionService:GetTagged(etiqueta) do
		registrar(inst, tipo)
	end
end

-- Subida rápida y caída larga: 0 antes del frente, 1 en el pico, 0 al terminar.
local function envolvente(tau: number, subida: number, bajada: number): number
	if tau <= 0 or tau >= subida + bajada then
		return 0
	end
	local x = if tau < subida then tau / subida else 1 - (tau - subida) / bajada
	return x * x * (3 - 2 * x)
end

local function fuerzaRafaga(t: number, avance: number, velocidad: number, retraso: number, subida: number, bajada: number): number
	local total = 0
	for _, r in rafagas do
		total += r.fuerza * envolvente(t - r.inicio - (avance - RECORRIDO_INICIO) / velocidad - retraso, subida, bajada)
	end
	return math.min(total, 1.2)
end

-- Viento del mapa activo (Partida.Efectos.Viento): manda sobre las ráfagas decorativas, que se apagan para que
-- la hierba solo avise de ráfagas reales. soplo va de 0 (calma) a 1 (ráfaga).
local soplo, ejeSoplo = 0, ejeViento

local reloj = 0
local proximaRafaga = 3
local proximaSeleccion = 0

local function alcance(tipo: string): number
	return if tipo == "Copa" then cfg("DistanciaArboles", 260) else cfg("DistanciaDetalle", 80)
end

local function seleccionar(origen: Vector3)
	table.clear(activos)
	for _, item in items do
		if (item.base.Position - origen).Magnitude < alcance(item.tipo) then
			table.insert(activos, item)
		elseif item.part.CFrame ~= item.base then
			restaurar(item)
		end
	end
end

RunService.PreRender:Connect(function(dt)
	reloj += math.min(dt, 0.1)
	local t = reloj
	local camara = workspace.CurrentCamera
	if not camara then
		return
	end
	local origen = camara.CFrame.Position

	if t >= proximaRafaga then
		table.insert(rafagas, { inicio = t, fuerza = azar:NextNumber(0.75, 1) })
		local minimo = cfg("PausaRafagaMin", 8)
		proximaRafaga = t + azar:NextNumber(minimo, math.max(minimo, cfg("PausaRafagaMax", 14)))
	end
	if rafagas[1] and t - rafagas[1].inicio > 40 then
		table.remove(rafagas, 1)
	end
	if t >= proximaSeleccion then
		proximaSeleccion = t + 0.5
		seleccionar(origen)
	end

	local fase = if jugador:GetAttribute("EnArena") then estado:GetAttribute("VientoFase") else nil
	local meta = if fase == "Rafaga" then 1 elseif fase == "Aviso" then 0.55 else 0
	soplo += (meta - soplo) * math.min(dt * 1.8, 1)
	local direccion = estado:GetAttribute("VientoDireccion")
	if typeof(direccion) == "Vector3" and direccion.Magnitude > 0.1 and (fase == "Aviso" or fase == "Rafaga" or soplo < 0.02) then
		ejeSoplo = Vector3.yAxis:Cross(direccion.Unit)
	end
	local decorativo = if fase then 0 else 1

	local intensidad = cfg("IntensidadViento", 1) * (if GuiService.ReducedMotionEnabled then 0.3 else 1)
	local rafaga = cfg("IntensidadRafaga", 1) * decorativo
	local velocidad = math.max(cfg("VelocidadRafaga", 26), 1)
	local gradosPasto, gradosRafaga = cfg("GradosPasto", 4), cfg("GradosPastoRafaga", 26)
	local gradosCopa, gradosFarol = cfg("GradosCopa", 0.9), cfg("GradosFarol", 1.4)

	local partes: { BasePart } = {}
	local poses: { CFrame } = {}
	for _, item in activos do
		local f, w = item.fase, item.ritmo
		local limite = alcance(item.tipo)
		-- Se atenúa hacia el borde para que nada arranque ni se detenga de golpe.
		local peso = math.clamp((limite - (item.base.Position - origen).Magnitude) / (limite * 0.2), 0, 1) * intensidad
		local grados, empuje = 0, 0
		local baja = 0
		if item.tipo == "Pasto" then
			local g = fuerzaRafaga(t, item.avance, velocidad, f * 0.05, 0.8, 2.6) * rafaga
			local vaiven = math.sin(t * 1.35 * w - item.avance * 0.09 + f) * 0.65 + math.sin(t * 2.17 * w + f * 2.3) * 0.35
			grados = (gradosPasto * (0.5 + vaiven) + g * (gradosRafaga + 2 * math.sin(t * 6.1 * w + f))) * item.escala
			grados *= peso
			empuje = soplo * (30 + 7 * math.sin(t * 6.5 * w - item.avance * 0.12 + f)) * item.escala * peso
			-- Hunde un poco los manojos anchos para que el borde trasero no se despegue del suelo.
			baja = math.max(0, item.extension * math.sin(math.rad(math.min(math.abs(grados) + empuje, 60))) - ENTERRADO)
		elseif item.tipo == "Copa" then
			local g = fuerzaRafaga(t, item.avance, velocidad, 0.4 + f * 0.1, 2.2, 5) * rafaga
			local vaiven = math.sin(t * 0.52 * w + f) * 0.7 + math.sin(t * 0.83 * w + f * 1.7) * 0.3
			grados = gradosCopa * (vaiven * 0.6 + g * 1.8) * peso
			empuje = soplo * (3 + math.sin(t * 2.4 * w + f)) * peso
		else
			local g = fuerzaRafaga(t, item.pivote.Position:Dot(dir), velocidad, 0.3, 1.2, 6) * rafaga
			local faseFarol = item.pivote.Position.X * 0.7
			empuje = soplo * (4 + 3 * math.sin(t * 3.1 + item.fase)) * peso
			grados = gradosFarol * (0.35 + 1.1 * g) * (math.sin(t * 2.05 + faseFarol) * 0.75 + math.sin(t * 1.31 + faseFarol) * 0.25) * peso
		end
		table.insert(partes, item.part)
		table.insert(poses, item.pivote * CFrame.new(0, -baja, 0) * CFrame.fromAxisAngle(ejeSoplo, math.rad(empuje)) * CFrame.fromAxisAngle(item.eje, math.rad(grados)) * item.relativo)
	end
	if #partes > 0 then
		workspace:BulkMoveTo(partes, poses, Enum.BulkMoveMode.FireCFrameChanged)
		-- El farol oscila, pero su punto de luz queda fijo: la iluminación no baila.
		for _, item in activos do
			if item.luz and item.luzBase then
				item.luz.WorldCFrame = item.luzBase
			end
		end
	end
end)
