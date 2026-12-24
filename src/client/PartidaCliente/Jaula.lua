--!strict
-- Dibuja la jaula del animal en este cliente, con la pose de Entrada. Llega sobre la plataforma y después la suben las cadenas.
-- Sube y baja como una sola pieza (modelo Movil). Hasta que se enganchan, las cadenas cuelgan aparte, flojas. La cadena sale del gancho, pasa por la polea central y la del poste, y
-- termina en un contrapeso que baja lo que la jaula sube. Cada eslabón guarda su sitio en ella (atributo S).
-- Las piezas no colisionan: la barrera es del servidor.
local Jaula = {}

type Rueda = { parte: BasePart, centro: CFrame, base: CFrame, radio: number }
type Cadena = { gancho: Vector3, alta: Vector3, extremo: Vector3, eslabones: { { parte: BasePart, s: number, giro: CFrame } } }

function Jaula.nueva(modelo: Instance)
	local self = {}
	local altura = (modelo:GetAttribute("Altura") or 0) :: number
	local reposo: { [BasePart]: CFrame } = {}
	local moviles: { BasePart }, pesos: { BasePart } = {}, {}
	local ruedas: { Rueda }, cadenas: { Cadena } = {}, {}
	local completa = false
	local dibujada, tendida0, floja = 0, 0, 0

	local function punto(nombre: string): Vector3?
		local a = modelo:FindFirstChild(nombre, true)
		return if a and a:IsA("Attachment") then a.WorldPosition else nil
	end
	local function reponer()
		for p, cf in reposo do
			if p.Parent then
				p.CFrame = cf
			end
		end
		dibujada, tendida0, floja = 0, 0, 0
	end
	local function leer()
		reponer()
		table.clear(reposo)
		table.clear(moviles)
		table.clear(pesos)
		table.clear(ruedas)
		table.clear(cadenas)
		completa = true
		local movil, grupo = modelo:FindFirstChild("Movil"), modelo:FindFirstChild("Cadenas")
		for _, p in (if movil then movil:GetDescendants() else {}) do
			if p:IsA("BasePart") then
				reposo[p] = p.CFrame
				table.insert(moviles, p)
			end
		end
		for i, m in (if grupo then grupo:GetChildren() else {}) do
			local n = m.Name:match("%d+") or tostring(i)
			local gancho, alta, extremo = punto("Gancho" .. n), punto("Alta" .. n), punto("Extremo" .. n)
			if not gancho or not alta or not extremo then
				continue
			end
			local c: Cadena = { gancho = gancho, alta = alta, extremo = extremo, eslabones = {} }
			table.insert(cadenas, c)
			for _, p in m:GetDescendants() do
				if not p:IsA("BasePart") then
					continue
				end
				reposo[p] = p.CFrame
				local polea = p.Parent :: Instance
				if p.Name == "Eslabon" then
					table.insert(c.eslabones, { parte = p, s = p:GetAttribute("S") :: number, giro = CFrame.Angles(0, if p:GetAttribute("Cruzado") then math.pi / 2 else 0, 0) })
				elseif p.Name == "Contrapeso" then
					table.insert(pesos, p)
				elseif polea:GetAttribute("Radio") and polea:FindFirstChild("Disco") then
					table.insert(ruedas, { parte = p, centro = (polea :: any).Disco.CFrame, base = p.CFrame, radio = polea:GetAttribute("Radio") :: number })
				end
			end
		end
	end
	local conexion = modelo.DescendantAdded:Connect(function()
		completa = false -- llegó una pieza más por streaming: se vuelve a leer
	end)

	function self.movil(): Instance?
		return modelo:FindFirstChild("Movil")
	end
	-- caida: desplazamiento de la plataforma que la trae.
	function self.paso(partes: { BasePart }, poses: { CFrame }, pose: any, caida: Vector3)
		if not completa then
			leer()
		end
		local conjunto = Vector3.yAxis * altura * pose.alto + caida
		local sube = Vector3.yAxis * altura * pose.cadena
		if conjunto.Y == dibujada and sube.Y == tendida0 and pose.holgura == floja then
			return
		end
		dibujada, tendida0, floja = conjunto.Y, sube.Y, pose.holgura
		local function poner(p: BasePart, cf: CFrame)
			table.insert(partes, p)
			table.insert(poses, cf)
		end
		for _, p in moviles do
			poner(p, reposo[p] + conjunto)
		end
		for _, p in pesos do
			poner(p, reposo[p] - sube)
		end
		for _, r in ruedas do
			poner(r.parte, r.centro * CFrame.Angles(-sube.Y / r.radio, 0, 0) * r.centro:ToObjectSpace(r.base))
		end
		for _, c in cadenas do
			local gancho = c.gancho + sube
			local tramo1, recta = c.alta.Y - gancho.Y, c.extremo - c.alta
			local tendida = CFrame.lookAlong(Vector3.zero, Vector3.yAxis, recta.Unit)
			for _, e in c.eslabones do
				local s = e.s
				local cf: CFrame
				if s < tramo1 then
					-- Floja, hace una curva entre el extremo y la polea.
					cf = CFrame.new(gancho + Vector3.yAxis * s + Vector3.xAxis * (1.3 * floja * math.sin(s / math.max(tramo1, 1) * math.pi)))
				elseif s < tramo1 + recta.Magnitude then
					cf = tendida + c.alta + recta.Unit * (s - tramo1)
				else
					cf = CFrame.new(c.extremo - Vector3.yAxis * (s - tramo1 - recta.Magnitude))
				end
				poner(e.parte, cf * e.giro)
			end
		end
	end
	function self.destruir()
		conexion:Disconnect()
		reponer()
	end
	return self
end

return Jaula
