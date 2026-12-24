--!strict
-- Contrato: el módulo devuelve crear(reposo), que devuelve animar(t, dt, pulsos, avisos) -> poses.
--   avisos: lo que el servidor anuncia. recurso y tipo: segundos que faltan para el próximo y cuál es. viento: segundos
--   que faltan para la ráfaga; direccion: hacia dónde sopla, en el marco del animal. libre: segundos desde que se abrió la
--   jaula. encerrado: todavía no se abrió. falta: segundos para abrirse. frente: ángulo hacia la
--   cámara de la presentación. variante: 1 a 3, cuál de las reacciones hace al quedar libre; todas duran lo
--   mismo y salen iguales en todos los clientes. Falta lo que no esté anunciado.
--   reposo[grupo]: centro de las piezas del grupo en reposo. Marco del animal: origen en el cuerpo, +Z hacia la cara.
--   t: reloj del servidor. dt: segundos desde el paso anterior. pulsos: recursos soltados hasta ahora.
--   poses.grupos[grupo]: movimiento respecto al reposo (identidad = quieto); un grupo que falte sigue a Cuerpo.
--   poses.ojos: apertura de 0 a 1. poses.escalas[grupo]: ensanchamiento al respirar.
local Ritmo = require(script.Parent.Parent:WaitForChild("Ritmo")) :: any
local rad, sin, cos = math.rad, math.sin, math.cos
local GIRO = rad(14) -- por segundo
local PASO = 1.25 -- segundos por zancada: cada pata da un paso en ese tiempo
local APOYO = 0.62 -- parte de la zancada con la pata quieta en el nido
local GESTOS = {
	{ nombre = "Picotear", peso = 4, duracion = 3 },
	{ nombre = "Aletear", peso = 3, duracion = 1.5 },
	{ nombre = "Sacudirse", peso = 1.5, duracion = 1.2 },
	{ nombre = "Nada", peso = 2, duracion = 1 },
}
local PICO_CUERPO = { { 0, 0 }, { 0.4, -2 }, { 0.85, 9 }, { 1.95, 8.5 }, { 2.55, -1.2 }, { 3, 0 } }
local PICO_CABEZA = { { 0, 0 }, { 0.4, -6 }, { 0.8, 25 }, { 0.95, 34 }, { 1.12, 23 }, { 1.28, 33 }, { 1.5, 24 }, { 1.68, 35 }, { 1.95, 24 }, { 2.55, -5 }, { 3, 0 } }

-- Puesta: curvas según los segundos que faltan (negativos) o pasaron (positivos) desde que sale el huevo.
-- Se acomoda, flexiona las patas y baja sobre la paja; sale el huevo y se incorpora. El dorado empieza antes: mira con
-- curiosidad y aletea. Los segundos previos no deben pasar del Anticipo del Config de la granja.
local ANTES, ANTES_ORO, DESPUES = 1.2, 2, 0.9
local BAJA = { { -1.2, 0 }, { -0.8, 0.4 }, { -0.55, 0.3 }, { -0.1, 1 }, { 0.25, 1 }, { 0.9, 0 } }
local ACOMODA = { { -1.2, 0 }, { -0.85, 1 }, { -0.5, -1 }, { -0.2, 0 } }
local EMPUJA = { { -0.2, 0 }, { 0.08, 1 }, { 0.4, 0 } }
local CURIOSA = { { -2, 0 }, { -1.8, 24 }, { -1.55, 24 }, { -1.35, -20 }, { -1.1, -20 }, { -0.8, 0 } }
-- Al abrirse la jaula, tres órdenes: se sacude, extiende las alas y acomoda las patas; estira primero las alas; o dos aletazos.
local LIBRE_DURA = 2.6
local LIBRES = {
	{ mira = { { 0, 0 }, { 0.3, 1 }, { 1.2, 0.7 }, { 1.8, 0 } }, sacude = { { 0.05, 0 }, { 0.2, 1 }, { 0.55, 1 }, { 0.8, 0 } }, alas = { { 0.6, 0 }, { 0.95, 1.3 }, { 1.4, 1.2 }, { 1.8, 0 } }, acomoda = { { 1.5, 0 }, { 1.8, 1 }, { 2.15, -1 }, { 2.5, 0 } } },
	{ mira = { { 0, 0 }, { 0.4, 1.1 }, { 1.1, 1 }, { 1.5, 0 } }, sacude = { { 1.05, 0 }, { 1.2, 1 }, { 1.5, 1 }, { 1.75, 0 } }, alas = { { 0.1, 0 }, { 0.5, 1.3 }, { 1, 1.25 }, { 1.35, 0 } }, acomoda = { { 1.6, 0 }, { 1.85, -1 }, { 2.2, 1 }, { 2.5, 0 } } },
	{ mira = { { 0, 0 }, { 0.3, 0.8 }, { 0.7, 0.2 }, { 1.1, 1 }, { 1.8, 0 } }, sacude = { { 0.05, 0 }, { 0.15, 0.8 }, { 0.3, 0 }, { 1.6, 0 }, { 1.75, 0.8 }, { 1.95, 0 } }, alas = { { 0.25, 0 }, { 0.45, 1.1 }, { 0.75, 0.1 }, { 1.05, 1.3 }, { 1.6, 0 } }, acomoda = { { 1.5, 0 }, { 1.9, 1 }, { 2.2, -0.8 }, { 2.5, 0 } } },
}
local ALETEA = { { -1, 0 }, { -0.5, 1 }, { 0.2, 1 }, { 0.7, 0 } }

-- Ángulo del suelo donde está una pata y cuánto la levanta. Mientras apoya, el ángulo no cambia: no patina.
local function pisada(t: number, desfase: number): (number, number)
	local fase = t / PASO + desfase
	local n = math.floor(fase)
	local u = fase - n
	local apoyo = GIRO * PASO * (n + APOYO / 2 - desfase)
	local k = Ritmo.suave((u - APOYO) / (1 - APOYO))
	return apoyo + GIRO * PASO * k, if u > APOYO then sin((u - APOYO) / (1 - APOYO) * math.pi) ^ 2 else 0
end

return function(reposo: { [string]: Vector3 })
	local vistos: number? = nil
	local cuello, barbas, rMira = Ritmo.resorte(), Ritmo.resorte(), Ritmo.resorte()
	local turnero, ocupa = Ritmo.turnero(), Ritmo.resorte()
	local rLibre = Ritmo.resorte()
	local rBaja, rAcomoda, rEmpuja, rAletea = Ritmo.resorte(), Ritmo.resorte(), Ritmo.resorte(), Ritmo.resorte()
	local momento: number? = nil -- segundos respecto a la puesta en curso
	local oro = false
	-- Reloj de las pisadas: se detiene durante la puesta, siempre con las dos patas en el suelo.
	local tau: number? = nil
	local marcha, parada: number? = 1, nil
	local desfase: number? = nil -- giro añadido para que quede de cara a la cámara al abrirse la jaula
	return function(t: number, dt: number, pulsos: number, avisos: any): any
		local falta: number? = if avisos then avisos.recurso else nil
		local nuevos = pulsos - (vistos or pulsos)
		vistos = pulsos
		if falta and falta < (if avisos.tipo == "Dorado" then ANTES_ORO else ANTES) then
			momento, oro = -falta, avisos.tipo == "Dorado"
		elseif momento and (nuevos > 0 or momento > -0.3) then
			-- El huevo salió: termina la secuencia una sola vez.
			local s = math.max(momento, 0) + dt
			momento = if s < DESPUES then s else nil
		else
			momento = nil -- el servidor lo aplazó
		end
		local m = momento or DESPUES
		local ocupada = math.clamp(Ritmo.seguir(ocupa, if momento then 1 else 0, dt, 11, 1), 0, 1)
		local baja = Ritmo.seguir(rBaja, Ritmo.curva(m, BAJA) + (if avisos and avisos.libre then 0.35 * math.abs(Ritmo.curva(avisos.libre, LIBRES[avisos.variante or 1].acomoda)) else 0), dt, 18, 1)
		local libera: number = if avisos and avisos.libre then avisos.libre else 9
		local reaccion = LIBRES[(if avisos then avisos.variante else nil) or 1] or LIBRES[1]
		local coloca = Ritmo.curva(libera, reaccion.acomoda)
		local acomoda = Ritmo.seguir(rAcomoda, Ritmo.curva(m, ACOMODA) + 1.4 * coloca, dt, 18, 1)
		local empuja = Ritmo.seguir(rEmpuja, Ritmo.curva(m, EMPUJA), dt, 24, 1)
		local curiosa = Ritmo.seguir(rMira, if oro then Ritmo.curva(m, CURIOSA) else 0, dt, 20, 1)
		local asombro = Ritmo.seguir(rLibre, Ritmo.curva(libera, reaccion.mira), dt, 14, 1)
		local alas = Ritmo.seguir(rAletea, (if oro then Ritmo.curva(m, ALETEA) else 0) + Ritmo.curva(libera, reaccion.alas), dt, 18, 1)

		local gesto, s, turno = Ritmo.gesto(11, t, 6.5, GESTOS)
		local visible = Ritmo.ceder(turnero, momento ~= nil or libera < LIBRE_DURA, turno, dt)
		local fuerza = 0.75 + 0.5 * Ritmo.azar(11, turno, 3)
		local picoteo = if gesto == "Picotear" then visible * Ritmo.peso(s, 3, 0.45) else 0
		local aleteo = if gesto == "Aletear" then visible * Ritmo.peso(s, 1.5, 0.35) * fuerza else 0
		local sacudida = if gesto == "Sacudirse" then visible * Ritmo.peso(s, 1.2, 0.4) else 0
		sacudida += 1.5 * Ritmo.curva(libera, reaccion.sacude)
		aleteo = math.min(aleteo + alas + 0.25 * math.max(empuja, 0), 1.3)

		-- Para la puesta termina el paso, espera con las dos patas apoyadas y luego vuelve a andar.
		local reloj = tau or t
		if momento then
			local medio, apoyadas = PASO / 2, 0.06 * PASO
			parada = parada or math.ceil((reloj + 0.17 - apoyadas) / medio) * medio + apoyadas
			marcha = math.min(marcha + dt * 2.5, math.clamp(((parada :: number) - reloj) * 6, 0, 1))
		else
			parada, marcha = nil, math.min(marcha + dt * 2.5, 1)
		end
		reloj += marcha * dt
		tau = reloj
		if avisos and avisos.falta then
			desfase = avisos.frente - GIRO * (reloj + avisos.falta + 0.9)
		elseif avisos and avisos.libre and not desfase then
			desfase = avisos.frente - GIRO * (reloj - avisos.libre + 0.9)
		end
		local orienta = desfase or 0

		-- El cuerpo avanza con cada paso y apoya el peso en la pata que se queda en el suelo.
		local zancada = reloj / PASO * 2 * math.pi
		local vaiven = cos(zancada - 0.81 * 2 * math.pi)
		local impulso = cos(2 * zancada - 1.62 * 2 * math.pi)
		local giro = GIRO * reloj + rad(1) * sin(2 * zancada - 1.62 * 2 * math.pi)
		local base = CFrame.Angles(0, giro + orienta, 0)
		local aire = Ritmo.respirar(t, 2.1)
		local pecho = if gesto == "Picotear" then visible * Ritmo.curva(s, PICO_CUERPO) * (0.8 + 0.2 * fuerza) else 0
		local cuerpo = Ritmo.articular(
			base * CFrame.new(0.22 * vaiven + 0.4 * acomoda, 0.1 * impulso + 0.1 * aire + 0.35 * aleteo - 1.5 * baja - 0.25 * empuja, 0),
			Vector3.new(0, -6.5, 2),
			CFrame.Angles(rad(pecho - 3.5 * aleteo + 0.5 * impulso - 2.5 * baja - 2 * empuja), rad(3 * acomoda), rad(-1.2 * vaiven - 1.5 * acomoda + 2 * sacudida * sin(t * 34)))
		)

		-- Mira a golpes cortos y sostiene la vista mientras el cuerpo gira debajo.
		local libre = (1 - 0.85 * picoteo) * (1 - ocupada)
		local medio = reloj / PASO * 2
		local n = math.floor(medio)
		local fijo = GIRO * PASO / 2 * (n + 0.36 + Ritmo.suave((medio - n - 0.72) / 0.28)) - GIRO * reloj
		local vista = libre * (rad(19) * Ritmo.mirada(12, t, 1.9, 0.24) + rad(7) * Ritmo.mirada(13, t, 1.3, 0.2)) + fijo + rad(curiosa)
		local ladeo = libre * rad(8) * Ritmo.mirada(14, t, 2.7, 0.26) + rad(0.5 * curiosa)
		local alza = libre * rad(4) * Ritmo.mirada(15, t, 2.3, 0.3) - rad(17) * asombro
		local clava = if gesto == "Picotear" then visible * Ritmo.curva(s, PICO_CABEZA) else 0
		-- El cuello responde al aleteo un instante después que el pecho.
		local tiron = Ritmo.seguir(cuello, aleteo + 0.7 * empuja, dt, 11, 0.5)
		local cabeza = Ritmo.articular(
			cuerpo * CFrame.new(0, 0.12 * aire + 0.25 * tiron, -0.25 * tiron),
			Vector3.new(0, 3.6, -0.5),
			CFrame.Angles(rad(clava - 6 * tiron) + alza, 0, 0) * CFrame.Angles(0, vista, 0) * CFrame.Angles(0, 0, ladeo + rad(3) * sacudida * sin(t * 34 - 1))
		)
		local colgar = Ritmo.seguir(barbas, -vista * 0.6 - ladeo + rad(4) * sacudida * sin(t * 30), dt, 13, 0.25)
		local caida = rad(-0.95 * (clava + pecho)) -- cuelgan a plomo aunque la cabeza se incline

		local grupos: { [string]: CFrame } = {
			Cuerpo = cuerpo,
			Cabeza = cabeza,
			Barbillas = Ritmo.articular(cabeza, Vector3.new(0, 5, 6.4), CFrame.Angles(math.clamp(caida, rad(-42), rad(4)), 0, math.clamp(colgar, rad(-12), rad(12)))),
			Cola = Ritmo.articular(cuerpo, Vector3.new(0, 2.5, -6.5), CFrame.Angles(rad(0.5 * pecho + 5 * tiron + 1.5 * impulso), rad(-2.5 * vaiven + 5 * sacudida * sin(t * 34 - 2)), 0)),
		}
		-- Plumas: la de arriba marca el aleteo y las demás la siguen con retraso.
		for i = 1, 4 do
			local r = (i - 1) * 0.35
			local ala = rad(1.5 * sin(t * 1.9 - r) + 2 * aire - 2.5 * picoteo + aleteo * (4 + 17 * sin(t * 17 - r)) + 3 * sacudida * sin(t * 34 - r))
			local barrido = rad(4) * aleteo * cos(t * 17 - r)
			grupos["AlaIzquierda" .. i] = Ritmo.articular(cuerpo, Vector3.new(-6.4, 3.5, -1), CFrame.Angles(0, barrido, -ala))
			grupos["AlaDerecha" .. i] = Ritmo.articular(cuerpo, Vector3.new(6.4, 3.5, -1), CFrame.Angles(0, -barrido, ala))
		end
		for i, grupo in { "PataIzquierda", "PataDerecha" } do
			local angulo, alto = pisada(reloj, (i - 1) * 0.5)
			local pie = reposo[grupo] or Vector3.zero
			grupos[grupo] = Ritmo.articular(CFrame.Angles(0, angulo + orienta, 0) * CFrame.new(0, 0.75 * alto, 0), pie, CFrame.Angles(rad(12) * alto, 0, 0))
		end
		return { grupos = grupos, ojos = Ritmo.parpadeo(16, t, 3.1, 0.2), escalas = { Cuerpo = Vector3.new(1 + 0.014 * aire, 1, 1 + 0.01 * aire) } }
	end
end
