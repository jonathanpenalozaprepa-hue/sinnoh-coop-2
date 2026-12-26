# Sinnoh Coop — v0.8 (Ruta 201, Lago Veraz y capítulo 1 de la historia)

Aldea de prueba con dos jugadores en el mismo mundo, conexión anfitrión/invitado y movimiento sincronizado, más combate cooperativo 2v2. Es el primer hito de `docs/ARQUITECTURA.md`.

## Estado real

| Función | Estado |
|---|---|
| Evoluciones por amistad y piedra, y duelos individuales o dobles entre jugadores (v0.32) | **Pruebas headless sin fallos; SIN PROBAR en móviles** |
| Televisión Jubileo, lotería, Equipo Galaxia, Golpe Roca en rocas, Repartir Exp, Más PP y Bloc de notas (v0.31) | **Pruebas headless sin fallos; SIN PROBAR en móviles** |
| Intercambio entre jugadores, con objeto equipado y evolución por intercambio (v0.30) | **Probado en PC (headless, compañero simulado); SIN PROBAR en móviles** |
| Mapa de prueba, anfitrión/invitado, movimiento sincronizado, cruceta táctil | **Probado en 2 móviles Android** (por Tailscale) |
| Combate 2v2 cooperativo (motor en el servidor, interfaz táctil) | **Escrito, sin probar en Godot ni en móvil** (H1) |
| Mundo en pixel art de 16 bits (aldea, río con puente, personajes de 4 direcciones) | **Escrito, sin probar en Godot ni en móvil.** La vista previa de `tools/preview_map.py` es un espejo en Python, no una captura del juego |
| Pruebas automáticas del motor (`tests/test_battle.gd`) | Escritas; se ejecutan en la compilación en la nube (no bloquean el APK) |
| Combate 2v2 y mundo pixel art (H1) | **Probado por el usuario en 2 móviles: funciona** |
| Guardado de mundos en el móvil del anfitrión (posiciones, contadores, equipos, identidad) | **Escrito, sin probar en Godot ni en móvil** (H2) |
| Exportar / importar un mundo (código de texto por portapapeles) | **Escrito, sin probar en Godot ni en móvil** (H2) |
| Reconexión al mismo personaje y combate reanudable | **Escrito, sin probar en Godot ni en móvil** (H2) |
| Pruebas automáticas del guardado (`tests/test_save.gd`) | Escritas; se ejecutan en la compilación en la nube (no bloquean el APK) |
| Pueblo Brisa e interiores, NPC y carteles (v0.6) y personajes nuevos, laboratorio y elección chico/chica (v0.7) | **Probado por el usuario en 2 móviles: funciona** |
| Ruta 201, Lago Veraz y capítulo 1 de la historia (v0.8): intro, laboratorio, lago, elección de inicial, combate contra Starly, regreso | **Escrito y probado con Godot 4.3 headless (simulación del servidor con dos jugadores y capturas del render real); SIN PROBAR en móviles** |
| Datos reales de Pokémon (12 iniciales, Starly, Bidoof, 18 tipos con Hada) | **Escritos y probados con Godot headless; sin probar en móviles** |
| Servidor dedicado / Internet sin VPN | **No existe aún** (Hito 3) |

### Qué incluye el combate de H1
- Cada jugador controla **su** criatura (anfitrión = primera, invitado = segunda) contra 2 rivales.
- Se activa al pisar **hierba alta** (10 % por casilla, con 4 casillas de gracia tras un combate) o con el botón **Combate (prueba)**. Desde v0.8 solo cuando los dos jugadores ya tienen Pokémon; los rivales salen de la tabla de encuentros del mapa.
- Desde v0.8: los 18 tipos reales (con Hada) y su tabla de efectividad, ataques físicos y especiales, bajadas de estadística, prioridad, velocidad, golpe crítico, precisión y bonificación por tipo propio (STAB).
- Movimientos de un objetivo, contra todos los rivales y **contra todos los demás** (daña también al aliado).
- Solo el servidor calcula. Los clientes envían su elección y reproducen el **mismo registro de eventos**.
- Si un jugador no elige en 45 s, el servidor elige por él. Si el compañero se desconecta, el combate espera hasta 60 s a que vuelva (H2).
- Desde v0.8 los datos salen de PokéAPI con `tools/gen_dex.py` (`scripts/battle/dex_data.gd`): por ahora solo los 12 iniciales, Starly y Bidoof, con movimientos de nivel 1 a 10. Las **imágenes** usan una forma provisional genérica (la misma para todas las especies, del color de su tipo); para usar tus propios PNG mira `assets/pokemon/LEEME.txt`.

### Interfaz de combate (v2)
Diseño propio, dibujado por código (sin texturas externas): fondo en perspectiva, tarjetas de estado con tipo y etiqueta (TÚ / COMPAÑERO / RIVAL),
barras de PS con color según el porcentaje, **temporizador del turno** visible, botones de movimiento con franja del color del tipo
(muestran potencia, precisión y a quién afectan), selección de objetivo con tarjetas grandes, animaciones de ataque/golpe/debilitado,
números flotantes de daño y pantalla de resultado. Botones de al menos 84 px de alto para uso táctil.

### Guardado, mundos y reconexión (H2, v0.5)
- **Mundos tipo Minecraft.** El anfitrión elige *Mundos (ser anfitrión)* y ve su lista: **Jugar, Exportar, Liberar compañero, Borrar**, más **Nuevo mundo** e **Importar**. Cada mundo es un archivo JSON en `user://worlds/` del móvil del anfitrión (con copia `.bak`; la escritura es atómica: archivo temporal → copia → renombrado).
- **Qué se guarda:** posición y dirección de ambos jugadores, combates/victorias/derrotas (del mundo y de cada jugador), identidad de cada jugador y el equipo de criaturas de cada uno (el primero de cada equipo es el que combate).
- **Cuándo se guarda:** al crear/abrir el mundo, cada 30 s si algo cambió, al terminar un combate, cuando alguien se desconecta, al pasar la app a segundo plano, al salir y con el botón **Guardar** (solo anfitrión).
- **Identidad.** Cada dispositivo genera un identificador aleatorio (`user://identity.cfg`). El invitado se identifica al conectar; el primero en unirse ocupa el hueco 2 y solo él puede volver a entrar a ese mundo. Un tercero es rechazado con un mensaje. El anfitrión puede **liberar** el hueco desde la pantalla de Mundos.
- **Exportar / importar.** El código (`SCW1.…`) se copia al portapapeles; quien lo reciba lo pega en *Importar*. Lleva todo el mundo, **sin identidades**: quien importa pasa a ser el anfitrión (jugador 1) y el primero en unirse será el invitado. Un código cortado o modificado se rechaza (firma SHA-256 y tamaño). **Limitación:** Godot 4.3 no trae selector de archivos nativo ni menú de compartir en Android sin plugins, por eso la exportación es un código de texto y no un archivo.
- **Reconexión.** Si el invitado pierde la conexión, la app reintenta cada 3 s durante ~90 s y le devuelve su personaje y su sitio. Si había combate, **se congela hasta 60 s** esperando al compañero (sin contar derrota) y se reanuda en el mismo turno. Si el que se cae es el **anfitrión**, el combate en curso se pierde (el servidor es su móvil), pero el mundo y las posiciones quedan guardados.
- Ambos móviles deben tener **la misma versión del APK** (las llamadas de red cambiaron).

### Capítulo 1, Ruta 201 y Lago Veraz (v0.8) — SIN PROBAR en móviles
- **Historia por pasos**, guardada en el mundo: 0 intro en casa → 1 ir al laboratorio → 2 ir al Lago Veraz → 3 combate contra los Starly → 4 regreso al laboratorio → 5 llevar el maletín a Pueblo Arena (el camino sigue en obras). La dirige el servidor y **no avanza hasta que están los dos conectados**.
- **Ruta 201** (30x46, al norte del pueblo) y **Lago Veraz** (36x26, por el oeste de la ruta): hierba alta con Starly y Bidoof salvajes (nivel 2 a 4), NPC y carteles. Dos obreros cierran el camino norte hasta la escena del laboratorio (están donde no se pueden rodear).
- **Puerta de espera:** la puerta del laboratorio no se abre hasta que **los dos** están en la entrada ("Esperando a tu compañero…"); entonces el servidor los mete a la vez. En el lago, la escena empieza cuando los dos llegan junto al profesor.
- **Escenas** (datos en `scripts/story/story_scenes.gd`): intro con tus padres, laboratorio con Dante y Dalia, explicación del Lago Veraz, maletín del Prof. Serbal, ataque de Starly, **elección de inicial** (12 opciones, sin repetir entre los dos jugadores; luego cada gemelo elige el que le gana a uno de ustedes), combate doble contra 2 Starly de nivel 2 con iniciales de nivel 5 (no se puede perder: nadie baja de 1 PS) y regreso al laboratorio. Los gemelos y el profesor también pelean contra otros Starly, pero se cuenta en texto.
- **Seguridad de eventos:** controles bloqueados durante las escenas, eventos solo con los dos conectados, pausa si alguien se cae (al volver sigue desde su último punto guardado) y el paso solo se guarda al terminar cada escena.
- **Sin Pokémon no hay combates:** los encuentros en hierba empiezan cuando ambos ya tienen inicial. Los mundos antiguos conservan su mapa, pero su equipo (que era de relleno) queda vacío y la historia empieza en el paso 0.
- **Imágenes de Pokémon:** una forma provisional genérica (la misma para todas las especies, del color de su tipo; no imita ningún diseño oficial). Tus propios PNG (frente y espalda) van en `assets/pokemon/front/` y `assets/pokemon/back/`; los nombres de archivo y tamaños están en `assets/pokemon/LEEME.txt`. Si un PNG falta, se usa la forma provisional.
- Sin experiencia, captura ni evolución todavía; los PS siempre empiezan llenos.
- Pruebas nuevas: `test_dex` (912), `test_story` (819, incluye recorrer los mapas paso a paso), `test_game_sim` (129, servidor real con un compañero simulado: capítulo completo, pausas y reconexión) y `test_battle_view` (11).

### Personajes, laboratorio y elección de aspecto (v0.7) — probado por el usuario en móviles
- **15 diseños de personaje** (no solo colores): protagonistas **chico y chica** (cada uno con colores de anfitrión rojo o de invitado azul), **Profesor Almendra**, **rivales gemelos Dante y Dalia** (siempre juntos, mismo estilo: pelo verde azulado y bufanda naranja), niño, niña, anciano (bastón y bigote), anciana (chal y falda larga), hombre, mujer, asistente de laboratorio y obrero. Se generan con `tools/art_people.py` (peinados, ropa, accesorios y proporciones distintas).
- **Cada jugador elige chico o chica** la primera vez que entra a un mundo (pantalla de selección). Se guarda en el mundo, no se puede cambiar después y el compañero lo ve.
- **Laboratorio nuevo:** por fuera es un edificio de piedra de 6x4 con cúpula, antena y puerta doble; por dentro tiene suelo de baldosas, pizarras, tubos de cultivo, bancos con matraces, microscopios, estantes con frascos y máquinas.
- **Camas dobles** (2x2 casillas).
- **Textos con Ñ y tildes** en diálogos y en la interfaz.
- Pruebas nuevas: cada hoja de personaje tiene una silueta distinta; elección de aspecto en la simulación del servidor.

### Pueblo Brisa e interiores (v0.6, H4 parte 1) — probado por el usuario en móviles
- **Pueblo Brisa** (40x26, original) con 4 casas que **se pueden entrar** (casa del anfitrión, casa del invitado, laboratorio del Prof. Almendra y casa de la Abuela Rosa), estanque, hierba alta al sureste y una puerta de la Ruta 1 **cerrada por obras** (la ruta viene en el siguiente paso).
- **Cada jugador tiene su propio mapa:** uno puede estar dentro de una casa y el otro fuera. Las puertas se cruzan caminando sobre ellas; si el compañero ocupa justo la casilla de llegada, se usa una vecina. El mapa de cada jugador se guarda en el mundo (los guardados anteriores abren en el pueblo).
- **Botón A** (o Enter/Espacio en PC): lee el cartel o habla con el personaje que tienes delante. El **servidor decide** y manda el texto; el cuadro de diálogo avanza tocando la pantalla. Los textos admiten `{jugador}`, `{companero}`, `{anfitrion}` e `{invitado}`.
- **NPC** (bloquean el paso, se giran hacia ti) y **carteles** definidos en el propio mapa.
- **Mapas en formato Tiled:** `maps/*.json` (abribles en Tiled 1.10+; capa `terreno` con la `leyenda` y capa `objetos` con puertas, NPC, carteles e inicios). El juego los lee tal cual. Detalles en `tools/gen_maps.py`. **No se ha abierto ningún mapa en Tiled todavía** (no hay Tiled en mi entorno): el formato sigue la especificación pero no está verificado con el programa.
- Una comprobación nueva en CI detiene la compilación del APK si algún script no compila.

### Mundo en pixel art (v0.4)
Estética de RPG clásico de 16 bits (inspirada en el género, con **arte 100 % original**: ningún sprite ni diseño copiado de otros juegos).
- **Mapa** de 32x20 casillas: aldea con dos casas, caminos de tierra, río con orillas de arena y puente, tres manchas de hierba alta, árboles, arbustos, vallas, flores, un cartel y un borde de bosque.
- **Casillas de 16x16 texels** dibujadas al doble de tamaño (32 px de mundo). La cámara usa zoom 2 y se ajusta a la rejilla de texels, así que se ve nítido sin tembleques.
- **Autotiling de 47 piezas**: las orillas, los bordes del camino, del bosque y de la hierba alta se eligen solos según los vecinos. Los mapas ahora son archivos de Tiled (ver «Pueblo Brisa e interiores»).
- **Capas**: suelo → agua animada → decorado → hierba alta animada → jugadores → copas de los árboles (los jugadores pasan por detrás de ellas). En hierba alta las hojas tapan los pies.
- **Personajes** de 16x24 texels con 4 direcciones y ciclo de paso: gorra roja para el anfitrión, gorra azul para el invitado. Mariposas decorativas (solo locales).
- **HUD** con ventanas azul marino y marco ámbar (9 porciones), cruceta táctil a juego y una viñeta suave.
- Si el atlas no se puede cargar, el mapa y los jugadores usan un dibujo de respaldo con rectángulos de colores (el juego no se rompe).

Todo el arte se **genera con código** (Python, sin instalar nada):

```
python3 tools/gen_art.py       # regenera assets/*.png y scripts/world/tile_art.gd
python3 tools/gen_maps.py      # valida y escribe los mapas de Tiled en maps/ (¡sobrescribe ediciones hechas en Tiled!)
```
Prueba automática: `godot --headless --path . -s tests/test_world_art.gd` (se ejecuta en la compilación en la nube).

### Corrección del bloqueo del primer turno
La vista de combate empezaba con la bandera `_busy` en verdadero, por lo que en el turno 1 no contaba el temporizador y los botones ignoraban el toque.
Corregido, con prueba de regresión en `tests/test_battle_view.gd`.

### Límites conocidos de H1 (deliberados)
- Sin objetos, cambio de criatura, estados alterados, habilidades, experiencia ni recompensas.
- La IA rival es básica (mayor daño esperado, 20 % al azar).
- El resultado del combate no se guarda; no hay captura.
- Si un jugador se une con un combate en curso, no lo ve.

## Probar la lógica (opcional, con Godot instalado)

```
godot --headless --path . --import                              # una vez: registra las clases
godot --headless --path . -s tests/test_battle.gd
godot --headless --path . -s tests/test_dex.gd
godot --headless --path . -s tests/test_story.gd
godot --headless --path . -s tests/test_save.gd
godot --headless --path . -s tests/test_world_art.gd
godot --headless --path . res://tests/test_game_sim.tscn        # como escena: necesita los autoloads
godot --headless --path . res://tests/test_battle_view.tscn     # como escena: necesita los autoloads
```
Imprime los fallos y termina con código 0 si todo pasa.

## Requisitos

- Godot **4.3 o superior**, versión estándar (no .NET): https://godotengine.org/download
- Para Android: plantillas de exportación, JDK 17 y Android SDK (ver abajo).

## 1. Probar en el PC (2 instancias)

1. Abre Godot → **Importar** → selecciona `project.godot`.
2. Menú **Depurar → Personalizar ejecución de instancias…** → activa **Habilitar varias instancias** → **2**.
3. Pulsa **F5**. Se abren dos ventanas.
4. Ventana 1: **Crear partida (anfitrión)**.
5. Ventana 2: escribe `127.0.0.1` → **Unirme**.
6. Mueve cada personaje con las flechas del teclado (o arrastrando el ratón sobre la cruceta de la esquina inferior izquierda). Cada ventana debe mostrar a los dos jugadores moviéndose.

Qué comprobar:
- El anfitrión lleva **gorra roja** y el invitado **gorra azul**; tu propio personaje lleva una flecha dorada y su nombre encima.
- Los jugadores no pueden atravesarse ni pisar la misma casilla, ni cruzar casas, árboles, vallas, arbustos o el río (sí el puente).
- Al caminar se anima el paso; en la hierba alta las hojas tapan los pies; al pasar por detrás de un árbol, su copa te tapa.
- Al pulsar **Salir** en el invitado, el anfitrión pasa a "esperando compañero…".

## 2. Probar con dos móviles Android (misma Wi-Fi)

1. Exporta el APK (siguiente sección) e instálalo en ambos móviles.
2. Conecta los dos a la **misma red Wi-Fi**.
3. Móvil A: **Crear partida (anfitrión)**. En pantalla verás su IP (p. ej. `192.168.1.20`).
4. Móvil B: escribe esa IP → **Unirme**.
5. Muévete con la cruceta de cada móvil.

Si no conecta: algunas Wi-Fi (invitados, hoteles, universidades) aíslan los dispositivos entre sí; prueba con un punto de acceso desde un tercer móvil. El puerto es **UDP 7777**.

## 3. Obtener el APK sin instalar nada (GitHub Actions)

El repositorio incluye `export_presets.cfg` y `.github/workflows/build-apk.yml`. GitHub compila el APK en la nube:

1. Crea una cuenta en https://github.com y un repositorio nuevo (puede ser privado).
2. Sube **todo el contenido** de esta carpeta (incluida la carpeta oculta `.github`) con *Add file -> Upload files*.
3. Pestana **Actions** -> el flujo "Compilar APK de Android" se ejecuta solo (o pulsa *Run workflow*). Tarda unos 5-10 min.
4. Al terminar, descarga `sinnoh-coop-debug.apk` desde **Releases** (columna derecha del repositorio) o desde *Artifacts* dentro de la ejecucion.
5. Pasalo al movil, permite "instalar apps desconocidas" e instala.

Si falla, abre la ejecucion en Actions, copia las ultimas lineas del paso en rojo y se corrige.

(La exportacion manual desde el editor de Godot sigue siendo posible, pero requiere JDK 17, Android SDK y plantillas.)

## Estructura

```
project.godot
scenes/main.tscn          Escena raíz (solo carga main.gd)
scripts/net.gd            Autoload "Net": crear / unirse / salir (ENet)
scripts/game.gd           Autoload "Game": simulación del servidor + todas las RPC
scripts/map_data.gd       Registro de mapas (carga maps/*.json de Tiled)
scripts/maps/map_def.gd   Un mapa cargado: casillas, puertas, carteles, NPC
scripts/dialog_box.gd     Cuadro de diálogo
maps/                     Mapas en formato Tiled (.json) + leyenda.png
scripts/main.gd           Alterna menú y mundo
scripts/menu.gd           Menú anfitrión / invitado
scripts/world.gd          Vista, cámara, capas, HUD, lectura de entrada
scripts/map_view.gd       Dibujo del mapa por capas con autotiling
scripts/player_view.gd    Sprite de un jugador (4 direcciones, paso, sombra, nombre)
scripts/touch_controls.gd Cruceta táctil
scripts/world/            map_layer.gd, tile_art.gd (generado), pixel_ui.gd, butterflies.gd
scripts/battle/           Combate 2v2 (motor, datos reales generados, interfaz, imágenes de Pokémon)
scripts/story/            Historia: guion como datos, director de escenas, selector de iniciales
assets/                   PNG generados (terreno, 15 personajes, interfaz) + assets/pokemon/ (tus sprites, ver LEEME.txt)
tools/                    Generadores en Python (arte: pixlib, art_*, gen_art; mapas: gen_maps; datos: gen_dex)
tests/                    Pruebas automáticas (motor, datos, historia, guardado, arte y mapas, servidor, pantalla de combate)
docs/ARQUITECTURA.md      Decisiones técnicas, riesgos y plan por hitos
```

## Cómo funciona la sincronización (resumen)

- El cliente envía solo su **dirección deseada** (`_s_input`), y únicamente cuando cambia.
- El servidor (el anfitrión) mueve casillas, valida colisiones y rechaza entradas inválidas.
- El servidor emite **instantáneas** a 20 Hz (`_c_snapshot`) y la **lista de jugadores** (`_c_roster`) cuando cambia.
- El cliente interpola hacia lo que dice el servidor. No hay predicción todavía, así que por Wi-Fi hay un retardo igual a la latencia de ida y vuelta.

## Próximo hito

Probar la v0.8 en los dos móviles (lista en `docs/NOTAS-PROYECTO.md`, sección 8). Después: el camino a Pueblo Arena (hoy cerrado por obras al norte de la Ruta 201), los combates contra Dante y Dalia, experiencia y captura básicas, y más datos de Pokémon. El servidor dedicado sin Tailscale (H3) sigue pendiente.
