--!strict
-- Martillo de juguete: modelo, recarga, alcance, inmovilización e inmunidad. Todo se decide aquí.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Partida"):WaitForChild("ConfigRonda"))

local Martillo = {}
local NOMBRE = "MartilloJuguete"

export type Contexto = {
	mapa: any,
	participantes: { [any]: string }, -- participante -> teamId
	cargando: (any) -> boolean,
	soltar: (any) -> boolean,
	refrescar: (any) -> (), -- vuelve a calcular su velocidad
	avisar: (any, string, any?) -> (),
	abierta: () -> boolean, -- la fase sigue aceptando acciones
}

local function pieza(modelo: Model, nombre: string, tam: Vector3, cf: CFrame, color: Color3, forma: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name, p.Size, p.Color = nombre, tam, color
	p.Shape = forma or Enum.PartType.Block
	p.Material = Enum.Material.SmoothPlastic
	p.CanCollide, p.CanTouch, p.CanQuery, p.Massless = false, false, false, true
	p.CFrame = cf
	p.Parent = modelo
	return p
end

function Martillo.equipar(personaje: Model, color: Color3)
	Martillo.quitar(personaje)
	local mano = personaje:FindFirstChild("RightHand") or personaje:FindFirstChild("Right Arm")
	if not mano or not mano:IsA("BasePart") then
		return
	end
	local modelo = Instance.new("Model")
	modelo.Name = NOMBRE
	local deLado = CFrame.Angles(0, math.rad(90), 0)
	local mango = pieza(modelo, "Mango", Vector3.new(0.35, 2.6, 0.35), CFrame.identity, color)
	pieza(modelo, "Cabeza", Vector3.new(1.5, 1.35, 1.35), CFrame.new(0, 1.5, 0) * deLado, Color3.fromRGB(142, 62, 176), Enum.PartType.Cylinder)
	pieza(modelo, "TapaA", Vector3.new(0.35, 1.5, 1.5), CFrame.new(0, 1.5, -0.85) * deLado, Color3.fromRGB(236, 132, 38), Enum.PartType.Cylinder)
	pieza(modelo, "TapaB", Vector3.new(0.35, 1.5, 1.5), CFrame.new(0, 1.5, 0.85) * deLado, Color3.fromRGB(236, 196, 52), Enum.PartType.Cylinder)
	for _, p in modelo:GetChildren() do
		if p ~= mango then
			local w = Instance.new("Weld")
			w.Part0, w.Part1, w.C0 = mango, p :: BasePart, (p :: BasePart).CFrame
			w.Parent = p
		end
	end
	local agarre = Instance.new("Weld")
	agarre.Part0, agarre.Part1 = mano, mango
	agarre.C0 = CFrame.new(0, -0.15, -0.75) * CFrame.Angles(math.rad(-90), 0, 0)
	agarre.Parent = mango
	modelo.PrimaryPart = mango
	modelo.Parent = personaje
end

function Martillo.quitar(personaje: Model)
	local modelo = personaje:FindFirstChild(NOMBRE)
	if modelo then
		modelo:Destroy()
	end
end

-- Quien transporta un huevo lleva el martillo guardado.
function Martillo.mostrar(personaje: Model?, visible: boolean)
	local modelo = personaje and personaje:FindFirstChild(NOMBRE)
	for _, p in (if modelo then modelo:GetChildren() else {}) do
		if p:IsA("BasePart") then
			p.Transparency = if visible then 0 else 1
		end
	end
end

local function raizViva(p: any): BasePart?
	local personaje: Model? = p.Character
	local humanoide = personaje and personaje:FindFirstChildOfClass("Humanoid")
	local raiz = personaje and personaje:FindFirstChild("HumanoidRootPart")
	return if humanoide and humanoide.Health > 0 and raiz and raiz:IsA("BasePart") then raiz else nil
end

function Martillo.nuevo(ctx: Contexto)
	local self = {}
	local datos: { [any]: { recarga: number, inmovil: number, inmune: number } } = {}
	local visible = RaycastParams.new()
	visible.FilterType = Enum.RaycastFilterType.Include
	visible.FilterDescendantsInstances = { ctx.mapa.model:FindFirstChild("Geometry") }
	visible.RespectCanCollide = true

	local function de(p: any)
		local d = datos[p]
		if not d then
			d = { recarga = 0, inmovil = 0, inmune = 0 }
			datos[p] = d
		end
		return d
	end

	function self.inmovil(p: any): boolean
		return workspace:GetServerTimeNow() < de(p).inmovil
	end

	local function objetivo(p: any, raiz: BasePart, ahora: number): any?
		local mejor, distancia = nil, Config.Martillo.Alcance
		local mirada = raiz.CFrame.LookVector * Vector3.new(1, 0, 1)
		for otro, equipo in ctx.participantes do
			local suya = if equipo ~= ctx.participantes[p] and ahora >= de(otro).inmune then raizViva(otro) else nil
			if suya then
				local hacia = suya.Position - raiz.Position
				local plano = hacia * Vector3.new(1, 0, 1)
				local deFrente = plano.Magnitude < 1.5 or mirada.Magnitude < 0.01
					or plano.Unit:Dot(mirada.Unit) >= math.cos(math.rad(Config.Martillo.Angulo))
				if hacia.Magnitude <= distancia and deFrente and not workspace:Raycast(raiz.Position, hacia, visible) then
					mejor, distancia = otro, hacia.Magnitude
				end
			end
		end
		return mejor
	end

	-- El martillo ya bajó: vuelve a comprobarlo todo con las posiciones de ahora. Sin empujón: solo suelta o inmoviliza.
	local function resolver(p: any)
		local ahora = workspace:GetServerTimeNow()
		local raiz = raizViva(p)
		if not ctx.abierta() or not ctx.participantes[p] or not raiz or ctx.cargando(p) or ahora < de(p).inmovil then
			return
		end
		local otro = objetivo(p, raiz, ahora)
		if not otro then
			return
		end
		local suyo, victima = de(otro), otro.Character
		suyo.inmune = ahora + Config.Martillo.Inmunidad
		if ctx.cargando(otro) then
			ctx.soltar(otro)
			ctx.avisar(otro, "PerdioHuevo")
		else
			suyo.inmovil = ahora + Config.Martillo.Inmovilizar
			victima:SetAttribute("Aturdido", true)
			ctx.refrescar(otro)
			ctx.avisar(otro, "Aturdido")
			ctx.mapa.track(task.delay(Config.Martillo.Inmovilizar, function()
				suyo.inmovil = 0
				victima:SetAttribute("Aturdido", nil)
				ctx.refrescar(otro)
			end))
		end
		victima:SetAttribute("Impacto", (victima:GetAttribute("Impacto") or 0) + 1)
		victima:SetAttribute("InmuneHasta", suyo.inmune)
		ctx.avisar(p, "Acierto")
	end

	-- Devuelve si se aceptó el uso, que gasta la recarga aunque falle. El resultado llega tras la anticipación.
	function self.golpear(p: any): boolean
		local ahora = workspace:GetServerTimeNow()
		local d, raiz = de(p), raizViva(p)
		if not raiz or ctx.cargando(p) or ahora < d.inmovil or ahora < d.recarga then
			return false
		end
		d.recarga = ahora + Config.Martillo.Recarga
		p:SetAttribute("RecargaHasta", d.recarga)
		local personaje = p.Character
		personaje:SetAttribute("Golpe", (personaje:GetAttribute("Golpe") or 0) + 1)
		ctx.mapa.track(task.delay(Config.Martillo.Anticipacion, resolver, p))
		return true
	end

	function self.olvidar(p: any)
		datos[p] = nil
	end

	return self
end

return Martillo
