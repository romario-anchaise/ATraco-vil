--!strict
-- Horario de la entrada y la salida del animal en este cliente: convierte lo que publica el servidor (Jaula, JaulaDesde, JaulaHasta)
-- en una pose. Quien llega tarde calcula la misma que los demás. No mueve nada: lo hacen Elevador, Jaula, AmbienteArena e Intro.
--   puertas: compuertas del foso, 0 tapado y 1 abierto. nivel: plataforma, 0 abajo y 1 en su sitio. alto: jaula, 0 y 1.
--   cadena: altura del extremo de las cadenas, en la escala de alto. holgura: lo flojas que cuelgan. pasos: puentes y rampas
--   conectados. valla: 1 en pie. temblor, polvo, brillo: fuerza de los efectos. libre: segundos desde que el animal queda libre; falta: los que quedan para ello.
--   oculto: el animal y la jaula no se ven. s: segundo de la entrada (nil fuera de ella). salida: igual, al guardarse.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Partida"):WaitForChild("ConfigRonda"))
local Ritmo = require(script.Parent:WaitForChild("Ritmo")) :: any

local Entrada = {}
export type Pose = {
	puertas: number, nivel: number, alto: number, cadena: number, holgura: number, pasos: number, valla: number, asiento: number,
	temblor: number, polvo: number, brillo: number, libre: number?, falta: number?, encerrado: boolean, oculto: boolean, s: number?, salida: number?,
}

local J = Config.Jaula
local ARRIBA = J.Temblor + J.Ascenso -- la plataforma llega
local TENSA = ARRIBA + J.Encaje -- la jaula empieza a subir
local TOTAL = TENSA + J.Subida
local SALIDA = J.Cierre + J.Descenso + J.Tapar
local LIBRE = TENSA + J.Subida * 0.5 -- a partir de aquí el animal se nota libre
local ARRANCA = J.Temblor * 0.75 -- la plataforma sale con las compuertas casi abiertas
Entrada.TENSA, Entrada.TOTAL = TENSA, TOTAL
Entrada.ARRANCA, Entrada.ARRIBA = ARRANCA, ARRIBA
-- Momentos con sonido, en segundos de la entrada (ReplicatedStorage.Partida.SonidosEntrada). Animal: el del mapa.
Entrada.MOMENTOS = { { "Temblor", 0 }, { "Compuertas", 0.15 }, { "Ascenso", ARRANCA }, { "Encaje", ARRIBA }, { "Cadenas", TENSA - 0.15 }, { "Animal", LIBRE + 0.2 } }

local suave = Ritmo.suave

-- Vibración en el segundo s: crece con el temblor, acompaña la subida y golpea al encajar.
function Entrada.temblor(s: number): number
	if s <= 0 then
		return 0
	end
	local golpe = if s >= ARRIBA then math.exp(-(s - ARRIBA) * 7) else 0
	return 0.55 * suave(s / 0.4) * (1 - suave((s - J.Temblor) / 0.5)) + 0.22 * suave(s / 0.4) * (1 - suave((s - ARRIBA + 0.4) / 0.4)) + golpe
end

local function fija(abierta: boolean): Pose
	local k = if abierta then 1 else 0
	return {
		puertas = k, nivel = k, alto = k, cadena = 1, holgura = 0, pasos = k, valla = 1 - k, asiento = 0, temblor = 0, polvo = 0,
		brillo = 0.3 * k, libre = if abierta then 99 else nil, encerrado = not abierta, oculto = not abierta, s = nil, salida = nil,
	}
end
Entrada.fija = fija

function Entrada.nueva(estado: Configuration)
	local self = {}
	local previa: any = nil
	local ultima: Pose = fija(false)
	local origen: Pose = fija(true)

	local function entrando(s: number): Pose
		local p = fija(false)
		if s <= 0 then
			return p
		end
		p.s = s
		p.puertas = suave((s - 0.12) / (J.Temblor * 1.05))
		p.valla = 1 - suave(s / (J.Temblor * 0.8))
		p.nivel = suave((s - ARRANCA) / (ARRIBA - ARRANCA))
		p.asiento = if s > ARRIBA then -0.35 * math.exp(-(s - ARRIBA) * 7) * math.sin((s - ARRIBA) * 20) else 0
		local bajaCadena = J.Temblor + J.Ascenso * 0.45
		if s < TENSA then
			local k = suave((s - bajaCadena) / (TENSA - 0.2 - bajaCadena))
			p.cadena = 1 - k
			p.holgura = math.sin(math.pi * math.min(k, 1)) + 0.35 * suave((s - bajaCadena) / 0.5) * (1 - suave((s - TENSA + 0.22) / 0.2))
		else
			p.alto = suave((s - TENSA) / J.Subida)
			p.cadena = p.alto
		end
		p.pasos = suave((s - TENSA - J.Subida * 0.42) / (J.Subida * 0.55))
		p.temblor = Entrada.temblor(s)
		p.polvo = math.max(suave(s / 0.3) * (1 - suave((s - ARRIBA + 0.5) / 0.5)), if s >= ARRIBA then 1 - suave((s - ARRIBA) / 0.45) else 0)
		p.brillo = suave(s / J.Temblor) * (1 - 0.7 * suave((s - TENSA) / (J.Subida + J.Reaccion)))
		p.libre = if s >= LIBRE then s - LIBRE else nil
		p.encerrado = p.libre == nil
		p.falta = if p.libre then nil else LIBRE - s
		p.oculto = p.puertas <= 0
		return p
	end
	-- Al revés: baja la jaula, desciende la plataforma y se tapa el foso, desde donde estuviera cada cosa.
	local function guardando(s: number): Pose
		local p = fija(false)
		p.salida = s
		local jaula, baja = suave(s / J.Cierre), suave((s - J.Cierre) / J.Descenso)
		p.alto = origen.alto * (1 - jaula)
		p.cadena = if s < J.Cierre then p.alto else suave((s - J.Cierre) / J.Descenso)
		p.pasos = origen.pasos * (1 - suave(s / (J.Cierre * 0.55)))
		p.nivel = origen.nivel * (1 - baja)
		p.puertas = origen.puertas * (1 - suave((s - J.Cierre - J.Descenso) / J.Tapar))
		p.valla = 1 - (1 - origen.valla) * (1 - suave((s - SALIDA + J.Tapar) / J.Tapar))
		p.brillo = origen.brillo * (1 - baja)
		p.oculto = p.nivel <= 0.001
		return p
	end

	-- conFoso: el mapa tiene elevador; sin noticias del servidor, el animal sigue escondido.
	function self.leer(conFoso: boolean): Pose
		local fase, desde, hasta = estado:GetAttribute("Jaula"), estado:GetAttribute("JaulaDesde"), estado:GetAttribute("JaulaHasta")
		if fase ~= previa then
			if fase == "Guardando" then
				origen = if previa == nil then fija(true) else ultima
			end
			previa = fase
		end
		local con = type(desde) == "number" and type(hasta) == "number"
		local u = if con then (workspace:GetServerTimeNow() - (desde :: number)) / math.max((hasta :: number) - (desde :: number), 0.01) else 0
		if con and (fase == "Entrando" or fase == "Abierta") then
			ultima = entrando(u * TOTAL)
		elseif con and fase == "Guardando" then
			ultima = guardando(math.clamp(u, 0, 1) * SALIDA)
		else
			ultima = fija(fase == "Abierta" or (fase == nil and not conFoso))
		end
		return ultima
	end
	return self
end

return Entrada
