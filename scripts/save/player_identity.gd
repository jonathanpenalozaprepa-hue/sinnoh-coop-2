class_name PlayerIdentity
extends RefCounted
## Identidad persistente de este dispositivo: un identificador aleatorio que no cambia al cambiar de IP
## ni al reinstalar la partida, y el nombre del jugador. Sirve para que el servidor te reconozca al volver.

static var path := "user://identity.cfg"
static var _cached_id := ""


static func get_id() -> String:
	if not _cached_id.is_empty():
		return _cached_id
	var cfg := ConfigFile.new()
	if cfg.load(path) == OK:
		var stored := str(cfg.get_value("player", "id", ""))
		if WorldSave.valid_id(stored.to_lower()):
			_cached_id = stored.to_lower()
			return _cached_id
	_cached_id = Crypto.new().generate_random_bytes(8).hex_encode()
	cfg.set_value("player", "id", _cached_id)
	cfg.save(path)
	return _cached_id


static func saved_name() -> String:
	var cfg := ConfigFile.new()
	if cfg.load(path) == OK:
		return WorldSave.clean_name(str(cfg.get_value("player", "name", "")), "")
	return ""


static func save_name(player_name: String) -> void:
	var cfg := ConfigFile.new()
	cfg.load(path)
	cfg.set_value("player", "name", WorldSave.clean_name(player_name, ""))
	cfg.save(path)
