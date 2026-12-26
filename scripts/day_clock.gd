class_name DayClock
extends RefCounted
## Reloj del juego, en minutos (0..1440). Un dia son 90 minutos reales: cada etapa de 8 horas dura 30.

const DAY := 1440.0
const REAL_SEC_PER_MIN := 90.0 * 60.0 / DAY      # 3,75 s reales por minuto del juego
const START := 360.0                             # los mundos empiezan a las 06:00
const MORNING := 4.0 * 60.0
const AFTERNOON := 12.0 * 60.0
const NIGHT := 20.0 * 60.0
const BLEND := 30.0                              # la luz cambia durante 30 min antes y despues de cada transicion
const TINTS := [Color(1, 1, 1), Color(1.0, 0.86, 0.70), Color(0.45, 0.50, 0.80)]
const NAMES := ["Mañana", "Tarde", "Noche"]


static func advance(minutes: float, real_delta: float) -> float:
	return fposmod(minutes + real_delta / REAL_SEC_PER_MIN, DAY)


## 0 = manana, 1 = tarde, 2 = noche.
static func stage(minutes: float) -> int:
	var m := fposmod(minutes, DAY)
	if m >= MORNING and m < AFTERNOON:
		return 0
	if m >= AFTERNOON and m < NIGHT:
		return 1
	return 2


static func label(minutes: float) -> String:
	var m := int(fposmod(minutes, DAY))
	return "%s %02d:%02d" % [NAMES[stage(minutes)], m / 60, m % 60]


## Color de la luz en exteriores, con paso suave entre etapas.
static func tint(minutes: float) -> Color:
	var m := fposmod(minutes, DAY)
	var starts := [MORNING, AFTERNOON, NIGHT]
	for i in 3:
		var d: float = m - float(starts[i])
		if absf(d) < BLEND:
			return (TINTS[(i + 2) % 3] as Color).lerp(TINTS[i], (d + BLEND) / (2.0 * BLEND))
	return TINTS[stage(m)]
