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
--   poses.brillo y poses.cristales (opcionales): luz del cuerpo y de sus cristales, de 0 a 1. AmbienteArena las dibuja.
local Ritmo = require(script.Parent.Parent:WaitForChild("Ritmo")) :: any
local rad, sin, cos = math.rad, math.sin, math.cos
local GESTOS = {
	{ nombre = "Estirarse", peso = 3, duracion = 6 },
	{ nombre = "Asentir", peso = 2, duracion = 4 },
	{ nombre = "Nada", peso = 2, duracion = 1 },
}
local ESTIRAR = { { 0, 0 }, { 2.2, 1 }, { 3.6, 0.92 }, { 6, 0 } }
local ASENTIR = { { 0, 0 }, { 1.1, 6 }, { 2, 1.5 }, { 2.8, 4 }, { 4, 0 } }

-- Llega dormida. Al abrirse la jaula abre los ojos, levanta la cabeza y se encienden los cristales; según la variante, mira al
-- frente y asiente, o se gira hacia un lado.
local LIBRE = { { 0.25, 0 }, { 1.15, 1.2 }, { 2.2, 1 }, { 3.4, 0 } }
local DESPIERTA = { { 0, 0 }, { 0.35, 0.4 }, { 0.55, 0.15 }, { 0.95, 1 } }
local LIBRES = {
	{ gira = { { 0, 0 } }, asiente = { { 1.3, 0 }, { 1.7, 7 }, { 2.1, 0 } } },
	{ gira = { { 0.8, 0 }, { 1.6, 1 }, { 2.3, 0.9 }, { 3.2, 0 } }, asiente = { { 0, 0 } } },
	{ gira = { { 0.8, 0 }, { 1.6, -1 }, { 2.3, -0.9 }, { 3.2, 0 } }, asiente = { { 0, 0 } } },
}

local CARGA = 1.2 -- segundos que tarda en encenderse el sitio donde va a brotar un cristal

return function(_reposo: { [string]: Vector3 })
	local vistos: number? = nil
	local golpe, encoge = Ritmo.resorte(), Ritmo.resorte()
	local carga = Ritmo.resorte()
	return function(t: number, dt: number, pulsos: number, avisos: any): any
		-- No es un gesto: el brillo convive con cualquiera.
		local falta: number? = if avisos then avisos.recurso else nil
		local meta = if falta then Ritmo.suave(1 - falta / CARGA) else 0
		local brillo = math.clamp(Ritmo.seguir(carga, meta, dt, 16, 1), 0, 1)
		local nuevos = pulsos - (vistos or pulsos)
		vistos = pulsos
		if nuevos > 0 then
			-- Brota un cristal cada poco: casi siempre se nota apenas y de vez en cuando encoge el cuello de verdad.
			golpe.velocidad += 2 + 4.5 * Ritmo.azar(21, pulsos, 1) ^ 2
		end
		local recoge = Ritmo.reaccion(golpe, encoge, dt, 5, 0.6)

		local aire = Ritmo.respirar(t, 0.85)
		local gesto, s = Ritmo.gesto(22, t, 15, GESTOS)
		local alivio = 0
		local estira = if gesto == "Estirarse" then Ritmo.curva(s, ESTIRAR) else 0
		local asiente = if gesto == "Asentir" then Ritmo.curva(s, ASENTIR) else 0
		local ojos, cristales, gira, reposa = Ritmo.parpadeo(25, t, 4.7, 0.5), 1, 0, 0
		if avisos and avisos.libre then
			local v = LIBRES[avisos.variante or 1] or LIBRES[1]
			local k = Ritmo.curva(avisos.libre, LIBRE)
			reposa = 1 - Ritmo.suave(avisos.libre / 1)
			estira = math.max(estira * Ritmo.suave((avisos.libre - 3) / 2), k)
			alivio = k
			asiente += Ritmo.curva(avisos.libre, v.asiente)
			gira = Ritmo.curva(avisos.libre, v.gira)
			ojos = math.min(ojos, Ritmo.curva(avisos.libre, DESPIERTA))
			cristales = Ritmo.suave((avisos.libre - 0.45) / 1.7)
		elseif avisos and avisos.encerrado then
			ojos, cristales, estira, asiente, reposa = 0, 0, 0, 0, 1
		end

		-- Se juega encima del caparazón: queda quieto y solo respiran y se mueven el cuello y la cabeza.
		local cuerpo = CFrame.identity
		-- Primero gira la base del cuello; la cabeza termina el gesto. Mira, espera y vuelve.
		local giroCuello = Ritmo.mirada(23, t, 7, 2.3, true) * (1 - reposa) * (1 - math.abs(gira)) + 1.5 * gira
		local giroCabeza = Ritmo.mirada(23, t - 0.45, 7, 2.3, true) * (1 - reposa) * (1 - math.abs(gira)) + 1.3 * gira
		local altura = Ritmo.mirada(24, t, 9.5, 2.6)
		local cuello = Ritmo.articular(
			cuerpo * CFrame.new(0, 0.1 * aire, 0.3 * aire + 1.3 * estira - 0.55 * recoge - 0.6 * reposa),
			Vector3.new(0, -1.5, 12.1),
			CFrame.Angles(rad(1.2 * altura - 4 * estira + 0.4 * asiente), rad(6.5 * giroCuello), 0)
		)
		local cabeza = Ritmo.articular(
			cuello,
			Vector3.new(0, 0.5, 19.1),
			CFrame.Angles(rad(2 * altura * (1 - reposa) - 2 * estira - 8 * alivio + asiente + 1.6 * recoge + 5 * reposa), rad(8.5 * giroCabeza), rad(2 * giroCabeza))
		)
		return {
			grupos = { Cuerpo = cuerpo, Cuello = cuello, Cabeza = cabeza, Patas = CFrame.identity },
			ojos = ojos,
			brillo = brillo,
			cristales = cristales,
			escalas = { Cuello = Vector3.new(1 + 0.03 * aire, 1 + 0.02 * aire, 1) },
		}
	end
end
