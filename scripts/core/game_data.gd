class_name GameData
extends RefCounted
## Loads the authored JSON content: tuning, the parts and the courses.

static var _db: Dictionary = {}


static func load_all() -> void:
	var parts := read_json("res://data/parts.json")
	var by_id := {}
	for p in parts.get("parts", []):
		by_id[str(p["id"])] = p
	_db = {
		"tuning": read_json("res://data/tuning.json"),
		"parts": by_id,
		"part_list": parts.get("parts", []),
		"start": parts.get("start", {}),
		"courses": read_json("res://data/courses.json").get("courses", []),
	}


static func db() -> Dictionary:
	if _db.is_empty():
		load_all()
	return _db


static func tuning() -> Dictionary:
	return db()["tuning"]


static func parts() -> Dictionary:
	return db()["parts"]


static func part(id: String) -> Dictionary:
	return parts().get(id, {})


static func part_list() -> Array:
	return db()["part_list"]


static func courses() -> Array:
	return db()["courses"]


static func course(id: String) -> Dictionary:
	for c in courses():
		if str(c["id"]) == id:
			return c
	return {}


static func read_json(path: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("GameData: %s is missing or not a JSON object" % path)
		return {}
	return parsed
