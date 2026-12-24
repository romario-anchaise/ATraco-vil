--!strict
-- Movimiento decorativo del mapa activo, solo en este cliente: animal, banderas, focos, molino, lava y recursos.
-- La hierba y las copas las mueve AmbienteViento (etiquetas VientoPasto y VientoCopa).
-- Piezas por etiqueta: ArenaAnimal (modelo con atributo Controlador; atributo Grupo en sus piezas y piezas Cuerpo y
-- Frente que marcan el centro y la cara; las piezas Ojo y Brillo parpadean), ArenaBandera (atributo Onda), ArenaFoco (modelo con Lente; atributo
-- ColorEncendido), ArenaMolino (pieza con atributo Eje) y ArenaLava. La colisión del animal es una pieza fija aparte.
-- El animal no crea ni mueve recursos: solo se entera de que el servidor soltó uno (pulsos) o anunció el siguiente (avisos).
-- Los efectos de entregas y el rastro del Frenesí están en Destellos y viven lo mismo que la escena.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local partida = ReplicatedStorage:WaitForChild("Partida")
local Trayectoria = require(partida:WaitForChild("Trayectoria"))
local estado = partida:WaitForChild("Estado")
local Animales = script.Parent:WaitForChild("Animales")
local Destellos = require(script.Parent:WaitForChild("Destellos"))
local Elevador = require(script.Parent:WaitForChild("Elevador")) :: any
local Entrada = require(script.Parent:WaitForChild("Entrada")) :: any
local Jaula = require(script.Parent:WaitForChild("Jaula"))
local Ritmo = require(script.Parent:WaitForChild("Ritmo")) :: any

local AmbienteArena = {}

local rad, sin = math.rad, math.sin

type Pieza = { parte: BasePart, mundo: CFrame, relativo: CFrame, tam: Vector3, grupo: string, ojo: CFrame?, visto: number }
type Tela = { parte: BasePart, base: CFrame, onda: number, fase: number }
type Foco = { lente: BasePart, base: CFrame, luz: SpotLight, haz: Beam, brillo: number, apagado: Color3, encendido: Color3, fase: number }
type Farol = { luz: PointLight, brillo: number }
type Salto = { parte: BasePart, desde: Vector3, hasta: CFrame, tam: Vector3, t: number }
type Rodada = { puntos: { Vector3 }, velocidad: number, nacido: number, salida: number, giro: CFrame, tam: Vector3 }

type Escena = {
	animar: (number, number, number, any) -> any, destellos: any, cuerpo: BasePart, brillo: number, punto: Vector3, resplandor: Attachment?, velo: Highlight?, marco: CFrame, reposo: { [string]: Vector3 }, cuantas: { [string]: number },
	jaula: any, elevador: any, entrada: any, pose: any, velo0: any, fallo: boolean, cristales: number, frente: number, animal: Instance, luces: { [PointLight]: number }, brillan: { [BasePart]: any }, piezas: { Pieza }, viento: number, molino: number,
	aspas: { { parte: BasePart, base: CFrame, eje: CFrame } }, lavas: { { parte: BasePart, color: Color3, fase: number } },
	rodando: { [BasePart]: Rodada }, brotes: { [BasePart]: { hasta: CFrame, tam: Vector3, t: number } },
	telas: { Tela }, focos: { Foco }, faroles: { Farol }, saltos: { Salto },
	conexiones: { RBXScriptConnection }, encendido: number, dibujado: number, pulsos: number, ultimoPulso: number,
}
local escena: Escena? = nil

-- El animal, su jaula y la plataforma no se ven mientras están bajo tierra.
function AmbienteArena.esconder(e: any, oculto: boolean, dt: number)
	local grupos: { Instance } = { e.animal }
	for _, g in { e.jaula and e.jaula.movil(), e.elevador and e.elevador.carga() } :: { any } do
		if g then
			table.insert(grupos, g)
		end
	end
	e.velo0.paso(oculto, dt, grupos)
end
-- Cristales del animal y de la plataforma (piezas Cristal). Su color va dentro de la unión, así que se encienden cambiando el
-- material, cada uno a su turno.
local function agregarCristal(e: any, p: Instance)
	if p:IsA("BasePart") and p.Name == "Cristal" and not e.brillan[p] then
		local turno = 0.1 + 0.8 * Ritmo.azar(51, math.round(p.Position.X), math.round(p.Position.Z))
		e.brillan[p] = { material = p.Material, turno = turno }
		p.Material = if e.cristales >= turno then p.Material else Enum.Material.Slate
	end
end
-- k: de 0 a 1; también regula las luces LuzCristal del mapa.
function AmbienteArena.pasoCristales(e: any, k: number)
	if math.abs(k - e.cristales) < 0.015 and k > 0 and k < 1 or k == e.cristales then
		return
	end
	e.cristales = k
	for p, dato in e.brillan do
		p.Material = if k >= dato.turno then dato.material else Enum.Material.Slate
	end
	for l, brillo in e.luces do
		l.Brightness = brillo * k
	end
end

function AmbienteArena.detener()
	local e = escena
	if e then
		escena = nil
		for _, c in e.conexiones do
			c:Disconnect()
		end
		e.destellos.destruir()
		if e.jaula then
			e.jaula.destruir()
		end
		if e.elevador then
			e.elevador.destruir()
		end
		AmbienteArena.esconder(e, false, 0)
		AmbienteArena.pasoCristales(e, 1)
		if e.resplandor then
			e.resplandor:Destroy()
		end
		-- Si el mapa sigue en pie, el animal vuelve a su pose original.
		for _, p in e.piezas do
			if p.parte.Parent then
				p.parte.CFrame, p.parte.Size = p.mundo, p.tam
			end
		end
	end
end

local function agregarPieza(e: Escena, p: Instance)
	if p:IsA("BasePart") then
		local grupo = (p:GetAttribute("Grupo") or "Cuerpo") :: string
		local relativo = e.marco:ToObjectSpace(p.CFrame)
		table.insert(e.piezas, { parte = p, mundo = p.CFrame, relativo = relativo, tam = p.Size, grupo = grupo, visto = 1 })
		agregarCristal(e, p)
		local n = (e.cuantas[grupo] or 0) + 1
		e.cuantas[grupo] = n
		e.reposo[grupo] = (e.reposo[grupo] or Vector3.zero):Lerp(relativo.Position, 1 / n)
		-- Cada brillo se cierra hacia el ojo más cercano.
		for _, b in e.piezas do
			if b.parte.Name == "Ojo" then
				b.ojo = b.relativo
			elseif b.parte.Name == "Brillo" then
				local cerca = math.huge
				for _, o in e.piezas do
					local d = (o.relativo.Position - b.relativo.Position).Magnitude
					if o.parte.Name == "Ojo" and d < cerca then
						cerca, b.ojo = d, o.relativo
					end
				end
			end
		end
	end
end
-- Avisa al animal una sola vez por recurso, aunque cambien varios atributos.
local function pulso(e: Escena, momento: number)
	if momento > e.ultimoPulso and workspace:GetServerTimeNow() - momento < 1 then
		e.ultimoPulso = momento
		e.pulsos += 1
	end
end
local function agregarTela(e: Escena, p: Instance)
	if p:IsA("BasePart") then
		table.insert(e.telas, { parte = p, base = p.CFrame, onda = (p:GetAttribute("Onda") or 1) :: number, fase = p.Position.X * 0.01 + p.Position.Z * 0.02 })
	end
end
local function agregarFoco(e: Escena, m: Instance)
	local lente = m:WaitForChild("Lente", 5) :: BasePart?
	local luz = lente and lente:WaitForChild("SpotLight", 5) :: SpotLight?
	local haz = lente and lente:WaitForChild("Haz", 5) :: Beam?
	if lente and luz and haz and escena == e then
		table.insert(e.focos, {
			lente = lente, base = lente.CFrame, luz = luz, haz = haz, brillo = luz.Brightness, apagado = lente.Color,
			encendido = (lente:GetAttribute("ColorEncendido") or luz.Color) :: Color3, fase = #e.focos * 1.3,
		})
	end
end

local function agregarAspa(e: Escena, p: Instance)
	local eje = p:GetAttribute("Eje")
	if p:IsA("BasePart") and typeof(eje) == "CFrame" then
		table.insert(e.aspas, { parte = p, base = p.CFrame, eje = eje })
	end
end
local function agregarLava(e: Escena, p: Instance)
	if p:IsA("BasePart") then
		table.insert(e.lavas, { parte = p, color = p.Color, fase = p.Position.X * 0.05 + p.Position.Z * 0.03 })
	end
end

local function agregarRecurso(e: Escena, h: Instance)
	if not h:IsA("BasePart") then
		return
	end
	local function seguirRodada()
		if h:GetAttribute("Estado") == "Rodando" then
			local puntos, velocidad, salida = Trayectoria.leer(h)
			e.rodando[h] = {
				puntos = puntos, velocidad = velocidad, salida = salida, nacido = (h:GetAttribute("NacidoEn") or salida) :: number,
				giro = CFrame.Angles(0, (h:GetAttribute("RecursoId") or 0) :: number * 2.4, 0), tam = h.Size,
			}
		elseif e.rodando[h] then
			h.Size = e.rodando[h].tam
			e.rodando[h] = nil
		end
	end
	local function brotar()
		local momento = h:GetAttribute("BrotaEn")
		if type(momento) == "number" and workspace:GetServerTimeNow() - momento < 1 then
			pulso(e, momento)
			e.brotes[h] = { hasta = h.CFrame, tam = h.Size, t = 0 }
		end
	end
	table.insert(e.conexiones, h:GetAttributeChangedSignal("BrotaEn"):Connect(brotar))
	table.insert(e.conexiones, h:GetAttributeChangedSignal("Estado"):Connect(function()
		seguirRodada()
		e.destellos.observar(h)
	end))
	seguirRodada()
	brotar()
	e.destellos.observar(h)
	local nacido = h:GetAttribute("NacidoEn")
	if type(nacido) == "number" and workspace:GetServerTimeNow() - nacido < 1 and not e.brotes[h] then
		pulso(e, nacido)
		if h:GetAttribute("Estado") == "Suelto" then
			table.insert(e.saltos, { parte = h, desde = e.marco.Position + Vector3.new(0, 3, 0), hasta = h.CFrame, tam = h.Size, t = 0 })
		end
	end
end

function AmbienteArena.iniciar(inst: Instance)
	local mapa = workspace:FindFirstChild("ActiveMap")
	if not mapa or not inst:IsDescendantOf(mapa) or not inst:IsA("Model") then
		return
	end
	AmbienteArena.detener()
	local cuerpo = inst:WaitForChild("Cuerpo", 10) :: BasePart?
	local cara = inst:WaitForChild("Frente", 10) :: BasePart?
	local modulo = Animales:FindFirstChild(tostring(inst:GetAttribute("Controlador")))
	if not cuerpo or not cara or not modulo or not inst.Parent then
		return
	end
	local hacia = cara.Position - cuerpo.Position
	local reposo: { [string]: Vector3 } = {}
	local e: Escena = {
		animar = (require(modulo) :: any)(reposo), reposo = reposo, cuantas = {},
		marco = CFrame.new(cuerpo.Position) * CFrame.Angles(0, math.atan2(hacia.X, hacia.Z), 0),
		viento = 0, molino = 0, aspas = {}, lavas = {}, rodando = {}, brotes = {}, piezas = {}, telas = {}, focos = {}, faroles = {}, saltos = {},
		conexiones = {}, encendido = 0, dibujado = -1, pulsos = 0, ultimoPulso = 0,
		destellos = Destellos.nuevo(estado), cuerpo = cuerpo, brillo = 0, punto = cuerpo.Position, resplandor = nil, velo = nil, jaula = nil,
		elevador = nil, entrada = Entrada.nueva(estado), pose = Entrada.fija(false), velo0 = Elevador.velo(), fallo = false, cristales = 1, frente = 0, animal = inst, luces = {}, brillan = {},
	}
	escena = e
	for _, p in inst:GetDescendants() do
		agregarPieza(e, p)
	end
	local function seguir(etiqueta: string, funcion: (Escena, Instance) -> ())
		table.insert(e.conexiones, CollectionService:GetInstanceAddedSignal(etiqueta):Connect(function(o)
			if o:IsDescendantOf(mapa) then
				funcion(e, o)
			end
		end))
		for _, o in CollectionService:GetTagged(etiqueta) do
			if o:IsDescendantOf(mapa) then
				task.spawn(funcion, e, o)
			end
		end
	end
	-- Hacia dónde queda la cámara de la presentación, en el marco del animal.
	for _, o in mapa:GetDescendants() do
		if o:GetAttribute("MarkerType") == "JaulaCamara" and o:IsA("BasePart") then
			local d = e.marco:PointToObjectSpace(o.Position)
			e.frente = math.atan2(d.X, d.Z)
		end
	end
	table.insert(e.conexiones, inst.DescendantAdded:Connect(function(p)
		agregarPieza(e, p)
	end))
	seguir("ArenaBandera", agregarTela)
	seguir("ArenaFoco", agregarFoco)
	seguir("ArenaMolino", agregarAspa)
	seguir("ArenaLava", agregarLava)
	seguir("ArenaJaula", function(_, m)
		if not e.jaula and escena == e then
			e.jaula = Jaula.nueva(m)
		end
	end)
	seguir("ArenaElevador", function(_, m)
		if not e.elevador and escena == e then
			e.elevador = Elevador.nuevo(m, tostring(inst:GetAttribute("Controlador")))
			for _, p in m:GetDescendants() do
				agregarCristal(e, p)
			end
		end
	end)
	seguir("RecursoRonda", agregarRecurso)
	local function farol(o: Instance)
		if o:IsA("PointLight") and o.Name == "LuzFarol" then
			table.insert(e.faroles, { luz = o, brillo = o.Brightness })
		elseif o:IsA("PointLight") and o.Name == "LuzCristal" then
			e.luces[o] = o.Brightness
		end
	end
	for _, o in mapa:GetDescendants() do
		farol(o)
	end
	table.insert(e.conexiones, mapa.DescendantAdded:Connect(farol))
end

-- Lo que el servidor ha anunciado para este animal, en segundos que faltan.
local function avisosDe(e: Escena): any
	local ahora = workspace:GetServerTimeNow()
	local avisos: { [string]: any } = {
		libre = e.pose.libre, encerrado = e.pose.encerrado, falta = e.pose.falta, frente = e.frente, variante = estado:GetAttribute("IntroCombinacion"),
	}
	local proximo, hasta, direccion = estado:GetAttribute("ProximoEn"), estado:GetAttribute("VientoHasta"), estado:GetAttribute("VientoDireccion")
	if type(proximo) == "number" then
		avisos.recurso, avisos.tipo = math.max(proximo - ahora, 0), estado:GetAttribute("ProximoTipo")
		local punto = estado:GetAttribute("ProximoPunto")
		if typeof(punto) == "Vector3" and avisos.recurso > 0 then
			e.punto = punto
		end
	end
	if typeof(direccion) == "Vector3" then
		avisos.direccion = e.marco:VectorToObjectSpace(direccion)
		if estado:GetAttribute("VientoFase") == "Aviso" and type(hasta) == "number" then
			avisos.viento = math.max(hasta - ahora, 0)
		end
	end
	return avisos
end

-- Enciende el sitio donde va a brotar el próximo recurso, con un velo tenue sobre el cuerpo. No cambia Color: las
-- uniones del cuerpo llevan colores propios.
local VIOLETA = Color3.fromRGB(168, 120, 255)
local function pasoBrillo(e: Escena, k: number)
	if math.abs(k - e.brillo) < 0.02 and (k > 0.01 or e.brillo == 0) then
		return
	end
	k = if k > 0.01 then k else 0
	e.brillo = k
	local sitio = e.resplandor
	if not sitio then
		sitio = Instance.new("Attachment")
		sitio.Name = "Resplandor"
		sitio.Parent = e.cuerpo
		e.resplandor = sitio
		local luz = Instance.new("PointLight")
		luz.Name, luz.Color, luz.Range, luz.Shadows = "Luz", VIOLETA, 13, false
		luz.Parent = sitio
		local chispas = Instance.new("ParticleEmitter")
		chispas.Name, chispas.Texture, chispas.Rate = "Chispas", "rbxasset://textures/particles/sparkles_main.dds", 14
		chispas.Color, chispas.LightEmission, chispas.LightInfluence = ColorSequence.new(Color3.fromRGB(226, 206, 255)), 0.8, 0
		chispas.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0) })
		chispas.Lifetime, chispas.Speed, chispas.SpreadAngle = NumberRange.new(0.4, 0.7), NumberRange.new(3, 6), Vector2.new(30, 30)
		chispas.Parent = sitio
		local nuevo = Instance.new("Highlight")
		nuevo.Name, nuevo.FillColor, nuevo.OutlineTransparency = "Velo", VIOLETA, 1
		nuevo.DepthMode = Enum.HighlightDepthMode.Occluded
		nuevo.Adornee = e.cuerpo
		nuevo.Parent = sitio
		e.velo = nuevo
	end
	sitio.WorldPosition = e.punto + Vector3.yAxis * 0.8
	local luz, chispas, velo = (sitio :: any).Luz, (sitio :: any).Chispas, e.velo :: Highlight
	luz.Enabled, luz.Brightness, chispas.Enabled = k > 0, 6 * k, k > 0.3
	velo.Enabled, velo.FillTransparency = k > 0, 1 - 0.22 * k
end

local function pasoAnimal(e: Escena, t: number, dt: number, partes: { BasePart }, poses: { CFrame }, caida: Vector3)
	local marco = e.marco + caida
	local pose = e.animar(t, math.min(dt, 0.1), e.pulsos, avisosDe(e))
	if pose.brillo then
		pasoBrillo(e, pose.brillo)
	end
	if pose.cristales then
		AmbienteArena.pasoCristales(e, pose.cristales)
	end
	local grupos, escalas = pose.grupos, pose.escalas
	for _, p in e.piezas do
		local relativo = p.relativo
		local escala: Vector3? = escalas[p.grupo]
		if escala then
			relativo = CFrame.new(relativo.Position * escala) * relativo.Rotation
			local tam = p.tam * escala
			-- Cambiar el tamaño cuesta más que mover: solo cuando se nota.
			if (p.parte.Size - tam).Magnitude > 0.02 then
				p.parte.Size = tam
			end
		elseif p.ojo then
			local brillo = p.parte.Name == "Brillo"
			local abierto = math.max(pose.ojos, if brillo then 0.05 else 0.12)
			if abierto ~= p.visto then
				p.visto = abierto
				p.parte.Size = p.tam * (if brillo then Vector3.one * abierto else Vector3.new(1, abierto, 1))
			end
			if brillo then
				local desdeOjo = p.ojo:PointToObjectSpace(relativo.Position)
				relativo = CFrame.new(p.ojo * (desdeOjo * Vector3.new(1, abierto, 1))) * relativo.Rotation
			end
		end
		table.insert(partes, p.parte)
		table.insert(poses, marco * (grupos[p.grupo] or grupos.Cuerpo) * relativo)
	end
end

local function pasoFocos(e: Escena, t: number, dt: number, frenesi: boolean, partes: { BasePart }, poses: { CFrame })
	local meta = if frenesi then 1 else 0
	e.encendido += math.clamp(meta - e.encendido, -dt / 2, dt / 2)
	local k = e.encendido
	if k > 0 then
		for _, f in e.focos do
			table.insert(partes, f.lente)
			table.insert(poses, f.base * CFrame.Angles(rad(7 * k * sin(t * 0.9 + f.fase * 1.7)), rad(16 * k * sin(t * 0.7 + f.fase)), 0))
		end
	end
	if k == e.dibujado then
		return
	end
	e.dibujado = k
	for _, f in e.focos do
		f.luz.Enabled, f.haz.Enabled = k > 0, k > 0
		f.luz.Brightness = f.brillo * k
		f.lente.Material = if k > 0.3 then Enum.Material.Neon else Enum.Material.SmoothPlastic
		f.lente.Color = f.apagado:Lerp(f.encendido, k)
		f.haz.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1 - 0.42 * k), NumberSequenceKeypoint.new(0.5, 1 - 0.16 * k), NumberSequenceKeypoint.new(1, 1),
		})
	end
	for _, f in e.faroles do
		f.luz.Brightness = f.brillo * (1 - 0.45 * k)
	end
end

function AmbienteArena.paso(dt: number, fase: any)
	local e = escena
	if not e then
		return
	end
	local t = workspace:GetServerTimeNow() % 86400 -- el mismo giro para todos los clientes
	local partes: { BasePart }, poses: { CFrame } = {}, {}
	local caida = Vector3.zero
	if not e.fallo then
		local ok, err = pcall(function()
			e.pose = e.entrada.leer(e.elevador ~= nil)
			caida = if e.elevador then e.elevador.caida(e.pose) else caida
			AmbienteArena.esconder(e, e.pose.oculto and e.elevador ~= nil, dt)
			if e.elevador then
				e.elevador.paso(partes, poses, e.pose)
			end
			if e.jaula then
				e.jaula.paso(partes, poses, e.pose, caida)
			end
		end)
		if not ok then
			-- Un fallo no debe tapar las rutas ni esconder al animal: todo a su sitio y sin más movimiento.
			warn("[AmbienteArena] La entrada del animal se interrumpe: " .. tostring(err))
			e.fallo, e.pose, caida = true, Entrada.fija(true), Vector3.zero
			table.clear(partes)
			table.clear(poses)
			pcall(AmbienteArena.esconder, e, false, dt)
			if e.elevador then
				pcall(e.elevador.destruir)
				pcall(e.elevador.paso, partes, poses, e.pose)
			end
			if e.jaula then
				pcall(e.jaula.paso, partes, poses, e.pose, caida)
			end
		end
	end
	if e.fallo or not e.pose.oculto or not e.elevador then
		pasoAnimal(e, t, dt, partes, poses, caida)
	end
	-- Viento del mapa: 0 en calma, sube durante el aviso y llega a 1 en la ráfaga.
	local soplo = estado:GetAttribute("VientoFase")
	local metaViento = if soplo == "Rafaga" then 1 elseif soplo == "Aviso" then 0.6 else 0
	e.viento += (metaViento - e.viento) * math.min(dt * 1.6, 1)
	e.molino += dt * (0.45 + 2.6 * e.viento)
	for _, a in e.aspas do
		table.insert(partes, a.parte)
		table.insert(poses, a.eje * CFrame.Angles(0, 0, e.molino) * a.eje:Inverse() * a.base)
	end
	for _, l in e.lavas do
		l.parte.Color = l.color:Lerp(Color3.fromRGB(255, 190, 84), 0.14 + 0.14 * sin(t * 0.9 + l.fase))
	end
	local ahora = workspace:GetServerTimeNow()
	for parte, b in e.rodando do
		if not parte.Parent then
			e.rodando[parte] = nil
			continue
		end
		local pose: CFrame
		if ahora < b.salida then
			-- Asoma entre la paja y se menea un poco.
			local k = math.clamp((ahora - b.nacido) / math.max(b.salida - b.nacido, 0.01), 0, 1)
			parte.Size = b.tam * (0.3 + 0.7 * Ritmo.suave(k * 1.6))
			pose = CFrame.new(b.puntos[1] - Vector3.yAxis * (1 - Ritmo.suave(k * 1.6)) * 0.6) * CFrame.Angles(0, 0, rad(10) * sin(k * 12) * (1 - k)) * b.giro
		else
			if parte.Size ~= b.tam then
				parte.Size = b.tam
			end
			-- Rueda hacia fuera y se endereza al frenar.
			local punto, avance, _, total = Trayectoria.posicion(b.puntos, b.velocidad, ahora - b.salida)
			local rumbo = CFrame.lookAt(Vector3.zero, (b.puntos[#b.puntos] - b.puntos[1]) * Vector3.new(1, 0, 1))
			local rueda = rumbo * CFrame.Angles(-avance * 0.8, 0, 0) * rumbo:Inverse() * b.giro
			pose = CFrame.new(punto) * rueda:Lerp(b.giro, Ritmo.suave((avance / total - 0.8) / 0.2))
		end
		table.insert(partes, parte)
		table.insert(poses, pose)
	end
	for parte, b in e.brotes do
		if parte:GetAttribute("Estado") ~= "Suelto" or not parte.Parent then
			e.brotes[parte] = nil
			parte.Size = b.tam
			continue
		end
		b.t = math.min(b.t + dt / 0.7, 1)
		local u = 1 - b.t
		local k = 0.1 + 0.9 * (1 - u * u * u + 0.35 * sin(b.t * math.pi) * u) -- crece desde la base y se pasa un pelín
		parte.Size = b.tam * k
		table.insert(partes, parte)
		table.insert(poses, b.hasta - Vector3.yAxis * (b.tam.Y / 2 * (1 - k)))
		if b.t >= 1 then
			parte.Size = b.tam
			e.brotes[parte] = nil
		end
	end
	for _, tela in e.telas do
		local amplitud = math.min(tela.onda * 0.075, 0.7) * (1 + 0.9 * e.viento)
		local onda = sin(t * 4.2 - tela.onda * 0.85 + tela.fase) * amplitud
		table.insert(partes, tela.parte)
		table.insert(poses, tela.base * CFrame.new(0, sin(t * 2.6 - tela.onda * 0.6 + tela.fase) * amplitud * 0.3, onda) * CFrame.Angles(0, rad(12) * math.cos(t * 4.2 - tela.onda * 0.85 + tela.fase), 0))
	end
	pasoFocos(e, t, dt, fase == "Frenesi", partes, poses)
	for i = #e.saltos, 1, -1 do
		local s = e.saltos[i]
		if s.parte:GetAttribute("Estado") ~= "Suelto" or not s.parte.Parent then
			table.remove(e.saltos, i) -- alguien lo recogió en el aire: manda el servidor
			s.parte.Size = s.tam
			continue
		end
		s.t = math.min(s.t + dt / 0.65, 1)
		local k = s.t
		local punto = s.desde:Lerp(s.hasta.Position, k) + Vector3.yAxis * (sin(k * math.pi) * 5)
		s.parte.Size = s.tam * (0.35 + 0.65 * k)
		table.insert(partes, s.parte)
		table.insert(poses, CFrame.new(punto) * CFrame.Angles((1 - k) * 7, 0, 0) * s.hasta.Rotation)
		if k >= 1 then
			table.remove(e.saltos, i)
		end
	end
	e.destellos.paso(dt, partes, poses)
	workspace:BulkMoveTo(partes, poses, Enum.BulkMoveMode.FireCFrameChanged)
end

return AmbienteArena
