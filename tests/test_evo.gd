extends SceneTree
## Evoluciones por amistad y por piedra.

const W := preload("res://scripts/save/world_save.gd")
var _fails := 0
var _checks := 0


func _check(cond: bool, msg: String) -> void:
	_checks += 1
	if not cond:
		_fails += 1
		print("FALLO: ", msg)


func _mon(w: Dictionary) -> Dictionary:
	return W.slot_data(w, 0)["team"][0]


func _init() -> void:
	var w: Dictionary = W.new_world("Evo")
	var team: Array = W.slot_data(w, 0)["team"]
	team.append({"species": "golbat", "level": 30, "nick": "", "fr": 215})
	W.grant_xp(w, 0, 1)
	_check(str(_mon(w)["species"]) == "golbat", "sin subir de nivel no evoluciona")
	W.grant_xp(w, 0, 5000)
	_check(str(_mon(w)["species"]) == "crobat", "Golbat evoluciona por amistad")
	team[0] = {"species": "budew", "level": 10, "nick": "", "fr": 230}
	W.grant_xp(w, 0, 400, 0, true)
	_check(str(_mon(w)["species"]) == "budew", "Budew no evoluciona de noche")
	W.grant_xp(w, 0, 1000, 0, false)
	_check(str(_mon(w)["species"]) == "roselia", "Budew evoluciona de dia")
	team[0] = {"species": "golbat", "level": 30, "nick": "", "fr": 250, "item": "everstone"}
	W.grant_xp(w, 0, 5000)
	_check(str(_mon(w)["species"]) == "golbat", "Piedra Eterna")
	_check(int(W._sanitize_team([_mon(w)])[0]["fr"]) == 255, "la amistad se guarda")
	for c in [["nidorina", "moon_stone", "nidoqueen"], ["nidorino", "moon_stone", "nidoking"], ["roselia", "shiny_stone", "roserade"]]:
		team[0] = {"species": c[0], "level": 20, "nick": ""}
		_check(W.use_item(w, 0, c[1], 0) == "", "sin la piedra no hace nada")
		W.add_item(w, 0, c[1], 1)
		_check(W.use_item(w, 0, c[1], 0) != "" and str(_mon(w)["species"]) == c[2], "%s evoluciona" % c[0])
		_check(W.item_count(w, 0, c[1]) == 0, "la piedra se gasta")
	team[0] = {"species": "starly", "level": 5, "nick": ""}
	W.add_item(w, 0, "moon_stone", 1)
	_check(W.use_item(w, 0, "moon_stone", 0) == "" and W.item_count(w, 0, "moon_stone") == 1, "no se gasta sin efecto")
	print("---- %d comprobaciones, %d fallos" % [_checks, _fails])
	quit(1 if _fails > 0 else 0)
