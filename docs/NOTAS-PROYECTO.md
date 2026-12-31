# NOTAS DEL PROYECTO: Sinnoh Coop
Fangame de Pokémon ambientado en Sinnoh, solo Android, con cooperativo online real para 2 jugadores.
Versión de estas notas: **26 dic 2026 · v0.33**

> **Para el chat nuevo:** lee primero la sección 0. El proyecto actual es `sinnoh-coop-v0.33.zip` (acumulativo). No hace falta releer todo el código para un cambio puntual. No empieces de cero ni rehagas lo que ya funciona.

## 0. Estado actual (manda sobre cualquier sección anterior que lo contradiga)

Cómo responder (pedido del usuario): en español, muy poco texto, sin intro ni resúmenes, sin "tienes razón", sin disculpas, sin explicar el código, sin negritas ni viñetas. Entregas pequeñas (una cosa por vez), probar solo lo que se tocó. No está obligado a preguntar antes de cada paso si la petición es clara. Plan gratis.

Hecho: capítulo 1 completo hasta la Medalla Lignito; mapas de Pueblo Brisa a Ciudad Pirita con interiores, Puerta Pirita, Mina Pirita y Galería Antigua; día y noche; encuentros en rutas y cuevas (pueblos y ciudades sin encuentros); combates individuales y dobles (seguir al compañero), 15 entrenadores y gimnasio; tiendas, Centro Pokémon, PC, Mochila, objetos y PP; habilidades (incluidas ocultas, 5% en salvajes); 92 MT y 8 MO ilimitadas.

v0.30: Intercambiar entre jugadores (mirar al compañero y A). El Pokémon viaja con su objeto y evoluciona al recibirse (Kadabra, Machoke, Graveler; Onix necesita Revestimiento Metálico, hay uno en Mina Pirita planta; Piedra Eterna lo impide salvo en Kadabra). Probado en PC (test_trade, test_game_sim, test_save, test_dex, test_story); sin probar en móviles.

v0.31: unión con la v0.29 de televisión del usuario (Televisión Jubileo y lotería, escena del Equipo Galaxia en Jubileo, Golpe Roca rompe rocas de cueva, Repartir Exp, Más PP, Bloc de notas, Stunky y Glameow). Pruebas headless sin fallos; la escena Galaxia no se ha jugado de principio a fin; sin probar en móviles.

v0.32: evoluciones por amistad (220 al subir de nivel; +10 por nivel, +3 por combate ganado, +1 cada 64 pasos; Budew solo de día) y por piedra (Lunar y Día, en tiendas tras la medalla). Luchar entre jugadores, individual o dobles (cada jugador necesita 6 Pokémon en el equipo, desde v0.33), con reto que el otro acepta; equipos curados, sin mochila, no cambia PS, experiencia ni dinero; si alguien se desconecta se cancela. Pruebas headless sin fallos; sin probar en móviles.

v0.34: carteles corregidos, Salir (y el botón Atrás) piden confirmación, y eficacia de cada ataque antes y después de usarlo. 

v0.35: turno de 90 s; en combates en pareja se puede cambiar la elección mientras el compañero no haya elegido (en duelos entre jugadores no). Sin probar en móviles.

v0.36: los ataques de área (all_foes, all_others, all) piden confirmación y muestran la eficacia sobre cada Pokémon alcanzado, incluido el aliado. Sin probar en móviles.

v0.37: unión de la rama v0.36 con la rama de historia y sistemas (cadena hasta el edificio Galaxia, Subsuelo, bayas, miel). Sin probar en móviles.

v0.38: datos de cada Pokémon (botón Datos), orden de equipo y ataques con flechas, apodo al capturar, liberar desde el PC con confirmación y aprender ataques en pleno combate. La pantalla de datos lee la naturaleza del campo "nature" de la ficha. Probado en PC; sin probar en móviles.

v0.37: naturalezas, IV, EV, 6 curvas de experiencia y ficha de datos (scripts/battle/mon_stats.gd, scripts/summary_view.gd; dex_data incluye "ev" y "growth"). Las partidas anteriores reciben naturaleza e IV al azar una sola vez y conservan nivel y avance. Vitaminas y Brazal Firme en la tienda de Jubileo. Sin probar en móviles.

v0.39: unión de v0.38 con las naturalezas y la ficha de datos (summary_view). Las flechas para ordenar ataques están en la pestaña Ataques. Probado en PC; sin probar en móviles.

v0.40: variocolor 1/2048 (PNG opcionales en assets/pokemon/front_shiny y back_shiny; si faltan se recolorea), animación de evolución (se cancela solo la de nivel o amistad), sacudidas de la Ball, veneno al caminar y guía (flecha y "!", destino en el mapa, tarjetas, botón A contextual, ayuda y ajustes, aviso de dos). Sin Pokérus. Probado en PC; sin probar en móviles.

Probado: las pruebas headless pasan en PC. Lo último que el usuario confirmó en móviles es antiguo (hacia v0.8.1); de v0.9 a v0.29 no hay confirmación en móviles.

Origen de v0.28: unión de la v0.26 (habilidades ocultas) con una v0.27 que el usuario trajo (objetos, PP, PC, objetos del mapa).

Pendiente conocido: Ruta 204 cerrada; Nosepass no evoluciona todavía; la mayoría de las MT aún no se consiguen en el mapa (solo 01, 09, 39, 70 y 76); Cacheo y Liviano sin efecto; el líder y la historia siguen a partir de la primera medalla. Siguiente paso: lo decide el usuario.

Pruebas: `godot --headless --path . -s tests/test_X.gd`; battle_view y game_sim se corren como escena `res://tests/test_X.tscn`. Datos: `python3 tools/gen_dex.py --cache <carpeta>`.

---

## 1. Quién es el usuario y cómo trabajar con él
- Habla **español**. Respuestas **breves, claras y paso a paso**. No es experto en GitHub ni en programación.
- Trabaja con un **primo que vive en otro estado**: son los dos jugadores de las pruebas.
- Sube el proyecto a GitHub **sin Git**: descomprime el ZIP, entra a la carpeta `sinnoh-coop` y arrastra **todo su contenido** (incluidas `.github` y `assets`, que a veces no se suben) a *Add file → Upload files*. Los archivos con el mismo nombre se sobrescriben y no se borra nada. Repositorio **público** `sinnoh-coop-2`.
- Instala el APK desde la pestaña **Releases** del repositorio.
- Le gusta que **antes de un paso grande le preguntes qué vas a hacer** (AskUserQuestion con opciones claras) y que le expliques qué probar después.
- Cuando algo falla, manda **capturas**. Pídele la captura del **primer paso en rojo** y de las líneas `ERROR` por encima del "exit code 1".
- Le funcionó el ejercicio de "los 15 porqués" para depurar. Úsalo cuando un error se repita.

## 2. Reglas del proyecto (vienen de su prompt original; siguen vigentes)
- **No afirmes que algo funciona si no está implementado o probado.** Di siempre qué está probado en móvil y qué está solo escrito.
- **No des pseudocódigo** cuando se pide código funcional. No inventes funciones que no existen.
- No reduzcas el alcance sin explicarlo; si hay limitaciones técnicas, explícalas y propón alternativas.
- Prioriza una implementación **estable** sobre muchas funciones a medias.
- Mantén la estructura de archivos ordenada y la documentación (`README.md`, `docs/ARQUITECTURA.md`, estas notas) **actualizada** en cada entrega.
- **Arte y contenido original (lo que dibujo y escribo yo).** Mapas, personajes, interfaz, diálogos y la forma provisional genérica de las criaturas (una sola para todas, del color del tipo) es original; no copio sprites, diseños, música ni mapas de juegos oficiales y **no dibujo diseños oficiales de Pokémon**. Los *datos* de juego (nombres, tipos, estadísticas, movimientos) salen de PokéAPI con `tools/gen_dex.py`. **Excepción decidida por el usuario (v0.8):** él mismo agregará los sprites de Pokémon Platino (frente y espalda) en `assets/pokemon/front|back/<nombre>.png`; yo solo programo el cargador y doy los nombres de archivo (`assets/pokemon/LEEME.txt`). Se le advirtió que el repositorio es PÚBLICO y que esas imágenes pueden hacer que GitHub lo retire; conviene pasarlo a privado.
- **Godot SÍ se puede descargar en el entorno de Claude** (GitHub está permitido: `Godot_v4.3-stable_linux.x86_64.zip` del release 4.3-stable). Úsalo: `--headless --import`, luego los tests y `--quit-after 90` para ver errores de compilación REALES. (Antes se creía que no había Godot; por eso un error de sintaxis en `save_store.gd` llegó al móvil.) Todo el código GDScript se valida con un comprobador de sintaxis propio y con la **compilación en la nube**; la prueba real es en los móviles. Sé honesto en cada entrega.

## 3. Visión del juego (resumen del prompt original)
- Basado en **Sinnoh / Pokémon Platino**: región, ciudades, rutas, gimnasios, Equipo Galaxia, legendarios (Dialga, Palkia, Giratina), Liga y Alto Mando, la historia principal.
- Mucho más difícil que los juegos oficiales: entrenadores con equipos completos y bien construidos, líderes y Alto Mando competitivos (EV/IV, naturalezas, objetos, cobertura), Campeona de las más duras, **rival que evoluciona** y contrarresta estrategias, **IA competitiva** (tipos, daño esperado, cambios, habilidades, objetos, estados, predicción, protección, prioridad, clima/terrenos, Megaevolución, dobles).
- **Todos los Pokémon de las gens 1–3** obtenibles dentro del juego (sin intercambios externos ni eventos temporales; crianza; legendarios por misiones). Estadísticas, tipos, movimientos, habilidades y evoluciones correctos.
- Mecánicas modernas: **tipo Hada**, **Megaevolución** (también para rivales), habilidades ocultas y de gens posteriores, movimientos de gens posteriores, objetos competitivos, climas, terrenos, combates simples y **dobles**.
- Entrenamiento competitivo **accesible**: ver/maximizar IV, EV (entrenar, reiniciar, ver), cambiar naturaleza, cápsulas/parches de habilidad, recordador y tutores de movimientos, MT reutilizables.
- **Cooperativo 2 jugadores, mundo compartido**: personajes independientes en el mismo mapa, equipos e inventarios individuales (salvo recursos compartidos a propósito), historia sincronizada, **eventos que obligan a cooperar** (Galaxia, legendarios, algunos gimnasios, final), combates dobles 2v2 con sinergias y daño entre aliados, invitación, reconexión.
- **Solo Android** (APK instalable, táctil, pantallas pequeñas, Wi-Fi o Internet). Servidor autoritativo. Guardado persistente.
- Contenido posterior a la Liga: entrenadores poderosos, instalaciones de combate, misiones legendarias, dobles cooperativos, desafíos extremos.

## 4. Decisiones técnicas (definitivas)
- **Godot 4.3**, GDScript, renderer `gl_compatibility`, horizontal, viewport 1280×720 (stretch `canvas_items`/`expand`). Autoloads: `Net` (`scripts/net.gd`) y `Game` (`scripts/game.gd`).
- **Cliente-servidor autoritativo sobre ENet (UDP 7777)**; el **anfitrión es el servidor** (listen server). Los clientes solo envían intenciones/elecciones; el servidor valida y calcula todo. **Todas las RPC viven en `Game`** para que la ruta `/root/Game` sea idéntica en todos los dispositivos.
- **APK compilado en la nube** con GitHub Actions (`.github/workflows/build-apk.yml`):
  - Trabajo **`apk-contenedor`** (imagen `barichello/godot-ci:4.3`): corre las pruebas y exporta. **Usar este APK** (release "APK build N", archivo `sinnoh-coop-debug.apk`).
  - Trabajo `apk-directo` (Ubuntu normal): firma con otra clave. **No mezclar** los dos APK; si Android rechaza la instalación, desinstalar primero.
  - El paso **"Ajustar project.godot"** activa `import_etc2_astc=true` y renombra el proyecto a "Sinnoh Coop". Resolvió el error de exportación en blanco ("configuration errors"); la causa exacta no está confirmada porque se cambiaron dos cosas a la vez.
  - El paso "Importar proyecto" (`godot --headless --import`) registra los `class_name` y las texturas antes de las pruebas.
  - Las pruebas corren con `continue-on-error: true` (no bloquean el APK): `test_battle`, `test_dex`, `test_story`, `test_battle_view` (escena), `test_world_art`, `test_save` y `test_game_sim` (escena). Lo único que **sí detiene** la compilación es el paso "Comprobar que todos los scripts compilan".
- **Conexión entre ciudades: Tailscale en los móviles** (no en el PC). Móviles de prueba: anfitrión `oneplus-9-5g` (100.103.138.119) y el del primo `a14-de-octavio` (100.112.107.107). El invitado escribe **UNA sola IP `100.x`** (la del anfitrión; una coma o dos IP juntas dan "código 20"). Android solo permite una VPN a la vez.
- Los dos móviles deben tener **la misma versión del APK** (las RPC cambian entre versiones).
- Mejora futura (H3): servidor dedicado en un VPS con códigos de sala, para jugar sin Tailscale.

## 5. Estructura del proyecto (carpeta `sinnoh-coop`)
```
project.godot, export_presets.cfg, README.md, .gitignore
.github/workflows/build-apk.yml      compilación del APK + pruebas
docs/ARQUITECTURA.md                 arquitectura, riesgos, hitos, registro de cambios (v0.5)
docs/NOTAS-PROYECTO.md               copia de estas notas
scenes/main.tscn                     escena raíz (script main.gd)
maps/                                mapas de Tiled (.json), generados por tools/gen_maps.py (7 mapas)
scripts/
  net.gd         sesión ENet; reintentos de reconexión (30 x 3 s)
  game.gd        estado del mundo, RPC, combate en servidor, identidad, guardado, pausa/reanudación
  main.gd        alterna Menu <-> World según la sesión
  menu.gd        menú principal + pantalla de Mundos (nuevo/jugar/exportar/importar/liberar/borrar)
  world.gd       vista del mundo, HUD (estado, Salir, Combate de prueba, Equipo, Guardar, aviso de reconexión)
  map_data.gd    registro de mapas; maps/*.json = mapas de Tiled (generados por tools/gen_maps.py); scripts/maps/map_def.gd; dialog_box.gd
  map_view.gd, player_view.gd, touch_controls.gd
  world/         map_layer, pixel_ui, butterflies, tile_art (GENERADO por tools/gen_art.py)
  battle/        battle_data + dex_data (datos reales GENERADOS por tools/gen_dex.py), pokemon_art (carga tus PNG), battle_engine (servidor), battle_view
                 (+ battle_ui, hp_bar, status_card, creature_sprite, battle_backdrop)
  story/         story_data (pasos, iniciales), story_scenes (guion como datos), story_director (lógica pura), starter_picker (pantalla de elección)
  save/          world_save (datos, validación, huecos, exportar/importar), save_store (disco), player_identity
tests/           test_battle, test_dex, test_story, test_save, test_world_art (con -s) y test_game_sim, test_battle_view (como ESCENA .tscn)
                 (godot --headless --path . -s tests/<archivo>.gd)
tools/           generadores en Python (pixlib, art_* incl. art_people, gen_art, gen_maps, gen_dex)
assets/          PNG generados (world_tiles, char_*, ui_window, vignette) + assets/pokemon/ (los sprites que ponga el usuario; ver LEEME.txt)
```
**No editar a mano** `scripts/world/tile_art.gd` ni los PNG (se regeneran con `python3 tools/gen_art.py`). Los mapas `maps/*.json` salen de `python3 tools/gen_maps.py`; si el usuario los edita en Tiled, NO volver a ejecutar el script (sobrescribe).

## 6. Cómo funciona lo ya hecho (lo mínimo para no romperlo)
- **Movimiento:** el servidor simula casillas (0,20 s por paso), valida y envía instantáneas a 20 Hz; el cliente solo pinta. Sin predicción local todavía (se nota algo "pegajoso" con latencia; previsto en H3).
- **Mapas (v0.6):** Pueblo Brisa (40×26) + 4 interiores, formato Tiled; `MapData.get_map(id)` devuelve un `MapDef` (`tile_at`, `is_walkable`, `doors`, `signs`, `npcs`, `spawns`). Cada jugador en su propio mapa; botón A con diálogos del servidor. Pixel art de 16 bits original (autotile de 47 piezas).
- **Combate 2v2 (probado, funciona):** `BattleEngine` corre solo en el servidor. Combatientes 0 y 1 = jugadores (hueco 0 anfitrión, hueco 1 invitado); 2 y 3 = rivales. Se dispara al pisar hierba alta (10 % por casilla, 4 casillas de gracia) o con el botón de prueba. Turno de 90 s; si alguien no elige, elige el servidor. Todos los clientes reproducen el **mismo registro de eventos**. Criaturas actuales: brasin, gotan, folin, roncho (originales de relleno).
- **Guardado (H2, sin probar):** mundos JSON en `user://worlds/<id>.json` en el móvil del anfitrión, escritura atómica + `.bak`. Se guardan posiciones, contadores (mundo y por jugador), identidad de cada jugador y equipos (la primera criatura de cada equipo es la que combate). Guarda al abrir, cada 30 s si hubo cambios, al acabar un combate, al desconectarse alguien, al pasar a segundo plano, al salir y con el botón Guardar.
- **Identidad:** cada dispositivo tiene un ID aleatorio (`user://identity.cfg`). El invitado envía `_s_hello`; el primero en unirse ocupa el hueco 1; otro jugador es rechazado; el anfitrión puede "Liberar compañero" desde Mundos. `Net.MAX_CLIENTS = 2` para permitir reconectar mientras la conexión vieja no se detecta como caída.
- **Exportar/importar:** código de texto `SCW1.<bytes>.<sha8>.<base64 deflate>` por portapapeles (Godot 4.3 no tiene selector de archivos ni compartir en Android sin plugins). Al importar se borran las identidades: quien importa es anfitrión.
- **Reconexión:** el invitado reintenta ~90 s; el combate se congela hasta 60 s (`_battle_paused`) y se reanuda en el mismo turno con el estado del servidor. Si cae el **anfitrión**, el combate en curso se pierde (vive en su memoria).

- **Historia (v0.8):** pasos `INTRO=0, GO_LAB=1, GO_LAKE=2, LAKE_BATTLE=3, LAKE_AFTER=4, GO_ARENA=5` en `story_data.gd`; el paso y las elecciones se guardan en `world["story"]`. Cada escena es una lista de operaciones (datos en `story_scenes.gd`); `StoryDirector` (lógica pura, sin nodos) la recorre y devuelve órdenes que `Game._story_exec` ejecuta (diálogo, teletransporte con fundido, efectos, selector de iniciales, combate...). Los disparadores son por mapa: zonas `zone` (la puerta del laboratorio y la zona de reunión del lago esperan a los DOS) o arranque automático. NPC con ventana de pasos (`desde/hasta`), texto por paso (`texto@N`) y marcas visuales (`marca`). RPC nuevas en `Game`: servidor→clientes `_c_story_state, _c_scene_say, _c_scene_fx, _c_pick_open, _c_pick_state, _c_pick_close, _c_pick_denied, _c_scene_reset, _c_gate_wait`; cliente→servidor `_s_scene_ack, _s_pick, _s_battle_closed`.
- **Reglas anti-errores de eventos (v0.8):** (1) el servidor dirige y guarda por pasos; (2) los eventos solo corren con los dos conectados; (3) sala de espera en la puerta del laboratorio y en el lago; (4) controles bloqueados durante las escenas; (5) si alguien se cae la escena se pausa y al volver sigue desde su último `cp`; el paso solo se guarda al final de cada escena.
- **Pruebas por escena:** con `-s` no existen los autoloads `Net`/`Game`; `test_game_sim` y `test_battle_view` se ejecutan como escena (`res://tests/<x>.tscn`). `test_game_sim` simula al invitado con `Game._net_sink` (lo que el servidor le enviaría llega a un `Callable` en vez de a la red): **la red real (`rpc_id`) no está cubierta**.
- **Datos de Pokémon:** `python3 tools/gen_dex.py` regenera `scripts/battle/dex_data.gd` desde los CSV de PokéAPI; no editarlo a mano. El ataque Tail Whip se llama "Agitacola".

## 7. Trampas de GDScript/Godot ya encontradas (evítalas)
- No usar `:=` con valores `Variant` (p. ej. un elemento de un `const` array sin tipo): declarar el tipo (`var x: Vector2i = ...`).
- No llamar a variables locales `tr`, `owner`, `size` si pueden chocar con miembros; renombrar.
- No asignar `arr[i].x = ...` en arrays empaquetados: leer–modificar–escribir.
- Usar `load()` directo en vez de `ResourceLoader.exists`.
- En modo `--headless`, los `class_name` solo existen tras `--import`; en las pruebas usar `preload` donde convenga.
- Indentación **solo con tabuladores**. El comprobador propio revisa tabuladores, delimitadores balanceados, variables duplicadas por función y miembros inexistentes entre clases.
- Antes de editar un archivo en varios sitios, leerlo (las suposiciones de indentación ya fallaron una vez).
- Una prueba con `-s` que usa algo del autoload `Game` **se cuelga** (el error aborta la corrutina y nunca llega a `quit()`): ejecútala como escena y ponle un temporizador de seguridad (así quedó `test_battle_view`).
- Un NPC no "cierra" un camino si se puede rodear por la hierba: comprueba el cierre con una búsqueda de caminos (`test_story` lo hace). Los obreros del norte del pueblo quedaron en (20,2) y (21,2), donde el camino mide 2 casillas y tiene bosque a los lados.
- El nombre de un NPC se dibuja encima de su casilla: no pongas un objeto pequeño (el maletín) justo debajo del nombre de otro personaje.

## 8. Estado real por pasos

### Pasos que definió el usuario
| # | Paso | Estado |
|---|---|---|
| 1 | Crear un pequeño mapa de prueba | **Hecho** |
| 2 | Conectar dos teléfonos Android | **Hecho y probado** (Tailscale, 2 móviles reales) |
| 3 | Que ambos personajes se vean y se muevan | **Hecho y probado** |
| 4 | Primer combate cooperativo 2v2 | **Hecho y probado por el usuario** ("funciona perfectamente": turno 1, críticos, tipos, precisión, potencia, apariciones) |
| — | Mundo en pixel art estilo RPG clásico | **Hecho y probado** ("los visuales son muy bonitos") |
| 5 | Guardado y sincronización | **Hecho y probado por el usuario** (19 dic, tras el arreglo v0.5.1: "funciona excelente") |
| 6 | Empezar a construir Sinnoh | **En curso:** Pueblo Brisa, interiores y personajes (v0.6 y v0.7) probados por el usuario; Ruta 201, Lago Veraz y capítulo 1 (v0.8) escritos y verificados en Godot headless, **sin probar en móviles**; falta el camino a Pueblo Arena |

### Hitos técnicos (`docs/ARQUITECTURA.md`, sección 8)
- **H0** mapa + conexión + movimiento: ✅ probado.
- **H1** combate 2v2 con interfaz táctil, encuentro en hierba: ✅ probado.
- **H2** guardado, identidad, exportar/importar, reconexión, combate reanudable: ✅ guardado probado (reconexión en modo avión no confirmada).
- **H4a** Pueblo Brisa + 4 interiores, NPC, carteles, personajes: ✅ probado por el usuario (v0.6 y v0.7).
- **H4b** Ruta 201, Lago Veraz, capítulo 1 de la historia, 12 iniciales y primer combate de historia: 🟡 escrito y probado en Godot headless (simulación con dos jugadores), sin probar en móviles (v0.8).
- **H3** servidor dedicado (VPS), códigos de sala, predicción de movimiento, sin Tailscale: ⬜.
- **H4** primer fragmento de Sinnoh (Pueblo Arena, ruta, primera ciudad) con mapas importados de Tiled: 🟡 en curso (Pueblo Brisa, Ruta 201 y Lago Veraz hechos; falta el camino a Pueblo Arena).
- **H5** base de datos de Pokémon gens 1–3 generada por script + estadísticas/IV/EV/naturalezas: 🟡 parcial (solo los 14 Pokémon de la historia; falta el resto, IV/EV/naturalezas, habilidades y evoluciones).
- **H6+** fases 5–11 (ver sección 9): ⬜.

### Pruebas pendientes del H2 (lo primero que debe hacerse)
1. Crear un mundo nuevo, jugarlo; ver nombre y contadores en el HUD.
2. El primo se une; caminar; salir y reabrir: deben aparecer donde se quedaron.
3. Hacer un combate; los contadores suben; "Guardar" muestra el aviso.
4. En combate, modo avión ~10 s en el móvil del invitado y quitarlo: debe volver y seguir en el mismo turno.
5. Exportar el mundo, pegarlo en Importar: aparece como mundo nuevo y se puede jugar.
6. Probar el rechazo de un tercero y "Liberar compañero".
Si algo falla: pedir captura del paso "Prueba del guardado y exportación de mundos" de la compilación y del error en el móvil.

### Pruebas pendientes de v0.8 (lo primero que debe hacerse; ambos móviles con el MISMO APK)
1. Crear un mundo **nuevo**: la historia no avanza hasta que entra el compañero. Elegir chico/chica.
2. Los dos empiezan en su casa; los padres mandan al laboratorio. Caminar hasta la puerta: el primero ve "Esperando a tu compañero…" y no entra solo; al llegar el otro entran juntos.
3. Escena del laboratorio (Dante y Dalia, el profesor) y el camino: pasar por la Ruta 201 y entrar al Lago Veraz por el oeste.
4. Escena del lago: maletín, ataque de Starly, **elección de inicial** (el segundo jugador no puede repetir el del primero) y ver el inicial del compañero.
5. Combate doble contra 2 Starly (no se puede perder) y regreso al laboratorio; el objetivo cambia a "Pueblo Arena". En la pantalla de combate, mirar que ninguna tarjeta tape a tus Pokémon y que el botón «Atrás» se lea completo.
6. Quitar la conexión de uno a media escena: la escena se pausa y sigue al volver.
7. Después de tener inicial: combates en la hierba alta de la ruta; sin Pokémon no debe haber combates.
8. Guardar y reabrir el mundo a media historia (también dentro de una casa).
Si algo falla: captura del error y de la pantalla; para fallos de compilación, el primer paso en rojo.

### Problemas conocidos / sin resolver
- Una desconexión espontánea durante los primeros combates sin causa encontrada (mitigada con timeouts largos y pantalla siempre encendida; H2 añade reconexión).
- No está confirmado cuál de los dos ajustes de `project.godot` arregló la exportación.
- Aún no hay captura, experiencia ni evolución; los PS siempre empiezan llenos al comenzar un combate (v0.8).
- La Ruta 201 termina en un camino cerrado por obras (Pueblo Arena todavía no existe).
- La interfaz de combate está dibujada por código y su estilo no coincide del todo con el mundo en pixel art (se ofreció armonizarla; el usuario no lo ha pedido aún).
- Fuente de texto por defecto; sin música ni sonido.
- El aviso «Partida guardada» (abajo a la izquierda) se superpone al control direccional; es solo estético y viene de antes de v0.8.

## 9. Todo lo que falta para terminar el juego (hoja de ruta)

### Siguiente paso recomendado
1. **Probar v0.8 en los móviles** (lista de la sección 8) y corregir lo que falle.
2. Siguiente fragmento de la historia: el camino a **Pueblo Arena** (hoy cerrado por obras), los combates contra Dante y Dalia, experiencia y captura básicas. Antes de empezar, **preguntar** al usuario con AskUserQuestion el alcance.
3. Datos: ampliar `tools/gen_dex.py` a más especies y ataques (H5) cuando la historia los necesite.

### Fases del plan original (prompt) y qué incluyen
- **Fases 1–2 (arquitectura y cooperativo):** ✅ base hecha (H0–H2). Falta H3 (servidor dedicado, salas, predicción).
- **Fase 3 – Mundo de Sinnoh:** mapas de todas las ciudades, rutas y cuevas importados desde Tiled (o similar), colisiones, transiciones entre mapas sincronizadas, NPC e interacción, objetos del suelo, escenas de historia.
- **Fase 4 – Pokémon:** base de datos de gens 1–3 (especies, tipos incluyendo Hada, estadísticas base, evoluciones, habilidades incluidas ocultas, movimientos incluidos los de gens posteriores), IV/EV/naturalezas, equipos de 6, cajas/PC, captura, crianza, intercambio entre los dos jugadores, inventarios individuales y recursos compartidos.
- **Fase 5 – Combate completo:** individuales y dobles, estados, climas, terrenos, habilidades y objetos con efectos, cambios de Pokémon, captura en combate, sinergias, daño entre aliados.
- **Fase 6 – Mecánicas modernas:** Megaevolución (jugadores y rivales; megapiedras en la aventura), Hada, habilidades ocultas, objetos competitivos.
- **Fase 7 – Entrenamiento competitivo accesible:** ver/maximizar IV, EV (entrenar/reiniciar/ver), cambiar naturaleza, cápsulas/parches de habilidad, recordador y tutores de movimientos, MT reutilizables.
- **Fase 8 – Entrenadores, gimnasios y dificultad:** curva de niveles, entrenadores y líderes competitivos, rival recurrente que evoluciona, IA avanzada (más fuerte en jefes), combates opcionales difíciles, recompensas y economía equilibradas.
- **Fase 9 – Historia y eventos cooperativos obligatorios:** Equipo Galaxia, legendarios (Dialga, Palkia, Giratina), gimnasios cooperativos, final; si uno llega antes, espera al otro; ningún avance individual.
- **Fase 10 – Liga y contenido posterior:** Alto Mando, Campeona (de los combates más difíciles), instalaciones de combate, misiones legendarias, dobles cooperativos, desafíos extremos.
- **Fase 11 – Pruebas, optimización y distribución:** rendimiento en móviles, compatibilidad de resoluciones, menús para pantallas pequeñas, pruebas largas de sincronización y desconexión, APK firmado de lanzamiento (el actual es de depuración).

### Pendientes transversales
- Interfaz moderna y consistente (menús, información detallada de Pokémon, indicadores de conexión del compañero y de progreso de historia, invitaciones, autoguardado y guardado manual).
- Invitación más cómoda (hoy es por IP de Tailscale; con H3, por código de sala).
- Rebalanceo continuo; música y sonido; fuente propia; ajustes (volumen, controles).

## 10. Receta para entregar y mantener cada hito
1. Resumir al usuario lo que se hará y **preguntar** lo importante (AskUserQuestion) antes de un paso grande.
2. Crear una lista de tareas y avanzar por ella.
3. Escribir el código en la carpeta del proyecto; pasar el comprobador de sintaxis; escribir tests nuevos en `tests/` y añadirlos al workflow.
4. Actualizar `README.md` (tabla "Estado real", marcando honestamente probado/sin probar), `docs/ARQUITECTURA.md` (registro de cambios) y estas notas.
5. Empaquetar el ZIP excluyendo `.godot`, `__pycache__` y `build_preview`; entregar con SendUserFile (nombres solo con letras, dígitos, espacios y `. _ -`).
6. Explicar cómo subirlo (arrastrar el **contenido**), qué probar y qué captura mandar si falla. El ZIP siempre es **acumulativo**: basta subir el último.
7. Decir qué **no** está probado.

## 11. Historial resumido
- **H0:** mapa de prueba y conexión; tras muchos fallos de compilación (rutas de Java/SDK, HOME, ajustes del editor, plantillas), se logró compilar en la nube; probado con Tailscale.
- **H1:** combate 2v2 (motor del servidor + interfaz táctil); se corrigió el bloqueo del primer turno (`_busy` mal inicializada) y se rediseñó la interfaz.
- **Mundo pixel art (v0.4):** rediseño completo inspirado en RPG clásicos (sin copiar diseños); probado y aprobado por el usuario.
- **H2 (v0.5):** guardado tipo Minecraft con exportación, identidad, equipos, contadores, reconexión y combate reanudable. Entregado en `sinnoh-coop-H2-guardado.zip`; **pendiente de probar**.

- **v0.5.1 (19 dic):** corregido error de sintaxis en `save_store.gd:96` que rompía el guardado ("Nuevo mundo" no hacía nada). Verificado con Godot headless. Guardado aún sin probar en móviles.
- **v0.6 (19 dic):** Pueblo Brisa + 4 interiores (formato Tiled), puertas, cada jugador en su mapa, NPC y carteles con diálogo, botón A. ZIP: `sinnoh-coop-H4-pueblo.zip`. Pendiente probar en móviles; Ruta 1 es el siguiente paso.
- **Entorno:** Godot 4.3 se puede descargar de GitHub en el entorno de Claude; `test_game_sim.tscn` se ejecuta como ESCENA (con `-s` los autoloads no existen).
- **v0.7 (19 dic):** 15 diseños de personaje (art_people.py), rivales = gemelos Dante y Dalia, cada jugador elige chico/chica (campo `body` del guardado), laboratorio nuevo (cúpula de piedra + interior de laboratorio), camas 2x2, textos con ñ/tildes. ZIP: `sinnoh-coop-H4-v0.7.zip`. Sin probar en móviles. Truco: Godot con `xvfb-run` y `--rendering-driver opengl3` permite sacar capturas reales del render (ver tests/ y esta sesión).
- **v0.7 probado (20 dic):** el usuario confirmó "Todo salió a la perfección".
- **v0.8 (21 dic):** Ruta 201 (30x46) y Lago Veraz (36x26); capítulo 1 completo con dos jugadores (sistema de historia dirigido por el servidor, `scripts/story/`); 12 iniciales (selector sin repetir; los gemelos eligen el que le gana a cada jugador); combate doble contra 2 Starly de nivel 2 con iniciales de nivel 5 que no se puede perder; datos reales de 14 Pokémon y 18 tipos (`tools/gen_dex.py`); cargador de los sprites del usuario (`assets/pokemon/`); puerta de espera para los dos jugadores; pausa y reanudación de escenas. Se corrigieron dos fallos hallados con las pruebas y las capturas: los obreros del norte se podían rodear, y el aviso de espera tapaba el cuadro de información. ZIP: `sinnoh-coop-H4-v0.8.zip`. Verificado con Godot 4.3 headless (test_story 819, test_dex 912, test_battle 283, test_save 83, test_world_art 734, test_game_sim 129, test_battle_view 11) y capturas del render real con xvfb; **sin probar en móviles**.

- **v0.8.1 (22 dic):** el usuario reportó que al unirse el segundo jugador hay teletransporte pero no empieza la historia. No reproducido en PC. Blindaje: el servidor repite diálogos/selector hasta recibir respuesta, punto de reanudación tras el teletransporte de la intro, versión y estado de historia en el HUD. Probado en headless con dos instancias; sin probar en móviles.

- **v0.9 (23 dic):** v0.8.1 probada en móviles por el usuario (todo bien). Añadido: experiencia y niveles para el Pokémon al frente, captura con Poké Ball en combates salvajes (10 iniciales, +1 al ganar si quedan menos de 5, equipo máx. 6, sin cajas), elegir quién combate desde Equipo. Probado en PC con dos instancias; sin probar en móviles. Siguiente: combate contra los gemelos o camino a Pueblo Arena (preguntar).

- **v0.10 (23 dic):** combate contra Dante y Dalia en el laboratorio tras el encargo (paso 5; GO_ARENA pasa a 6). Rivales al nivel del Pokémon al frente (mín. 5); se puede perder una vez, la revancha no. Mundos en el antiguo paso 5 lo juegan al abrir. v0.9 y v0.10 sin probar en móviles. Siguiente: camino a Pueblo Arena.

- **v0.11 (23 dic):** Ruta 201 se abre al este y lleva a Pueblo Arena (mapa nuevo, 40x30: laboratorio de Serbal, Centro, tienda, casas cerradas, mar, salida norte a Ruta 202 cerrada). Solo mapa; la historia del pueblo y sus interiores quedan pendientes. Sin probar en móviles.

- **v0.12 (23 dic):** mapas Ruta 202, Ciudad Jubileo, Ruta 203 y Ciudad Pirita (primer gimnasio, cerrado). Solo mapa: sin encuentros en rutas nuevas, sin interiores ni cueva Puerta Pirita. Sin probar en móviles.

- **v0.13 (23 dic):** 20 interiores (Pueblo Arena, Ciudad Jubileo, Ciudad Pirita), puertas abiertas, NPC, letreros y decoración exterior. Sin rivales, sin líder, sin especies nuevas, rutas 202/203 sin encuentros. Generado en tools/interiors_city.py. Sin probar en móviles.

- **v0.14 (23 dic):** 92 especies con líneas evolutivas completas (hasta gen 4) en la dex; ataques por nivel hasta 100 (solo los que soporta el motor). Evolución por nivel activa al ganar experiencia; piedra, intercambio y amistad guardadas pero sin activar. Sin zonas de aparición ni entrenadores nuevos. Sin probar en móviles.

- **v0.15 (23 dic):** ciclo día/noche (scripts/day_clock.gd): 90 min reales por día, mañana 04-12, tarde 12-20, noche 20-04; reloj del anfitrión guardado en el mundo, solo avanza en partida; luz solo en exteriores; hora en el HUD. Sin probar en móviles.

- **v0.16 (23 dic):** encuentros por hora en Ruta 201, 202 y 203 (props encuentros, encuentros_tarde, encuentros_noche) y hierba nueva en el exterior del Lago Veraz, según las tablas del usuario. Añadidos Rattata y Taillow (96 especies). Niveles elegidos: 201 y lago 2-4, 202 3-6, 203 5-8. Pueblo Brisa y Pueblo Arena siguen con Starly/Bidoof. Sin probar en móviles.

- **v0.17 (23 dic):** sin encuentros salvajes en pueblos y ciudades (decisión del usuario).

- **v0.18 (23 dic):** Puerta Pirita (planta y sótano), Mina Pirita (planta y sótano) y Galería Antigua (zona extra). Ruta 203 -> Puerta Pirita -> Ciudad Pirita; entrada de la mina al sureste de la ciudad. Tema de interior "cueva" (tools/cave_maps.py, tools/art_cave.py). Distribución propia, sin encuentros, sin líder. Sin probar en móviles.

- **v0.19 (23 dic):** encuentros en Puerta Pirita (niv. 5-8) y Mina Pirita (niv. 6-10), cualquier horario; en cuevas salen al caminar por el suelo (mitad de frecuencia que la hierba). Galería Antigua sin tabla. Añadidas líneas de Psyduck y Nosepass. Sin probar en móviles.

v0.20: todos los ataques funcionan (scripts/battle/battle_engine.gd, efectos por codigo "fx" de gen_dex). Estados, cambios, clima, pantallas, rachas y huidas. Sin probar en moviles. Pendiente: relevos y equipos de mas de dos, habilidades, objetos, PP (lo que depende de ellos falla: Relevo, Lanzamiento, Don Natural, Truco, Imitacion; Puas Toxicas se ponen pero no actuan). Abra propio lleva Placaje ademas de Teletransporte.

v0.21: combates individuales (salvajes; _start_trainer_battle listo para entrenadores del mapa, sin colocar ninguno) y dobles al seguir
(A mirando al companero > Seguir). Cada jugador puede tener su combate a la vez (Game._sessions). Cambios, relevo, huida (termina el
combate de los dos), 2 contra 1, Relevo, Rugido/Remolino, Persecucion y Puas Toxicas. La experiencia se reparte entre los Pokemon que
combatieron y siguen en pie. Pendiente: Intercambiar, Luchar entre jugadores, PS persistentes/Centro Pokemon (cada combate empieza
con todos sanos), habilidades, objetos, PP. Sin probar en telefonos.

v0.22: 15 entrenadores (scripts/story/trainer_data.gd) en Ruta 202, Escuela, Ruta 203, Puerta Pirita sotano y Galeria Antigua, minimo 2
Pokemon, nombres y dialogos propios. Cada jugador los vence por separado (slot "beaten"); siguiendose se combate en doble. Los de la
Escuela se retan hablandoles. Al perder, el entrenador no insiste hasta salir de su vista. Nuevas familias: Budew, Burmy, Buizel,
Cherubi, Ponyta, Wurmple, Shellos. Sin probar en telefonos.

v0.23: gimnasio de Ciudad Pirita. 3 entrenadores y lider + ayudante, siempre dobles y con los dos jugadores dentro. El lider exige vencer
a los 3. Lider y ayudante usan cada uno sus Pokemon (campo "owner"). Medalla Lignito guardada en slot "beaten" (gym_roco) y visible en
Equipo. Ataques nuevos: Excavar (con turno bajo tierra) y Golpe Roca. Sin probar en telefonos.

v0.24: capitulo 1 completo hasta la Medalla Lignito (pasos 6 a 16, dialogos propios; ZONES y STORY_NPCS en story_data.gd): Serbal y
Pokedex, Diario y paquete en casa, leccion de captura, paquete a los gemelos, tres cupones y Poketch, revancha en Ruta 203, MO Golpe
Roca, Roco en la mina, gimnasio y medalla. Rutas 202 y 203 cerradas hasta su paso. PS y estados persisten; Centro Pokemon (tambien
mama y papa) cura y fija el punto de regreso; al quedarse sin Pokemon se vuelve ahi curado y se pierde 10% del dinero. Tienda, Mochila,
Pokedex, pociones en combate, dinero por entrenador. Pendiente: PC/cajas, PP, habilidades, objetos equipados, usar MO en el mapa,
Antidoto en combate, Intercambiar y Luchar. Sin probar en telefonos.

## v0.25 Habilidades

- Datos en DexData.ABILITIES (41) y "abilities"/"female" por especie (tools/gen_dex.py, descripciones propias).
- El equipo guarda "ab" (ranura de habilidad) y "sx" (sexo). Efectos en battle_engine.gd (_has, _on_entry, BREAKABLE).
- Sin efecto hasta que existan objetos equipados: Gula y Viscosidad. Recogida da a veces una Pocion al ganar.

## v0.26 Habilidades ocultas

- "hidden" por especie; ranura 2 de "ab". 5% de los salvajes (HIDDEN_CHANCE). Cacheo y Liviano sin efecto hasta que haya objetos equipados.

## v0.28 Union de v0.26 y v0.27, y MT

- DexData.MACHINES (tm01-tm92, hm01-hm08) y "tm" por especie. ItemData.info arma los objetos; WorldSave.teach. Las MT y MO son ilimitadas.
- En el mapa: MT09 Ruta 203, MT70 y MT01 en Puerta Pirita, MT39 Mina Pirita; MT76 la da Roco.

v0.41: tablas de encuentros de Platino por hora (tools/encuentros.json, lo aplica gen_maps.py), tablas de Surf y de las tres cañas, Caña Buena y Supercaña (todavía sin forma de conseguirlas), especies nuevas (Pachirisu, Murkrow, Misdreavus, Gastly, Togepi, Clefairy, Mr. Mime y sus familias), 10 habilidades y 8 ataques programados. Murkrow y Misdreavus añadidos a mano al Bosque Vetusto de noche. Prado Aromaflor solo tiene árboles de miel, como en Platino. Sin probar en móviles.

v0.42: ocho Balls especiales (Malla en las tiendas de Pirita y Vetusta, el resto en Vetusta), MT03, 24, 27, 46, 78 y 82, entrenadores de Platino por ruta (especies de Platino, niveles de la curva del juego, nombres propios; los extra se quedan) y revanchas: tras la primera medalla, hablar con un entrenador de ruta, una vez al día, +4 niveles (+10 con la segunda). Magnemite, Mantyke, Remoraid y Meditite. La revancha hablando no está probada dentro de una partida. Sin probar en móviles.

v0.43: tras la segunda medalla y el Edificio Galaxia: Bicicleta (Ciclista Ramiro en Vetusta, solo al aire libre), Huevo de Togepi (Cintia; 1200 pasos, la mitad con Cuerpo Llama o Escudo Magma; guardado aparte del equipo), Repartir Exp (Ayudante Vera en Vetusta con 35 vistos), Ruta 207 al norte de Ciudad Pirita (encuentros y entrenadores de Platino) y Vs. Buscador (Vera en la 207). Las revanchas ahora exigen el Vs. Buscador. Gligar. Sin probar en móviles.

v0.44: ficha al atrapar con eleccion PC o equipo (con equipo lleno se elige quien sale); ya no se regalan Balls tras combates salvajes; quitadas las mesitas frente al PC del Centro Pokemon. Pantalla nueva sin probar en moviles.

v0.45: con Seguir activo, dialogos, regalos, objetos del suelo y curacion valen para los dos. Sin probar en moviles.

v0.46: Modo moderador temporal (scripts/moderator.gd). Botón en el inicio, mundo aparte y compañero bot. Para quitarlo: borrar moderator.gd y las líneas marcadas MODERADOR en menu.gd y main.gd. Probado en PC; sin probar en móviles.

v0.47: habilidades fuera de combate (scripts/systems/field_abilities.gd). Sin probar en moviles.
