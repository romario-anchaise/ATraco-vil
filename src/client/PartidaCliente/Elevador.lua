--!strict
-- Dibuja en este cliente el elevador del centro (modelo con la etiqueta ArenaElevador y el atributo Profundidad) según Entrada.
--   Carga: sube y baja. Compuertas: cada pieza baja Antes, se desliza Abre y termina de bajar Despues. Pasos: puentes y rampas;
--   se retiran Recoge a lo largo de su pendiente. Valla: se hunde el atributo Hunde. Efectos: emisores Polvo y LuzFoso.
--   Piezas Junta: el resplandor entre las losas. En el servidor nada de esto se mueve, y SueloFijo impide caer al foso.
-- También esconde lo que esté bajo tierra y lanza los sonidos de SonidosEntrada.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local Sonidos = require(ReplicatedStorage:WaitForChild("Partida"):WaitForChild("SonidosEntrada")) :: any
local Entrada = require(script.Parent:WaitForChild("Entrada")) :: any
local Ritmo = require(script.Parent:WaitForChild("Ritmo")) :: any

local Elevador = {}
type Pieza = { parte: BasePart, base: CFrame, antes: number, abre: Vector3, despues: number }

-- Esconde y muestra grupos de piezas con sus luces, sin tocar su transparencia.
function Elevador.velo()
	local self = {}
	local puesto, repaso = false, 0
	local luces: { [any]: boolean } = {}
	function self.paso(oculto: boolean, dt: number, grupos: { Instance })
		repaso -= dt
		if oculto == puesto and repaso > 0 then
			return
		end
		puesto, repaso = oculto, 0.5 -- lo que llega por streaming puede traer el estado que tenía al irse
		for _, g in grupos do
			for _, d in g:GetDescendants() do
				if d:IsA("BasePart") then
					d.LocalTransparencyModifier = if oculto then 1 else 0
				elseif oculto and (d:IsA("Light") or d:IsA("Beam")) and (d :: any).Enabled then
					luces[d] = true;
					(d :: any).Enabled = false
				end
			end
		end
		if not oculto then
			for l in luces do
				l.Enabled = true
			end
			table.clear(luces)
		end
	end
	return self
end

function Elevador.nuevo(modelo: Instance, animal: string)
	local self = {}
	local fondo = (modelo:GetAttribute("Profundidad") or 0) :: number
	local reposo: { [BasePart]: CFrame } = {}
	local colores: { [BasePart]: Color3 } = {}
	local carga: { BasePart }, hojas: { Pieza }, pasos: { Pieza }, valla: { BasePart } = {}, {}, {}, {}
	local emisores: { ParticleEmitter }, luz: any, brilloLuz = {}, nil, 0
	local ritmos: { [ParticleEmitter]: number } = {}
	local completa, hunde = false, 0
	local dibujado: { [string]: number } = {}
	local antes, antesSalida = nil :: number?, nil :: number?
	local sonando: { [any]: boolean } = {}
	local punto: BasePart? = nil

	local function reponer()
		for p, cf in reposo do
			if p.Parent then
				p.CFrame = cf
			end
		end
		for p, c in colores do
			p.Color = c
		end
		for e, r in ritmos do
			e.Enabled, e.Rate = false, r
		end
		if luz then
			luz.Enabled, luz.Brightness = false, brilloLuz
		end
		table.clear(dibujado)
	end
	local function leer()
		reponer()
		for _, t in { reposo, colores, carga, hojas, pasos, valla, emisores, ritmos } :: { any } do
			table.clear(t)
		end
		completa, luz = true, nil
		for _, p in modelo:GetDescendants() do
			if p:IsA("ParticleEmitter") then
				table.insert(emisores, p)
				ritmos[p] = p.Rate
			elseif p:IsA("PointLight") and p.Parent and p.Parent.Name == "LuzFoso" then
				luz, brilloLuz, punto = p, p.Brightness, p.Parent :: BasePart
			end
			if not p:IsA("BasePart") then
				continue
			end
			local grupo: Instance = p
			while grupo.Parent and grupo.Parent ~= modelo do
				grupo = grupo.Parent
			end
			if p.Name == "Junta" then
				colores[p] = p.Color
			end
			if grupo.Name == "Carga" then
				table.insert(carga, p)
			elseif grupo.Name == "Valla" then
				hunde = (grupo:GetAttribute("Hunde") or 0) :: number
				table.insert(valla, p)
			elseif grupo.Name == "Compuertas" then
				table.insert(hojas, { parte = p, base = p.CFrame, antes = (p:GetAttribute("Antes") or 0) :: number, abre = (p:GetAttribute("Abre") or Vector3.zero) :: Vector3, despues = (p:GetAttribute("Despues") or 0) :: number })
			elseif grupo.Name == "Pasos" then
				table.insert(pasos, { parte = p, base = p.CFrame, antes = 0, abre = (p:GetAttribute("Recoge") or Vector3.zero) :: Vector3, despues = 0 })
			else
				continue
			end
			reposo[p] = p.CFrame
		end
	end
	local conexion = modelo.DescendantAdded:Connect(function(d)
		if not sonando[d] and d:IsA("BasePart") then
			completa = false
		end
	end)

	local function sonar(nombre: string)
		local s = Sonidos[if nombre == "Animal" then animal else nombre]
		if not s or s.Id == "" or not punto then
			return
		end
		local sitio = Instance.new("Attachment")
		sitio.Name = "Sonido" .. nombre
		local fuente, salida, cable = Instance.new("AudioPlayer"), Instance.new("AudioEmitter"), Instance.new("Wire")
		fuente.Asset, fuente.Volume = s.Id, s.Volumen
		cable.SourceInstance, cable.TargetInstance = fuente, salida
		fuente.Parent, salida.Parent, cable.Parent = sitio, sitio, sitio
		sitio.Parent = punto
		sonando[sitio] = true
		if SoundService.DefaultListenerLocation == Enum.ListenerLocation.Default then
			SoundService.DefaultListenerLocation = Enum.ListenerLocation.Camera
		end
		fuente:Play()
		task.delay(s.Segundos + 2, function()
			sonando[sitio] = nil
			sitio:Destroy()
		end)
	end
	-- Suena lo que acaba de cumplirse; quien llega tarde no oye lo que ya pasó.
	local function pasoSonidos(pose: any)
		local s, salida = pose.s, pose.salida
		if s and antes then
			for _, m in Entrada.MOMENTOS do
				if (antes :: number) < m[2] and s >= m[2] and s - m[2] < 0.4 then
					sonar(m[1])
				end
			end
		end
		if salida and not antesSalida and salida < 0.4 then
			sonar("Descenso")
		end
		antes, antesSalida = s or -1, salida
	end

	-- Desplazamiento de la plataforma y de lo que lleva encima.
	function self.caida(pose: any): Vector3
		return Vector3.yAxis * (fondo * (pose.nivel - 1) + pose.asiento)
	end
	function self.carga(): Instance?
		return modelo:FindFirstChild("Carga")
	end
	function self.paso(partes: { BasePart }, poses: { CFrame }, pose: any)
		if not completa then
			leer()
		end
		pasoSonidos(pose)
		local function cambia(clave: string, valor: number): boolean
			if dibujado[clave] == valor then
				return false
			end
			dibujado[clave] = valor
			return true
		end
		local caida = self.caida(pose)
		if cambia("carga", caida.Y) then
			for _, p in carga do
				table.insert(partes, p)
				table.insert(poses, reposo[p] + caida)
			end
		end
		if cambia("puertas", pose.puertas) then
			local k = pose.puertas
			local a, b, c = Ritmo.suave(k / 0.3), Ritmo.suave((k - 0.12) / 0.78), Ritmo.suave((k - 0.6) / 0.4)
			for _, h in hojas do
				table.insert(partes, h.parte)
				table.insert(poses, h.base + h.abre * b + Vector3.yAxis * (h.antes * a + h.despues * c))
			end
		end
		if cambia("pasos", pose.pasos) then
			for _, h in pasos do
				table.insert(partes, h.parte)
				table.insert(poses, h.base + h.abre * (1 - pose.pasos))
			end
		end
		if cambia("valla", pose.valla) then
			for _, p in valla do
				table.insert(partes, p)
				table.insert(poses, reposo[p] - Vector3.yAxis * hunde * (1 - pose.valla))
			end
		end
		if cambia("brillo", math.round(pose.brillo * 50) / 50) then
			for p, c in colores do
				p.Color = Color3.fromRGB(34, 28, 36):Lerp(c, pose.brillo)
			end
			if luz then
				luz.Enabled, luz.Brightness = pose.brillo > 0.31, brilloLuz * pose.brillo
			end
		end
		if cambia("polvo", math.round(pose.polvo * 12) / 12) then
			for e, r in ritmos do
				e.Enabled, e.Rate = pose.polvo > 0.05, r * pose.polvo
			end
		end
	end
	function self.destruir()
		conexion:Disconnect()
		reponer()
		for sitio in sonando do
			sitio:Destroy()
		end
	end
	return self
end

return Elevador
