# Sinnoh Coop — Arquitectura técnica (Fase 1)

Estado del documento: v0.5 · 2026-12-18 (H0 y H1 verificados en 2 móviles; guardado, exportación y reconexión H2 escritos, pendientes de probar)
Alcance: decisiones técnicas, riesgos y plan por hitos. El código que lo acompaña cubre **solo** los pasos 1–3 del plan (mapa de prueba, conexión de dos dispositivos, personajes visibles y sincronizados).

---

## 1. Decisión

| Decisión | Elección |
|---|---|
| Motor | **Godot 4.3+** (GDScript), renderizador `gl_compatibility` |
| Plataforma | Android (APK), orientación horizontal, controles táctiles |
| Red | ENet (UDP) con la API de multijugador de alto nivel de Godot |
| Modelo | Cliente-servidor **autoritativo**: el servidor simula, valida y guarda |
| Servidor (prototipo) | El móvil anfitrión actúa de servidor (*listen server*), por Wi-Fi |
| Servidor (objetivo) | Servidor dedicado *headless* (misma base de código) en un VPS, con códigos de sala |
| Datos de juego | JSON propios (Pokémon, movimientos, habilidades, objetos), generados a partir de fuentes abiertas |
| Combate | Motor propio, determinista y ejecutado en el servidor |

---

## 2. Comparativa de motores

Criterios en el orden de prioridad que pediste.

| Criterio | Godot 4 | Unity | Pokémon Essentials / RPG Maker XP | Unreal |
|---|---|---|---|---|
| 1. Cooperativo real | Alto-nivel RPC/ENet integrado, servidor headless exportable | Muy bueno (Netcode for GameObjects, Mirror, Fish-Net), pero hay que elegir y aprender un paquete | **No hay red integrada.** Existen mods de la comunidad, ninguno con servidor autoritativo | Excelente, pero desproporcionado para un RPG 2D |
| 2. Misma partida sincronizada | Sí, con servidor autoritativo propio | Sí | Muy difícil: el motor asume un único jugador y estado local | Sí |
| 3. Desarrollo y mantenimiento | GDScript ligero, editor pequeño, iteración rápida | C# sólido, editor pesado | Muy fácil para mapas y eventos, pero Ruby 1.8 y herramientas antiguas | Pesado |
| 4. Rendimiento en Android | Bueno en 2D, APK pequeño | Bueno, APK mayor | Depende de ports no oficiales (mkxp-z); estabilidad variable | Excesivo |
| 5. Combate Pokémon | Sin base, se escribe a medida | Sin base, se escribe a medida | **Es su gran ventaja:** Essentials trae un motor de combate y datos, pero de generaciones antiguas y difícil de extender a combates dobles cooperativos en red | Sin base |
| 6. Distribución a 2 jugadores | APK gratuito, sin cuotas | APK; licencia y condiciones a vigilar | Port Android no oficial | APK grande |

**Conclusión.**

- **Pokémon Essentials / RPG Maker XP: descartado como base.** Su ventaja (combate y editor de mapas) no compensa que el multijugador autoritativo sea inviable. Lo que sí podemos aprovechar es su *formato de datos* como referencia, no su motor.
- **Unity: alternativa válida**, pero para un juego 2D por casillas añade peso (APK, editor, build) sin dar nada que Godot no resuelva. Solo la elegiría si el equipo ya dominara C#.
- **Godot 4: elegido.** Es el único que combina red integrada, exportación a Android sencilla, servidor *headless* con el mismo código y coste cero.

Lo que Godot **no** da y habrá que construir: el motor de combate, la importación de mapas (se usará Tiled → TileMap), la base de datos de Pokémon y la IA. Es la mayor parte del trabajo, y es el mismo trabajo en cualquier motor.

---

## 3. Topología de red (y el problema real de los móviles)

Tres opciones:

| Opción | Cómo funciona | Pros | Contras |
|---|---|---|---|
| A. *Listen server* | Un móvil abre el puerto, el otro se conecta por IP | Cero infraestructura; perfecto para el prototipo | Solo funciona en la misma Wi-Fi. El anfitrión puede hacer trampa (él es el servidor). Si el anfitrión cierra la app, se acaba la partida |
| B. Servidor dedicado | Un proceso Godot *headless* en un VPS; ambos móviles son clientes | Autoridad real, guardado persistente, reconexión, funciona por Internet | Cuesta un VPS (unos pocos dólares al mes) y hay que operarlo |
| C. P2P por Internet | Un móvil abre el puerto a Internet | Sin servidor propio | **Inviable en la práctica:** los operadores móviles usan CGNAT, los routers domésticos bloquean entrante y UPnP no es fiable |

**Decisión:** empezar con A (para demostrar la sincronización con dos teléfonos) y migrar a B antes de construir contenido. La lógica de servidor vive en un único autoload (`Game`) protegido por `multiplayer.is_server()`, de modo que pasar a B es exportar el mismo proyecto como servidor Linux sin reescribir nada.

Esto responde a tus requisitos "Wi-Fi o Internet" y "guardado persistente y autoritativo". Con A no es posible garantizar que un cliente (o el anfitrión) no manipule datos; con B sí.

---

## 4. Modelo de sincronización (prototipo)

**Principio:** el cliente envía *intención*, nunca *estado*.

| Mensaje | Dirección | Fiabilidad | Contenido |
|---|---|---|---|
| `_s_input(dir)` | cliente → servidor | fiable | Dirección cardinal (`ZERO/UP/DOWN/LEFT/RIGHT`); solo se envía al cambiar |
| `_c_roster(dict)` | servidor → todos | fiable | Quién está conectado, nombre y color |
| `_c_snapshot(dict)` | servidor → todos | no fiable, ordenado | Posición, orientación y si camina, 20 veces por segundo |

**Servidor** (60 Hz de física): mueve casillas con duración fija (0,20 s), comprueba colisiones con el mapa y entre jugadores, y rechaza cualquier entrada que no sea una dirección cardinal válida.

**Cliente:** pinta lo que dice el servidor con suavizado exponencial.

**Limitaciones conocidas del prototipo (deliberadas):**

- Sin predicción en el cliente: el invitado nota el retardo de ida y vuelta (en Wi-Fi local es imperceptible; por Internet se añadirá predicción).
- Sin reconexión con identidad: si el invitado se desconecta y vuelve, reaparece en el punto de inicio. Cuando haya guardado, se identificará por un ID de jugador persistente.
- Todas las RPC viven en el autoload `Game` (ruta `/root/Game` idéntica en todos los dispositivos), lo que evita el problema clásico de rutas de nodos distintas entre cliente y servidor.

---

## 5. Combate cooperativo 2v2 (diseño para el Hito 1)

- El **servidor** es el único que resuelve turnos. Estado de batalla, RNG con semilla y reglas viven ahí.
- Cada turno: el servidor envía `solicitar_eleccion` a cada jugador; cada cliente responde con su acción (movimiento + objetivo, cambio, objeto); cuando están ambas (o vence el temporizador), el servidor resuelve y envía un **registro de eventos** (daño, estados, mensajes) que los clientes reproducen como animación.
- El cliente nunca calcula daño. Solo muestra el registro.
- Orden de resolución: prioridad → velocidad (con efectos de clima/terreno/objetos) → desempate con RNG del servidor.
- Los datos (estadísticas base, tipos, movimientos, habilidades) irán en JSON versionado. Los sistemas que pides (tipo Hada, Megaevolución, climas, terrenos, habilidades de generaciones posteriores) se modelan como **efectos declarativos + ganchos** (`on_switch_in`, `on_before_move`, `on_damage`…), lo que permite añadirlos sin tocar el núcleo.

Aviso de alcance: un motor de combate fiel a las mecánicas modernas es, por sí solo, un proyecto grande. Para el Hito 1 se implementará un subconjunto (daño, tipos, prioridad, 2v2, 4 movimientos de prueba) y se ampliará por capas, con pruebas automáticas comparando resultados esperados.

---

## 6. Guardado y persistencia

**Implementado en H2 (v0.5, sin probar en dispositivo):**
- `scripts/save/world_save.gd` (`WorldSave`): formato del mundo (JSON, `format = 1`), validación y reparación (`sanitize`: nada del disco ni de un código importado se acepta sin revisar), huecos de jugador, posiciones, contadores y el **código de exportación** (`SCW1.<bytes>.<sha8>.<base64 de JSON comprimido con deflate>`).
- `scripts/save/save_store.gd` (`SaveStore`): `user://worlds/<id>.json`, escritura atómica con `.tmp`, copia `.bak` y recuperación automática si el principal está dañado. Los identificadores solo admiten `[a-z0-9]{4,32}` (sin rutas).
- `scripts/save/player_identity.gd` (`PlayerIdentity`): identificador aleatorio del dispositivo y nombre.
- `Game` (servidor): el mundo vive en el anfitrión. Tras conectar, el cliente envía `_s_hello(player_id, nombre)`; el servidor asigna hueco (0 = anfitrión, 1 = invitado), restaura posición, rechaza intrusos (`_c_join_refused`) y expulsa a quien no se identifique en 6 s. `Net.MAX_CLIENTS = 2` permite que el invitado reconecte mientras la conexión vieja aún no se detectó como caída; el saludo reemplaza la conexión vieja.
- **Reconexión:** `Net` reintenta cada 3 s hasta 30 veces. En combate, `_on_peer_disconnected` ya no cancela: congela el turno (`_battle_paused`, 60 s) y avisa (`_c_battle_pause`). Al volver, `_c_battle_start` con `resume = true` reconstruye la vista desde el estado del servidor (PS, turno, elecciones ya enviadas) y `_c_battle_resume` reinicia el reloj.
- **Límite conocido:** el estado del combate vive en la memoria del servidor; si el anfitrión cierra la app durante un combate, ese combate no se puede reanudar.

**Previsto (H3):** servidor dedicado (el mundo viviría en el servidor), cuentas y copia en la nube.

## 7. Riesgos principales

| Riesgo | Impacto | Mitigación |
|---|---|---|
| NAT/CGNAT impide jugar por Internet | Bloquea el objetivo "Internet" | Servidor dedicado con códigos de sala (Hito 3) |
| Alcance del contenido (386 Pokémon, movimientos, habilidades, mapas de Sinnoh, IA) | Años de trabajo si se aborda entero | Vertical slice primero; datos generados por script; contenido por oleadas |
| Motor de combate con errores sutiles | Combates injustos o rotos | Pruebas automáticas con casos conocidos; servidor autoritativo con registro de eventos reproducible |
| Pantallas pequeñas y táctil | Menús incómodos | Diseñar UI a 1280×720 con zonas táctiles mínimas de 56 px; probar en móvil real desde el principio |
| Trampas del anfitrión (listen server) | Partida no fiable | Aceptado en prototipo; resuelto con servidor dedicado |
| **Propiedad intelectual** | Nintendo/Game Freak/The Pokémon Company retiran fangames con regularidad | Sprites, música y nombres oficiales son material protegido. El proyecto usa gráficos propios de relleno; reemplazar por arte original antes de cualquier distribución pública |
| Latencia en Internet | Sensación de retardo | Predicción en cliente para el movimiento; el combate por turnos tolera latencia |

---

## 8. Plan por hitos

Los hitos siguen el orden que pediste: mapa de prueba → conectar teléfonos → verse y moverse → combate 2v2 → guardado/sync → Sinnoh. Cada hito tiene un criterio de salida comprobable; no se pasa al siguiente sin cumplirlo.

| Hito | Contenido | Criterio de salida |
|---|---|---|
| **H0 (este entrega)** | Mapa de prueba, conexión anfitrión/invitado, dos personajes visibles que se mueven, controles táctiles | Dos instancias en un PC **y** dos móviles Android en la misma Wi-Fi se ven y se mueven mutuamente |
| H1 | Combate 2v2 mínimo servidor-autoritativo (daño, tipos, prioridad) con interfaz táctil; encuentro en hierba alta | Dos móviles completan un combate; ambos ven exactamente el mismo resultado |
| H2 | Guardado persistente, ID de jugador, reconexión | Cerrar y reabrir ambas apps restaura mundo y equipos; una desconexión se recupera sin perder el combate |
| H3 | Servidor dedicado headless en VPS, códigos de sala, predicción de movimiento | Dos móviles en redes distintas (datos móviles y Wi-Fi) juegan la misma partida |
| H4 | Primer fragmento de Sinnoh (Pueblo Arena, ruta, primera ciudad) con importación desde Tiled | Se recorre el fragmento sin errores de colisión ni desincronización |
| H5 | Base de datos Pokémon (generaciones 1–3) generada por script + estadísticas/IV/EV/naturalezas | Cálculo de estadísticas verificado contra valores conocidos |
| H6+ | Fases 5–11 del plan original: combate completo, Megaevolución, entrenamiento, entrenadores e IA, historia cooperativa, Liga y contenido posterior, optimización y distribución | Se define al cerrar H5 |

**Estado (21 dic 2026):** H0, H1 y H2 probados en móviles; H4 en curso (Pueblo Brisa y personajes probados; Ruta 201, Lago Veraz y capítulo 1 en v0.8, solo verificados en Godot headless); H5 parcial (los 14 Pokémon de la historia); H3 sin empezar.

No doy fechas: dependen de cuántas horas semanales puedas dedicar y de si trabajas solo o en equipo. Lo realista es considerar H0–H3 como la base técnica y todo lo posterior como producción de contenido continua.

---

## 9. Estructura de carpetas

```
sinnoh-coop/
├── project.godot
├── scenes/
│   └── main.tscn            # única escena; el resto se construye por código
├── scripts/
│   ├── net.gd               # autoload "Net": crear/unirse/salir (ENet)
│   ├── game.gd              # autoload "Game": simulación del servidor + RPC
│   ├── map_data.gd          # registro de mapas (carga maps/*.json de Tiled)
│   ├── main.gd              # cambia entre menú y mundo
│   ├── menu.gd              # menú de anfitrión/invitado
│   ├── world.gd             # vista del mundo, cámara, capas, HUD, entrada
│   ├── map_view.gd          # mapa por capas con autotiling de 47 piezas
│   ├── player_view.gd       # sprite de un jugador (4 direcciones, paso, sombra)
│   ├── touch_controls.gd    # cruceta táctil multitoque
│   ├── world/               # map_layer, tile_art (generado), pixel_ui, butterflies
│   ├── save/                # guardado de mundos (datos, disco, identidad)
│   ├── story/               # historia: pasos, guion como datos, director de escenas, selector de iniciales
│   └── battle/              # combate 2v2: motor, datos reales (dex_data), interfaz, imágenes
├── maps/                    # mapas de Tiled (.json) generados por tools/gen_maps.py
├── assets/                  # PNG generados por tools/gen_art.py + assets/pokemon/ (sprites del usuario)
├── tools/                   # generador del arte y del mapa (Python, sin dependencias)
├── tests/                   # pruebas automáticas (motor, datos, historia, guardado, arte y mapas, servidor, pantalla de combate)
└── docs/
    └── ARQUITECTURA.md
```

Estructura prevista a partir de H1: `scripts/battle/`, `data/` (JSON), `maps/` (Tiled), `server/` (preset de exportación headless).

---

## 10. Decisiones que necesito de ti

1. **Servidor dedicado:** ¿estás dispuesto a pagar un VPS pequeño (o usar uno que ya tengas) para el modo Internet? Sin él, el juego por Internet no es fiable.
2. **Arte:** ¿usarás arte propio / de encargo, o de momento solo relleno de desarrollo?
3. **Equipo:** ¿trabajas solo? Afecta al ritmo y a cuánto contenido es realista por hito.

---

## 11. Registro de cambios

**v0.2 (H1, combate 2v2).** Se añade `scripts/battle/` (datos, motor, vista) y las RPC de combate en `Game`:
`_s_battle_choice` (cliente → servidor), `_c_battle_start`, `_c_battle_update`, `_c_battle_locked`, `_c_battle_abort` (servidor → todos, fiables).
El servidor congela el movimiento durante el combate, valida cada elección con `BattleEngine.valid_action`, y envía a ambos el mismo registro de eventos.
H0 verificado en dos móviles Android conectados por Tailscale (IP 100.x). Hito 1 pendiente de prueba en dispositivo.

**v0.3 (H1, correcciones y UI).** Corrección del bloqueo del primer turno (bandera `_busy` mal inicializada en `BattleView`).
Interfaz de combate rediseñada (`battle_ui.gd`, `hp_bar.gd`, `status_card.gd`, `creature_sprite.gd`, `battle_backdrop.gd`).
Red: `Net._relax_timeout` amplía los tiempos de espera de ENet (32 / 15 s / 60 s) y `main.gd` mantiene la pantalla encendida.

**v0.4 (mundo en pixel art).** El mundo pasa de rectángulos de colores a pixel art de 16 bits **original** (el género es la inspiración; no hay sprites ni diseños de otros juegos).
- Arte generado por código en `tools/` (Python estándar): `pixlib.py` (imagen, PNG, ruido, matemáticas del autotiling), `art_tiles.py` (terreno), `art_objects.py` (árboles, casas, puente…), `art_chars.py` (personajes), `art_ui.py` (ventana y viñeta), `gen_art.py` (empaqueta el atlas y escribe `scripts/world/tile_art.gd`), `art_interior.py` (interiores), `gen_maps.py` (mapas Tiled y validación).
- Casilla de 16x16 texels a 2x (32 px de mundo, `MapData.TILE` no cambia: el servidor sigue igual). Cámara con zoom 2 ajustada a la rejilla de texels; `PlayerView` también se ajusta a ella.
- `MapView` calcula la máscara de 8 vecinos de cada casilla (47 piezas canónicas) para agua, camino, bosque y hierba alta, y reparte el dibujo en capas (`MapLayer`): suelo, agua animada (4 fotogramas), decorado, hierba alta animada (2) y copas de árboles sobre los jugadores (`z_index` 2; jugadores 1).
- El mapa nuevo es de 32x20 casillas. `MapData` añade caracteres (`=` camino, `B` puente, `f` flores, `b` arbusto, `H` casa, `F` valla, `S` cartel); `is_walkable` usa `WALKABLE := ".,=fB"`. La hierba alta sigue siendo `,`, así que el servidor (`Game`) no cambió.
- `PixelUi` da estilo de ventana (9 porciones) al HUD; `TouchControls` se recolorea a juego.
- Sin protocolo nuevo: el cambio es solo visual (cliente). Pruebas en `tests/test_world_art.gd`. Sin ejecutar aún en Godot ni en móvil.


**v0.5 (H2, guardado y reconexión).** Nuevos `scripts/save/*`, pantalla de Mundos en `menu.gd`, saludo de identidad y combate reanudable en `Game`, reintentos en `Net`, `BattleView` con modo reanudación y capa de pausa, HUD del mundo con nombre/estadísticas, botón Equipo, botón Guardar, aviso de reconexión. `tests/test_save.gd` (CI). **Nada de esto se ha ejecutado en Godot por quien lo escribió**: la primera ejecución real es la compilación en la nube y la prueba en los móviles.

**v0.5.1 (corrección H2).** `scripts/save/save_store.gd` línea 96 tenía un error de sintaxis (`var p := ...` con un valor sin tipo) que impedía compilar `SaveStore`; por eso "Nuevo mundo" no hacía nada en el móvil. Corregido (`var p: String`). Verificado ejecutando Godot 4.3 headless: importación sin errores, `test_save` (70 comprobaciones) y `test_battle`/`test_world_art` pasan, y la escena principal arranca sin errores. Sigue pendiente la prueba del guardado en móviles.

**v0.6 (H4 parte 1: Pueblo Brisa e interiores).**
- Mapas: `maps/<id>.json` en formato Tiled, generados por `tools/gen_maps.py`. `MapData` (registro; `IDS` define el índice de mapa que viaja por red, solo se añaden al final) los carga con `load()` (recurso JSON; si falla, `FileAccess`) y `MapDef` los representa: `tile_at`, `is_walkable` (incluye NPC), `doors`, `signs`, `npcs`, `spawns`. Verificado que los `.json` entran en el paquete exportado (`--export-pack`).
- Servidor: cada jugador tiene `map` además de `tile`. `_tile_taken` solo compara jugadores del mismo mapa. Al terminar un paso sobre una puerta (`_check_door`) se teletransporta al destino (o a una casilla vecina libre). Instantánea: `[x, y, fx, fy, moving, indice_de_mapa]`. Encuentros: según el mapa del jugador.
- Interacción: RPC `_s_interact` (cliente → servidor) y `_c_dialog` (servidor → un cliente). El servidor mira la casilla que el jugador tiene delante (cartel o NPC) y envía el texto ya con los marcadores sustituidos.
- Guardado: cada hueco guarda `map`; si falta o es inválido se usa `pueblo`. Formato de mundo sin cambios (FORMAT 1).
- Cliente (`World`): solo dibuja el mapa propio; al cambiar de mapa recrea `MapView`, mariposas (solo exteriores) y NPC, hace un fundido y muestra el nombre. La cámara se centra en mapas más pequeños que la pantalla.
- Pruebas nuevas: `tests/test_game_sim.tscn` (se ejecuta como escena para tener los autoloads; simula un anfitrión: entrar/salir de casa, NPC bloquea, cartel, diálogo, guardado del mapa) y comprobaciones por mapa en `test_world_art.gd`/`test_save.gd`. CI: paso nuevo que falla si algún script no compila.
- Estado: probado con Godot 4.3 headless en el entorno de desarrollo; **sin probar en móviles**.

**v0.7 (personajes, laboratorio, aspecto).**
- Arte: `tools/art_people.py` genera 15 hojas `assets/char_*.png` a partir de fichas (escala adulto/niño/anciano, peinado, ropa, accesorios). `char_<host|guest>_<m|f>` son los protagonistas; los demás se usan por clave desde los mapas (propiedad `sprite` de los NPC; claves en `PlayerView.NPC_KEYS`). `art_objects.lab_building()` (96x64), `art_interior` (cama 2x2, tema laboratorio).
- Mapas: nuevo carácter `Z` (laboratorio 6x4, puerta en columnas 2-3 de la fila inferior), `G` (tubo) e `Y` (pizarra); `E` ahora es una cama 2x2; interiores con propiedad `tema` (`casa` | `laboratorio`). Se elimina `J`.
- Guardado: cada hueco guarda `body` (-1 sin elegir, 0 chico, 1 chica). RPC `_s_choose_body` (solo vale una vez; el servidor valida y guarda) y `roster[id].body`. El cliente muestra `BodyPicker` si su `body` es -1.
- Estado: probado en Godot 4.3 headless y con capturas de render real (xvfb); sin probar en móviles.

**v0.8 (H4 parte 2: Ruta 201, Lago Veraz y capítulo 1).**
- Datos: `tools/gen_dex.py` lee los CSV de PokéAPI y escribe `scripts/battle/dex_data.gd` (14 especies: 12 iniciales + Starly + Bidoof; estadísticas base, tipos, movimientos de nivel 1 a 10; tabla de 18 tipos con Hada; ataques físicos/especiales y de bajada de estadística). `BattleData` da los accesores y `BattleEngine.setup(seed, equipo_jugadores, rivales, opciones)` admite `protect_players` (nadie baja de 1 PS: el combate de historia no se puede perder). `PokemonArt` carga `res://assets/pokemon/{front,back}/<id>.png` (nombre en inglés o número de Pokédex de 3 cifras) y, si falta, `CreatureSprite` dibuja una forma provisional genérica (igual para todas las especies, con color y emblema según el tipo). Comprobado con un paquete exportado (PCK) que las imágenes entran y cargan con `ResourceLoader` fuera de la carpeta del proyecto.
- Mapas: `MapData.IDS` añade `ruta_201` (5) y `lago_veraz` (6) al final (el orden es el índice de red). `MapDef` añade ventanas de NPC (`desde/hasta`), texto por paso (`texto@N`), marcas visuales (`marca`), zonas (`zone`: `evento`, `paso`), puertas con `bloqueada_hasta` y tablas de encuentros (`encuentros = "especie:min-max:peso,..."`). Las salidas entre exteriores están en casillas `=` del borde (pueblo ↔ Ruta 201 ↔ Lago Veraz).
- Historia: `scripts/story/`. `StoryData` (pasos 0–5, 12 iniciales, objetivos), `StoryScenes` (cada escena = lista de operaciones: say, each, tp, flags, fx, wait, cp, pick, twins, give, battle, step, end), `StoryDirector` (lógica pura: recorre la escena y devuelve órdenes; esperas ack/timer/pick/battle/closed; `interrupt`/`resume`/`battle_aborted`), `StarterPicker` (pantalla de elección). `Game` ejecuta las órdenes (`_story_exec`), detecta las zonas de espera (`_on_gate`) y guarda `world["story"] = {step, picks, twins}`. RPC nuevas: `_c_story_state`, `_c_scene_say`, `_c_scene_fx`, `_c_pick_open`, `_c_pick_state`, `_c_pick_close`, `_c_pick_denied`, `_c_scene_reset`, `_c_gate_wait` (servidor → clientes) y `_s_scene_ack`, `_s_pick`, `_s_battle_closed` (cliente → servidor). **Ambos móviles deben tener la misma versión.**
- Reglas anti-errores de eventos: el servidor dirige y guarda por pasos; los eventos solo corren con los dos conectados; puerta de espera (laboratorio) y zona de reunión (lago) que esperan a los dos; controles bloqueados durante las escenas; si alguien se cae la escena se pausa y al volver sigue desde su último punto (`cp`); solo se guarda al terminar cada escena.
- Guardado: los equipos nuevos empiezan vacíos (`WorldSave.give_starters` entrega los iniciales a nivel 5, sin repetir); un mundo nuevo empieza dentro de la casa de cada jugador; los mundos antiguos se reparan (las especies que ya no existen se descartan). Formato de mundo sin cambio de versión.
- Encuentros: solo con los dos jugadores con equipo; tabla por mapa (Pueblo Brisa y Ruta 201: Starly y Bidoof de nivel 2 a 4).
- Cliente (`World`): panel de objetivo, panel de espera (abajo, donde va el objetivo), aviso de pausa, fundido, destello, sacudida, título de capítulo y selector de iniciales.
- Pruebas: `test_dex` (912), `test_story` (819; incluye recorrer los mapas paso a paso), `test_battle` (283), `test_save` (83), `test_world_art` (734), `test_game_sim` (129; servidor real con un compañero simulado por `Game._net_sink`; la red real no queda cubierta) y `test_battle_view` (11; ahora es una escena porque la vista usa `Game`). El flujo de CI las ejecuta.
- Estado: verificado con Godot 4.3 headless y capturas de render real (xvfb); **sin probar en móviles**.
- Nota de diseño: una primera versión de las formas provisionales tenía rasgos por tipo (hojas, llama, aleta) que recordaban a los diseños oficiales; se sustituyó por una sola forma genérica para que el juego no dependa de ningún diseño ajeno mientras el usuario no ponga sus propios PNG.

### v0.30: intercambio entre jugadores
- El servidor dirige la pantalla (`Game._trade`, RPC `_s_trade` / `_c_trade`); `WorldSave.swap_mons` cambia y evoluciona. Con ella abierta no se puede mover ni tocar el equipo; se cierra si alguien se desconecta o arranca un combate o escena.
- Probado en headless (`tests/test_trade.tscn`); sin probar en móviles.

### v0.31: unión con la rama de televisión
- Mapa `tv_jubileo` y lotería, paso GALAXY (16; DONE pasa a 17), rocas con Golpe Roca, Repartir Exp, Más PP, `memo_pad.gd`.

### v0.32: amistad, piedras y duelos
- `BattleEngine.setup_pvp`: el equipo 1 lo controla el invitado; el servidor invierte los puestos (0<->2, 1<->3) para que cada cliente se vea como bando 0.
- `Game`: reto (`_duel`), elecciones por combatiente y `_resolve_duel_turn`; no escribe nada en el mundo.
