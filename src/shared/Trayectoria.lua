--!strict
-- Recorrido de un recurso que rueda desde el nido. Servidor y cliente usan esta misma fórmula con la hora del
-- servidor: el servidor valida la recogida y el cliente dibuja el movimiento, sin física ni tráfico de red.
local Trayectoria = {}

-- Sale a la velocidad indicada y frena hasta pararse en el último punto.
-- Devuelve el punto, la distancia recorrida, si ya llegó y la distancia total.
function Trayectoria.posicion(puntos: { Vector3 }, velocidad: number, transcurrido: number): (Vector3, number, boolean, number)
	local total = 0
	for i = 1, #puntos - 1 do
		total += (puntos[i + 1] - puntos[i]).Magnitude
	end
	local k = math.clamp(transcurrido * velocidad / (2 * total), 0, 1)
	local avance = total * (1 - (1 - k) * (1 - k))
	local resta = avance
	for i = 1, #puntos - 1 do
		local tramo = (puntos[i + 1] - puntos[i]).Magnitude
		if resta <= tramo and tramo > 0 then
			return puntos[i]:Lerp(puntos[i + 1], resta / tramo), avance, k >= 1, total
		end
		resta -= tramo
	end
	return puntos[#puntos], avance, k >= 1, total
end

-- Lee el recorrido que el servidor publicó en los atributos de la pieza.
function Trayectoria.leer(parte: Instance): ({ Vector3 }, number, number)
	local puntos = {}
	local i = 1
	while parte:GetAttribute("P" .. i) do
		table.insert(puntos, parte:GetAttribute("P" .. i) :: any)
		i += 1
	end
	return puntos, (parte:GetAttribute("Velocidad") or 0) :: number, (parte:GetAttribute("SalidaEn") or 0) :: number
end

return Trayectoria
