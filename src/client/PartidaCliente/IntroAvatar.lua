--!strict
-- Copia local de un avatar para la introducción: camina, se detiene y hace un gesto.
-- Caminar y respirar usan las animaciones que trae el propio avatar (su script Animate) o las R15 de Roblox. Los gestos
-- son poses por código sobre las articulaciones R15, así que no necesitan recursos de animación y se adaptan a cada
-- proporción. Si la caminata no carga, las piernas se mueven también por código.
local CollectionService = game:GetService("CollectionService")

local Ritmo = require(script.Parent:WaitForChild("Ritmo")) :: any

local IntroAvatar = {}

export type Pose = {
	gesto: string, -- "adorno" (sombrero u hombros) o "martillo"
	s: number, -- segundos desde que se detuvo; negativo mientras camina
	peso: number, -- 1 con la pose completa, 0 al devolver el control
	companero: number, -- lado del compañero: 1 izquierda, -1 derecha, 0 si no hay
	saludo: boolean, -- además, se miran y asienten
}
type Junta = { inst: any, c0: CFrame, c1: CFrame }

local CAMINAR, REPOSO = "rbxassetid://507777826", "rbxassetid://507766388" -- R15 de Roblox
local NOMBRES = { "Waist", "Neck", "LeftShoulder", "LeftElbow", "RightShoulder", "RightElbow", "LeftHip", "LeftKnee", "RightHip", "RightKnee" }
local rad, V = math.rad, Vector3.new

local function leerJuntas(modelo: Model): { [string]: Junta }
	local r: { [string]: Junta } = {}
	for _, d in modelo:GetDescendants() do
		if table.find(NOMBRES, d.Name) then
			if d:IsA("AnimationConstraint") and d.Attachment0 and d.Attachment1 then
				r[d.Name] = { inst = d, c0 = d.Attachment0.CFrame, c1 = d.Attachment1.CFrame }
			elseif d:IsA("Motor6D") then
				r[d.Name] = { inst = d, c0 = d.C0, c1 = d.C1 }
			end
		end
	end
	return r
end

local function idDe(modelo: Model, nombre: string): string?
	local animate = modelo:FindFirstChild("Animate")
	local valor = animate and animate:FindFirstChild(nombre)
	local a = valor and valor:FindFirstChildWhichIsA("Animation")
	return if a and a.AnimationId ~= "" then a.AnimationId else nil
end

-- Un sombrero de verdad: los audífonos y diademas también son accesorios de tipo Hat, pero no sobresalen por arriba.
local function buscarSombrero(modelo: Model, cabeza: BasePart): BasePart?
	for _, a in modelo:GetChildren() do
		local asa = if a:IsA("Accessory") and a.AccessoryType == Enum.AccessoryType.Hat then a:FindFirstChild("Handle") else nil
		if asa and asa:IsA("BasePart") and not a.Name:lower():find("phone") then
			local centro = cabeza.CFrame:PointToObjectSpace(asa.Position)
			if centro.Y + asa.Size.Y / 2 > cabeza.Size.Y * 0.6 then
				return asa
			end
		end
	end
	return nil
end

local function mezclar(j: Junta?, meta: CFrame, peso: number)
	if j and peso > 0 then
		j.inst.Transform = j.inst.Transform:Lerp(meta, math.min(peso, 1))
	end
end

local function marco(direccion: Vector3, bisagra: Vector3): CFrame
	local y = -direccion.Unit
	return CFrame.fromMatrix(Vector3.zero, (bisagra - y * bisagra:Dot(y)).Unit, y)
end

function IntroAvatar.crear(real: Model, carpeta: Instance): any
	local archivable = real.Archivable
	real.Archivable = true
	local modelo = real:Clone()
	real.Archivable = archivable
	local ids = { caminar = idDe(modelo, "walk"), reposo = idDe(modelo, "idle") }
	modelo.Name = "CopiaIntro"
	-- Sin etiquetas ni atributos: para el resto de la partida esta copia no es un participante.
	for _, etiqueta in CollectionService:GetTags(modelo) do
		CollectionService:RemoveTag(modelo, etiqueta)
	end
	for nombre in modelo:GetAttributes() do
		modelo:SetAttribute(nombre, nil)
	end
	for _, d in modelo:GetDescendants() do
		if d:IsA("LuaSourceContainer") or d:IsA("ForceField") or d:IsA("Sound") or d:IsA("BillboardGui") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = false
			d.CanCollide, d.CanTouch, d.CanQuery = false, false, false
			d.LocalTransparencyModifier = 0
			d.AssemblyLinearVelocity, d.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
		end
	end
	local humanoide = modelo:FindFirstChildOfClass("Humanoid") :: Humanoid
	local raiz = modelo:FindFirstChild("HumanoidRootPart") :: BasePart
	local cabeza = modelo:FindFirstChild("Head") :: BasePart
	assert(humanoide and raiz and cabeza, "avatar incompleto")
	humanoide.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoide.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoide.RequiresNeck, humanoide.BreakJointsOnDeath = false, false
	humanoide.EvaluateStateMachine = false
	raiz.Anchored = true

	local self = {}
	self.modelo = modelo
	-- Del suelo al centro de la raíz (en R6, HipHeight es 0 y las piernas miden 2).
	self.apoyo = humanoide.HipHeight + raiz.Size.Y / 2 + (if humanoide.RigType == Enum.HumanoidRigType.R6 then 2 else 0)
	self.alto = self.apoyo + (cabeza.Position.Y - raiz.Position.Y) + cabeza.Size.Y / 2

	local J = leerJuntas(modelo)
	local sombrero = buscarSombrero(modelo, cabeza)
	self.tieneSombrero = sombrero ~= nil
	-- Ala del sombrero, a la izquierda y un poco adelante, en el espacio de la cabeza.
	local ala = V(-cabeza.Size.X * 0.75, cabeza.Size.Y * 0.45, -cabeza.Size.Z * 0.35)
	if sombrero then
		local centro = cabeza.CFrame:PointToObjectSpace(sombrero.Position)
		ala = V(centro.X - math.min(sombrero.Size.X * 0.42, cabeza.Size.X * 1.1), math.max(centro.Y - sombrero.Size.Y * 0.2, cabeza.Size.Y * 0.3), centro.Z - sombrero.Size.Z * 0.2)
	end
	carpeta.Archivable = false
	modelo.Parent = carpeta

	local animador = humanoide:FindFirstChildOfClass("Animator") or Instance.new("Animator")
	animador.Parent = humanoide
	local function cargar(id: string, prioridad: Enum.AnimationPriority): AnimationTrack?
		local a = Instance.new("Animation")
		a.AnimationId = id
		local ok, pista = pcall(function()
			return (animador :: Animator):LoadAnimation(a)
		end)
		if ok and pista then
			pista.Looped, pista.Priority = true, prioridad
			return pista
		end
		return nil
	end
	local esR15 = humanoide.RigType == Enum.HumanoidRigType.R15
	local reposo = if esR15 then cargar(ids.reposo or REPOSO, Enum.AnimationPriority.Idle) else nil
	local caminatas: { AnimationTrack } = {}
	if esR15 then
		for _, id in { ids.caminar or CAMINAR, CAMINAR } do
			local pista = cargar(id, Enum.AnimationPriority.Movement)
			if pista then
				table.insert(caminatas, pista)
			end
		end
	end
	if reposo then
		reposo:Play(0)
	end

	local pista: AnimationTrack? = nil
	local zancada, manual = 0, 0
	self.caminata = "ninguna" -- para revisar en pruebas: propia, comun o codigo

	function self.colocar(suelo: CFrame)
		raiz.CFrame = suelo + Vector3.yAxis * self.apoyo
	end

	-- Studs por segundo que recorre la caminata a velocidad 1. Cada avatar trae la suya, así que se mide mirando cuánto
	-- retrocede el pie apoyado; así no patina. Empieza con la relación que usa el Animate de Roblox.
	local natural = 6.4 * math.max(humanoide.HipHeight, 0.5) / 2
	local pies = { modelo:FindFirstChild("LeftFoot"), modelo:FindFirstChild("RightFoot") } :: { any }
	local previos: { Vector3 } = {}
	local usada = 0
	local function medir(dt: number)
		local a, b = pies[1], pies[2]
		if not a or not b or dt <= 0 then
			return
		end
		local ahora = { raiz.CFrame:PointToObjectSpace(a.Position), raiz.CFrame:PointToObjectSpace(b.Position) }
		local i = if ahora[1].Y < ahora[2].Y then 1 else 2
		if previos[i] and usada > 0.2 then
			local atras = (ahora[i].Z - previos[i].Z) / dt / usada
			if atras > 1.5 and atras < 14 then
				natural += (atras - natural) * math.min(dt * 7, 0.5)
			end
		end
		previos = ahora
	end
	-- Ensayo sin avanzar, mientras la cámara mira a otro lado.
	function self.ensayar(si: boolean, dt: number)
		local c = caminatas[1]
		if c and si and c.Length > 0 then
			if not c.IsPlaying then
				c:Play(0)
			end
			medir(dt)
			c:AdjustSpeed(1)
			usada = 1
		elseif c and usada > 0 and not pista then
			c:Stop(0)
			usada, previos = 0, {}
		end
	end

	-- velocidad en studs por segundo de la secuencia; ritmo compensa las rondas aceleradas de desarrollo.
	function self.caminar(velocidad: number, ritmo: number, dt: number)
		local anda = velocidad > 0.6
		if anda and not pista then
			for i, c in caminatas do
				if c.Length > 0 then -- ya cargada
					pista = c
					self.caminata = if i == 1 and ids.caminar then "propia" else "comun"
					c:Play(0.1)
					break
				end
			end
		elseif not anda and pista then
			pista:Stop(0.3)
			pista, usada, previos = nil, 0, {}
		end
		if pista then
			medir(dt)
			usada = ritmo * math.clamp(velocidad / natural, 0.1, 2.5)
			pista:AdjustSpeed(usada)
		end
		manual += ((if anda and not pista then math.min(velocidad / 6, 1) else 0) - manual) * math.min(dt * 10, 1)
		zancada += dt * ritmo * velocidad / math.max(self.apoyo, 1) * 2.1
		if manual > 0.02 then
			self.caminata = if anda then "codigo" else self.caminata
		end
	end

	-- Lleva la muñeca a un punto del espacio del torso. codo: hacia dónde apunta el codo.
	local function alcanzar(lado: string, meta: Vector3, codo: Vector3, peso: number)
		local h, e, m = J[lado .. "Shoulder"], J[lado .. "Elbow"], modelo:FindFirstChild(lado .. "LowerArm")
		if not h or not e or not m or peso <= 0 then
			return
		end
		local brazo = e.c0.Position - h.c1.Position
		local antebrazo = V(0, -(m :: BasePart).Size.Y / 2, 0) - e.c1.Position
		local a, b, origen = brazo.Magnitude, antebrazo.Magnitude, h.c0.Position
		local d = meta - origen
		local dist = math.clamp(d.Magnitude, math.abs(a - b) + 0.05, (a + b) * 0.995)
		local dir = d.Unit
		local fuera = (codo - dir * codo:Dot(dir)).Unit
		local c = math.clamp((a * a + dist * dist - b * b) / (2 * a * dist), -1, 1)
		local pcodo = origen + dir * (a * c) + fuera * (a * math.sqrt(1 - c * c))
		local bisagra = -dir:Cross(fuera)
		local r1 = marco(pcodo - origen, bisagra) * marco(brazo, Vector3.xAxis):Inverse()
		local r2 = marco(origen + dir * dist - pcodo, bisagra) * marco(antebrazo, Vector3.xAxis):Inverse()
		local pBrazo = CFrame.new(origen) * r1 * CFrame.new(-h.c1.Position)
		local pAnte = CFrame.new(pcodo) * r2 * CFrame.new(-e.c1.Position)
		mezclar(h, h.c0:Inverse() * pBrazo * h.c1, peso)
		mezclar(e, (pBrazo * e.c0):Inverse() * pAnte * e.c1, peso)
	end

	local function cuello(cabeceo: number, giro: number, peso: number)
		mezclar(J.Neck, CFrame.Angles(0, rad(giro), 0) * CFrame.Angles(rad(cabeceo), 0, 0), peso)
	end

	-- Se llama tras el Animator y antes de la física, en cada fotograma.
	function self.posar(p: Pose)
		if manual > 0.02 then
			local o = math.sin(zancada)
			for lado, k in { Left = 1, Right = -1 } do
				mezclar(J[lado .. "Hip"], CFrame.Angles(rad(28 * o * k), 0, 0), manual)
				mezclar(J[lado .. "Knee"], CFrame.Angles(rad(-20 - 20 * math.cos(zancada) * k), 0, 0), manual)
				mezclar(J[lado .. "Shoulder"], CFrame.Angles(rad(-20 * o * k), 0, 0), manual)
			end
		end
		local s, w = p.s, p.peso
		if s <= 0 or w <= 0 then
			return
		end
		if p.gesto == "martillo" then
			-- Lo levanta, lo observa y lo apoya en el hombro, donde se queda.
			local sube = w * Ritmo.suave(s / 0.55)
			local hombro = Ritmo.curva(s, { { 0, 10 }, { 0.6, 38 }, { 1.25, 34 }, { 1.85, 16 } })
			local codo = Ritmo.curva(s, { { 0, 20 }, { 0.6, 62 }, { 1.25, 66 }, { 1.85, 140 } })
			local abre = Ritmo.curva(s, { { 0, 0 }, { 0.6, -10 }, { 1.25, -10 }, { 1.85, 14 } })
			mezclar(J.RightShoulder, CFrame.Angles(rad(hombro), 0, rad(abre)), sube)
			mezclar(J.RightElbow, CFrame.Angles(rad(codo), 0, 0), sube)
			local mira = Ritmo.suave((s - 0.15) / 0.4) * (1 - Ritmo.suave((s - 1.25) / 0.45))
			cuello(6, -20, w * mira)
			mezclar(J.Waist, CFrame.Angles(0, rad(-6), 0), w * mira)
		elseif self.tieneSombrero then
			-- La mano llega al ala, la ajusta con dos toques cortos y baja.
			local k = Ritmo.suave((s - 0.1) / 0.55) * (1 - Ritmo.suave((s - 1.5) / 0.6))
			local toque = math.sin(math.clamp((s - 0.7) / 0.7, 0, 1) * math.pi * 4) * 0.05
			if J.Neck then
				cuello(-7 + 60 * toque, 0, w * k)
				local enCabeza = J.Neck.c0 * J.Neck.inst.Transform * J.Neck.c1:Inverse()
				local arco = V(-0.5, 0, -0.5) * (4 * k * (1 - k))
				alcanzar("Left", enCabeza * (ala + V(-0.12, -0.18 + toque, -0.1)) + arco, V(-1, -0.35, -0.25), w * k)
			end
		else
			-- La mano izquierda va al hombro contrario y lo masajea mientras el torso y el cuello giran a los lados.
			local k = Ritmo.suave((s - 0.1) / 0.55) * (1 - Ritmo.suave((s - 1.45) / 0.65))
			local rueda = math.sin(math.clamp((s - 0.3) / 1.5, 0, 1) * math.pi * 2)
			mezclar(J.Waist, CFrame.Angles(rad(9), 0, rad(3 * rueda)), w * k)
			mezclar(J.Neck, CFrame.Angles(rad(5), 0, rad(13 * rueda)), w * k)
			mezclar(J.RightShoulder, CFrame.Angles(rad(-12 + 14 * rueda), 0, rad(10)), w * k)
			if J.RightShoulder then
				local hombro = J.RightShoulder.c0.Position
				alcanzar("Left", hombro + V(-0.12 + 0.06 * rueda, -0.08, -0.6), V(-0.5, -0.6, -0.8), w * k)
			end
		end
		if p.saludo and p.companero ~= 0 then
			local mira = Ritmo.peso(s - 1.3, 1.05, 0.3)
			cuello(-10 * math.max(0, math.sin((s - 1.55) / 0.3 * math.pi)), 42 * p.companero, w * mira)
		end
	end

	function self.destruir()
		modelo:Destroy()
	end
	return self
end

return IntroAvatar
