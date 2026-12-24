--!strict
-- Ráfagas de viento del mapa: Calma -> Aviso -> Rafaga -> Calma. Las cifras están en Config.Ambiente del mapa.
-- Publica el estado para que cada cliente anime hierba, banderas y molino; el freno lo decide solo este módulo.
-- Frena a quien camina contra el viento dentro del radio expuesto y fuera de las zonas protegidas (ShelterZone).
local Partida = script.Parent.Parent
local Movimiento = require(Partida.Movimiento)
local Red = require(Partida.Red)

local Viento = {}
local PLANO = Vector3.new(1, 0, 1)
-- Segundos que se adelanta la entrada al resguardo: el servidor ve al jugador con retraso y revisa cada 0,1 s;
-- sin esto, el freno llegaría cuando ya está entre los setos.
local ANTICIPO = 0.45

local function dentro(zona: BasePart, punto: Vector3): boolean
	local p = zona.CFrame:PointToObjectSpace(punto)
	local m = zona.Size / 2
	return math.abs(p.X) <= m.X and math.abs(p.Y) <= m.Y and math.abs(p.Z) <= m.Z
end

-- Factor de velocidad por viento de un personaje en este instante (1 = sin efecto).
function Viento.factor(mapa: any, raiz: BasePart, direccion: Vector3): number
	local cfg = mapa.config.Ambiente
	if ((raiz.Position - mapa.centro) * PLANO).Magnitude > cfg.RadioExpuesto then
		return 1
	end
	local v = raiz.AssemblyLinearVelocity * PLANO
	if v.Magnitude < 2 then
		return 1
	end
	local proxima = raiz.Position + v * ANTICIPO
	for _, zona in mapa.markers.zonasProtegidas do
		if dentro(zona, raiz.Position) or dentro(zona, proxima) then
			return 1
		end
	end
	local enContra = -v.Unit:Dot(direccion)
	if enContra < 0.3 then
		return 1
	end
	-- Escalones de 5 %: evita reenviar la velocidad por cambios mínimos de rumbo.
	return 1 - math.round(cfg.Intensidad * math.min(enContra, 1) * 20) / 20
end

-- participantes() devuelve una tabla cuyas claves son quienes están en el mapa.
function Viento.iniciar(mapa: any, participantes: () -> { [any]: any })
	local cfg = mapa.config.Ambiente
	local azar = Random.new()
	local afectados: { [any]: boolean } = {}
	local function soltar(p: any)
		afectados[p] = nil
		Movimiento.poner(p, "Viento", nil)
		p:SetAttribute("ContraViento", nil)
	end
	local function fase(nombre: string, direccion: Vector3, segundos: number)
		Red.publicar("VientoDireccion", direccion)
		Red.publicar("VientoHasta", workspace:GetServerTimeNow() + segundos)
		Red.publicar("VientoFase", nombre)
	end
	mapa.track(function()
		for p in table.clone(afectados) do
			soltar(p)
		end
		for _, clave in { "VientoFase", "VientoDireccion", "VientoHasta" } do
			Red.publicar(clave, nil)
		end
	end)
	mapa.track(task.spawn(function()
		local bolsa: { Vector3 } = {}
		while true do
			-- Cada dirección sale una vez antes de repetir: los cuatro equipos la sufren por igual.
			if #bolsa == 0 then
				bolsa = table.clone(cfg.Direcciones)
				azar:Shuffle(bolsa)
			end
			local direccion = (table.remove(bolsa) :: Vector3).Unit
			fase("Calma", direccion, cfg.Intervalo)
			task.wait(cfg.Intervalo)
			fase("Aviso", direccion, cfg.Aviso)
			task.wait(cfg.Aviso)
			fase("Rafaga", direccion, cfg.Duracion)
			local fin = workspace:GetServerTimeNow() + cfg.Duracion
			while workspace:GetServerTimeNow() < fin do
				local presentes = participantes()
				for p in presentes do
					local personaje: Model? = p.Character
					local raiz = personaje and personaje:FindFirstChild("HumanoidRootPart")
					local f = if raiz and raiz:IsA("BasePart") then Viento.factor(mapa, raiz, direccion) else 1
					if f < 1 then
						afectados[p] = true
						Movimiento.poner(p, "Viento", f)
						p:SetAttribute("ContraViento", true)
					elseif afectados[p] then
						soltar(p)
					end
				end
				for p in table.clone(afectados) do
					if not presentes[p] then
						soltar(p)
					end
				end
				task.wait(0.1)
			end
			for p in table.clone(afectados) do
				soltar(p)
			end
		end
	end))
end

return Viento
