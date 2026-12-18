# Sinnoh Coop — Prototipo H1 (combate 2v2 y mundo pixel art)

Aldea de prueba con dos jugadores en el mismo mundo, conexión anfitrión/invitado y movimiento sincronizado, más combate cooperativo 2v2. Es el primer hito de `docs/ARQUITECTURA.md`.

## Estado real

| Función | Estado |
|---|---|
| Mapa de prueba, anfitrión/invitado, movimiento sincronizado, cruceta táctil | **Probado en 2 móviles Android** (por Tailscale) |
| Combate 2v2 cooperativo (motor en el servidor, interfaz táctil) | **Escrito, sin probar en Godot ni en móvil** (H1) |
| Mundo en pixel art de 16 bits (aldea, río con puente, personajes de 4 direcciones) | **Escrito, sin probar en Godot ni en móvil.** La vista previa de `tools/preview_map.py` es un espejo en Python, no una captura del juego |
| Pruebas automáticas del motor (`tests/test_battle.gd`) | Escritas; se ejecutan en la compilación en la nube (no bloquean el APK) |
| Guardado persistente | **No existe aún** (Hito 2) |
| Reconexión con identidad | **No existe aún** (Hito 2) |
| Servidor dedicado / Internet sin VPN | **No existe aún** (Hito 3) |

### Qué incluye el combate de H1
- Cada jugador controla **su** criatura (anfitrión = primera, invitado = segunda) contra 2 rivales.
- Se activa al pisar **hierba alta** (10 % por casilla, con 4 casillas de gracia tras un combate) o con el botón **Combate (prueba)**.
- Tipos (Llama, Marea, Brote, Común), prioridad, velocidad, golpe crítico, precisión, bonificación por tipo propio (STAB).
- Movimientos de un objetivo, contra todos los rivales y **contra todos los demás** (daña también al aliado).
- Solo el servidor calcula. Los clientes envían su elección y reproducen el **mismo registro de eventos**.
- Si un jugador no elige en 45 s, el servidor elige por él. Si el compañero se desconecta, el combate se cancela.
- Las criaturas, tipos y movimientos son **datos originales de relleno** (`scripts/battle/battle_data.gd`), pensados para sustituirse.

### Interfaz de combate (v2)
Diseño propio, dibujado por código (sin texturas externas): fondo en perspectiva, tarjetas de estado con tipo y etiqueta (TÚ / COMPAÑERO / RIVAL),
barras de PS con color según el porcentaje, **temporizador del turno** visible, botones de movimiento con franja del color del tipo
(muestran potencia, precisión y a quién afectan), selección de objetivo con tarjetas grandes, animaciones de ataque/golpe/debilitado,
números flotantes de daño y pantalla de resultado. Botones de al menos 84 px de alto para uso táctil.

### Mundo en pixel art (v0.4)
Estética de RPG clásico de 16 bits (inspirada en el género, con **arte 100 % original**: ningún sprite ni diseño copiado de otros juegos).
- **Mapa** de 32x20 casillas: aldea con dos casas, caminos de tierra, río con orillas de arena y puente, tres manchas de hierba alta, árboles, arbustos, vallas, flores, un cartel y un borde de bosque.
- **Casillas de 16x16 texels** dibujadas al doble de tamaño (32 px de mundo). La cámara usa zoom 2 y se ajusta a la rejilla de texels, así que se ve nítido sin tembleques.
- **Autotiling de 47 piezas**: las orillas, los bordes del camino, del bosque y de la hierba alta se eligen solos según los vecinos. Para cambiar el mapa basta con editar `tools/gen_map.py` (o `MapData.ROWS`).
- **Capas**: suelo → agua animada → decorado → hierba alta animada → jugadores → copas de los árboles (los jugadores pasan por detrás de ellas). En hierba alta las hojas tapan los pies.
- **Personajes** de 16x24 texels con 4 direcciones y ciclo de paso: gorra roja para el anfitrión, gorra azul para el invitado. Mariposas decorativas (solo locales).
- **HUD** con ventanas azul marino y marco ámbar (9 porciones), cruceta táctil a juego y una viñeta suave.
- Si el atlas no se puede cargar, el mapa y los jugadores usan un dibujo de respaldo con rectángulos de colores (el juego no se rompe).

Todo el arte se **genera con código** (Python, sin instalar nada):

```
python3 tools/gen_art.py       # regenera assets/*.png y scripts/world/tile_art.gd
python3 tools/gen_map.py       # valida el mapa y reescribe scripts/map_data.gd
python3 tools/preview_map.py   # vista previa en PNG (build_preview/), sin abrir Godot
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

## Probar la lógica del motor (opcional, con Godot instalado)

```
godot --headless --path . -s tests/test_battle.gd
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
scripts/map_data.gd       Mapa de la aldea y colisiones (generado por tools/gen_map.py)
scripts/main.gd           Alterna menú y mundo
scripts/menu.gd           Menú anfitrión / invitado
scripts/world.gd          Vista, cámara, capas, HUD, lectura de entrada
scripts/map_view.gd       Dibujo del mapa por capas con autotiling
scripts/player_view.gd    Sprite de un jugador (4 direcciones, paso, sombra, nombre)
scripts/touch_controls.gd Cruceta táctil
scripts/world/            map_layer.gd, tile_art.gd (generado), pixel_ui.gd, butterflies.gd
scripts/battle/           Combate 2v2 (motor, datos, interfaz)
assets/                   world_tiles.png, char_host.png, char_guest.png, ui_window.png, vignette.png (generados)
tools/                    Generador del arte y del mapa en Python (pixlib, art_*, gen_*, preview_map)
tests/                    Pruebas automáticas (motor, pantalla de combate, arte y mapa)
docs/ARQUITECTURA.md      Decisiones técnicas, riesgos y plan por hitos
```

## Cómo funciona la sincronización (resumen)

- El cliente envía solo su **dirección deseada** (`_s_input`), y únicamente cuando cambia.
- El servidor (el anfitrión) mueve casillas, valida colisiones y rechaza entradas inválidas.
- El servidor emite **instantáneas** a 20 Hz (`_c_snapshot`) y la **lista de jugadores** (`_c_roster`) cuando cambia.
- El cliente interpola hacia lo que dice el servidor. No hay predicción todavía, así que por Wi-Fi hay un retardo igual a la latencia de ida y vuelta.

## Próximo hito

H1: combate cooperativo 2v2 mínimo, resuelto por el servidor, disparado al caminar por la hierba alta (`,`). No se empieza hasta que H0 funcione en dos móviles reales.
