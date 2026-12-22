class_name PokemonArt
extends RefCounted
## Imagenes de los Pokemon.
##
## El juego busca los PNG del usuario en  res://assets/pokemon/front/<id>.png  (de frente, para rivales)
## y  res://assets/pokemon/back/<id>.png  (de espalda, para los Pokemon propios), donde <id> es el
## identificador en minusculas y en ingles (bulbasaur, charmander, starly...) o el numero de la Pokedex
## nacional con tres cifras (001, 004, 396). Si falta un PNG se usa la forma provisional generica que dibuja
## CreatureSprite. Si falta solo el de espalda, se usa el de frente.
## Un PNG puede ser una sola imagen cuadrada (p. ej. 80x80) o varias apiladas en vertical (se usa la primera).

const DIR := "res://assets/pokemon/"

static var _cache: Dictionary = {}


## Textura de la especie o null si no hay PNG (entonces se dibuja la forma provisional).
static func texture(species: String, back: bool) -> Texture2D:
	var key := ("b:" if back else "f:") + species
	if _cache.has(key):
		return _cache[key]
	var tex: Texture2D = _find(species, back)
	if tex == null and back:
		tex = _find(species, false)
	_cache[key] = tex
	return tex


static func has_art(species: String) -> bool:
	return texture(species, false) != null or texture(species, true) != null


static func clear_cache() -> void:
	_cache = {}


static func candidates(species: String, back: bool) -> Array:
	var folder := DIR + ("back/" if back else "front/")
	var out: Array = [folder + species + ".png"]
	if BattleData.has_species(species):
		out.append(folder + "%03d.png" % int((BattleData.SPECIES[species] as Dictionary)["dex"]))
	return out


static func _find(species: String, back: bool) -> Texture2D:
	for path in candidates(species, back):
		var tex: Texture2D = _load(str(path))
		if tex != null:
			return _first_frame(tex)
	return null


static func _load(path: String) -> Texture2D:
	# Exportado (APK): el PNG original no esta, pero ResourceLoader conoce la version importada.
	if ResourceLoader.exists(path):
		var res: Resource = load(path)
		if res is Texture2D:
			return res as Texture2D
	# En el editor o en pruebas sin importar: se lee el archivo suelto.
	if FileAccess.file_exists(path):
		var img := Image.load_from_file(ProjectSettings.globalize_path(path))
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)
	return null


static func _first_frame(tex: Texture2D) -> Texture2D:
	var w := tex.get_width()
	var h := tex.get_height()
	if w > 0 and h >= w * 2:
		var at := AtlasTexture.new()
		at.atlas = tex
		at.region = Rect2(0, 0, w, w)
		return at
	return tex
