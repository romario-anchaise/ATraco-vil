--!strict
-- Poses por código sobre las articulaciones R15 (AnimationConstraint o Motor6D), solo visuales:
-- brazos que abrazan el recurso, golpe de martillo, reacción al impacto, aturdimiento e inmunidad. Se suman a la
-- animación de correr. Prioridad: el aturdimiento apaga el golpe, y llevar un recurso también.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Ritmo = require(script.Parent:WaitForChild("Ritmo")) :: any

local Animaciones = {}

local ETIQUETA = "PersonajeRonda"
local NOMBRES = { "LeftShoulder", "LeftElbow", "RightShoulder", "RightElbow", "Waist", "Neck" }
local DURACION_GOLPE = 0.7 -- baja a los 0,2 s, como Martillo.Anticipacion
local DURACION_IMPACTO = 0.4
local INMUNE = Color3.fromRGB(214, 240, 255)
local rad = math.rad

type Ficha = { juntas: { [string]: any }, carga: number, mareo: number, golpe: number, impacto: number, inmune: boolean, estrellas: ParticleEmitter?, conexiones: { RBXScriptConnection }, aviso: BillboardGui? }
local fichas: { [Model]: Ficha } = {}
local iniciado = false

-- Unas pocas estrellas sobre la cabeza al recibir el golpe.
local function estrellas(modelo: Model, ficha: Ficha)
	local cabeza = modelo:FindFirstChild("Head")
	local p = ficha.estrellas
	if cabeza and (not p or p.Parent ~= cabeza) then
		p = Instance.new("ParticleEmitter")
		p.Name, p.Rate, p.Texture = "EstrellasGolpe", 0, "rbxasset://textures/particles/sparkles_main.dds"
		p.Color, p.LightEmission, p.LightInfluence = ColorSequence.new(Color3.fromRGB(255, 222, 110)), 0.7, 0
		p.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.7), NumberSequenceKeypoint.new(1, 0) })
		p.Lifetime, p.Speed, p.SpreadAngle = NumberRange.new(0.3, 0.5), NumberRange.new(6, 10), Vector2.new(180, 180)
		p.Parent = cabeza
		ficha.estrellas = p
	end
	if p then
		p:Emit(7)
	end
end

local function marcaDe(modelo: Model): Highlight?
	return modelo:FindFirstChild("MarcaEquipo") :: Highlight?
end

local function registrar(inst: Instance)
	if not inst:IsA("Model") or fichas[inst] then
		return
	end
	local ficha: Ficha = { juntas = {}, carga = 0, mareo = 0, golpe = -10, impacto = -10, inmune = false, estrellas = nil, conexiones = {}, aviso = nil }
	fichas[inst] = ficha
	table.insert(ficha.conexiones, inst:GetAttributeChangedSignal("Golpe"):Connect(function()
		-- El golpe propio ya se animó al pulsar.
		if inst ~= Players.LocalPlayer.Character and inst:GetAttribute("Golpe") then
			ficha.golpe = os.clock()
		end
	end))
	table.insert(ficha.conexiones, inst:GetAttributeChangedSignal("Impacto"):Connect(function()
		if inst:GetAttribute("Impacto") then
			ficha.impacto = os.clock()
			estrellas(inst, ficha)
		end
	end))
	local function aturdido()
		if ficha.aviso then
			ficha.aviso:Destroy()
			ficha.aviso = nil
		end
		local cabeza = inst:FindFirstChild("Head")
		if inst:GetAttribute("Aturdido") and cabeza then
			local gui = Instance.new("BillboardGui")
			gui.Size, gui.StudsOffset = UDim2.fromScale(4, 1.2), Vector3.new(0, 2, 0)
			gui.Adornee = cabeza :: any
			local t = Instance.new("TextLabel")
			t.Size, t.BackgroundTransparency, t.TextScaled = UDim2.fromScale(1, 1), 1, true
			t.Text, t.TextColor3, t.TextStrokeTransparency = "★ ★ ★", Color3.fromRGB(255, 214, 80), 0.4
			t.Parent = gui
			gui.Parent = cabeza
			ficha.aviso = gui
		end
	end
	table.insert(ficha.conexiones, inst:GetAttributeChangedSignal("Aturdido"):Connect(aturdido))
	aturdido()
end

local function retirar(inst: Instance)
	local ficha = fichas[inst :: Model]
	if ficha then
		for _, c in ficha.conexiones do
			c:Disconnect()
		end
		if ficha.aviso then
			ficha.aviso:Destroy()
		end
		if ficha.estrellas then
			ficha.estrellas:Destroy()
		end
		local marca = marcaDe(inst :: Model)
		if marca then
			marca.FillTransparency = 1
		end
		fichas[inst :: Model] = nil
	end
end

local function juntas(modelo: Model, ficha: Ficha): { [string]: any }
	if not ficha.juntas.RightShoulder or not ficha.juntas.RightShoulder.Parent then
		table.clear(ficha.juntas)
		for _, d in modelo:GetDescendants() do
			if table.find(NOMBRES, d.Name) and (d:IsA("AnimationConstraint") or d:IsA("Motor6D")) then
				ficha.juntas[d.Name] = d
			end
		end
	end
	return ficha.juntas
end

local function mezclar(junta: any, meta: CFrame, peso: number)
	if junta and peso > 0 then
		junta.Transform = junta.Transform:Lerp(meta, peso)
	end
end

function Animaciones.golpe(personaje: Model)
	local ficha = fichas[personaje]
	if ficha then
		ficha.golpe = os.clock()
	end
end

-- Ángulo del brazo y giro de la cintura en cada parte del golpe: sube, descarga, se asienta y vuelve.
local BRAZO = { { 0, 20 }, { 0.26, 168 }, { 0.38, 38 }, { 0.5, 52 }, { 1, 20 } }
local CINTURA = { { 0, 0 }, { 0.26, 20 }, { 0.38, -24 }, { 0.6, -14 }, { 1, 0 } }

local function paso(_: number, dt: number)
	local ahora, hora = os.clock(), workspace:GetServerTimeNow()
	for modelo, ficha in fichas do
		local function hacia(valor: number, activo: any, rapidez: number): number
			return valor + ((if activo then 1 else 0) - valor) * math.min(dt * rapidez, 1)
		end
		ficha.carga = hacia(ficha.carga, modelo:GetAttribute("Carga"), 14)
		ficha.mareo = hacia(ficha.mareo, modelo:GetAttribute("Aturdido"), 16)

		-- Inmunidad: un velo claro que late despacio sobre el contorno de equipo.
		local inmune = hora < ((modelo:GetAttribute("InmuneHasta") or 0) :: number)
		if inmune or ficha.inmune then
			ficha.inmune = inmune
			local marca = marcaDe(modelo)
			if marca then
				marca.FillColor = INMUNE
				marca.FillTransparency = if inmune then 0.74 + 0.12 * math.sin(ahora * 9) else 1
			end
		end

		local t = (ahora - ficha.golpe) / DURACION_GOLPE
		local golpeado = (ahora - ficha.impacto) / DURACION_IMPACTO
		if ficha.carga < 0.02 and ficha.mareo < 0.02 and t >= 1 and golpeado >= 1 then
			continue
		end
		local j = juntas(modelo, ficha)
		local c = ficha.carga
		if c >= 0.02 then
			mezclar(j.LeftShoulder, CFrame.Angles(rad(72), 0, rad(14)), c)
			mezclar(j.RightShoulder, CFrame.Angles(rad(72), 0, rad(-14)), c)
			mezclar(j.LeftElbow, CFrame.Angles(rad(22), 0, 0), c)
			mezclar(j.RightElbow, CFrame.Angles(rad(22), 0, 0), c)
		end
		if t < 1 then
			local peso = Ritmo.suave(t / 0.14) * Ritmo.suave((1 - t) / 0.35) * (1 - c) * (1 - ficha.mareo)
			mezclar(j.RightShoulder, CFrame.Angles(rad(Ritmo.curva(t, BRAZO)), 0, 0), peso)
			mezclar(j.RightElbow, CFrame.Angles(rad(12), 0, 0), peso)
			mezclar(j.Waist, CFrame.Angles(0, rad(Ritmo.curva(t, CINTURA)), 0), peso)
		end
		if ficha.mareo >= 0.02 then
			mezclar(j.Waist, CFrame.Angles(rad(-8), 0, rad(9 * math.sin(ahora * 11))), 0.9 * ficha.mareo)
			mezclar(j.Neck, CFrame.Angles(rad(-12), rad(16 * math.sin(ahora * 9)), 0), 0.9 * ficha.mareo)
		end
		if golpeado < 1 then
			-- Sacudida hacia atrás; el personaje no se mueve del sitio.
			local k = math.sin(Ritmo.suave(golpeado ^ 0.6) * math.pi)
			mezclar(j.Waist, CFrame.Angles(rad(24), 0, 0), 0.7 * k)
			mezclar(j.Neck, CFrame.Angles(rad(20), 0, 0), 0.6 * k)
		end
	end
end

function Animaciones.iniciar()
	if iniciado then
		return
	end
	iniciado = true
	CollectionService:GetInstanceAddedSignal(ETIQUETA):Connect(registrar)
	CollectionService:GetInstanceRemovedSignal(ETIQUETA):Connect(retirar)
	for _, inst in CollectionService:GetTagged(ETIQUETA) do
		registrar(inst)
	end
	-- Después del Animator y antes de la física: ahí se puede ajustar Transform.
	RunService.Stepped:Connect(paso)
end

return Animaciones
