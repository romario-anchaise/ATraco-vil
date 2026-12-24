# Mapas de partida

Detalle técnico de los mapas y sus sistemas. El estado del proyecto, el flujo de trabajo y los pendientes están en
[`CONTEXTO_PROYECTO.md`](../CONTEXTO_PROYECTO.md), que es la referencia principal.

Las plantillas viven en `ServerStorage.Maps`. Al jugar, `MapLoader` valida una, la copia en
`Workspace.ActiveMap` y retira la anterior con sus luces, efectos y objetos temporales.

## Ronda de granja

JUGAR lleva al campo de inmediato, aunque falten participantes (ver «Espera en el campo»). Con cuatro empieza la cuenta
atrás; al cerrar, se forman parejas por orden de llegada, caminan a su base y se juega la recolección (3:00). Volcán, tienda y combate final siguen sin mapa ni reglas en
`Modes.AsaltoDeVil`, y la ronda termina en la primera de ellas. Para activar el volcán cuando esté revisado, copia ahí
la fase `Volcan` de `Modes.PruebaMapas`.

| Pieza | Responsabilidad |
|---|---|
| `ReplicatedStorage.Partida.ConfigRonda` | Cifras comunes: cola, tiempos, alcances, martillo, Frenesí. Las de cada recurso y efecto están en el `Config` del mapa |
| `ServerScriptService.Partida.Cola` | Entrada al campo, cuenta atrás, parejas, ciclo e identificador de ronda |
| `CaminoABase` | Paseo de cada pareja hasta su base |
| `Equipos` | Reparto en parejas; admite parejas preformadas (`Cola.preformadas`) |
| `Fases.Recoleccion` | Reglas y tiempos de la fase |
| `Recursos` | Identificador, estado y dueño de cada huevo, cristal o botella; depósitos |
| `Martillo` / `Personaje` | Golpes (el impacto se valida tras `Anticipacion`, 0,2 s) / marca de equipo e inmovilización |
| `Movimiento` | Combina los factores de velocidad activos (Frenesí, viento, inmovilizado) y la recalcula al quitar uno |
| `Efectos.Viento` | Ráfagas: calma, aviso y ráfaga; el servidor aplica el freno |
| `StarterPlayerScripts.PartidaCliente` | Interfaz, controles, animaciones y ambiente de la arena |

Una fase nueva es un módulo en `Partida.Fases` con `ejecutar(ronda, mapa, fase)`; se indica en `Reglas` dentro del modo.
`ronda.recursos.<fase>[equipo]` guarda `total`, `tipos` y `valor` (monedas) para la tienda.

## Espera en el campo

`Partida.Estado.Cola` recorre `EsperaEnCampo` → `CuentaAtras` (20 s) → `Preparacion` → `Ronda` → `EsperaEnCampo`.

- Hay una sola arena. La crea el primero que pulsa JUGAR, se reutiliza entre rondas y se retira cuando no queda nadie.
- `Preparacion`: se publican los equipos y `Fase` vale `IrABase` hasta `FinCamino` (`ConfigRonda.Camino`: 15 s; termina
  antes si todos llegan). A quien falte, el servidor lo coloca en su base. No se puede recoger, robar ni golpear hasta `Normal`.
- Si alguien se va en `Preparacion`, lo sustituye quien espera; si no, se juntan los que quedaron solos. Con menos
  de dos parejas se cancela y todos siguen en el campo.
- Quien queda impar (`SinPareja`) o llega con una ronda en marcha espera en el mirador, separado por muros invisibles.
  Queda inscrito para la siguiente ronda y, si quedó impar, entra primero.
- Tras el resultado, quienes jugaron vuelven al menú; quienes esperaban en el mirador pasan al campo.
- El atributo `EnCampo` del jugador indica que está en la arena; el menú se abre y se cierra según él.
- Marcadores, en `Markers.Espera`: ocho `Llegada` (campo) y ocho `EsperaRonda` (mirador), siempre juntos. Solo los tiene
  la granja. Un mapa sin ellos sirve para rondas, pero no para la primera fase de JUGAR.
- En el cliente: `PartidaCliente.EsperaCampo` (aviso y «Volver al menú», que pide dos pulsaciones) y `SenalBase` (color,
  nombre, icono, flecha y franja en el suelo).

## Introducción de la partida

Después de `IrABase`, `Fase` pasa por `Intro` (unos 11 s), `Preparacion` (3 s, con el 3, 2, 1) y `Normal`. En `Intro`, la pareja camina
(2 s) y hace su gesto (2 s), y después llega el animal (6,6 s). El reloj y los recursos cuentan desde el final de `Preparacion`.
La pareja se presenta una vez por partida; el animal, en cada mapa que tenga jaula.

- `ServerScriptService.Partida.Intro` coloca a las parejas y publica en `Partida.Estado` `IntroInicio`, `IntroFin` e
  `IntroCombinacion` (1 a 3, se alternan). El servidor no espera a ningún cliente.
- `PartidaCliente.Intro` mueve la cámara y `PartidaCliente.IntroAvatar` anima copias locales de los avatares. Los personajes
  de la pareja se ocultan solo en ese cliente. Quien carga tarde entra por donde vaya la escena; con menos de 1,5 s, espera.
- Al omitir, morir, salir o fallar algo, vuelven la cámara y los controles y se borran las copias.
- Tiempos en `ConfigRonda.Intro` y `ConfigRonda.Jaula`. Gestos en `COMBINACIONES`, dentro de `PartidaCliente.Intro`.
- Marcadores: el modelo `Intro` dentro de cada equipo en `Markers`, con `IntroEntrada` y `IntroParada` (`Index` 1 y 2),
  `IntroCamaraGeneral`, `IntroCamaraCaminata` e `IntroCamaraGestos`. Sin `IntroParada`, el mapa empieza sin introducción.
- Los gestos son poses por código sobre el R15. Caminar y estar quieto usan las animaciones del propio avatar, o las de Roblox si faltan.

## Entrada del animal

Durante la espera, el centro está vacío y tapado. Al final de la intro, una plataforma sube desde un foso con el animal
enjaulado, encaja, y las cadenas elevan la jaula. El servidor (`ServerScriptService.Partida.Jaula`) decide cuándo; cada cliente
calcula la pose con esa hora (`PartidaCliente.Entrada`) y la dibuja (`Elevador`, `Jaula`, `AmbienteArena`). En el servidor no se
mueve ninguna pieza: el suelo, los puentes y las rampas están siempre en su sitio.

- `Partida.Estado.Jaula`: `Oculta` → `Entrando` → `Abierta` → `Guardando` → `Oculta`, con `JaulaDesde` y `JaulaHasta` (hora del servidor).
- Tiempos en `ConfigRonda.Jaula`: `Temblor`, `Ascenso`, `Encaje`, `Subida` y `Reaccion` (entrada); `Cierre`, `Descenso` y `Tapar` (salida).
- La barrera invisible (`Cierre.LimiteJaula`) impide entrar hasta que la jaula está arriba. Barrotes y cadenas no colisionan nunca.
- Al terminar la ronda, el servidor saca del centro a quien quede, pone la barrera y guarda jaula, plataforma y animal.
- Si la presentación no se puede programar, `Jaula.directa` deja el animal en su sitio y se avisa con el evento `SinEntrada`.
- Cada animal tiene tres variantes de reacción (`LIBRES`, en su módulo). El servidor elige con `IntroCombinacion`; todas duran lo mismo.
- La vibración de cámara (`SACUDE`, en `PartidaCliente.Intro`) se anula con el movimiento reducido del sistema.
- `ReplicatedStorage.Partida.SonidosEntrada` lista los nueve sonidos previstos. Hoy tienen `Id` vacío: no hay audio.

Para otro mapa, dentro de `Geometry`:

**Jaula**: un modelo con la etiqueta `ArenaJaula` y el atributo `Altura` (studs que sube), con

- `Movil`: lo que sube, con los attachments `Gancho1` y `Gancho2`. Anclado y sin colisión.
- `Soportes`: postes y vigas, fuera de los accesos, con los attachments `Alta1`, `Extremo1`, `Alta2` y `Extremo2` (por donde pasa cada cadena).
- `Cadenas.Cadena1` y `Cadena2`: `Eslabon` (atributos `S`, distancia desde el gancho, y `Cruzado`), modelos `Polea` (`Radio`) y `Contrapeso`.
- `Cierre`: las paredes `LimiteJaula`, con el eje X hacia fuera, formando un contorno convexo.

**Elevador**: un modelo `Atomic` con la etiqueta `ArenaElevador` y el atributo `Profundidad` (studs que baja), con

- `Carga`: lo que sube y baja con el animal.
- `Compuertas`: tapan el foso. Atributos de cada pieza: `Antes` (baja), `Abre` (Vector3, se desliza) y `Despues` (termina de bajar).
- `Foso`: paredes y fondo. `Efectos`: piezas `Polvo` con emisores y la luz `LuzFoso`.
- `Valla` (granja y pradera): cerca de la espera; se hunde según el atributo `Hunde`. `SueloFijo`: colisión fija e invisible sobre el hueco.
- `Pasos` (volcán): puentes y rampas, que se retiran según el atributo `Recoge`.

**En `Markers`**: `JaulaCamara`, desde dónde se filma, y `ElevadorCentro`, centro de la plataforma (atributo `AltoAnimal`).

Sin el modelo de la jaula, el mapa funciona igual y la intro termina tras los gestos.

## Los tres mapas

| | ArenaGranja | ArenaVolcan | ArenaPradera |
|---|---|---|---|
| Animal | Gallina | Tortuga | Vaca |
| Recurso (monedas) | Huevo (1), dorado (5) | Cristal violeta o turquesa (2) | Botella de leche (1, provisional) |
| Aparición (`Patron`) | `Nido`: la gallina lo pone y rueda a un `ResourceSpawn` | `Crece`: brotan en el caparazón | `Marcadores`: `ResourceSpawn`, por zonas |
| Dificultad | Contadores ocultos, Frenesí | Subir, disputar arriba y bajar cargado | Ráfagas de viento, contadores ocultos, Frenesí |
| Duración | 3:00 | 2:30 | 3:00 |

Gana quien guarda más recursos; las monedas son solo para la futura tienda. La lava es decorativa.
En el volcán se sube por dos puentes anchos y se vuelve por ellos o saltando a la meseta y bajando por la rampa de cada
equipo. Desde la meseta no se puede subir al caparazón. Un cristal caído que nadie recoge en 12 s (`ReposoCaido`)
brota de nuevo arriba con el mismo identificador, tipo y valor.
La gallina y la tortuga siguen `Intervalo` y `Maximo` del `Config`: con el tope lleno, no sale ninguno más.
En la pradera, cada equipo tiene un camino directo expuesto y otro más largo entre setos, resguardado del viento.

## Herramienta de desarrollo (solo Studio)

Abajo a la izquierda, en el menú: **DEV: GRANJA**, **DEV: VOLCÁN** y **DEV: PRADERA** (visita sin ronda) y
**COMPLETAR COLA CON BOTS** (también mientras se espera en el campo). Dentro de un mapa: los mismos tres para cambiar, **RONDA CON BOTS**, **RECARGAR** y
**VOLVER AL MENÚ** (en una ronda, la abandona).

Los bots no se mueven, no recogen y no golpean. Sirven para llenar equipos, no para medir el equilibrio.

Ronda rápida: pon el atributo numérico `EscalaTiempo` en `ReplicatedStorage.Partida` (0.2 = cinco veces más corta).
Bórralo al terminar. En el juego publicado se ignora.

Para apagarla, pon en `false` el atributo `Activa` de `ServerScriptService.Partida.DevArena` y de
`StarterPlayerScripts.DevArena`.

## Prueba con cuatro personas

En Studio: pestaña **Test**, *Server & Clients* con 4 clientes (un equipo con 16 GB libres va más cómodo), o los cuatro
en el lugar cuando esté publicado en privado.

1. Uno pulsa JUGAR y aparece solo en el campo: «PARTICIPANTES: 1». Entran los otros y todos se ven moverse. Con cuatro,
   cuenta de 20 s. Uno vuelve al menú: la cuenta se detiene y los demás siguen en su sitio. Entra otra vez.
2. Dos en Rojo y dos en Amarillo, cada uno con el nombre de su compañero y la señal de su base. Una pareja camina; la otra
   se queda quieta y a los 15 s aparece en su base. La intro empieza a la vez en las cuatro pantallas.
3. Dos rivales pulsan E a la vez sobre el mismo huevo: solo uno lo lleva; el otro sigue con las manos vacías.
4. Entregar suma 1. Pulsar E sin huevo en el depósito propio no suma. Robar resta 1 al rival y suma al entregar.
5. Martillo: a quien lleva huevo se le cae; a quien no, se queda quieto 1 s. En ambos casos hay 2 s de inmunidad desde el golpe. Recarga de 8 s.
6. A 1:30 los contadores muestran «?» en las cuatro pantallas; a 1:00 vuelven, suben la velocidad y los focos.
7. Uno cierra su cliente llevando un huevo: el huevo queda en el suelo y su compañero sigue.
8. Resultado igual en todas las pantallas, vuelta al menú y segunda ronda desde cero.
9. Un quinto cliente entra a mitad: aparece en el mirador, ve la ronda, no puede salir de allí ni tocar nada. Al terminar
   pasa al campo. Repetid con cinco desde el principio: uno lee «TE QUEDASTE SIN PAREJA».
10. Uno cierra su cliente mientras las parejas caminan: entra quien esperaba o, si quedan tres, todos siguen en el campo.

Comprobad también con lag: que el huevo transportado y el golpe se vean fluidos en las otras pantallas.

### Introducción entre cuatro

1. Los cuatro pulsan JUGAR a la vez. Cada uno ve a su propia pareja, con el color y los dos nombres de su equipo.
2. Grabad las cuatro pantallas. El 3, 2, 1 y el primer segundo del reloj deben coincidir.
3. Uno omite durante la caminata: ve la espera y no puede moverse. Los otros tres siguen viendo la escena.
4. Uno entra con conexión lenta: se incorpora a la escena o a la espera, y los demás empiezan a su hora.
5. Uno cierra su cliente durante la caminata: su compañero sigue solo en el plano, y la partida empieza.
6. Probad con un avatar muy alto, uno pequeño, uno con sombrero y uno en móvil.
7. Jugad una segunda ronda: gestos distintos, cámara normal y ningún avatar repetido.

### Entrada del animal entre cuatro

1. Durante la espera, intentad entrar en el centro corriendo y saltando desde varios lados. Nadie debe caer al foso.
2. Grabad las cuatro pantallas: el temblor, la subida, la jaula y el 3, 2, 1 deben coincidir.
3. Uno omite durante la subida y otro durante la apertura: recuperan su cámara en la base y empiezan con los demás.
4. Un quinto entra a mitad de la subida: ve la plataforma, la jaula y el animal a la altura correcta.
5. Al empezar, entrad los cuatro al centro desde lados distintos. En el volcán, usad los dos puentes y las cuatro rampas.
6. Terminad con alguien en el centro: aparece en un sitio seguro antes de que baje la jaula. La siguiente ronda empieza con el centro vacío.
7. Con conexión lenta: la subida no da saltos y la barrera no sigue puesta cuando la jaula ya está arriba.
8. Con un móvil, en vertical y horizontal: el animal se ve entero. Con movimiento reducido activado, la cámara no vibra.

### Volcán y pradera entre cuatro

La herramienta de desarrollo solo existe en Studio y su ronda rellena con bots. Para jugarlos los cuatro por JUGAR,
cambia de forma temporal en `Modes.AsaltoDeVil` el `MapId` de la primera fase (`ArenaVolcan` o `ArenaPradera`), copia
`Requiere` y `Tiempos` de la fase equivalente de `Modes.PruebaMapas` y deshazlo al acabar.

1. Volcán: dos rivales pulsan E a la vez sobre un cristal del caparazón. Solo uno lo lleva.
2. Volcán: subid por los dos puentes y volved por ellos y por las cuatro rampas. Cruzaos dos en el mismo puente.
3. Volcán: soltad un cristal con un golpe y no lo recojáis. A los 12 s vuelve a brotar arriba.
4. Pradera: hierba, banderas, molino y aviso se agitan 3 s antes de que el viento frene.
5. Pradera: dos personas salen a la vez del centro contra el viento, una por el camino directo y otra entre setos.
6. Pradera: durante el Frenesí, corred contra el viento y recibid un golpe. Al terminar cada efecto la velocidad se recupera.
7. En ambos: entregar, robar, soltar por golpe y cerrar un cliente con un recurso en la mano.
8. Anotad si algún equipo llega antes o recibe más recursos.

### Escolta, interceptación y robo

Dos en Rojo (A lleva, B acompaña) y dos en Amarillo (C ataca, D distrae). En la granja y en el volcán:

1. Escolta: A baja con el recurso y B va delante. C se acerca; B lo golpea. C queda quieto 1 s y A sigue sin perder nada.
2. Interceptación: C golpea a A a mitad del puente. El recurso cae a sus pies, A no se desplaza y cualquiera de los cuatro
   puede recogerlo. Repetidlo con A y C pulsando E a la vez.
3. Inmunidad: D golpea a A justo después de C. No le afecta durante 2 s; pasado ese tiempo, sí.
4. Recarga: C falla un golpe a propósito. No puede repetir hasta que el recuadro del martillo vuelva a decir LISTO (8 s).
5. Robo: D atrae a B lejos del depósito rojo, C coge un recurso de allí y lo entrega. Rojo baja 1 y Amarillo sube 1.
6. Compañeros: A y B se golpean. No pasa nada, aunque el martillo se gasta.
7. Con lag: comprobad si el golpe se siente justo a quien ataca y a quien lo recibe.

## Añadir otro mapa

1. Duplica la plantilla más parecida de `ServerStorage.Maps`, cámbiale el nombre y el atributo `MapId`.
2. Cambia `Geometry` por el nuevo escenario. Las luces del mapa van dentro.
3. Mueve los marcadores de `Markers`; conserva `TeamId`, `MarkerType` e `Index`. Cada equipo lleva
   dos `PlayerSpawn`, un `Deposit` y un `Generator`, anclados, invisibles y sin colisión.
   Recursos: `ResourceSpawn`. Con `Patron = "Nido"` hace falta además un marcador `Nest`, de donde sale el huevo. Resguardo: `ShelterZone`.
4. Edita `Config`: `MapId` igual al atributo, `SupportedModes`, `LightingProfile` (de `ReplicatedStorage.Partida.LightingProfiles`),
   `Animal`, `Recurso`, `Generacion`, `Zona`, `Ambiente` si lo hay y `Reglas`. Una regla en `false` impide cargar el mapa en
   las fases que la piden. El animal es un módulo de `PartidaCliente.Animales`; el recurso, un modelo de `ServerStorage.Recursos`.
5. Añade su fase a `Modes.PruebaMapas` y su botón a `MAPAS` en `StarterPlayerScripts.DevArena`. Cuando esté revisado, ponlo en `Modes.AsaltoDeVil`.

Si falta algo, `MapLoader.validate(mapId, modeId)` devuelve la lista de problemas y no carga nada.
`PreviewEggs` es solo referencia visual; la ronda vacía la copia activa. Los modelos de huevo están en `ServerStorage.Recursos`.

Etiquetas que dan movimiento a un mapa: `VientoPasto`, `VientoCopa`, `ArenaBandera` (atributo `Onda`: distancia al asta),
`ArenaFoco` (modelo con `Lente`), `ArenaMolino`, `ArenaLava` y `ArenaAnimal` (atributo `Controlador`; `Grupo` en sus piezas).

### Animales

`AmbienteArena` mueve el animal en cada cliente; es solo decoración. El servidor decide qué recursos salen, y su aparición
llega al animal como un pulso.

- Cada módulo de `PartidaCliente.Animales` ofrece `crear(reposo)`, que devuelve `animar(t, dt, pulsos, avisos)`. Esa función da la
  pose de cada `Grupo`, el cierre de ojos (0 a 1), las escalas de la respiración y, si quiere, `brillo` (0 a 1, resplandor
  del cuerpo), en el marco del animal (+Z hacia la cara).
- `avisos` dice lo que está por ocurrir según el servidor: próximo recurso y su tipo, y viento. Mientras dura un aviso, los
  gestos de reposo ceden (`Ritmo.ceder`).
- `PartidaCliente.Ritmo` reúne lo común: respiración, parpadeos, miradas, gestos al azar, muelles y reacciones.
- Para articular una pieza, ponle el atributo `Grupo` y da su pose en el módulo. Los ojos se llaman `Ojo` y `Brillo`.

### Reacciones visuales

Son locales y siguen al servidor; ninguna decide el resultado.

- `PartidaCliente.Destellos`: vuelo del recurso entregado, chispas o estrellas en el depósito y rastro en los pies.
- `Interfaz`: rebote del contador, «+n», aviso agrupado de entregas y cuenta atrás del Frenesí. El evento `Entregado` trae
  `nombre`, `tipo` y `monedas` (el `Valor` del `Config`). Con los contadores ocultos solo lo recibe quien entrega.
- Atributos de `Partida.Estado`: `ProximoTipo`, `ProximoEn` y `ProximoPunto` (siguiente recurso, su hora y su sitio), `Pista`
  (texto de ayuda del mapa) y `FrenesiEn`. Se borran al cerrar.
- Atributos del recurso: `SalidaEn` (el huevo no se puede coger antes) y `BrotaEn` (el cristal crece desde esa hora).
- La superficie transitable de la tortuga (`ColisionCaparazon`) está fija; solo se animan cabeza, cuello y respiración.
- `Anticipo`, en un tipo de recurso del `Config`: segundos mínimos de aviso. Sin ese aviso el recurso no sale.
- La etiqueta `Veloz` marca al personaje con la velocidad aumentada; el rastro aparece y desaparece con ella.

## Archivos locales

- El flujo real es de Studio a los archivos, por MCP. Está explicado en `CONTEXTO_PROYECTO.md`, apartado 5.
- `default.project.json` (Rojo) gestiona solo los scripts: `src/match`, `src/shared` y `src/client`. Los mapas y `maps/Recursos.rbxm` quedan
  fuera: se importan y exportan a mano o por MCP.
- Los atributos de ajuste de `MenuPrincipal` y `AmbienteViento` y la malla del sombrero solo existen en Studio.
- Si editas un mapa en Studio, vuelve a exportarlo a su archivo de `maps/`.
