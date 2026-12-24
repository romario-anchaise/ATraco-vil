--!strict
-- Valores ajustables de la cola y de la ronda de granja. Los leen el servidor y la interfaz.
-- Prueba rápida (solo en Studio): pon el atributo EscalaTiempo en ReplicatedStorage.Partida.
-- Con 0.1, la cuenta atrás y la ronda duran una décima parte. Sin el atributo, todo dura lo normal.
local RunService = game:GetService("RunService")

local Config = {
	Cola = {
		Minimo = 4, -- inscritos para iniciar la cuenta atrás
		Maximo = 8, -- participantes por ronda; el resto conserva su sitio en la cola
		CuentaAtras = 20,
	},
	-- Tras formar equipos, cada pareja camina a su base. Caminar: segundos como mucho; si llegan todos antes, solo Margen más.
	-- Radio: studs desde el depósito que cuentan como estar en la base.
	Camino = { Caminar = 15, Margen = 1.5, Radio = 22 },
	-- Introducción, en segundos: la pareja camina y hace su gesto, y después llega el animal. Margen: lo que se deja para que
	-- cada cliente monte la escena. Al final sigue Preparacion, con la cámara de vuelta y el 3, 2, 1.
	Intro = { Margen = 0.8, Caminata = 2, Gestos = 2 },
	-- Entrada del animal, en segundos. Temblor: polvo y compuertas. Ascenso: sube la plataforma. Encaje: se asienta y las
	-- cadenas se tensan. Subida: la jaula. Reaccion: el animal, ya libre. Los tres últimos son la salida, al terminar la
	-- ronda: baja la jaula, desciende la plataforma y se tapa el foso.
	Jaula = { Temblor = 0.9, Ascenso = 2.2, Encaje = 0.5, Subida = 1.7, Reaccion = 1.3, Cierre = 1.8, Descenso = 2.2, Tapar = 0.8 },
	Tiempos = { -- segundos; Ocultar, Frenesi y Final se cuentan desde el inicio de la recolección
		Preparacion = 3,
		Ocultar = 90,
		Frenesi = 120,
		Final = 180,
		Resultado = 12,
	},
	-- El volcán dura 2:30, con los contadores siempre visibles y sin Frenesí (diseño original).
	TiemposVolcan = { Preparacion = 3, Final = 150, Resultado = 12 },
	-- Recurso, valor, ritmo de generación, límite y efecto ambiental están en el Config de cada mapa.
	-- Studs; el cliente avisa un poco antes. ToleranciaMovil cubre la latencia al recoger algo que rueda.
	Alcances = { Recoger = 8, Deposito = 10, MargenCliente = 1, ToleranciaMovil = 3 },
	Martillo = {
		Alcance = 8,
		Angulo = 75, -- grados a cada lado de la mirada
		Anticipacion = 0.2, -- el martillo sube; el golpe se decide al bajar
		Recarga = 8,
		Inmovilizar = 1,
		Inmunidad = 2, -- desde que se recibe el golpe
	},
	VelocidadFrenesi = 1.35,
	Equipos = {
		Red = { Nombre = "Rojo", Color = Color3.fromRGB(226, 62, 56) },
		Blue = { Nombre = "Azul", Color = Color3.fromRGB(64, 122, 240) },
		Yellow = { Nombre = "Amarillo", Color = Color3.fromRGB(244, 196, 44) },
		Green = { Nombre = "Verde", Color = Color3.fromRGB(64, 188, 78) },
	} :: { [string]: { Nombre: string, Color: Color3 } },
}

function Config.segundos(n: number): number
	local escala = script.Parent:GetAttribute("EscalaTiempo")
	if RunService:IsStudio() and type(escala) == "number" and escala > 0 then
		return n * escala
	end
	return n
end

return Config
