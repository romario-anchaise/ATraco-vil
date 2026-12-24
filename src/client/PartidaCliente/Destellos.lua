--!strict
-- Efectos breves de la arena, solo en este cliente: vuelo de cada entrega al depósito, caída de lo que se suelta, estrellas del huevo dorado y
-- rastro de quien corre de más. AmbienteArena crea uno por mapa y lo destruye con él.
-- No decide nada: el vuelo empieza cuando el servidor marca el recurso como Guardado, y el rastro sigue su etiqueta Veloz.
local CollectionService = game:GetService("CollectionService")

local Destellos = {}

local VUELO, ARCO = 0.42, 2.6 -- segundos y studs de altura
local CAIDA, SALTO, LEJOS = 0.32, 1.4, 14 -- lo que se suelta: segundos, altura y distancia máxima que se anima
local BOTE = 0.34
local MAX_BOTES = 12 -- recursos que saltan a la vez en un depósito
local VELOZ = "Veloz"
local CHISPA = "rbxasset://textures/particles/sparkles_main.dds"
local ORO, CREMA = Color3.fromRGB(255, 206, 74), Color3.fromRGB(255, 236, 200)

type Carga = { punto: Vector3, tam: Vector3 }
type Vuelo = { desde: Vector3, hasta: CFrame, inicial: Vector3, final: Vector3, t: number, caida: boolean }
type Bote = { base: CFrame, alto: number, t: number }
type Deposito = { chispas: ParticleEmitter, estrellas: ParticleEmitter, luz: PointLight }

local function emisor(padre: Instance, c: Color3, tam: number, rapidez: NumberRange, vida: NumberRange): ParticleEmitter
	local p = Instance.new("ParticleEmitter")
	p.Rate = 0
	p.Texture = CHISPA
	p.Color = ColorSequence.new(c)
	p.LightEmission, p.LightInfluence = 0.8, 0
	p.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, tam), NumberSequenceKeypoint.new(0.6, tam * 0.8), NumberSequenceKeypoint.new(1, 0) })
	p.Speed, p.Lifetime = rapidez, vida
	p.SpreadAngle = Vector2.new(65, 65)
	p.Acceleration = Vector3.new(0, -20, 0)
	p.RotSpeed = NumberRange.new(-160, 160)
	p.Rotation = NumberRange.new(0, 360)
	p.Parent = padre
	return p
end

function Destellos.nuevo(estado: Instance)
	local self = {}
	local cargas: { [BasePart]: Carga } = {}
	local vuelos: { [BasePart]: Vuelo } = {}
	local botes: { [BasePart]: Bote } = {}
	local depositos: { [string]: Deposito } = {}
	local rastros: { [Instance]: { Instance } } = {}
	local conexiones: { RBXScriptConnection } = {}

	-- Un ancla invisible para los puntos de emisión de los depósitos; se crean con la primera entrega de cada equipo.
	local ancla = Instance.new("Part")
	ancla.Name = "DestellosArena"
	ancla.Anchored, ancla.CanCollide, ancla.CanTouch, ancla.CanQuery = true, false, false, false
	ancla.Transparency, ancla.Size = 1, Vector3.one
	ancla.Parent = workspace

	local function deposito(teamId: string): Deposito?
		local punto = estado:GetAttribute("Deposito_" .. teamId)
		if typeof(punto) ~= "Vector3" then
			return nil
		end
		local d = depositos[teamId]
		if not d then
			local a = Instance.new("Attachment")
			a.Parent = ancla
			local luz = Instance.new("PointLight")
			luz.Color, luz.Range, luz.Brightness, luz.Shadows, luz.Enabled = ORO, 16, 0, false, false
			luz.Parent = a
			d = {
				chispas = emisor(a, CREMA, 0.45, NumberRange.new(5, 8), NumberRange.new(0.3, 0.45)),
				estrellas = emisor(a, ORO, 1.1, NumberRange.new(9, 20), NumberRange.new(0.75, 1.15)), luz = luz,
			}
			depositos[teamId] = d
		end
		(d.luz.Parent :: Attachment).WorldPosition = punto + Vector3.yAxis * 1.6
		return d
	end

	-- El recurso se asienta y mueve a sus vecinos; con uno dorado salta el depósito entero, en onda, y se ilumina.
	local function aterrizar(h: BasePart, v: Vuelo)
		local equipo = h:GetAttribute("Equipo")
		local dorado = h:GetAttribute("Tipo") == "Dorado"
		local cerca: { { parte: BasePart, d: number } } = {}
		for _, o in CollectionService:GetTagged("RecursoRonda") do
			if o:IsA("BasePart") and o ~= h and not vuelos[o] and not botes[o] and o:GetAttribute("Estado") == "Guardado" and o:GetAttribute("Equipo") == equipo then
				local d = (o.Position - v.hasta.Position).Magnitude
				if dorado or d < 2 then
					table.insert(cerca, { parte = o, d = d })
				end
			end
		end
		table.sort(cerca, function(a, b)
			return a.d < b.d
		end)
		botes[h] = { base = v.hasta, alto = if dorado then 1 else 0.45, t = 0 }
		for i = 1, math.min(#cerca, MAX_BOTES - 1) do
			local o = cerca[i]
			botes[o.parte] = { base = o.parte.CFrame, alto = if dorado then 0.8 else 0.22, t = -0.05 * o.d }
		end
		local d = deposito(tostring(equipo))
		if d and dorado then
			d.estrellas:Emit(16)
			d.luz.Brightness, d.luz.Enabled = 1.8, true
		elseif d then
			d.chispas:Emit(5)
		end
	end

	-- Se llama cada vez que cambia el estado de un recurso.
	function self.observar(h: BasePart)
		local situacion = h:GetAttribute("Estado")
		local carga = cargas[h]
		if (situacion == "Guardado" or situacion == "Suelto") and not carga then
			return -- ya está en movimiento o asentado
		end
		cargas[h], vuelos[h], botes[h] = nil, nil, nil
		if situacion == "Transportado" then
			cargas[h] = { punto = h.Position, tam = h.Size }
		elseif situacion == "Guardado" then
			vuelos[h] = { desde = carga.punto, hasta = h.CFrame, inicial = carga.tam, final = h.Size, t = 0, caida = false }
		elseif situacion == "Suelto" and (h.Position - carga.punto).Magnitude < LEJOS then
			vuelos[h] = { desde = carga.punto, hasta = h.CFrame, inicial = carga.tam, final = h.Size, t = 0, caida = true }
		end
	end

	---------------------------------------------------------------- rastro
	local function quitarRastro(personaje: Instance)
		local piezas = rastros[personaje]
		rastros[personaje] = nil
		for _, o in piezas or {} do
			o:Destroy()
		end
	end
	local function ponerRastro(personaje: Instance)
		local raiz = personaje:WaitForChild("HumanoidRootPart", 5)
		local humanoide = personaje:FindFirstChildOfClass("Humanoid")
		if not raiz or not raiz:IsA("BasePart") or not humanoide or rastros[personaje] or not ancla.Parent or not CollectionService:HasTag(personaje, VELOZ) then
			return
		end
		local y = 0.25 - raiz.Size.Y / 2 - humanoide.HipHeight
		local a, b, estela = Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("Trail")
		a.Name, b.Name, estela.Name = "RastroI", "RastroD", "Rastro"
		a.Position, b.Position = Vector3.new(-0.55, y, 0.3), Vector3.new(0.55, y, 0.3)
		estela.Attachment0, estela.Attachment1 = a, b
		estela.Color = ColorSequence.new(Color3.fromRGB(255, 176, 96), Color3.fromRGB(255, 110, 190))
		estela.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 1) })
		estela.WidthScale = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0.25) })
		estela.Lifetime, estela.MinLength = 0.4, 0.15
		estela.LightEmission, estela.LightInfluence = 0.5, 0
		rastros[personaje] = { a, b, estela }
		a.Parent, b.Parent, estela.Parent = raiz, raiz, raiz
	end
	table.insert(conexiones, CollectionService:GetInstanceAddedSignal(VELOZ):Connect(ponerRastro))
	table.insert(conexiones, CollectionService:GetInstanceRemovedSignal(VELOZ):Connect(quitarRastro))
	for _, personaje in CollectionService:GetTagged(VELOZ) do
		task.spawn(ponerRastro, personaje)
	end

	---------------------------------------------------------------- cada fotograma
	function self.paso(dt: number, partes: { BasePart }, poses: { CFrame })
		for h, c in cargas do
			if not h.Parent then
				cargas[h] = nil
			elseif h:GetAttribute("Estado") == "Transportado" then
				c.punto, c.tam = h.Position, h.Size
			else
				self.observar(h) -- la posición nueva puede llegar un instante antes que la señal del atributo
			end
		end
		for h, v in vuelos do
			if not h.Parent then
				vuelos[h] = nil
				continue
			end
			v.t = math.min(v.t + dt / (if v.caida then CAIDA else VUELO), 1)
			local k = v.t * v.t * (3 - 2 * v.t)
			h.Size = v.inicial:Lerp(v.final, k)
			table.insert(partes, h)
			table.insert(poses, CFrame.new(v.desde:Lerp(v.hasta.Position, k) + Vector3.yAxis * (math.sin(k * math.pi) * (if v.caida then SALTO else ARCO))) * CFrame.Angles(if v.caida then 0 else (1 - k) * 6, 0, 0) * v.hasta.Rotation)
			if v.t >= 1 then
				vuelos[h] = nil
				if v.caida then
					botes[h] = { base = v.hasta, alto = 0.5, t = 0 }
				else
					aterrizar(h, v)
				end
			end
		end
		for h, b in botes do
			if not h.Parent then
				botes[h] = nil
				continue
			end
			b.t = math.min(b.t + dt / BOTE, 1)
			table.insert(partes, h)
			table.insert(poses, b.base + Vector3.yAxis * (b.alto * math.sin(math.max(b.t, 0) * math.pi)))
			if b.t >= 1 then
				botes[h] = nil
			end
		end
		for _, d in depositos do
			if d.luz.Enabled then
				d.luz.Brightness = math.max(0, d.luz.Brightness - dt * 2)
				d.luz.Enabled = d.luz.Brightness > 0
			end
		end
	end

	function self.destruir()
		for _, c in conexiones do
			c:Disconnect()
		end
		for h, v in vuelos do
			h.CFrame, h.Size = v.hasta, v.final
		end
		for h, b in botes do
			h.CFrame = b.base
		end
		for personaje in table.clone(rastros) do
			quitarRastro(personaje)
		end
		table.clear(cargas)
		table.clear(vuelos)
		table.clear(botes)
		ancla:Destroy()
	end
	return self
end

return Destellos
