--!strict
-- Herramientas para animar animales por código. Los gestos se calculan a partir del reloj del servidor: no crean hilos
-- ni conexiones, salen igual en todos los clientes y se detienen con solo dejar de llamarlos.
-- canal: número propio de cada movimiento; separa sus intervalos de los demás.
local Ritmo = {}

export type Gesto = { nombre: string, peso: number, duracion: number }
export type Resorte = { valor: number, velocidad: number }

-- Número entre 0 y 1, siempre el mismo para el mismo canal y turno.
function Ritmo.azar(canal: number, turno: number, dato: number): number
	return (math.sin(turno * 12.9898 + canal * 78.233 + dato * 37.719) * 43758.5453) % 1
end

-- De 0 a 1 sin arranque ni frenada bruscos.
function Ritmo.suave(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * x * (x * (x * 6 - 15) + 10)
end

-- Valor en el segundo s de una lista { segundo, valor }; llega y sale de cada punto con velocidad cero.
function Ritmo.curva(s: number, puntos: { { number } }): number
	if s <= puntos[1][1] then
		return puntos[1][2]
	end
	for i = 2, #puntos do
		local a, b = puntos[i - 1], puntos[i]
		if s < b[1] then
			return a[2] + (b[2] - a[2]) * (0.5 - 0.5 * math.cos((s - a[1]) / (b[1] - a[1]) * math.pi))
		end
	end
	return puntos[#puntos][2]
end

-- Respiración entre 0 y 1: toma aire antes de lo que tarda en soltarlo y nunca repite el compás exacto.
function Ritmo.respirar(t: number, velocidad: number): number
	local f = t * velocidad + 0.5 * math.sin(t * velocidad * 0.13)
	return 0.5 + 0.5 * math.sin(f + 0.35 * math.sin(f))
end

-- Un gesto por turno, elegido al azar y en un momento cualquiera del turno. Los gestos de un mismo canal nunca coinciden.
-- Devuelve nombre, segundos desde que empezó y número de turno.
function Ritmo.gesto(canal: number, t: number, periodo: number, gestos: { Gesto }): (string?, number, number)
	local turno = math.floor(t / periodo)
	local total = 0
	for _, g in gestos do
		total += g.peso
	end
	local sorteo = Ritmo.azar(canal, turno, 1) * total
	for _, g in gestos do
		sorteo -= g.peso
		if sorteo < 0 then
			local s = t - turno * periodo - Ritmo.azar(canal, turno, 2) * (periodo - g.duracion)
			if s >= 0 and s <= g.duracion then
				return g.nombre, s, turno
			end
			return nil, 0, turno
		end
	end
	return nil, 0, turno
end

-- Peso de un gesto: entra y sale en margen segundos.
function Ritmo.peso(s: number, duracion: number, margen: number): number
	return Ritmo.suave(s / margen) * Ritmo.suave((duracion - s) / margen)
end

-- Pasa de un objetivo a otro y lo mantiene: mirar, inclinarse, apoyar el peso. Valor entre -1 y 1.
-- vuelve: si es true, uno de cada dos turnos regresa cerca del centro.
function Ritmo.mirada(canal: number, t: number, periodo: number, transicion: number, vuelve: boolean?): number
	local turno = math.floor(t / periodo)
	local function objetivo(n: number): number
		if vuelve and n % 2 == 1 then
			return (Ritmo.azar(canal, n, 1) - 0.5) * 0.3
		end
		local v = Ritmo.azar(canal, n, 1) * 2 - 1
		return if vuelve then math.sign(v) * (0.45 + 0.55 * math.abs(v)) else v
	end
	local inicio = Ritmo.azar(canal, turno, 2) * (periodo - transicion)
	local k = Ritmo.suave((t - turno * periodo - inicio) / transicion)
	return objetivo(turno - 1) * (1 - k) + objetivo(turno) * k
end

-- Apertura de los ojos (1 abiertos, 0 cerrados). Uno de cada cinco parpadeos es doble; algún turno no parpadea.
function Ritmo.parpadeo(canal: number, t: number, periodo: number, duracion: number): number
	local turno = math.floor(t / periodo)
	local tipo = Ritmo.azar(canal, turno, 1)
	if tipo > 0.9 then
		return 1
	end
	local s = t - turno * periodo - Ritmo.azar(canal, turno, 2) * (periodo - duracion * 2.4)
	if tipo < 0.2 and s > duracion * 1.3 then
		s -= duracion * 1.3
	end
	if s <= 0 or s >= duracion then
		return 1
	end
	-- Cierra en un tercio del tiempo y abre en el resto.
	local k = s / duracion
	return 1 - (if k < 0.35 then Ritmo.suave(k / 0.35) else Ritmo.suave((1 - k) / 0.65))
end

function Ritmo.resorte(): Resorte
	return { valor = 0, velocidad = 0 }
end

-- Persigue meta. frecuencia: rapidez. freno: 1 llega sin pasarse; menos de 1 se balancea.
function Ritmo.seguir(r: Resorte, meta: number, dt: number, frecuencia: number, freno: number): number
	local pasos = math.max(1, math.ceil(dt * 60))
	local h = dt / pasos
	for _ = 1, pasos do
		r.velocidad += (frecuencia * frecuencia * (meta - r.valor) - 2 * freno * frecuencia * r.velocidad) * h
		r.valor += r.velocidad * h
	end
	return r.valor
end

-- Reacción a un recurso: se empuja con impulso.velocidad += n y la salida arranca y termina suave.
function Ritmo.reaccion(impulso: Resorte, salida: Resorte, dt: number, frecuencia: number, freno: number): number
	return Ritmo.seguir(salida, Ritmo.seguir(impulso, 0, dt, frecuencia, freno), dt, 16, 1)
end

-- Cede el paso a un aviso: el gesto de reposo que coincide con él se apaga y no vuelve hasta el turno siguiente.
-- Devuelve cuánto se ve el gesto de reposo (0 a 1).
function Ritmo.turnero(): any
	return { resorte = { valor = 1, velocidad = 0 }, vetado = -1 }
end
function Ritmo.ceder(p: any, ocupado: boolean, turno: number, dt: number): number
	if ocupado then
		p.vetado = turno
	end
	return math.clamp(Ritmo.seguir(p.resorte, if p.vetado == turno then 0 else 1, dt, 10, 1), 0, 1)
end

-- Gira alrededor de un punto (la articulación) dentro del marco del que cuelga la pieza.
function Ritmo.articular(marco: CFrame, pivote: Vector3, giro: CFrame): CFrame
	return marco * CFrame.new(pivote) * giro * CFrame.new(-pivote)
end

return Ritmo
