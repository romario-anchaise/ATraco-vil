--!strict
-- Estado de los recursos de una ronda (huevos, cristales, leche...) y de los depósitos. Lo propio de cada recurso
-- y su generación viene de la ficha del mapa (Config.Recurso y Config.Generacion).
-- Cada unidad tiene un id y está en un solo sitio: Rodando, Suelto, Transportado o Guardado. Las transiciones no
-- ceden el hilo (nada de task.wait), así que dos solicitudes simultáneas se resuelven una tras otra y la segunda
-- ya ve el cambio.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local partida = ReplicatedStorage:WaitForChild("Partida")
local Config = require(partida:WaitForChild("ConfigRonda"))
local Trayectoria = require(partida:WaitForChild("Trayectoria"))

local Recursos = {}
Recursos.__index = Recursos

type Unidad = {
	id: number, tipo: string, estado: string, parte: BasePart,
	portador: any?, equipo: string?, hueco: number?, union: Weld?,
	puntos: { Vector3 }?, salida: number?, destino: BasePart?, vence: number?,
}
export type Conteo = { total: number, valor: number, tipos: { [string]: number } }

local COLUMNAS, FILAS, PASO_X, PASO_Z = 6, 3, 1.45, 1.35
local DELANTE = CFrame.new(0, 0.25, -1.9)
local PLANO = Vector3.new(1, 0, 1)

local function base(m: BasePart): Vector3
	return m.Position - Vector3.yAxis * (m.Size.Y / 2)
end

function Recursos.nuevo(rondaId: string, mapa: any)
	local carpeta = Instance.new("Folder")
	carpeta.Name = "Recursos"
	carpeta.Parent = mapa.runtime
	return setmetatable({
		rondaId = rondaId, mapa = mapa, carpeta = carpeta, azar = Random.new(),
		recurso = mapa.config.Recurso, generacion = mapa.config.Generacion,
		lista = {} :: { [number]: Unidad }, porPortador = {} :: { [any]: Unidad },
		generados = 0, siguienteId = 0, bolsa = {} :: { string }, turnos = {} :: { any },
	}, Recursos)
end

function Recursos._modelo(self: any, tipo: string): BasePart
	return (ServerStorage :: any).Recursos[self.recurso.Tipos[tipo].Modelo]
end

function Recursos._crearParte(self: any, h: Unidad)
	local parte = self:_modelo(h.tipo):Clone()
	parte.Name = "Recurso" .. h.id
	parte:SetAttribute("RecursoId", h.id)
	parte:SetAttribute("Tipo", h.tipo)
	parte:SetAttribute("Nombre", self.recurso.Tipos[h.tipo].Nombre)
	parte:SetAttribute("Estado", h.estado)
	h.parte = parte
	CollectionService:AddTag(parte, "RecursoRonda")
end

function Recursos._marcar(_self: any, h: Unidad, estado: string)
	h.estado = estado
	h.parte:SetAttribute("Equipo", h.equipo)
	h.parte:SetAttribute("Estado", estado)
end

function Recursos._separar(self: any, h: Unidad)
	if h.union then
		h.union:Destroy()
		h.union = nil
	end
	if h.portador then
		self.porPortador[h.portador] = nil
		local personaje = h.portador.Character
		if personaje then
			personaje:SetAttribute("Carga", nil)
		end
		h.portador = nil
	end
	h.equipo, h.hueco, h.puntos, h.salida, h.destino, h.vence = nil, nil, nil, nil, nil, nil
end

function Recursos._dejarEn(self: any, h: Unidad, suelo: Vector3)
	h.parte.Anchored = true
	h.parte.Size = self:_modelo(h.tipo).Size
	h.parte.AssemblyLinearVelocity = Vector3.zero
	h.parte.CFrame = CFrame.new(suelo + Vector3.yAxis * (h.parte.Size.Y / 2)) * CFrame.Angles(0, h.id * 2.4, 0)
	self:_marcar(h, "Suelto")
end

function Recursos.sueltos(self: any): number
	local n = 0
	for _, h in self.lista do
		if h.estado == "Suelto" or h.estado == "Rodando" then
			n += 1
		end
	end
	return n
end

---------------------------------------------------------------- generación
-- Bolsa con las cantidades de Reparto, barajada: con 9 normales y 1 dorado, cada bloque de diez trae un dorado
-- en una posición al azar.
function Recursos._tipoSiguiente(self: any): string
	if #self.bolsa == 0 then
		for tipo, datos in self.recurso.Tipos do
			for _ = 1, datos.Reparto do
				table.insert(self.bolsa, tipo)
			end
		end
		table.sort(self.bolsa)
		self.azar:Shuffle(self.bolsa)
	end
	return self.bolsa[#self.bolsa]
end

-- Reparte turnos barajados entre zonas: cada una sale una vez antes de repetir.
function Recursos._turno(self: any, opciones: { any }): any
	if #self.turnos == 0 then
		self.turnos = table.clone(opciones)
		self.azar:Shuffle(self.turnos)
	end
	return table.remove(self.turnos)
end

-- Sin nada encima ni en camino.
function Recursos._libre(self: any, m: BasePart): boolean
	for _, h in self.lista do
		if h.estado == "Suelto" or h.estado == "Rodando" then
			local donde: BasePart = h.destino or h.parte
			if ((donde.Position - m.Position) * PLANO).Magnitude < 3 then
				return false
			end
		end
	end
	return true
end

function Recursos._marcadorLibre(self: any, rareza: string?): BasePart?
	local porGrupo: { [any]: { BasePart } } = {}
	local grupos: { any }, especiales: { BasePart } = {}, {}
	for _, m in self.mapa.markers.resourceSpawns do
		local libre = self:_libre(m)
		local suya = m:GetAttribute("Rarity")
		if libre and suya then
			if suya == rareza then
				table.insert(especiales, m)
			end
		elseif libre then
			local g = m:GetAttribute("Grupo") or 0
			if not porGrupo[g] then
				porGrupo[g] = {}
				table.insert(grupos, g)
			end
			table.insert(porGrupo[g], m)
		end
	end
	if #especiales > 0 then
		return especiales[self.azar:NextInteger(1, #especiales)]
	elseif #grupos == 0 then
		return nil
	end
	local primero = grupos[1]
	local lista = porGrupo[self:_turno(grupos)] or porGrupo[primero]
	return lista[self.azar:NextInteger(1, #lista)]
end

-- Deja una unidad medio oculta en el nido (marcador Nest); a los EnNido segundos rueda sobre el borde hasta su marcador.
function Recursos._rodar(self: any, h: Unidad, destino: BasePart)
	local nido: BasePart = self.mapa.markers.nido
	local tam = self:_modelo(h.tipo).Size
	local final = base(destino)
	local rumbo = ((final - nido.Position) * PLANO).Unit
	local radio, paja = nido.Size.X / 2, nido.Position.Y
	local alto = tam.Y / 2
	local centro = nido.Position * PLANO
	local puntos = {
		centro + rumbo * (radio - 2.4) + Vector3.yAxis * (paja + 0.1),
		centro + rumbo * (radio + 0.2) + Vector3.yAxis * (paja + 0.5 + alto),
		centro + rumbo * (radio + 2.8) + Vector3.yAxis * (final.Y + alto),
		final + Vector3.yAxis * alto,
	}
	for i, p in puntos do
		h.parte:SetAttribute("P" .. i, p)
	end
	h.puntos, h.destino = puntos, destino
	h.salida = workspace:GetServerTimeNow() + self.generacion.EnNido
	h.parte.Anchored = true
	h.parte.CFrame = CFrame.new(puntos[1])
	h.parte:SetAttribute("Velocidad", self.generacion.Velocidad)
	h.parte:SetAttribute("SalidaEn", h.salida)
	self:_marcar(h, "Rodando")
end

-- Hace crecer una unidad en un marcador (patrón Crece).
function Recursos._brotar(self: any, h: Unidad, marcador: BasePart)
	self:_dejarEn(h, base(marcador))
	h.parte:SetAttribute("BrotaEn", workspace:GetServerTimeNow())
end

-- Tipo y marcador de la próxima unidad, o nil si ahora mismo no cabe otra. El marcador se mantiene mientras siga libre.
function Recursos.previsto(self: any): (string?, BasePart?)
	if self:sueltos() >= self.generacion.Maximo then
		self.elegido = nil
		return nil, nil
	end
	local tipo = self:_tipoSiguiente()
	local elegido: BasePart? = self.elegido
	if not elegido or not self:_libre(elegido) then
		elegido = self:_marcadorLibre(self.recurso.Tipos[tipo].Marcador)
		self.elegido = elegido
	end
	if not elegido then
		return nil, nil
	end
	return tipo, elegido
end

-- Pone una unidad si hay sitio. Devuelve su id, o nil si se alcanzó el límite (la bolsa no avanza).
function Recursos.generar(self: any): number?
	local tipo, marcador = self:previsto()
	if not tipo or not marcador then
		return nil
	end
	self.elegido = nil
	table.remove(self.bolsa)
	self.generados += 1
	self.siguienteId += 1
	local h: Unidad = { id = self.siguienteId, tipo = tipo, estado = "Suelto", parte = nil :: any }
	self:_crearParte(h)
	h.parte:SetAttribute("NacidoEn", workspace:GetServerTimeNow())
	self.lista[h.id] = h
	local patron = self.generacion.Patron
	if patron == "Nido" then
		self:_rodar(h, marcador)
	elseif patron == "Crece" then
		self:_brotar(h, marcador)
	else
		self:_dejarEn(h, base(marcador))
	end
	h.parte.Parent = self.carpeta
	return h.id
end

---------------------------------------------------------------- acciones de los jugadores
function Recursos.posicion(self: any, h: Unidad): Vector3
	if h.estado == "Rodando" and h.puntos and h.salida then
		return (Trayectoria.posicion(h.puntos, self.generacion.Velocidad, workspace:GetServerTimeNow() - h.salida))
	end
	return h.parte.Position
end

function Recursos.carga(self: any, portador: any): Unidad?
	return self.porPortador[portador]
end

-- Recoge una unidad suelta, rodando o del depósito de otro equipo. Devuelve éxito y el equipo robado, si lo hubo.
function Recursos.recoger(self: any, portador: any, equipo: string, raiz: BasePart, id: number): (boolean, string?)
	local h: Unidad? = self.lista[id]
	if not h or self.porPortador[portador] then
		return false, nil
	end
	local robado: string? = nil
	if h.estado == "Rodando" and h.salida and workspace:GetServerTimeNow() < h.salida then
		return false, nil -- aún está en el nido
	elseif h.estado == "Suelto" or h.estado == "Rodando" then
		local alcance = Config.Alcances.Recoger + (if h.estado == "Rodando" then Config.Alcances.ToleranciaMovil else 0)
		if (raiz.Position - self:posicion(h)).Magnitude > alcance then
			return false, nil
		end
	elseif h.estado == "Guardado" and h.equipo and h.equipo ~= equipo then
		local deposito = self.mapa.markers.teams[h.equipo].deposit
		if (raiz.Position - deposito.Position).Magnitude > Config.Alcances.Deposito then
			return false, nil
		end
		robado = h.equipo
	else
		return false, nil
	end
	self:_separar(h)
	self.porPortador[portador] = h
	h.portador = portador
	h.parte.Size = self:_modelo(h.tipo).Size
	h.parte.CFrame = raiz.CFrame * DELANTE
	local union = Instance.new("Weld")
	union.Part0, union.Part1, union.C0 = raiz, h.parte, DELANTE
	union.Parent = h.parte
	h.union = union
	h.parte.Anchored = false
	self:_marcar(h, "Transportado")
	portador.Character:SetAttribute("Carga", h.tipo)
	return true, robado
end

-- Entrega en el depósito propio. Con las manos vacías o lejos no hace nada. Devuelve éxito, nombre y tipo.
function Recursos.entregar(self: any, portador: any, equipo: string, raiz: BasePart): (boolean, string?, string?)
	local h: Unidad? = self.porPortador[portador]
	local deposito: BasePart = self.mapa.markers.teams[equipo].deposit
	if not h or (raiz.Position - deposito.Position).Magnitude > Config.Alcances.Deposito then
		return false, nil
	end
	self:_separar(h)
	local ocupado: { [number]: boolean } = {}
	for _, otro in self.lista do
		if otro.estado == "Guardado" and otro.equipo == equipo and otro.hueco then
			ocupado[otro.hueco] = true
		end
	end
	local hueco = 0
	while ocupado[hueco] do
		hueco += 1
	end
	h.equipo, h.hueco = equipo, hueco
	local datos = self.recurso.Tipos[h.tipo]
	local tam = self:_modelo(h.tipo).Size * (datos.EscalaGuardado or 0.7)
	local capa = math.floor(hueco / (COLUMNAS * FILAS))
	local x = hueco % COLUMNAS - (COLUMNAS - 1) / 2
	local z = math.floor(hueco / COLUMNAS) % FILAS - (FILAS - 1) / 2
	h.parte.Anchored = true
	h.parte.Size = tam
	-- El fondo de la bandeja queda a la altura del centro del marcador.
	h.parte.CFrame = deposito.CFrame * CFrame.new(x * PASO_X, tam.Y / 2 - 0.05 + capa * tam.Y * 0.83, z * PASO_Z)
	self:_marcar(h, "Guardado")
	return true, datos.Nombre, h.tipo
end

---------------------------------------------------------------- caídas y zona válida
-- Busca suelo libre cerca de un punto. Fuera del mapa o dentro de un obstáculo, usa el marcador libre más próximo.
-- desde: quién lo suelta; no se deja nada al otro lado de una pared o valla.
function Recursos._sueloValido(self: any, punto: Vector3, desde: Vector3?): Vector3
	local geometria = self.mapa.model:FindFirstChild("Geometry")
	local marcadores: { BasePart } = self.mapa.markers.resourceSpawns
	local zona = self.mapa.config.Zona
	local rayo = RaycastParams.new()
	rayo.FilterType = Enum.RaycastFilterType.Include
	rayo.FilterDescendantsInstances = { geometria }
	rayo.RespectCanCollide = true
	local volumen = OverlapParams.new()
	volumen.FilterType = Enum.RaycastFilterType.Include
	volumen.FilterDescendantsInstances = { geometria }
	volumen.RespectCanCollide = true
	for _, radio in { 0, 2.5, 5 } do
		for i = 1, if radio == 0 then 1 else 8 do
			local giro = i * math.pi / 4
			local origen = punto + Vector3.new(math.cos(giro) * radio, 2, math.sin(giro) * radio)
			if desde and workspace:Raycast(desde, origen - desde, rayo) then
				continue
			end
			local r = workspace:Raycast(origen, Vector3.yAxis * -40, rayo)
			if r and r.Normal.Y > 0.7 and r.Position.Y > zona.AlturaMinima and r.Position.Y < zona.AlturaMaxima
				and ((r.Position - self.mapa.centro) * PLANO).Magnitude < zona.Radio
				and #workspace:GetPartBoundsInRadius(r.Position + Vector3.yAxis * 1.7, 1.2, volumen) == 0 then
				return r.Position
			end
		end
	end
	local mejor, menor = marcadores[1], math.huge
	for _, m in marcadores do
		local d = (m.Position - punto).Magnitude + (if self:_libre(m) then 0 else 1000)
		if d < menor then
			mejor, menor = m, d
		end
	end
	return base(mejor)
end

-- Suelta lo que lleve el portador (golpe, caída o abandono) cerca de sus pies. Conserva id, tipo y valor.
function Recursos.soltar(self: any, portador: any): boolean
	local h: Unidad? = self.porPortador[portador]
	if not h then
		return false
	end
	local punto = h.parte.Position
	local raiz = portador.Character and portador.Character:FindFirstChild("HumanoidRootPart")
	self:_separar(h)
	if not h.parte.Parent then
		self:_reponerParte(h)
	end
	self:_dejarEn(h, self:_sueloValido(punto, if raiz then raiz.Position else nil))
	self:_programarRetorno(h)
	return true
end

-- Regla de recuperación: con ReposoCaido en la ficha, lo que alguien suelta y nadie recoge en ese tiempo vuelve a brotar
-- en un marcador libre, esté donde esté. Así no queda nada atascado.
function Recursos._programarRetorno(self: any, h: Unidad)
	local segundos: number? = self.generacion.ReposoCaido
	h.vence = if segundos then workspace:GetServerTimeNow() + segundos else nil
end

function Recursos._reponerParte(self: any, h: Unidad)
	self:_crearParte(h)
	h.parte.Parent = self.carpeta
end

-- Mantenimiento: asienta lo que terminó de rodar, recupera lo caído que nadie recogió y repone piezas destruidas
-- por el motor (p. ej. al caer al vacío).
function Recursos.revisar(self: any)
	local ahora = workspace:GetServerTimeNow()
	for _, h in self.lista do
		if h.parte.Parent ~= self.carpeta then
			local punto = h.parte.Position
			self:_separar(h)
			self:_reponerParte(h)
			self:_dejarEn(h, self:_sueloValido(punto))
			self:_programarRetorno(h)
		elseif h.estado == "Rodando" and h.puntos and h.salida then
			local punto, _, fin = Trayectoria.posicion(h.puntos, self.generacion.Velocidad, ahora - h.salida)
			if fin then
				self:_separar(h)
				self:_dejarEn(h, punto - Vector3.yAxis * (h.parte.Size.Y / 2))
			end
		elseif h.estado == "Suelto" and h.vence and ahora >= h.vence then
			local marcador = self:_marcadorLibre(self.recurso.Tipos[h.tipo].Marcador)
			if marcador then -- si están todos ocupados, espera
				self:_separar(h)
				self:_brotar(h, marcador)
			end
		end
	end
end

function Recursos.conteo(self: any, equipo: string): Conteo
	local c = { total = 0, valor = 0, tipos = {} }
	for tipo in self.recurso.Tipos do
		c.tipos[tipo] = 0
	end
	for _, h in self.lista do
		if h.estado == "Guardado" and h.equipo == equipo then
			c.total += 1
			c.valor += self.recurso.Tipos[h.tipo].Valor
			c.tipos[h.tipo] += 1
		end
	end
	return c
end

return Recursos
