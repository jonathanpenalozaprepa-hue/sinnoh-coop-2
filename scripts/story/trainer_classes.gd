class_name TrainerClasses
extends RefCounted
## Clases de entrenador listas para usar. Para agregar uno nuevo:
##   var t := TrainerClasses.make("nadador", "r219_leo", "ruta_219", [8, 12], "abajo", "Leo", 24)
## y sumar el resultado a TrainerData.LIST (o poner "sprite" en un NPC normal).

const CLASSES := {
	"joven": {"title": "Joven", "sprites": ["youngster"], "pool": ["rattata", "pidgey", "starly", "bidoof", "shinx", "zigzagoon"]},
	"chica": {"title": "Chica", "sprites": ["lass"], "pool": ["buneary", "pachirisu", "cherubi", "clefairy", "starly", "budew"]},
	"escolar": {"title": "Escolar", "sprites": ["schoolkid", "schoolkid_f"], "pool": ["abra", "machop", "shinx", "kricketot", "bidoof"]},
	"preescolar": {"title": "Preescolar", "sprites": ["preschooler"], "pool": ["cleffa", "togepi", "mime_jr", "munchlax"]},
	"guay_m": {"title": "Chico Guay", "sprites": ["ace_m"], "pool": ["staraptor", "luxray", "floatzel", "rapidash", "heracross", "gliscor"]},
	"guay_f": {"title": "Chica Guay", "sprites": ["ace_f"], "pool": ["roserade", "lopunny", "gastrodon", "togekiss", "medicham", "mismagius"]},
	"dama": {"title": "Dama", "sprites": ["lady"], "pool": ["glameow", "clefairy", "togetic", "buneary", "roselia"]},
	"caballero": {"title": "Caballero", "sprites": ["gentleman"], "pool": ["snorlax", "noctowl", "linoone", "purugly", "chatot"]},
	"montanero": {"title": "Montañero", "sprites": ["hiker"], "pool": ["geodude", "onix", "graveler", "gligar", "nosepass", "machop"]},
	"pescador": {"title": "Pescador", "sprites": ["fisher", "fisher_f"], "pool": ["magikarp", "goldeen", "tentacool", "barboach", "buizel", "gyarados"]},
	"cazabichos": {"title": "Cazabichos", "sprites": ["bug_catcher"], "pool": ["wurmple", "silcoon", "cascoon", "kricketot", "ledyba", "spinarak", "nincada"]},
	"campista": {"title": "Campista", "sprites": ["camper"], "pool": ["sandshrew", "shinx", "ponyta", "aipom", "poochyena"]},
	"dominguera": {"title": "Dominguera", "sprites": ["picnicker"], "pool": ["budew", "pachirisu", "hoppip", "cherrim", "sentret"]},
	"nadador": {"title": "Nadador", "sprites": ["swimmer_m"], "pool": ["tentacool", "shellos", "buizel", "mantyke", "remoraid"]},
	"nadadora": {"title": "Nadadora", "sprites": ["swimmer_f"], "pool": ["finneon", "goldeen", "psyduck", "shellos", "squirtle"]},
	"ciclista": {"title": "Ciclista", "sprites": ["cyclist"], "pool": ["ponyta", "shinx", "buizel", "magnemite"]},
	"motorista": {"title": "Motorista", "sprites": ["roughneck"], "pool": ["stunky", "glameow", "machop", "murkrow"]},
	"cientifico": {"title": "Científico", "sprites": ["scientist"], "pool": ["magnemite", "magneton", "gastly", "abra", "stunky"]},
	"policia": {"title": "Policía", "sprites": ["officer"], "pool": ["poochyena", "mightyena", "shinx", "machop", "staravia"]},
	"karateka": {"title": "Karateka", "sprites": ["black_belt"], "pool": ["machop", "machoke", "meditite", "makuhita", "mankey"]},
	"obrero": {"title": "Obrero", "sprites": ["worker", "worker_f"], "pool": ["geodude", "machop", "magnemite", "aron"]},
	"cocinero": {"title": "Cocinero", "sprites": ["chef"], "pool": ["ponyta", "cherubi", "seedot", "lotad", "chimchar"]},
	"camarero": {"title": "Camarero", "sprites": ["waiter"], "pool": ["combee", "cherubi", "budew", "clefairy", "lotad"]},
	"ocultista": {"title": "Ocultista", "sprites": ["hex_maniac"], "pool": ["gastly", "misdreavus", "drifloon", "haunter", "murkrow"]},
	"medium": {"title": "Médium", "sprites": ["channeler"], "pool": ["gastly", "haunter", "drifloon", "misdreavus"]},
	"psiquico": {"title": "Psíquico", "sprites": ["psychic"], "pool": ["abra", "kadabra", "meditite", "mime_jr", "psyduck"]},
	"veterano": {"title": "Veterano", "sprites": ["veteran", "veteran_f"], "pool": ["snorlax", "gyarados", "steelix", "alakazam", "magnezone"]},
	"ornitologo": {"title": "Ornitólogo", "sprites": ["bird_keeper"], "pool": ["starly", "staravia", "hoothoot", "taillow", "chatot", "spearow"]},
	"artista": {"title": "Artista", "sprites": ["painter"], "pool": ["cherrim", "shellos", "togepi", "mime_jr", "buneary"]},
	"musico": {"title": "Músico", "sprites": ["musician"], "pool": ["kricketune", "chatot", "kricketot", "clefairy"]},
	"recluta": {"title": "Recluta Galaxia", "sprites": ["grunt_m", "grunt_f"], "pool": ["zubat", "stunky", "glameow", "golbat", "murkrow", "wurmple"]},
	"payaso": {"title": "Payaso", "sprites": ["clown"], "pool": ["mime_jr", "mr_mime", "chatot", "drifloon", "aipom"]},
	"pokemaniaco": {"title": "Pokémaníaco", "sprites": ["pokemaniac"], "pool": ["cranidos", "shieldon", "omanyte", "kabuto", "lileep", "anorith"]},
	"cosplayer": {"title": "Cosplayer", "sprites": ["cosplayer"], "pool": ["clefairy", "buneary", "pachirisu", "togepi"]},
}


## Entrenador nuevo con la forma que usa TrainerData.LIST.
static func make(cls: String, id: String, map_id: String, tile: Array, facing: String,
		npc_name: String, level: int, size: int = 2, sight: int = 4) -> Dictionary:
	var c: Dictionary = CLASSES[cls]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id)
	var pool: Array = c["pool"]
	var start := rng.randi() % pool.size()
	var team: Array = []
	for i in size:
		team.append([pool[(start + i) % pool.size()], level])
	var sprites: Array = c["sprites"]
	return {"id": id, "map": map_id, "tile": tile, "facing": facing, "sight": sight,
		"sprite": sprites[rng.randi() % sprites.size()], "name": "%s %s" % [c["title"], npc_name],
		"intro": "¡Te reto!", "after": "Buen combate.", "team": team}
