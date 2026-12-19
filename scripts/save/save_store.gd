class_name SaveStore
extends RefCounted
## Lee y escribe mundos en el dispositivo del anfitrion: user://worlds/<id>.json
## Escritura segura: se escribe a un archivo temporal, se guarda copia (.bak) del anterior y despues se renombra.
## Si el archivo principal falla al leerse, se recupera la copia .bak.

static var dir := "user://worlds"


static func _ensure_dir() -> bool:
	if DirAccess.dir_exists_absolute(dir):
		return true
	return DirAccess.make_dir_recursive_absolute(dir) == OK


static func path_of(world_id: String) -> String:
	return "%s/%s.json" % [dir, world_id]


static func save_world(world: Dictionary) -> bool:
	var wid := str(world.get("world_id", ""))
	if not WorldSave.valid_id(wid) or not _ensure_dir():
		return false
	world["saved"] = int(Time.get_unix_time_from_system())
	world["revision"] = int(world.get("revision", 0)) + 1
	var final_path := path_of(wid)
	var tmp_path := final_path + ".tmp"
	var bak_path := final_path + ".bak"
	var f := FileAccess.open(tmp_path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(world))
	f.close()
	# El archivo temporal debe poder releerse antes de sustituir nada.
	if not _readable(tmp_path):
		DirAccess.remove_absolute(tmp_path)
		return false
	if FileAccess.file_exists(final_path):
		if FileAccess.file_exists(bak_path):
			DirAccess.remove_absolute(bak_path)
		DirAccess.copy_absolute(final_path, bak_path)
		DirAccess.remove_absolute(final_path)
	var err := DirAccess.rename_absolute(tmp_path, final_path)
	return err == OK


static func _readable(path: String) -> bool:
	return bool(_read(path)["ok"])


static func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"ok": false, "world": {}, "error": "No existe."}
	var text := FileAccess.get_file_as_string(path)
	if text.is_empty():
		return {"ok": false, "world": {}, "error": "El archivo esta vacio."}
	var parsed: Variant = JSON.parse_string(text)
	return WorldSave.sanitize(parsed)


## Devuelve {"ok", "world", "error", "recovered"}; "recovered" es true si se uso la copia .bak.
static func load_world(world_id: String) -> Dictionary:
	if not WorldSave.valid_id(world_id):
		return {"ok": false, "world": {}, "error": "Identificador no valido.", "recovered": false}
	var res := _read(path_of(world_id))
	res["recovered"] = false
	if bool(res["ok"]):
		return res
	var bak := _read(path_of(world_id) + ".bak")
	if bool(bak["ok"]):
		bak["recovered"] = true
		return bak
	return res


## Resumen de los mundos guardados, el mas reciente primero.
static func list_worlds() -> Array:
	var out: Array = []
	if not DirAccess.dir_exists_absolute(dir):
		return out
	for fname in DirAccess.get_files_at(dir):
		if not fname.ends_with(".json"):
			continue
		var wid := fname.trim_suffix(".json")
		var res := load_world(wid)
		if bool(res["ok"]):
			out.append(res["world"])
	out.sort_custom(func(a, b): return int(a["saved"]) > int(b["saved"]))
	return out


static func delete_world(world_id: String) -> void:
	if not WorldSave.valid_id(world_id):
		return
	for suffix in ["", ".bak", ".tmp"]:
		var p: String = path_of(world_id) + suffix
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


static func exists(world_id: String) -> bool:
	return FileAccess.file_exists(path_of(world_id))


## Guarda un mundo importado. Si ya hay uno local con el mismo id, se guarda como copia nueva (id nuevo).
static func store_imported(world: Dictionary) -> Dictionary:
	var w := world.duplicate(true)
	if exists(str(w["world_id"])):
		w["world_id"] = WorldSave.new_id()
		w["name"] = WorldSave.clean_name("%s (copia)" % str(w["name"]), "Mundo importado")
	if not save_world(w):
		return {"ok": false, "world": {}, "error": "No se pudo guardar el mundo en este dispositivo."}
	return {"ok": true, "world": w, "error": ""}
