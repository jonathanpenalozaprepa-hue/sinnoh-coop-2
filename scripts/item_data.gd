class_name ItemData
extends RefCounted
## Objetos (las MT/MO salen de DexData.MACHINES). "ball" se guarda aparte (slot "balls"); el resto en "bag".
## price: precio en la tienda. sell: lo que pagan al venderlo. heal / heal_frac / cure / revive: medicinas.
## boost / focus: solo en combate. ball: multiplicador de captura. repel: pasos. power_type: tipo que potencia.
## resist: tipo que reduce a la mitad (una vez). fling: potencia al lanzarlo.

const ITEMS := {
	"ball": {"name": "Poké Ball", "price": 200, "sell": 100, "ball": 1.0, "desc": "Atrapa Pokémon salvajes."},
	"great_ball": {"name": "Super Ball", "price": 600, "sell": 300, "ball": 1.5, "desc": "Atrapa mejor que la Poké Ball."},
	"heal_ball": {"name": "Sana Ball", "price": 300, "sell": 150, "ball": 1.0, "desc": "El Pokémon atrapado queda curado."},
	"dusk_ball": {"name": "Ocaso Ball", "price": 1000, "sell": 500, "ball": 1.0, "desc": "Atrapa mucho mejor de noche o en cuevas."},
	"potion": {"name": "Poción", "price": 300, "sell": 150, "heal": 20, "desc": "Recupera 20 PS."},
	"super_potion": {"name": "Superpoción", "price": 700, "sell": 350, "heal": 50, "desc": "Recupera 50 PS."},
	"antidote": {"name": "Antídoto", "price": 100, "sell": 50, "cure": ["psn", "tox"], "desc": "Cura el veneno."},
	"paralyze_heal": {"name": "Antiparalizador", "price": 200, "sell": 100, "cure": ["par"], "desc": "Cura la parálisis."},
	"awakening": {"name": "Despertar", "price": 250, "sell": 125, "cure": ["slp"], "desc": "Despierta a un Pokémon."},
	"burn_heal": {"name": "Antiquemar", "price": 250, "sell": 125, "cure": ["brn"], "desc": "Cura quemaduras."},
	"ice_heal": {"name": "Antihielo", "price": 250, "sell": 125, "cure": ["frz"], "desc": "Descongela."},
	"revive": {"name": "Revivir", "price": 1500, "sell": 750, "revive": true, "desc": "Reanima con la mitad de PS."},
	"x_attack": {"name": "Ataque X", "price": 500, "sell": 250, "boost": "atk", "desc": "Sube el Ataque en combate."},
	"x_defense": {"name": "Defensa X", "price": 550, "sell": 275, "boost": "def", "desc": "Sube la Defensa en combate."},
	"dire_hit": {"name": "Directo", "price": 650, "sell": 325, "focus": true, "desc": "Más golpes críticos en combate."},
	"repel": {"name": "Repelente", "price": 350, "sell": 175, "repel": 100, "desc": "Aleja Pokémon débiles 100 pasos."},
	"super_repel": {"name": "Superrepelente", "price": 500, "sell": 250, "repel": 200, "desc": "Aleja Pokémon débiles 200 pasos."},
	"escape_rope": {"name": "Cuerda Huida", "price": 550, "sell": 275, "escape": true, "desc": "Saca de una cueva."},
	"stardust": {"name": "Polvoestelar", "sell": 1000, "desc": "Se vende bien."},
	"pearl": {"name": "Perla", "sell": 700, "desc": "Se vende bien."},
	"tiny_mushroom": {"name": "Miniseta", "sell": 250, "desc": "Se vende."},
	"heart_scale": {"name": "Escama Corazón", "sell": 50, "desc": "Alguien la querrá más adelante."},
	"yellow_shard": {"name": "Parte Amarilla", "sell": 100, "desc": "Alguien la querrá más adelante."},
	"oran_berry": {"name": "Baya Aranja", "sell": 10, "heal": 10, "berry": "poison", "desc": "Recupera 10 PS. Equipada, se usa sola."},
	"sitrus_berry": {"name": "Baya Zidra", "sell": 10, "heal_frac": 4, "berry": "psychic", "desc": "Recupera un cuarto de los PS."},
	"pecha_berry": {"name": "Baya Meloc", "sell": 10, "cure": ["psn", "tox"], "berry": "electric", "desc": "Cura el veneno."},
	"chilan_berry": {"name": "Baya Chilan", "sell": 10, "resist": "normal", "berry": "normal", "desc": "Reduce un golpe Normal."},
	"payapa_berry": {"name": "Baya Payapa", "sell": 10, "resist": "psychic", "berry": "psychic", "desc": "Reduce un golpe Psíquico muy eficaz."},
	"shuca_berry": {"name": "Baya Acardo", "sell": 10, "resist": "ground", "berry": "ground", "desc": "Reduce un golpe Tierra muy eficaz."},
	"yache_berry": {"name": "Baya Rimoya", "sell": 10, "resist": "ice", "berry": "ice", "desc": "Reduce un golpe Hielo muy eficaz."},
	"charti_berry": {"name": "Baya Alcho", "sell": 10, "resist": "rock", "berry": "rock", "desc": "Reduce un golpe Roca muy eficaz."},
	"wacan_berry": {"name": "Baya Gualot", "sell": 10, "resist": "electric", "berry": "electric", "desc": "Reduce un golpe Eléctrico muy eficaz."},
	"quick_claw": {"name": "Garra Rápida", "sell": 100, "fling": 80, "desc": "A veces permite atacar primero."},
	"twisted_spoon": {"name": "Cuchara Torcida", "sell": 50, "power_type": "psychic", "desc": "Potencia ataques Psíquicos."},
	"hard_stone": {"name": "Piedra Dura", "sell": 50, "power_type": "rock", "fling": 100, "desc": "Potencia ataques Roca."},
	"sharp_beak": {"name": "Pico Afilado", "sell": 50, "power_type": "flying", "fling": 50, "desc": "Potencia ataques Volador."},
	"metal_coat": {"name": "Revestimiento Metálico", "sell": 50, "power_type": "steel", "desc": "Potencia ataques Acero."},
	"poison_barb": {"name": "Flecha Venenosa", "sell": 50, "power_type": "poison", "fling": 70, "desc": "Potencia ataques Veneno."},
	"silver_powder": {"name": "Polvo Plata", "sell": 50, "power_type": "bug", "fling": 10, "desc": "Potencia ataques Bicho."},
	"miracle_seed": {"name": "Semilla Milagro", "sell": 50, "power_type": "grass", "desc": "Potencia ataques Planta."},
	"everstone": {"name": "Piedra Eterna", "sell": 100, "desc": "Quien la lleva no evoluciona."},
	"kings_rock": {"name": "Roca del Rey", "sell": 50, "desc": "A veces hace retroceder al rival."},
	"metronome": {"name": "Metrónomo", "sell": 100, "desc": "Repetir un ataque lo hace más fuerte."},
	"shed_shell": {"name": "Muda Concha", "sell": 50, "desc": "Permite cambiar aunque estés atrapado."},
	"moon_stone": {"name": "Piedra Lunar", "price": 2100, "sell": 1050, "stone": true, "desc": "Evoluciona a ciertos Pokémon."},
	"shiny_stone": {"name": "Piedra Día", "price": 2100, "sell": 1050, "stone": true, "desc": "Evoluciona a ciertos Pokémon."},
	# Premios de la loteria de la Television Jubileo.
	"ultra_ball": {"name": "Ultra Ball", "sell": 600, "ball": 2.0, "desc": "Atrapa mucho mejor que la Super Ball."},
	"master_ball": {"name": "Master Ball", "ball": 255.0, "desc": "Atrapa sin fallar."},
	"pp_up": {"name": "Más PP", "sell": 4900, "ppup": true, "desc": "Sube los PP máximos de un ataque."},
	"exp_share": {"name": "Repartir Exp", "sell": 1500, "share": true, "desc": "Quien lo lleva gana experiencia sin combatir."},
	"max_revive": {"name": "Revivir Máximo", "sell": 2000, "revive": true, "full": true, "desc": "Reanima con todos los PS."},
}
const SHOP := ["ball", "potion", "super_potion", "antidote", "paralyze_heal", "awakening", "burn_heal", "ice_heal",
	"revive", "escape_rope", "repel"]
const KEY_ITEMS := {"maletin": "Maletín", "pokedex": "Pokédex", "diario": "Diario", "paquete": "Paquete",
	"mapa": "Mapa", "poketch": "Pokétch", "golpe_roca": "MO Golpe Roca", "old_rod": "Caña Vieja",
	"estuche": "Estuche de accesorios", "memo": "Bloc de notas (Pokétch)"}
const START_MONEY := 3000
## Objetos que pueden llevar los salvajes: especie -> [[objeto, probabilidad %]] (PokeAPI, Platino).
const WILD := {
	"rattata": [["chilan_berry", 5]], "raticate": [["chilan_berry", 5]], "fearow": [["sharp_beak", 5]],
	"sandshrew": [["quick_claw", 5]], "sandslash": [["quick_claw", 5]], "mankey": [["payapa_berry", 5]],
	"primeape": [["payapa_berry", 5]], "abra": [["twisted_spoon", 5]], "kadabra": [["twisted_spoon", 5]],
	"geodude": [["everstone", 5]], "graveler": [["everstone", 5]], "ponyta": [["shuca_berry", 5]],
	"rapidash": [["shuca_berry", 5]], "sentret": [["oran_berry", 5]], "furret": [["oran_berry", 50], ["sitrus_berry", 5]],
	"steelix": [["metal_coat", 5]], "poochyena": [["pecha_berry", 5]], "mightyena": [["pecha_berry", 5]],
	"zigzagoon": [["oran_berry", 5]], "linoone": [["oran_berry", 50], ["sitrus_berry", 5]], "beautifly": [["shed_shell", 5]],
	"dustox": [["shed_shell", 5]], "taillow": [["charti_berry", 5]], "swellow": [["charti_berry", 5]],
	"hariyama": [["kings_rock", 5]], "nosepass": [["hard_stone", 5]], "aron": [["hard_stone", 5]],
	"lairon": [["hard_stone", 5]], "roselia": [["poison_barb", 5]], "starly": [["yache_berry", 5]],
	"staravia": [["yache_berry", 5]], "bibarel": [["oran_berry", 50], ["sitrus_berry", 5]],
	"kricketot": [["metronome", 5]], "kricketune": [["metronome", 5]], "budew": [["poison_barb", 5]],
	"wormadam": [["silver_powder", 5]], "mothim": [["silver_powder", 5]], "buizel": [["wacan_berry", 5]],
	"floatzel": [["wacan_berry", 5]], "cherubi": [["miracle_seed", 5]], "cherrim": [["miracle_seed", 5]],
}


static func item_name(id: String) -> String:
	return str(info(id).get("name", id))


## MT y MO no estan en ITEMS: se arman a partir de DexData.MACHINES.
static func info(id: String) -> Dictionary:
	if DexData.MACHINES.has(id):
		var move := str(DexData.MACHINES[id])
		var hm := id.begins_with("hm")
		var label := "%s%s %s" % ["MO" if hm else "MT", id.substr(2), str(DexData.MOVES[move]["name"])]
		return {"name": label, "tm": move, "reusable": true, "desc": "Enseña %s." % str(DexData.MOVES[move]["name"])}
	return ITEMS.get(id, {})


static func exists(id: String) -> bool:
	return ITEMS.has(id) or DexData.MACHINES.has(id)


## Sirve como medicina sobre un Pokemon.
static func is_medicine(id: String) -> bool:
	var d := info(id)
	return d.has("heal") or d.has("heal_frac") or d.has("cure") or d.has("revive") or d.has("stone")


static func shop_stock(map_id: String, badge: bool) -> Array:
	var out: Array = SHOP.duplicate()
	if map_id == "tienda_jubileo" or map_id == "tienda_pirita":
		out.append("heal_ball")
	if badge:
		out.append_array(["great_ball", "super_repel", "moon_stone", "shiny_stone"])
	return out


## roll: 0..99. "" si no lleva nada.
static func wild_item(species: String, roll: int) -> String:
	var acc := 0
	for e in WILD.get(species, []):
		acc += int(e[1])
		if roll < acc:
			return str(e[0])
	return ""
