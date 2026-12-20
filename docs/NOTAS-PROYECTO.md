# NOTAS DEL PROYECTO: Sinnoh Coop
Fangame de Pokémon ambientado en Sinnoh, solo Android, con cooperativo online real para 2 jugadores.
Versión de estas notas: **19 dic 2026 · estado: H2 PROBADO; v0.6 (Pueblo Brisa) probado por el usuario sin errores; v0.7 (personajes nuevos, laboratorio, elección chico/chica) escrito y verificado con Godot, pendiente de probar en móviles.**

> **Para el chat nuevo:** lee este archivo completo. Si el usuario adjunta `sinnoh-coop-H2-guardado.zip`, ese ZIP es el proyecto actual (acumulativo, trae todo). Antes de programar, confirma con el usuario cuál es el siguiente paso (sección 9). No empieces de cero ni rehagas lo que ya funciona.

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
- **Arte y contenido original.** No copiar sprites, diseños, música ni mapas de juegos oficiales. Las criaturas actuales son **de relleno y originales**. Los *datos* de juego (estadísticas, tipos, movimientos) se cargarán más adelante desde una base de datos propia.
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
  - Las pruebas corren con `continue-on-error: true` (no bloquean el APK): `test_battle.gd`, `test_battle_view.gd`, `test_world_art.gd`, `test_save.gd`.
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
scripts/
  net.gd         sesión ENet; reintentos de reconexión (30 x 3 s)
  game.gd        estado del mundo, RPC, combate en servidor, identidad, guardado, pausa/reanudación
  main.gd        alterna Menu <-> World según la sesión
  menu.gd        menú principal + pantalla de Mundos (nuevo/jugar/exportar/importar/liberar/borrar)
  world.gd       vista del mundo, HUD (estado, Salir, Combate de prueba, Equipo, Guardar, aviso de reconexión)
  map_data.gd    registro de mapas; maps/*.json = mapas de Tiled (generados por tools/gen_maps.py); scripts/maps/map_def.gd; dialog_box.gd
  map_view.gd, player_view.gd, touch_controls.gd
  world/         map_layer, pixel_ui, butterflies, tile_art (GENERADO por tools/gen_art.py)
  battle/        battle_data (criaturas/movimientos de relleno), battle_engine (servidor), battle_view
                 (+ battle_ui, hp_bar, status_card, creature_sprite, battle_backdrop)
  save/          world_save (datos, validación, huecos, exportar/importar), save_store (disco), player_identity
tests/           test_battle, test_battle_view, test_world_art, test_save
                 (godot --headless --path . -s tests/<archivo>.gd)
tools/           generadores de arte en Python (pixlib, art_*, gen_art, gen_maps)
assets/          PNG generados (world_tiles, char_host, char_guest, ui_window, vignette)
```
**No editar a mano** `scripts/world/tile_art.gd` ni los PNG (se regeneran con `python3 tools/gen_art.py`). Los mapas `maps/*.json` salen de `python3 tools/gen_maps.py`; si el usuario los edita en Tiled, NO volver a ejecutar el script (sobrescribe).

## 6. Cómo funciona lo ya hecho (lo mínimo para no romperlo)
- **Movimiento:** el servidor simula casillas (0,20 s por paso), valida y envía instantáneas a 20 Hz; el cliente solo pinta. Sin predicción local todavía (se nota algo "pegajoso" con latencia; previsto en H3).
- **Mapas (v0.6):** Pueblo Brisa (40×26) + 4 interiores, formato Tiled; `MapData.get_map(id)` devuelve un `MapDef` (`tile_at`, `is_walkable`, `doors`, `signs`, `npcs`, `spawns`). Cada jugador en su propio mapa; botón A con diálogos del servidor. Pixel art de 16 bits original (autotile de 47 piezas).
- **Combate 2v2 (probado, funciona):** `BattleEngine` corre solo en el servidor. Combatientes 0 y 1 = jugadores (hueco 0 anfitrión, hueco 1 invitado); 2 y 3 = rivales. Se dispara al pisar hierba alta (10 % por casilla, 4 casillas de gracia) o con el botón de prueba. Turno de 45 s; si alguien no elige, elige el servidor. Todos los clientes reproducen el **mismo registro de eventos**. Criaturas actuales: brasin, gotan, folin, roncho (originales de relleno).
- **Guardado (H2, sin probar):** mundos JSON en `user://worlds/<id>.json` en el móvil del anfitrión, escritura atómica + `.bak`. Se guardan posiciones, contadores (mundo y por jugador), identidad de cada jugador y equipos (la primera criatura de cada equipo es la que combate). Guarda al abrir, cada 30 s si hubo cambios, al acabar un combate, al desconectarse alguien, al pasar a segundo plano, al salir y con el botón Guardar.
- **Identidad:** cada dispositivo tiene un ID aleatorio (`user://identity.cfg`). El invitado envía `_s_hello`; el primero en unirse ocupa el hueco 1; otro jugador es rechazado; el anfitrión puede "Liberar compañero" desde Mundos. `Net.MAX_CLIENTS = 2` para permitir reconectar mientras la conexión vieja no se detecta como caída.
- **Exportar/importar:** código de texto `SCW1.<bytes>.<sha8>.<base64 deflate>` por portapapeles (Godot 4.3 no tiene selector de archivos ni compartir en Android sin plugins). Al importar se borran las identidades: quien importa es anfitrión.
- **Reconexión:** el invitado reintenta ~90 s; el combate se congela hasta 60 s (`_battle_paused`) y se reanuda en el mismo turno con el estado del servidor. Si cae el **anfitrión**, el combate en curso se pierde (vive en su memoria).

## 7. Trampas de GDScript/Godot ya encontradas (evítalas)
- No usar `:=` con valores `Variant` (p. ej. un elemento de un `const` array sin tipo): declarar el tipo (`var x: Vector2i = ...`).
- No llamar a variables locales `tr`, `owner`, `size` si pueden chocar con miembros; renombrar.
- No asignar `arr[i].x = ...` en arrays empaquetados: leer–modificar–escribir.
- Usar `load()` directo en vez de `ResourceLoader.exists`.
- En modo `--headless`, los `class_name` solo existen tras `--import`; en las pruebas usar `preload` donde convenga.
- Indentación **solo con tabuladores**. El comprobador propio revisa tabuladores, delimitadores balanceados, variables duplicadas por función y miembros inexistentes entre clases.
- Antes de editar un archivo en varios sitios, leerlo (las suposiciones de indentación ya fallaron una vez).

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
| 6 | Empezar a construir Sinnoh | **En curso:** Pueblo Brisa + interiores (v0.6, sin probar en móviles); falta Ruta 1 |

### Hitos técnicos (`docs/ARQUITECTURA.md`, sección 8)
- **H0** mapa + conexión + movimiento: ✅ probado.
- **H1** combate 2v2 con interfaz táctil, encuentro en hierba: ✅ probado.
- **H2** guardado, identidad, exportar/importar, reconexión, combate reanudable: ✅ guardado probado (reconexión en modo avión no confirmada).
- **H4a** Pueblo Brisa + 4 interiores, NPC, carteles: 🟡 escrito y probado en Godot headless, sin probar en móviles.
- **H3** servidor dedicado (VPS), códigos de sala, predicción de movimiento, sin Tailscale: ⬜.
- **H4** primer fragmento de Sinnoh (Pueblo Arena, ruta, primera ciudad) con mapas importados de Tiled: ⬜.
- **H5** base de datos de Pokémon gens 1–3 generada por script + estadísticas/IV/EV/naturalezas: ⬜.
- **H6+** fases 5–11 (ver sección 9): ⬜.

### Pruebas pendientes del H2 (lo primero que debe hacerse)
1. Crear un mundo nuevo, jugarlo; ver nombre y contadores en el HUD.
2. El primo se une; caminar; salir y reabrir: deben aparecer donde se quedaron.
3. Hacer un combate; los contadores suben; "Guardar" muestra el aviso.
4. En combate, modo avión ~10 s en el móvil del invitado y quitarlo: debe volver y seguir en el mismo turno.
5. Exportar el mundo, pegarlo en Importar: aparece como mundo nuevo y se puede jugar.
6. Probar el rechazo de un tercero y "Liberar compañero".
Si algo falla: pedir captura del paso "Prueba del guardado y exportación de mundos" de la compilación y del error en el móvil.

### Problemas conocidos / sin resolver
- Una desconexión espontánea durante los primeros combates sin causa encontrada (mitigada con timeouts largos y pantalla siempre encendida; H2 añade reconexión).
- No está confirmado cuál de los dos ajustes de `project.godot` arregló la exportación.
- Equipos fijos: aún no hay captura, experiencia ni evolución.
- La interfaz de combate está dibujada por código y su estilo no coincide del todo con el mundo en pixel art (se ofreció armonizarla; el usuario no lo ha pedido aún).
- Fuente de texto por defecto; sin música ni sonido.

## 9. Todo lo que falta para terminar el juego (hoja de ruta)

### Siguiente paso recomendado
1. **Probar H2 en los móviles** (lista anterior) y corregir lo que falle.
2. **Paso 6 del usuario: empezar a construir Sinnoh** = H4 (primer fragmento) apoyado en H5 (datos). Antes de empezar, **preguntar** al usuario con AskUserQuestion el alcance del primer fragmento (qué pueblo/ruta, herramienta de mapas, cómo cargar los datos).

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
