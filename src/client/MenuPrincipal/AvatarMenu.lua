--!strict
-- Copia local del avatar del jugador, apoyada en la camioneta.
-- La pose se calcula con cinemática inversa sobre las articulaciones R15 (AnimationConstraint o Motor6D),
-- así que no necesita recursos de animación y se adapta a las proporciones de cada avatar.
local RunService = game:GetService("RunService")

local AvatarMenu = {}

export type Sitio = { origen: Vector3, normal: Vector3, frente: Vector3, camara: Vector3, granero: Vector3 }
type Articulacion = { inst: any, c0: CFrame, c1: CFrame }

local ESPERA_MIN, ESPERA_MAX = 10, 25 -- segundos entre gestos
local INCLINACION = 7 -- grados del cuerpo hacia la camioneta
local GIRO = 74 -- grados que el cuerpo mira hacia el morro, desde la perpendicular a la puerta
local HOLGURA = 0.02 -- separación entre el cuerpo y la carrocería, para la ropa

local V, C = Vector3.new, CFrame.new
local X, Y = Vector3.xAxis, Vector3.yAxis

local function suave(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * x * (x * (x * 6 - 15) + 10)
end

-- 0 -> 1 -> 0 con entrada, pausa y salida.
local function pulso(t: number, retraso: number, entrada: number, pausa: number, salida: number): number
	t -= retraso
	if t < entrada + pausa then
		return suave(t / entrada)
	end
	return 1 - suave((t - entrada - pausa) / salida)
end

local function marco(direccion: Vector3, bisagra: Vector3): CFrame
	local y = -direccion.Unit
	local x = (bisagra - y * bisagra:Dot(y)).Unit
	return CFrame.fromMatrix(Vector3.zero, x, y)
end

local NOMBRES = {
	"Root", "Waist", "Neck",
	"LeftShoulder", "LeftElbow", "LeftWrist", "RightShoulder", "RightElbow", "RightWrist",
	"LeftHip", "LeftKnee", "LeftAnkle", "RightHip", "RightKnee", "RightAnkle",
}

local function leerArticulaciones(modelo: Model): { [string]: Articulacion }?
	local r: { [string]: Articulacion } = {}
	for _, d in modelo:GetDescendants() do
		if table.find(NOMBRES, d.Name) then
			if d:IsA("AnimationConstraint") and d.Attachment0 and d.Attachment1 then
				r[d.Name] = { inst = d, c0 = d.Attachment0.CFrame, c1 = d.Attachment1.CFrame }
			elseif d:IsA("Motor6D") then
				r[d.Name] = { inst = d, c0 = d.C0, c1 = d.C1 }
			end
		end
	end
	for _, n in NOMBRES do
		if not r[n] then
			return nil
		end
	end
	return r
end

function AvatarMenu.crear(personaje: Model, sitio: Sitio, carpeta: Instance)
	local archivable = personaje.Archivable
	personaje.Archivable = true
	local modelo = personaje:Clone()
	personaje.Archivable = archivable
	modelo.Name = "AvatarMenu"
	for _, d in modelo:GetDescendants() do
		if d:IsA("LuaSourceContainer") or d:IsA("Animator") or d:IsA("ForceField") or d:IsA("Sound") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = false
			d.CanCollide, d.CanTouch, d.CanQuery = false, false, false
			d.AssemblyLinearVelocity, d.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
		end
	end
	-- Sombrero solo en esta copia. Los audífonos y otros sombreros se quitan de la copia para que no choquen.
	local plantilla = script:FindFirstChild("SombreroVaquero")
	local cabeza = modelo:FindFirstChild("Head")
	if plantilla and plantilla:IsA("BasePart") and cabeza and cabeza:IsA("BasePart") then
		for _, a in modelo:GetChildren() do
			if a:IsA("Accessory") and (a.AccessoryType == Enum.AccessoryType.Hat or a.Name:lower():find("headphone")) then
				a:Destroy()
			end
		end
		local sombrero = plantilla:Clone()
		sombrero.Name = "SombreroMenu"
		local escala = plantilla:GetAttribute("Escala") :: Vector3
		sombrero.Size = cabeza.Size * escala
		sombrero.Anchored, sombrero.Massless = false, true
		sombrero.CanCollide, sombrero.CanTouch, sombrero.CanQuery = false, false, false
		local union = Instance.new("Weld")
		union.Part0, union.Part1 = cabeza, sombrero
		union.C0 = C(cabeza.Size * (plantilla:GetAttribute("Posicion") :: Vector3)) * CFrame.Angles(math.rad(plantilla:GetAttribute("Inclinacion") :: number), 0, 0)
		union.Parent = sombrero
		sombrero.Parent = modelo
	end
	local humanoide = modelo:FindFirstChildOfClass("Humanoid") :: Humanoid
	humanoide.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoide.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoide.RequiresNeck = false
	humanoide.BreakJointsOnDeath = false
	humanoide.EvaluateStateMachine = false
	local raiz = modelo:FindFirstChild("HumanoidRootPart") :: BasePart
	raiz.Anchored = true

	local N, F = sitio.normal, sitio.frente
	local miraCuerpo = (N * math.cos(math.rad(GIRO)) + F * math.sin(math.rad(GIRO))).Unit
	local derecha = miraCuerpo:Cross(Y)
	local alturaRaiz = humanoide.HipHeight + raiz.Size.Y / 2
	local ejeInclina = Y:Cross(-N)
	local arts = leerArticulaciones(modelo)

	local control = { modelo = modelo, gesto = "reposo", gestosActivos = true, completo = arts ~= nil }
	function control.destruir()
		modelo:Destroy()
	end

	if not arts then
		-- Rig R6: pose sencilla, sin gestos (no tiene codos ni rodillas).
		raiz.CFrame = CFrame.fromAxisAngle(ejeInclina, math.rad(INCLINACION * 0.6))
			* CFrame.lookAlong(Vector3.zero, miraCuerpo)
			+ sitio.origen + N * 1.35 + Y * (alturaRaiz + (if humanoide.RigType == Enum.HumanoidRigType.R6 then 2 else 0))
		modelo.Parent = carpeta
		return control
	end
	local J = arts :: { [string]: Articulacion }
	local function parte(n: string): BasePart
		return modelo:FindFirstChild(n) :: BasePart
	end

	-- Medidas del avatar en reposo.
	local function largo(a: string, b: string): Vector3
		return J[b].c0.Position - J[a].c1.Position
	end
	local muslo = { Left = largo("LeftHip", "LeftKnee"), Right = largo("RightHip", "RightKnee") }
	local tibia = { Left = largo("LeftKnee", "LeftAnkle"), Right = largo("RightKnee", "RightAnkle") }
	local brazo = { Left = largo("LeftShoulder", "LeftElbow"), Right = largo("RightShoulder", "RightElbow") }
	local antebrazo = { Left = largo("LeftElbow", "LeftWrist"), Right = largo("RightElbow", "RightWrist") }
	local pelvisReposo = J.Root.c0.Position - J.Root.c1.Position
	local alturaPelvis = alturaRaiz + pelvisReposo.Y
	local largoPierna = muslo.Left.Magnitude + tibia.Left.Magnitude
	local largoBrazo = brazo.Left.Magnitude + antebrazo.Left.Magnitude
	local alturaTobillo = alturaPelvis + J.LeftHip.c0.Position.Y + muslo.Left.Y + tibia.Left.Y

	-- Coloca dos huesos para que el extremo llegue a «meta». Devuelve las dos piezas.
	local function dosHuesos(origen: Vector3, meta: Vector3, h1: Vector3, h2: Vector3, polo: Vector3, signo: number, c1a: Vector3, c1b: Vector3): (CFrame, CFrame)
		local a, b = h1.Magnitude, h2.Magnitude
		local d = meta - origen
		local dist = math.clamp(d.Magnitude, math.abs(a - b) + 0.05, (a + b) * 0.998)
		local dir = d.Unit
		local lado = (polo - dir * polo:Dot(dir)).Unit
		local cosA = math.clamp((a * a + dist * dist - b * b) / (2 * a * dist), -1, 1)
		local codo = origen + dir * (a * cosA) + lado * (a * math.sqrt(1 - cosA * cosA))
		local fin = origen + dir * dist
		local bisagra = dir:Cross(lado) * signo
		local r1 = marco(codo - origen, bisagra) * marco(h1, X):Inverse()
		local r2 = marco(fin - codo, bisagra) * marco(h2, X):Inverse()
		return C(origen) * r1 * C(-c1a), C(codo) * r2 * C(-c1b)
	end

	local metaPie: { [string]: Vector3 } = {}
	local basePelvis = Vector3.zero

	type Estado = { respira: number, vaiven: number, rasca: number, sube: number, frota: number, mira: number, paso: number, alza: number, peso: number, t: number }

	local function resolver(e: Estado): { [string]: CFrame }
		local p: { [string]: CFrame } = {}
		local pelvis = basePelvis + F * (e.vaiven * 0.018 + e.peso * 0.1) - Y * (largoPierna * 0.02 + math.abs(e.peso) * 0.03)
		local giroBase = CFrame.lookAlong(Vector3.zero, miraCuerpo)
		local inclina = CFrame.fromAxisAngle(ejeInclina, math.rad(INCLINACION))
		p.LowerTorso = C(pelvis) * inclina * giroBase * CFrame.Angles(0, 0, math.rad(3.5 + e.peso * 2))
		-- Se compensa con la cintura para que el hombro no entre en la puerta.
		p.UpperTorso = p.LowerTorso * J.Waist.c0
			* CFrame.Angles(math.rad(-0.5 + e.respira * 1.1), 0, math.rad(-3.5 + e.peso * -2))
			* J.Waist.c1:Inverse()

		-- Cabeza: en reposo hacia la cámara; durante el gesto, hacia el granero.
		-- El cuello endereza la cabeza: quien toca la puerta es el hombro.
		local cuello = p.UpperTorso * J.Neck.c0
		cuello = C(cuello.Position) * CFrame.fromAxisAngle(ejeInclina, math.rad(-INCLINACION * 0.85)) * cuello.Rotation
		local function haciaPunto(punto: Vector3, limite: number): (number, number)
			local v = (cuello:Inverse() * punto).Unit
			return math.clamp(math.atan2(-v.X, -v.Z), -limite, limite), math.clamp(math.asin(v.Y), -0.25, 0.25)
		end
		local y1, p1 = haciaPunto(sitio.camara, 0.6)
		local y2, p2 = haciaPunto(sitio.granero, 1.05)
		y1 = y1 * 0.75 + math.sin(e.t * 0.31) * 0.03
		p1 = p1 * 0.35 + math.sin(e.t * 0.47 + 1) * 0.015
		-- Al rascarse baja un poco la vista hacia el brazo.
		p1 -= e.rasca * 0.22
		p.Head = cuello * CFrame.Angles(0, y1 + (y2 - y1) * e.mira, 0) * CFrame.Angles(p1 + (p2 - p1) * e.mira, 0, math.rad(-1 * (1 - e.mira))) * J.Neck.c1:Inverse()

		-- Piernas: los pies tienen meta fija en el mundo, así que no resbalan.
		for _, l in { "Left", "Right" } do
			local cadera = (p.LowerTorso * J[l .. "Hip"].c0).Position
			local pie = metaPie[l]
			if l == "Left" then
				pie += miraCuerpo * (-0.2 * e.paso) - derecha * (0.08 * e.paso) + Y * (0.16 * e.alza)
			end
			local polo = miraCuerpo + derecha * (if l == "Left" then -0.12 else 0.05)
			p[l .. "UpperLeg"], p[l .. "LowerLeg"] = dosHuesos(cadera, pie, muslo[l], tibia[l], polo, 1, J[l .. "Hip"].c1.Position, J[l .. "Knee"].c1.Position)
			local abre = if l == "Left" then 0.3 else -0.1
			p[l .. "Foot"] = C(pie) * CFrame.lookAlong(Vector3.zero, miraCuerpo) * CFrame.Angles(-0.25 * (if l == "Left" then e.alza else 0), abre, 0) * J[l .. "Ankle"].c1:Inverse()
		end

		-- Brazos, en el espacio del torso (x derecha, y arriba, -z adelante).
		local T = p.UpperTorso
		local L = largoBrazo
		local hd, hi = J.RightShoulder.c0.Position, J.LeftShoulder.c0.Position
		-- Derecho: cuelga junto a la puerta; al rascarse, el antebrazo sube delante del vientre.
		local mdReposo = hd + V(0.02, -0.96, -0.14) * L
		local mdSube = hd + V(-0.26, -0.55, -0.68) * L
		local md = mdReposo:Lerp(mdSube, e.sube)
		p.RightUpperArm, p.RightLowerArm = dosHuesos((T * J.RightShoulder.c0).Position, T * md, brazo.Right, antebrazo.Right,
			T:VectorToWorldSpace(V(0.15 + 0.35 * e.sube, -0.5, 1)), -1, J.RightShoulder.c1.Position, J.RightElbow.c1.Position)
		p.RightHand = p.RightLowerArm * J.RightWrist.c0 * CFrame.Angles(math.rad(4 + 8 * e.sube), 0, 0) * J.RightWrist.c1:Inverse()

		-- Izquierdo: reposo al costado, o mano sobre el antebrazo derecho.
		local miReposo = hi + V(-0.1, -0.94, -0.2) * L
		local miW = T * miReposo
		local ante, mano = parte("RightLowerArm"), parte("LeftHand")
		local ejeAnte = p.RightLowerArm.UpVector
		local fuera = (Y * 0.75 + T.LookVector * 0.65)
		fuera = (fuera - ejeAnte * fuera:Dot(ejeAnte)).Unit
		local dirMano = (T.RightVector * 0.9 + T.LookVector * 0.25)
		dirMano = (dirMano - fuera * dirMano:Dot(fuera)).Unit
		local radio = math.max(ante.Size.X, ante.Size.Z) / 2
		local contacto = p.RightLowerArm.Position + ejeAnte * (0.02 + e.frota * 0.09) + fuera * (radio + mano.Size.X / 2 + 0.13)
		local muneca = contacto - dirMano * (mano.Size.Y * 0.45)
		local arco = 4 * e.rasca * (1 - e.rasca)
		local mi = miW:Lerp(muneca, e.rasca) + (T.LookVector * 0.24 - T.RightVector * 0.12) * (arco * L)
		p.LeftUpperArm, p.LeftLowerArm = dosHuesos((T * J.LeftShoulder.c0).Position, mi, brazo.Left, antebrazo.Left,
			T:VectorToWorldSpace(V(-0.45, -0.55, 0.8)), -1, J.LeftShoulder.c1.Position, J.LeftElbow.c1.Position)
		local wr = p.LeftLowerArm * J.LeftWrist.c0
		local rotRasca = CFrame.fromMatrix(Vector3.zero, -fuera, -dirMano)
		local rot = wr.Rotation:Lerp(rotRasca, e.rasca)
		p.LeftHand = C(wr.Position) * rot * J.LeftWrist.c1:Inverse()
		return p
	end

	local reposo: Estado = { respira = 0, vaiven = 0, rasca = 0, sube = 0, frota = 0, mira = 0, paso = 0, alza = 0, peso = 0, t = 0 }

	-- Distancia más corta a la carrocería de las piezas dadas.
	local function margen(p: { [string]: CFrame }): number
		local m = math.huge
		for n, cf in p do
			local s = parte(n).Size / 2
			local rel = cf.Position - sitio.origen
			local alcance = math.abs(cf.RightVector:Dot(N)) * s.X + math.abs(cf.UpVector:Dot(N)) * s.Y + math.abs(cf.LookVector:Dot(N)) * s.Z
			m = math.min(m, rel:Dot(N) - alcance)
		end
		return m
	end

	local function colocar(dn: number)
		basePelvis = sitio.origen + N * dn + Y * alturaPelvis
		-- Derecho: sostiene el peso, casi debajo de la cadera. Izquierdo: libre, un poco adelantado.
		local suelo = sitio.origen + N * (dn + 0.12) + Y * alturaTobillo
		local cadera = math.abs(J.RightHip.c0.Position.X)
		metaPie.Right = suelo + derecha * (cadera * 0.85)
		metaPie.Left = suelo - derecha * (cadera + 0.14) + miraCuerpo * 0.55
	end
	colocar(0)
	-- Acerca el cuerpo hasta que el hombro, el brazo o la cadera tocan la puerta.
	-- La cabeza solo pone un tope, para que no atraviese el cristal ni la chapa.
	local poseBase = resolver(reposo)
	local soloCabeza = { Head = poseBase.Head }
	poseBase.Head = nil :: any
	colocar(math.max(HOLGURA - margen(poseBase), 0.03 - margen(soloCabeza)))

	raiz.CFrame = CFrame.lookAlong(basePelvis - pelvisReposo, miraCuerpo)
	local PADRES = {
		{ "Root", "HumanoidRootPart", "LowerTorso" }, { "Waist", "LowerTorso", "UpperTorso" }, { "Neck", "UpperTorso", "Head" },
		{ "LeftShoulder", "UpperTorso", "LeftUpperArm" }, { "LeftElbow", "LeftUpperArm", "LeftLowerArm" }, { "LeftWrist", "LeftLowerArm", "LeftHand" },
		{ "RightShoulder", "UpperTorso", "RightUpperArm" }, { "RightElbow", "RightUpperArm", "RightLowerArm" }, { "RightWrist", "RightLowerArm", "RightHand" },
		{ "LeftHip", "LowerTorso", "LeftUpperLeg" }, { "LeftKnee", "LeftUpperLeg", "LeftLowerLeg" }, { "LeftAnkle", "LeftLowerLeg", "LeftFoot" },
		{ "RightHip", "LowerTorso", "RightUpperLeg" }, { "RightKnee", "RightUpperLeg", "RightLowerLeg" }, { "RightAnkle", "RightLowerLeg", "RightFoot" },
	}
	local function aplicar(p: { [string]: CFrame })
		p.HumanoidRootPart = raiz.CFrame
		for _, x in PADRES do
			local j = J[x[1]]
			j.inst.Transform = (p[x[2]] * j.c0):Inverse() * (p[x[3]] * j.c1)
		end
	end

	local azar = Random.new()
	local reloj, inicioGesto, duracion = 0, 0, 0
	local proximo = azar:NextNumber(ESPERA_MIN, ESPERA_MAX)
	local bolsa: { string } = {}
	local DURACION = { rascar = 4.4, granero = 4, pie = 5.2, peso = 5 }

	-- Inicia un gesto si no hay otro en curso.
	function control.hacer(nombre: string): boolean
		local d = (DURACION :: any)[nombre]
		if control.gesto ~= "reposo" or not d then
			return false
		end
		control.gesto, inicioGesto, duracion = nombre, reloj, d
		return true
	end
	local function elegir(): string
		if #bolsa == 0 then
			bolsa = { "rascar", "granero", "pie", "peso" }
			azar:Shuffle(bolsa)
		end
		return table.remove(bolsa) :: string
	end

	aplicar(resolver(reposo))
	modelo.Parent = carpeta
	-- Para revisar en Play: el atributo Gesto dice cuál está activo y PedirGesto lanza uno
	-- («rascar», «granero», «pie» o «peso»).
	modelo:SetAttribute("Gesto", "reposo")
	modelo:GetAttributeChangedSignal("PedirGesto"):Connect(function()
		local g = modelo:GetAttribute("PedirGesto")
		if type(g) == "string" and g ~= "" then
			control.hacer(g)
			modelo:SetAttribute("PedirGesto", "")
		end
	end)

	local conexion = RunService.PreSimulation:Connect(function(dt)
		reloj += dt
		if control.gesto ~= "reposo" and reloj - inicioGesto >= duracion then
			control.gesto = "reposo"
			proximo = reloj + azar:NextNumber(ESPERA_MIN, ESPERA_MAX)
		elseif control.gesto == "reposo" and reloj >= proximo then
			if control.gestosActivos then
				control.hacer(elegir())
			else
				proximo = reloj + ESPERA_MIN
			end
		end
		local g, t = control.gesto, reloj - inicioGesto
		modelo:SetAttribute("Gesto", g)
		local e = table.clone(reposo)
		e.t = reloj
		e.respira = math.sin(reloj * 1.55)
		e.vaiven = math.sin(reloj * 0.43) * 0.7 + math.sin(reloj * 0.71 + 2) * 0.3
		if g == "rascar" then
			e.sube = pulso(t, 0, 0.9, 2.4, 1.1)
			e.rasca = pulso(t, 0.35, 1, 1.75, 1)
			e.frota = math.sin((t - 1.35) * 13) * suave((t - 1.35) / 0.25) * (1 - suave((t - 2.8) / 0.3))
		elseif g == "granero" then
			e.mira = pulso(t, 0, 1, 1.8, 1.2)
		elseif g == "pie" then
			-- El pie se levanta, se recoge junto al otro, descansa y regresa.
			e.paso = pulso(t, 0.1, 0.6, 3, 0.6)
			e.alza = math.sin(math.pi * math.clamp((t - 0.1) / 0.6, 0, 1)) + math.sin(math.pi * math.clamp((t - 3.7) / 0.6, 0, 1))
			e.peso = -0.3 * pulso(t, 0, 0.9, 2.9, 1.3)
		elseif g == "peso" then
			e.peso = pulso(t, 0, 1.4, 1.8, 1.6)
		end
		aplicar(resolver(e))
	end)

	function control.destruir()
		conexion:Disconnect()
		modelo:Destroy()
	end
	function control.margenCarroceria(): number
		local p = {}
		for _, x in PADRES do
			p[x[3]] = parte(x[3]).CFrame
		end
		return margen(p)
	end
	return control
end

return AvatarMenu
