--!strict
-- Contrato: el módulo devuelve crear(reposo), que devuelve animar(t, dt, pulsos, avisos) -> poses.
--   avisos: lo que el servidor anuncia. recurso y tipo: segundos que faltan para el próximo y cuál es. viento: segundos
--   que faltan para la ráfaga; direccion: hacia dónde sopla, en el marco del animal. libre: segundos desde que se abrió la
--   jaula. encerrado: todavía no se abrió. variante: 1 a 3, cuál de las reacciones hace al quedar libre; todas duran lo
--   mismo y salen iguales en todos los clientes. Falta lo que no esté anunciado.
--   reposo[grupo]: centro de las piezas del grupo en reposo. Marco del animal: origen en el cuerpo, +Z hacia la cara.
--   t: reloj del servidor. dt: segundos desde el paso anterior. pulsos: recursos soltados hasta ahora.
--   poses.grupos[grupo]: movimiento respecto al reposo (identidad = quieto); un grupo que falte sigue a Cuerpo.
--   poses.ojos: apertura de 0 a 1. poses.escalas[grupo]: ensanchamiento al respirar.
local Ritmo = require(script.Parent.Parent:WaitForChild("Ritmo")) :: any
local rad, sin, cos = math.rad, math.sin, math.cos
local GESTOS = {
	{ nombre = "Bajar", peso = 4, duracion = 6 },
	{ nombre = "Alzar", peso = 2, duracion = 4 },
	{ nombre = "Sacudir", peso = 1.5, duracion = 1.6 },
	{ nombre = "Nada", peso = 2, duracion = 1 },
}
local BAJAR = { { 0, 0 }, { 1.6, 1 }, { 2.4, 0.86 }, { 3.1, 1 }, { 3.9, 0.9 }, { 6, 0 } }
local ALZAR = { { 0, 0 }, { 1.1, 1 }, { 2.7, 0.9 }, { 4, 0 } }
-- Al abrirse la jaula cambia el peso de lado, mueve las orejas y sacude un poco la campana. Variantes: hacia un lado, hacia el
-- otro, o con un meneo de cabeza.
local LIBRE_DURA = 2.8
local LIBRES = {
	{ alza = { { 0.2, 0 }, { 0.8, 1 }, { 1.6, 0.8 }, { 2.6, 0 } }, peso = { { 0, 0 }, { 0.55, -1.5 }, { 1.4, 1.5 }, { 2.7, 0 } }, menea = { { 0, 0 } } },
	{ alza = { { 0, 0 }, { 0.6, 1.1 }, { 1.8, 1 }, { 2.6, 0 } }, peso = { { 0.2, 0 }, { 0.8, 1.5 }, { 1.7, -1.3 }, { 2.7, 0 } }, menea = { { 0, 0 } } },
	{ alza = { { 0.1, 0 }, { 0.5, 0.7 }, { 1.4, 0.3 }, { 2, 0.7 }, { 2.7, 0 } }, peso = { { 0, 0 }, { 0.6, 1.3 }, { 1.5, -1.3 }, { 2.7, 0 } }, menea = { { 0.5, 0 }, { 0.8, 0.7 }, { 1.4, 0.7 }, { 1.8, 0 } } },
}
local CAMPANA = { { 0.2, 0 }, { 0.6, 1 }, { 1.7, 0.8 }, { 2.7, 0 } }
local COLA = { { nombre = "Coletazo", peso = 3, duracion = 2 }, { nombre = "Nada", peso = 1, duracion = 1 } }
local COLETAZO = { { 0, 0 }, { 0.35, -0.45 }, { 0.8, 1 }, { 1.25, -0.5 }, { 1.6, 0.15 }, { 2, 0 } }
local OREJA = { { 0, 0 }, { 0.09, 1 }, { 0.2, -0.35 }, { 0.31, 0.75 }, { 0.6, 0 } }
local SACUDON = { { nombre = "Oreja", peso = 3, duracion = 0.6 }, { nombre = "Nada", peso = 1, duracion = 0.5 } }
local ANCLA = Vector3.new(0, 0.3, 11.6) -- de donde cuelga la campana
local PATAS = { "PataDelanteraIzquierda", "PataDelanteraDerecha", "PataTraseraIzquierda", "PataTraseraDerecha" }

-- Cada tramo de la cola repite el gesto un poco después que el anterior.
local function cola(t: number): number
	local gesto, s, turno = Ritmo.gesto(31, t, 7.3, COLA)
	local lado = if Ritmo.azar(31, turno, 3) < 0.5 then -1 else 1
	local golpe = if gesto == "Coletazo" then lado * (0.7 + 0.3 * Ritmo.azar(31, turno, 4)) * Ritmo.curva(s, COLETAZO) else 0
	return 2.2 * sin(t * 0.9 + 0.6 * sin(t * 0.23)) + 8.5 * golpe
end
local function oreja(canal: number, t: number, periodo: number): (number, number)
	local gesto, s = Ritmo.gesto(canal, t, periodo, SACUDON)
	return if gesto == "Oreja" then Ritmo.curva(s, OREJA) else 0, Ritmo.mirada(canal + 1, t, periodo * 1.7, 0.5)
end

return function(reposo: { [string]: Vector3 })
	local vistos: number? = nil
	local golpe, eco = Ritmo.resorte(), Ritmo.resorte()
	local seguidor: { [string]: any } = { X = Ritmo.resorte(), Z = Ritmo.resorte() }
	local alerta, turnero, tension = Ritmo.resorte(), Ritmo.turnero(), 0
	return function(t: number, dt: number, pulsos: number, avisos: any): any
		-- Antes de la ráfaga levanta la cabeza hacia el viento, aguza las orejas y hace sonar la campana, cada vez más.
		local falta: number? = if avisos then avisos.viento else nil
		if falta then
			tension = 1 - math.clamp(falta / 3, 0, 1)
		end
		local previa = math.clamp(Ritmo.seguir(alerta, if falta then 1 else 0, dt, 5, 1), 0, 1)
		local origen = if avisos and avisos.direccion then math.clamp(-avisos.direccion.X, -1, 1) else 0
		local libera: number = if avisos and avisos.libre then avisos.libre else 9
		local reaccion = LIBRES[(if avisos then avisos.variante else nil) or 1] or LIBRES[1]
		local alivio = Ritmo.curva(libera, reaccion.alza)
		local tiembla = previa * (0.35 + 0.65 * tension) + 0.9 * Ritmo.curva(libera, CAMPANA)
		local nuevos = pulsos - (vistos or pulsos)
		vistos = pulsos
		if nuevos > 0 then
			golpe.velocidad += 3 + 3 * Ritmo.azar(32, pulsos, 1)
		end
		local toque = Ritmo.reaccion(golpe, eco, dt, 6, 0.5)

		local aire = Ritmo.respirar(t, 1.35)
		local calma = math.max(1 - Ritmo.suave(libera / 0.5), Ritmo.suave((libera - 2) / 1.5))
		local apoyo = Ritmo.mirada(33, t, 10, 2.8) * calma + Ritmo.curva(libera, reaccion.peso) -- hacia qué lado carga el peso
		local gesto, s, turno = Ritmo.gesto(34, t, 12, GESTOS)
		local lado = if Ritmo.azar(34, turno, 3) < 0.5 then -1 else 1
		local visible = Ritmo.ceder(turnero, falta ~= nil or libera < LIBRE_DURA, turno, dt)
		local baja = if gesto == "Bajar" then visible * Ritmo.curva(s, BAJAR) else 0
		local alza = (if gesto == "Alzar" then visible * Ritmo.curva(s, ALZAR) else 0) + 0.8 * previa + 1.3 * alivio
		local meneo = if gesto == "Sacudir" then visible * Ritmo.peso(s, 1.6, 0.6) else 0
		local sacude = lado * meneo * sin(s * 12) + Ritmo.curva(libera, reaccion.menea) * sin(libera * 12)

		local cuerpo = Ritmo.articular(
			CFrame.new(0.42 * apoyo, 0.08 * aire - 0.12 * math.abs(apoyo) - 0.15 * toque, 0),
			Vector3.new(0, -6, 0),
			CFrame.Angles(rad(0.5 * baja - 0.4 * alza), 0, rad(-0.9 * apoyo))
		)
		-- Al bajar la cabeza mira menos a los lados: así el hocico no choca con el pecho.
		local libre = (1 - 0.6 * baja - 0.8 * meneo) * (1 - previa)
		local rumbo = 12 * origen * previa
		local vista, vistaCabeza = Ritmo.mirada(35, t, 5.3, 1.3), Ritmo.mirada(35, t - 0.22, 5.3, 1.3)
		local altura = Ritmo.mirada(36, t, 6.7, 1.6)
		local cuello = Ritmo.articular(
			cuerpo * CFrame.new(0, 0.1 * aire, 0),
			Vector3.new(0, 1.5, 6.5),
			CFrame.Angles(rad(8 * baja - 4 * alza + 0.8 * altura + 1.5 * toque), rad(6 * vista * libre + 0.4 * rumbo), 0)
		)
		local cabeza = Ritmo.articular(
			cuello,
			Vector3.new(0, 5.5, 10.5),
			CFrame.Angles(rad(12 * baja - 6 * alza + 1.8 * altura + 2.5 * toque), rad(11 * vistaCabeza * libre + 9 * sacude + 0.6 * rumbo), rad(2.5 * vistaCabeza * libre + 4 * sacude))
		)

		-- La campana cuelga a plomo del cuello y se queda atrás cuando este se mueve.
		local gancho = cuello * ANCLA
		local atraso = {}
		for eje, r in seguidor do
			local meta = (gancho :: any)[eje]
			if r.valor == 0 and r.velocidad == 0 then
				r.valor = meta
			end
			atraso[eje] = meta - Ritmo.seguir(r, meta, dt, 6.5, 0.22)
		end
		local campana = CFrame.new(gancho)
			* CFrame.Angles(math.clamp(atraso.Z * 0.9, rad(-14), rad(5)), 0, math.clamp(-atraso.X * 0.9 + rad(3) * toque + rad(13) * tiembla * sin(t * 10), rad(-16), rad(16)))
			* CFrame.new(-ANCLA)

		local golpeI, ladeoI = oreja(37, t, 3.4)
		local golpeD, ladeoD = oreja(41, t, 4.3)
		local caida = 5 * baja - 4 * alza - 9 * previa
		-- Cada oreja vibra a su ritmo.
		golpeI += 0.55 * tiembla * sin(t * 21)
		golpeD += 0.55 * tiembla * sin(t * 24 + 1)
		local grupos: { [string]: CFrame } = {
			Cuerpo = cuerpo, Patas = CFrame.identity, Cuello = cuello, Cabeza = cabeza, Campana = campana,
			OrejaIzquierda = Ritmo.articular(cabeza, Vector3.new(-4.6, 8.1, 11.4), CFrame.Angles(0, rad(-5 * ladeoI - 12 * golpeI), rad(caida + 3 * ladeoI - 14 * golpeI - 10 * sacude))),
			OrejaDerecha = Ritmo.articular(cabeza, Vector3.new(4.6, 8.1, 11.4), CFrame.Angles(0, rad(5 * ladeoD + 12 * golpeD), rad(-caida - 3 * ladeoD + 14 * golpeD - 10 * sacude))),
		}
		local tramo, altoTramo = cuerpo, 3.2
		for i = 1, 5 do
			tramo = Ritmo.articular(tramo, Vector3.new(0, altoTramo, -9.7), CFrame.Angles(rad(0.8 + 0.5 * sin(t * 0.7 - i * 0.4)), 0, rad(cola(t - (i - 1) * 0.09) * (0.7 + 0.12 * i))))
			grupos["Cola" .. i] = tramo
			altoTramo -= 2.1
		end
		-- Las pezuñas no se mueven; cada pata se inclina sobre la suya para acompañar al cuerpo.
		for _, grupo in PATAS do
			local pata = reposo[grupo] or Vector3.zero
			local cadera = pata + Vector3.new(0, 3.5, 0)
			local d = cuerpo * cadera - cadera
			grupos[grupo] = Ritmo.articular(CFrame.identity, pata - Vector3.new(0, 3.5, 0), CFrame.Angles(math.atan2(d.Z, 7), 0, -math.atan2(d.X, 7)))
		end
		return {
			grupos = grupos, ojos = Ritmo.parpadeo(45, t, 3.9, 0.3),
			escalas = { Cuerpo = Vector3.new(1 + 0.035 * aire, 1 + 0.01 * aire, 1) },
		}
	end
end
