# Asalto de Vil: contexto del proyecto

Referencia principal para personas y agentes que continúan el proyecto. Comprobado el **2026-12-23** leyendo los archivos y,
por MCP, el lugar abierto en Roblox Studio. El detalle técnico de los mapas está en [`maps/README.md`](maps/README.md).

> **Antes de empezar**
> 1. **Studio (Team Create) es la fuente de verdad.** Los archivos `src/` y `maps/` son una copia exportada desde allí.
> 2. GitHub, rama `main`, lleva esa copia: los scripts, los tres mapas, los recursos y este documento.
> 3. Rojo solo gestiona los scripts, y **escribe en el lugar compartido por todos**. Lee el apartado 5 antes de conectarlo.

## Inicio rápido para un agente nuevo

Lee en este orden:

1. Este documento, sobre todo los apartados 2, 5 y 8.
2. `src/shared/ConfigRonda.lua`: todas las cifras de la ronda.
3. `src/match/Cola.lua` y `src/match/Fases/Recoleccion.lua`: el ciclo de partida y las reglas.
4. `src/match/Red.lua` y `src/client/PartidaCliente/init.client.lua`: cómo se comunican servidor y cliente.
5. `maps/README.md`, si vas a tocar mapas, animales, jaula o introducción.

Comprueba antes de modificar:

- [ ] `list_roblox_studios` muestra el `placeId` **122120933161991** y Studio está en modo **Edit**.
- [ ] Nadie más está editando lo mismo (indicador de colaboradores de Team Create).
- [ ] Los archivos locales coinciden con Studio (comprobación del apartado 5). Si no coinciden, exporta antes de editar.
- [ ] `ReplicatedStorage.Partida` no tiene el atributo `EscalaTiempo`.
- [ ] Hay un respaldo nuevo, con fecha, que no sobrescribe otro.
- [ ] No guardes en Roblox, publiques, cambies la privacidad ni hagas commits sin que lo pida quien dirige el proyecto.

## 1. Concepto y diseño

Juego de Roblox por parejas. Cada equipo recolecta recursos junto a un animal gigante, los lleva a su base, roba los de sus
rivales y los interrumpe con un martillo de juguete. Hasta ocho personas en cuatro equipos: rojo, amarillo, azul y verde.

El diseño original es un PDF, `Frenesi-de-Granja-Diseno-del-juego.pdf`, titulado «El último granero». **No está en el
repositorio**: pídelo a quien lo dirige. Sus reglas están resumidas aquí.

### Partida prevista en el PDF (9 minutos)

| Acto | Duración | Reglas |
|---|---|---|
| Granja | 3:00 | La gallina suelta huevos. Uno de cada diez es dorado. A 1:30 se ocultan los contadores; a 2:00 vuelven y empieza el Frenesí, con focos de fiesta y más velocidad |
| Volcán | 2:30 | La tortuga suelta cristales. Contadores siempre visibles |
| Tienda | 0:30 | Lo guardado se convierte en un saldo común de la pareja. Huevo: 1 moneda; cristal: 2; huevo dorado: 5 |
| Combate final | 3:00 | Cada base tiene un generador. Gana el último en pie o el que conserve más vida |
| Desempate | hasta 0:30 | Gana quien mantenga la zona central 5 segundos |

- **Martillo:** quien carga algo lo suelta; quien va con las manos vacías queda inmóvil 1 s. Recarga de 8 s y breve inmunidad.
- **Tienda:** segundo corazón 8, lanzador mejorado 20, barricada 12, kit de reparación 8. Son precios iniciales.
- **Combate:** un corazón por persona, dos como máximo. Quien cae reaparece si le queda otro y su generador sigue activo.

### Ampliaciones y cambios acordados después

- Entrar al campo al pulsar JUGAR y esperar allí a los demás, con mirador para quien llega tarde.
- Rondas desde cuatro personas, con cuenta atrás de 20 s; quien queda impar conserva la prioridad.
- Pradera con vaca, botellas de leche y viento. Es una **ampliación**, no figura en el PDF. El valor de la leche es provisional.
- Puesta natural: la gallina pone el huevo en el nido y este rueda hasta el patio.
- Los cristales **brotan sobre el caparazón** y hay que subir por dos puentes. En el PDF caían por las rampas.
- Introducción de cada pareja, jaula elevable y entrada cinematográfica del animal.

### Todavía pendiente

Encadenar el volcán tras la granja, tienda, combate final, desempate e invitación de compañero. `Cola.preformadas` admite
parejas ya formadas, pero nada la rellena. El lugar de la pradera en la partida está sin decidir.

## 2. Estado actual

**Probada** significa probada en Play dentro de Studio con **un cliente real y participantes simulados**. Nada se ha
confirmado con cuatro personas reales.

| Función | Estado | Notas |
|---|---|---|
| Menú 3D con avatar, JUGAR, Ajustes y Créditos | Implementada y probada | Avatares R6 y mando, sin probar |
| Entrada al campo y espera | Implementada y probada | La arena se crea con la primera persona y se retira al quedar vacía |
| Mirador para llegadas tardías | Implementada y probada | Entrar a mitad de la subida muestra bien plataforma, jaula y animal |
| Cola, cuenta atrás y parejas | Implementada y probada | Por orden de llegada. Falta con personas reales |
| Camino a la base | Implementada y probada | 15 s como máximo; después el servidor coloca a quien falte |
| Introducción de la pareja y Omitir | Implementada y probada | Omitir probado durante la subida y la apertura |
| Entrada cinematográfica del animal | Implementada, pruebas pendientes | Ver la lista del apartado 6 |
| Jaula elevable y centro despejado | Implementada y probada | Barrera activa en la espera y apagada al empezar |
| Ronda de granja: contadores ocultos y Frenesí | Implementada y probada | 3:00 |
| Recoger, transportar, entregar y robar | Implementada y probada | Robar un recurso en pleno vuelo, sin probar |
| Martillo, inmovilización e inmunidad | Implementada y probada | Falta la sensación con lag entre personas |
| Resultado y segunda ronda | Implementada y probada | Sin animales ni escenas duplicados |
| Volcán y Pradera como rondas sueltas | Implementada y probada | **Solo con las herramientas DEV**; JUGAR siempre usa la granja |
| Sonido | Planificada | Nueve momentos preparados en `src/shared/SonidosEntrada.lua`, sin audio |
| Volcán tras la granja, tienda, combate y desempate | Planificada | Las fases figuran vacías en `src/match/Modes/AsaltoDeVil.lua` |
| Invitar a un compañero | Planificada | |

## 3. Mapas y animales

| | Granja | Volcán | Pradera |
|---|---|---|---|
| `MapId` | `ArenaGranja` | `ArenaVolcan` | `ArenaPradera` |
| Animal | Gallina | Tortuga | Vaca |
| Recurso (monedas) | Huevo (1), dorado (5) | Cristal violeta o turquesa (2) | Botella de leche (1, provisional) |
| Aparición (`Patron`) | `Nido` | `Crece` | `Marcadores` |
| Intervalo / máximo sin recoger | 3 s / 14 | 2,2 s / 10 | 2 s / 14 |
| Duración | 3:00 | 2:30 | 3:00 |
| Dificultad ambiental | Contadores ocultos y Frenesí | Subir al caparazón y bajar cargado; la lava es decorativa | Ráfagas de viento, contadores ocultos y Frenesí |
| Zona de espera y mirador | Sí | No | No |

**Viento de la pradera:** 12 s de calma, 3 s de aviso y 6 s de ráfaga. Frena hasta un 45 % a quien camina en contra, salvo en
las rutas protegidas, que son más largas.

### Últimos cambios solicitados

| Cambio | ¿Aplicado? | Dónde |
|---|---|---|
| Puesta natural de huevos | Sí, probado | `Config` de la granja, `src/match/Recursos.lua`, `src/client/PartidaCliente/Animales/Gallina.lua` |
| Subir al caparazón a por cristales | Sí, probado | `Geometry.Puentes` y 12 `ResourceSpawn` sobre el caparazón |
| Jaulas elevables | Sí, probado | `src/match/Jaula.lua`, `src/client/PartidaCliente/Jaula.lua` |
| Entrada cinematográfica | Sí, con pruebas pendientes | `src/client/PartidaCliente/Entrada.lua`, `Elevador.lua` e `Intro.lua` |

La entrada dura 6,6 s: temblor, subida de la plataforma, encaje, apertura de la jaula y reacción del animal. Con la
presentación de la pareja, la fase `Intro` dura unos 11 s; después van el 3, 2, 1 y el inicio.

### Cargar y añadir mapas

`src/match/MapLoader.lua` busca en `ServerStorage.Maps` el modelo con el atributo `MapId`, lo valida, copia la plantilla en
`Workspace.ActiveMap` y retira el mapa anterior con sus luces, efectos y conexiones. Si falta algo, no carga nada y devuelve
la lista de problemas. El mapa de JUGAR lo decide la primera fase de `src/match/Modes/AsaltoDeVil.lua`.

Para añadir uno: duplica la plantilla más parecida, cambia `Geometry`, coloca los marcadores, edita `Config`, añade su fase a
`src/match/Modes/PruebaMapas.lua` y su botón a `src/client/DevArena.client.lua`. Pasos completos en `maps/README.md`,
«Añadir otro mapa».

## 4. Archivos y arquitectura

```text
CONTEXTO_PROYECTO.md      Este documento
default.project.json      Configuración de Rojo: solo scripts (apartado 5)
maps/
  README.md               Detalle técnico de mapas, intro, jaula y pruebas
  Arena{Granja,Volcan,Pradera}.rbxm   Plantillas de ServerStorage.Maps
  Recursos.rbxm           Modelos de huevos, cristales y botella
src/
  match/                  -> ServerScriptService.Partida
    EntradaPartida.server.lua   Punto de entrada del servidor
    Cola.lua              Inscripción, cuenta atrás y ciclo de ronda
    Equipos.lua           Reparto en parejas
    CaminoABase.lua       Paseo hasta la base
    MatchController.lua   Fases, asientos y colocación de jugadores
    MapLoader.lua         Validación, carga y limpieza de mapas
    Intro.lua, Jaula.lua  Horarios de la introducción y del animal; barrera
    Recursos.lua          Estado de cada recurso y depósitos
    Martillo.lua, Movimiento.lua, Personaje.lua
    Red.lua               Crea los canales de comunicación
    Fases/Recoleccion.lua Reglas y tiempos de una ronda
    Efectos/Viento.lua    Ráfagas de la pradera
    Modes/                AsaltoDeVil (JUGAR) y PruebaMapas (DEV)
    DevArena.server.lua, DevBots.lua    Solo Studio
  shared/                 -> ReplicatedStorage.Partida
    ConfigRonda.lua       Cifras comunes
    LightingProfiles.lua, Trayectoria.lua, SonidosEntrada.lua
  client/                 -> StarterPlayer.StarterPlayerScripts
    MenuPrincipal/        Menú, avatar y conexión con la partida
    PartidaCliente/       Interfaz, controles, intro, animales y efectos
    VistaLuz.client.lua   Iluminación según la vista
    AmbienteViento.client.lua           Viento de la granja del menú
    DevArena.client.lua   Botones DEV
```

`init.client.lua` es el script de la carpeta que lo contiene. `Cerrar.model.json` crea el evento que cierra el menú, y
`AvatarMenu.meta.json` evita que Rojo borre el sombrero. Puntos de entrada del cliente: los `*.client.lua` de
`src/client`, `MenuPrincipal/init.client.lua` y `PartidaCliente/init.client.lua`.

**Solo está en Studio, no en el repositorio:** la granja del menú (`Workspace.GranjaNocturna`), Lighting, el terreno,
`ServerStorage.HierbaOriginal_Respaldo`, la malla `AvatarMenu.SombreroVaquero` y los
atributos de ajuste de `MenuPrincipal` y `AmbienteViento`.

### Configuración

| Qué | Dónde |
|---|---|
| Cola, tiempos, alcances, martillo, Frenesí, colores | `src/shared/ConfigRonda.lua` |
| Recurso, generación, zona, viento y reglas de cada mapa | ModuleScript `Config`, dentro de cada mapa (`maps/*.rbxm`) |
| Mapas de cada modo | `src/match/Modes/` |
| Iluminación | `src/shared/LightingProfiles.lua` |
| Encuadre del menú y viento de su granja | Atributos de `MenuPrincipal` y `AmbienteViento`, en Studio |

### Servidor y cliente

**El servidor decide** inscripción, equipos, mapa, tiempos, aparición y propiedad de cada recurso, distancias, golpes, recarga,
velocidad, barrera de la jaula y resultado. **El cliente presenta** menú, cámara, interfaz, animaciones y efectos, y solo envía
solicitudes. Los movimientos sincronizados se calculan con la hora del servidor, así que quien llega tarde ve el estado correcto.

Canales, en `ReplicatedStorage.Partida` (los crea `Red.lua` al arrancar, no existen en Edit):

| Canal | Uso |
|---|---|
| `Cola` (RemoteFunction) | `"Entrar"` y `"Salir"` |
| `Accion` (RemoteEvent, cliente a servidor) | `rondaId, tipo, idRecurso`; tipo `Interactuar` o `Golpear` |
| `Evento` (RemoteEvent, servidor a cliente) | Avisos puntuales |
| `Estado` (Configuration) | Atributos públicos: `Cola`, `Fase`, `RondaId`, `Jaula`, `JaulaDesde`, `JaulaHasta`, etc. |

- `Estado.Cola`: `EsperaEnCampo` → `CuentaAtras` → `Preparacion` → `Ronda` → `EsperaEnCampo`.
- `Estado.Fase`: `IrABase` → `Intro` → `Preparacion` → `Normal` → `Oculto` → `Frenesi` → `Resultado`. El volcán no usa `Oculto` ni `Frenesi`.
- `Estado.Jaula`: `Oculta` → `Entrando` → `Abierta` → `Guardando` → `Oculta`.

Los `RondaId` se crean por ronda, y lo que llega con otro se descarta. Los recursos llevan `RecursoId` y la etiqueta
`RecursoRonda`. Los equipos se identifican como `Red`, `Yellow`, `Blue` y `Green`.

### Requisitos de un mapa

Un Model en `ServerStorage.Maps` con atributo `MapId`, carpetas `Geometry` y `Markers`, y ModuleScript `Config`. Los
marcadores son piezas ancladas, invisibles y sin colisión, identificadas por el atributo `MarkerType`:

| Marcador | Cantidad | Uso |
|---|---|---|
| `PlayerSpawn`, `Deposit`, `Generator` | 2, 1 y 1 por equipo | Obligatorios, en una carpeta con `TeamId` |
| `ResourceSpawn` | Al menos `MinResourceSpawns` | Obligatorio |
| `Nest` | 1 | Con el patrón `Nido` |
| `TiebreakZone` | 1 | Si `RequiresTiebreakZone` es verdadero |
| `ShelterZone` | Las que hagan falta | Zonas a cubierto del viento |
| `Llegada` y `EsperaRonda` | 8 y 8 en la granja; siempre juntos | Espera y mirador. Imprescindibles en el mapa que abre JUGAR |
| `IntroEntrada`, `IntroParada`, `IntroCamara*` | Por equipo | Introducción de la pareja, opcional |
| `JaulaCamara`, `ElevadorCentro` | 1 y 1 | Entrada del animal, opcional |

La jaula lleva la etiqueta `ArenaJaula`; el elevador, `ArenaElevador`; el animal, `ArenaAnimal`. Sus piezas están en `maps/README.md`.

## 5. Trabajar en el proyecto

### Accesos necesarios

| Recurso | Cómo conseguirlo |
|---|---|
| Repositorio privado | Invitación de colaborador en GitHub. Al revisarlo, solo tenía acceso la cuenta propietaria |
| Lugar de Roblox | Permiso de edición sobre la experiencia, que concede su propietario |
| PDF de diseño e imágenes de referencia | Pedirlos a quien dirige el proyecto |

- **Repositorio:** <https://github.com/romario-anchaise/ATraco-vil>
- **Lugar:** `placeId` 122120933161991, `universeId` 10792987950. En Roblox aparece como **«Atraco Vil»**.

Los recursos de Roblox encontrados son tres identificadores de mallas o texturas (`88035894741819`, `6372755229` y `1029586`) y dos
animaciones usadas como alternativa en `IntroAvatar.lua`. No se han comprobado sus permisos desde otra cuenta.

### Preparar un equipo

1. Instala Roblox Studio, Git y Python 3 (solo para la comprobación de más abajo).
2. Clona el repositorio:

   ```bash
   git clone https://github.com/romario-anchaise/ATraco-vil.git
   cd ATraco-vil
   git status
   ```
3. Abre en Studio la experiencia **Atraco Vil** desde las compartidas contigo. Entrarás en la sesión de Team Create.
   Un archivo local no sirve: perderías los cambios de los demás.
4. Comprueba en la barra de comandos: `print(game.PlaceId)` debe dar `122120933161991`.

### Conectar MCP

Studio incluye el servidor MCP. Instrucciones oficiales: <https://create.roblox.com/docs/studio/mcp>.

1. En Studio: **Assistant** → **…** → **Manage MCP Servers** → **Enable Studio as MCP server**.
2. En **Quick connect**, activa tu cliente (Claude Code, Codex CLI, Cursor, Gemini CLI, VS Code y otros).
3. Reinicia el cliente y pide `list_roblox_studios`. Debe aparecer el lugar.

Si configuras el cliente a mano, el comando es:

| Sistema | Comando |
|---|---|
| Windows | `cmd.exe /c %LOCALAPPDATA%\Roblox\mcp.bat` |
| macOS | `/Applications/RobloxStudio.app/Contents/MacOS/StudioMCP` |

En Linux, Studio no tiene versión oficial. El equipo original usa Vinegar (Flatpak) y un script propio que ejecuta
`StudioMCP.exe --stdio` dentro de la misma instancia de Vinegar. Studio debe estar abierto antes que el cliente.

El identificador `studio_id` cambia al abrir o cerrar Studio: consúltalo siempre y no lo anotes. Un cliente MCP puede modificar
cualquier lugar que puedas abrir, así que revisa el `placeId` antes de escribir.

### Flujo real de sincronización

**Se edita en Studio, normalmente por MCP, y después se exporta a los archivos.** No hay sincronización automática.

1. Comprueba que los archivos coinciden con Studio.
2. Edita en modo Edit y prueba en Play. Lo que cambies durante Play en `Client` o `Server` se pierde al parar.
3. Exporta los scripts cambiados a `src/`, copiando el `Source` exacto, y los mapas cambiados a `maps/`.
4. Repite la comprobación y, si procede, haz el commit.

Para exportar un mapa a mano: clic derecho sobre él en `ServerStorage.Maps` → guardar en archivo, como `.rbxm`. Los actuales se
generaron por MCP con `SerializationService:SerializeInstancesAsync({ mapa })`. El método manual no se ha probado aquí y puede
dar una suma distinta aunque el contenido sea igual.

### Rojo (opcional, solo scripts)

El flujo habitual no usa Rojo, pero `default.project.json` ya es coherente con el lugar actual:

| Carpeta | Destino en Studio |
|---|---|
| `src/match` | `ServerScriptService.Partida` |
| `src/shared` | `ReplicatedStorage.Partida` |
| `src/client` | `StarterPlayer.StarterPlayerScripts` |

Comprobado con Rojo 7.8.1: `rojo build` genera los 47 scripts con las mismas rutas, clases y código que Studio. **La conexión en
vivo (`rojo serve` y su plugin) no se ha probado**, para no arriesgar el lugar compartido.

```bash
rojo build -o prueba.rbxlx   # comprueba la configuración; borra después el archivo
rojo serve                   # solo acepta el lugar 122120933161991
```

- Rojo copia de los archivos a Studio. Si tus archivos están atrasados, **revierte el trabajo de los demás**. Haz antes la
  comprobación de abajo, revisa la lista de cambios que muestra el plugin y avisa al equipo. La primera vez, prueba en una copia
  del lugar, quitando `servePlaceIds` en tu equipo.
- **Los mapas quedan fuera a propósito.** Tienen más de 1.800 uniones sólidas, mallas y miles de piezas con el mismo nombre, que la
  sincronización en vivo puede no reproducir. Se importan y exportan como `.rbxm`.
- `rojo build` no crea un juego completo: faltan los mapas y lo que solo está en Studio (apartado 4).
- Los atributos de ajuste no están en los archivos y Rojo no los gestiona.

### Comprobar que los archivos coinciden

En Studio, en modo Edit (por `execute_luau`, o en la barra de comandos cambiando el `return` final por `print(...)`):

```lua
local SS = game:GetService("SerializationService")
local lineas = {}
local function suma(b)
	local a, c = 1, 0
	for i = 0, buffer.len(b) - 1 do a = (a + buffer.readu8(b, i)) % 65521; c = (c + a) % 65521 end
	return c * 65536 + a
end
local function anotar(ruta, b) table.insert(lineas, `{ruta}|{buffer.len(b)}|{suma(b)}`) end
local SUFIJO = { Script = ".server.lua", LocalScript = ".client.lua", ModuleScript = ".lua" }
local function recorrer(o, ruta)
	if o:IsA("LuaSourceContainer") then
		local init = if o:FindFirstChildWhichIsA("LuaSourceContainer", true) then "/init" else ""
		anotar(ruta .. init .. SUFIJO[o.ClassName], buffer.fromstring(o.Source))
	end
	for _, h in o:GetChildren() do recorrer(h, ruta .. "/" .. h.Name) end
end
for carpeta, raiz in { match = game.ServerScriptService.Partida, shared = game.ReplicatedStorage.Partida, client = game.StarterPlayer.StarterPlayerScripts } do
	for _, h in raiz:GetChildren() do recorrer(h, `src/{carpeta}/{h.Name}`) end
end
for _, m in { game.ServerStorage.Maps.ArenaGranja, game.ServerStorage.Maps.ArenaVolcan, game.ServerStorage.Maps.ArenaPradera, game.ServerStorage.Recursos } do
	anotar(`maps/{m.Name}.rbxm`, SS:SerializeInstancesAsync({ m })); task.wait()
end
table.sort(lineas)
local todo = table.concat(lineas, "\n")
return `{todo}\nTOTAL {#lineas} {suma(buffer.fromstring(todo))}`
```

En la raíz del repositorio, con Python 3 (`python3 -` en Linux y macOS con este bloque como entrada, o guardado en un archivo temporal):

```python
import pathlib, zlib
lineas = []
for p in [*pathlib.Path("src").rglob("*.lua"), *pathlib.Path("maps").glob("*.rbxm")]:
    r = p.as_posix()
    b = p.read_bytes()
    if p.suffix == ".lua": b = b.replace(b"\r\n", b"\n")
    lineas.append(f"{r}|{len(b)}|{zlib.adler32(b)}")
todo = "\n".join(sorted(lineas))
print(todo); print("TOTAL", len(lineas), zlib.adler32(todo.encode()))
```

La última línea debe ser igual en ambos (cambia con cada entrega). Si no, compara las demás para localizar el archivo. El 2026-12-23 las dos dieron
**`TOTAL 51 2004296921`**. No incluye lo que solo vive en Studio.

### Coordinarse

- En Team Create los cambios llegan a todos al momento. Avisad de qué carpeta o mapa toca cada persona, y no dejéis que dos
  agentes editen el mismo script o mapa a la vez.
- Una persona exporta y hace el commit de cada entrega. Los `.rbxm` son binarios: Git no puede fusionar dos versiones.
- `ConfigRonda`, `Cola`, `MapLoader`, `Recoleccion` y `PartidaCliente` afectan a todo: avisad antes de cambiarlos.
- Trabajad en ramas para los archivos, pero recordad que **Studio no tiene ramas**: solo hay un lugar compartido.
- No cerréis Studio en mitad de una edición ni reemplacéis el lugar por una copia local.

## 6. Pruebas

### Controles

| Acción | Teclado y ratón | Mando | Táctil |
|---|---|---|---|
| Recoger, robar o entregar | E | X | Botón en pantalla |
| Martillo | Clic izquierdo | R2 | Botón en pantalla |
| Omitir la introducción | Botón «Omitir intro» | B | El mismo botón |
| Volver al menú | Botón «Volver al menú», dos pulsaciones | | El mismo botón |

### Herramientas DEV

**Solo funcionan dentro de Studio**: servidor y cliente comprueban `RunService:IsStudio()`. En el juego publicado no existen. Se
desactivan con el atributo `Activa = false` en los dos scripts `DevArena`.

| Botón | Cuándo está disponible | Qué hace |
|---|---|---|
| DEV: GRANJA / VOLCÁN / PRADERA | Siempre. Si hay una ronda, **la termina** | Visita el mapa sin ronda |
| RONDA CON BOTS | Dentro de un mapa y sin ronda | Juega ese mapa; completa hasta cuatro |
| RECARGAR | Dentro de un mapa y sin ronda | Vuelve a crear el mapa |
| COMPLETAR COLA CON BOTS | En el menú o esperando, sin ronda | Completa hasta cuatro inscritos |
| VOLVER AL MENÚ | Dentro de un mapa | Sale; en una ronda, la abandona |

Los bots no se mueven, no recogen y no golpean. No sirven para medir el equilibrio.

- **Ronda corta:** atributo numérico `EscalaTiempo` en `ReplicatedStorage.Partida` (0.2 = cinco veces más rápida). Solo actúa en
  Studio. Ponlo durante Play, o bórralo de Edit al terminar.
- **Automatización:** en Play, servidor, `ServerScriptService.Partida.DevArena.Prueba:Invoke(orden, nombre, a, b)`, con
  `Resumen`, `Bots`, `Mover`, `Actuar`, `Abandonar` o `Cancelar`. Los parámetros están en `src/match/DevArena.server.lua`.

### Probar solo

1. Pulsa Play y espera al menú.
2. Pulsa COMPLETAR COLA CON BOTS. Espera 20 s, camina a tu base y mira la introducción.
3. Recoge con E, entrega en tu base y comprueba los contadores a 1:30 y a 2:00.
4. Para otro mapa: DEV: VOLCÁN o DEV: PRADERA y después RONDA CON BOTS.
5. Para Play y comprueba que `EscalaTiempo` no quedó en Edit.

### Probar con cuatro personas

- **Un solo equipo:** pestaña Test de Studio, servidor y cuatro clientes locales.
- **Personas reales:** publica en privado y da acceso a las cuatro. Necesitan pulsar JUGAR **cuatro**, porque fuera de Studio no hay bots.

Los guiones están en `maps/README.md`: «Prueba con cuatro personas», «Introducción entre cuatro», «Entrada del animal entre
cuatro», «Volcán y pradera entre cuatro» y «Escolta, interceptación y robo».

### Pendiente de probar

**Con varios clientes reales:** dos personas a por el mismo recurso, escolta y robo, golpes con lag, sincronía de la
introducción en todas las pantallas, abandonos en cada fase, quien queda impar, llegada tardía y segunda ronda.

**De la entrada del animal:**

- Recorrer a pie, tras la entrada, los puentes y rampas del volcán. La búsqueda de rutas del motor ya encuentra camino por los dos puentes y las cuatro rampas.
- Ver de nuevo en el volcán el encendido gradual de los cristales y una roca corregida junto a una rampa.
- Orientación final de la gallina hacia la cámara.
- Encuadre en móvil, vertical y horizontal; movimiento reducido; salida de emergencia `SinEntrada`; y audio real.
- Cambio Granja → Volcán → Pradera en una sola sesión. Granja → Volcán ya salió bien.

### Casos límite

Morir o salir con un recurso, robar en pleno vuelo, golpear durante la inmunidad, acabar la ronda con alguien en el centro,
menos de dos parejas tras un abandono y avatares muy altos, pequeños o R6.

### Problemas conocidos

- **Una sola arena por servidor**, con ocho participantes. El lugar admite más personas (`Players.MaxPlayers` marca 60 en
  Studio), y las demás quedarían esperando.
- La consola muestra un error de `CutsceneEdit.Plugin`: es de un plugin instalado en el equipo original, no del juego.
- Se corrigió una pantalla negra al volver al menú y entrar enseguida. Se repitió una vez sin fallo; conviene insistir.
- Valores de la pradera y del volcán, provisionales hasta jugar con personas.

## 7. Guardado y versiones

Situación el 2026-12-23, al guardar la versión 70:

| Lugar | Contenido | Certeza |
|---|---|---|
| Team Create (Studio) | Todo, incluidas la jaula y la entrada del animal | Comprobado al reabrir el lugar |
| GitHub, rama `main` | Scripts y mapas iguales que Studio | Comprobado, `TOTAL 51 2004296921` |
| Versión guardada en Roblox | **v70**: jaula, entrada del animal y sin el prototipo antiguo | Comprobado al guardar. Team Create puede crear versiones automáticas posteriores |
| Versión publicada | **Desconocida** | No se pudo comprobar. Compáralo en el historial de versiones |
| Privacidad | Privada | Comprobado |

**Prototipo retirado:** `ServerScriptService.AtracoGallinero` y `src/server` eran la primera prueba de recoger un huevo y llevarlo a una
camioneta. Los sustituyen `Recursos` y `Fases/Recoleccion`. Tras retirarlo se jugó una ronda completa con bots sin errores. El
código de `src/server` sigue en el historial de Git, commit `308eddc`.

**No se suben al repositorio:** `output/` (respaldos, capturas y documentos ajenos al juego), `cinematograficas-rpg/` ni los vídeos. No
uses `git add .`; añade por nombre:

```bash
git add CONTEXTO_PROYECTO.md default.project.json maps src
git status --short
```

**Respaldos:** están en `output/respaldos/`, **solo en el equipo original**, con fecha 2026-12-23:

| Carpeta o archivo | Contenido |
|---|---|
| `asalto-de-vil-con-entrada-antes-retirar-prototipo-…` | Con la entrada del animal y el prototipo antiguo, incluido su script de Studio |
| `asalto-de-vil-con-jaula-antes-entrada-animales-…` | Con jaula, antes de la entrada del animal |
| `asalto-de-vil-v59-antes-jaula-…` | Versión 59 |
| `asalto-de-vil-v54-…`, `v50-…`, `v44-…`, `v40-…` | Versiones guardadas anteriores |
| `asalto-de-vil-v37-con-correcciones-…` | El último con `lugar-sin-mapas.rbxm`, que incluye el menú y el resto del lugar |
| `asalto-de-vil-antes-*.rbxm`, `con-*.rbxm`, `scripts-antes-*` | Etapas iniciales |

Desde la v40 los respaldos solo llevan scripts y mapas. Ninguno incluye el terreno ni los ajustes de la experiencia.

**Guardar y publicar son cosas distintas.** Guardar crea una versión que los jugadores no ven; publicar actualiza el juego. MCP
puede guardar con `save_place`, pero no publicar: se hace a mano en Studio. Publicar no cambia la privacidad.

## 8. Próximos pasos

1. **Dar acceso a los tres compañeros** en GitHub y en Roblox, y que cada uno repita la comprobación del apartado 5.
2. **Terminar las pruebas de la entrada del animal** (apartado 6), empezando por el volcán y el móvil.
3. **Primera prueba con cuatro personas reales**, en privado, con los guiones de `maps/README.md`.
4. **Conectar el volcán tras la granja:** copiar la fase de `PruebaMapas` a `AsaltoDeVil` y probar el cambio de mapa dentro de una partida.
5. **Decidir el papel de la pradera** y el valor de la leche.
6. **Tienda**, usando `ronda.recursos`, que ya guarda totales y monedas por equipo.
7. **Combate final y desempate.** Los mapas ya tienen marcadores `Generator` y `TiebreakZone`; no hay reglas.
8. **Audio**, invitación de compañero y ajuste de cifras con lo aprendido jugando.
9. **Flujo de archivos:** un `.gitignore` para lo que no debe subirse, y probar la conexión en vivo de Rojo en una copia del lugar.
