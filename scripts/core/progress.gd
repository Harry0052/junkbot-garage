class_name Progress
extends RefCounted
## SaveV1: what Junkbot Garage keeps between sessions - the parts owned, the
## robot on the bench (exactly as it was left: blueprint T05), scrap, each
## course's best time and medals, and the wall of failed-test stamps. Pure
## functions on the save Dictionary. A run pays out once (keyed by its run
## id); a timeout or a crash pays no medal and no finish (T04).

const SAVE_VERSION := 1
const MEDALS: PackedStringArray = ["bronze", "silver", "gold"]
const STAMP_WALL := 9

const DEFAULTS := {
	"settings": {},
	"scrap": 0,
	"owned": [],
	"build": {"head": "", "body": "", "base": ""},
	"courses": {},
	"stamps": [],
	"next_run": 1,
	"last_banked_run": 0,
	"tests": 0,
}


static func sanitize(d: Dictionary) -> void:
	d["scrap"] = maxi(0, int(_num(d.get("scrap"), 0.0)))
	d["tests"] = maxi(0, int(_num(d.get("tests"), 0.0)))
	d["next_run"] = maxi(1, int(_num(d.get("next_run"), 1.0)))
	d["last_banked_run"] = clampi(int(_num(d.get("last_banked_run"), 0.0)), 0, int(d["next_run"]) - 1)
	var parts := GameData.parts()
	# owned parts: real ones, once each, and the starters always
	var owned: Array = d["owned"] if typeof(d.get("owned")) == TYPE_ARRAY else []
	var seen := {}
	for p in owned.duplicate():
		if typeof(p) != TYPE_STRING or not parts.has(str(p)) or seen.has(str(p)):
			owned.erase(p)
		else:
			seen[str(p)] = true
	for p in GameData.part_list():
		if int(p["cost"]) == 0 and not owned.has(str(p["id"])):
			owned.append(str(p["id"]))
	d["owned"] = owned
	# the robot on the bench: each slot holds an owned part of that slot, or nothing
	var build: Dictionary = d["build"] if typeof(d.get("build")) == TYPE_DICTIONARY else {}
	# never tested and nothing on the bench: a new garage
	var fresh := int(d["tests"]) == 0 and not bool(d.get("tutorial_complete", false)) and str(build.get("head", "")).is_empty() and str(build.get("body", "")).is_empty() and str(build.get("base", "")).is_empty()
	for slot in Robot.SLOTS:
		var id := str(build.get(slot, "")) if typeof(build.get(slot)) == TYPE_STRING else ""
		if not id.is_empty() and (not parts.has(id) or str(parts[id]["slot"]) != slot or not owned.has(id)):
			id = ""
		if typeof(build.get(slot)) != TYPE_STRING or str(build[slot]) != id:
			build[slot] = id
	for k in build.keys():
		if not Robot.SLOTS.has(k):
			build.erase(k)
	if fresh:
		# a first robot: a head and a body, the base left for the player to choose
		var start: Dictionary = GameData.db()["start"]
		build["head"] = str(start["head"])
		build["body"] = str(start["body"])
		build["base"] = ""
	d["build"] = build
	# course records
	var courses: Dictionary = d["courses"] if typeof(d.get("courses")) == TYPE_DICTIONARY else {}
	for cid in courses.keys():
		if GameData.course(str(cid)).is_empty() or typeof(courses[cid]) != TYPE_DICTIONARY:
			courses.erase(cid)
			continue
		var r: Dictionary = courses[cid]
		var best := maxf(0.0, _num(r.get("best"), 0.0))
		if typeof(r.get("best")) != TYPE_FLOAT or float(r["best"]) != best:
			r["best"] = best
		var medals: Array = r["medals"] if typeof(r.get("medals")) == TYPE_ARRAY else []
		for m in medals.duplicate():
			if typeof(m) != TYPE_STRING or not MEDALS.has(str(m)):
				medals.erase(m)
		r["medals"] = medals
		var finished := typeof(r.get("finished")) == TYPE_BOOL and bool(r["finished"])
		if typeof(r.get("finished")) != TYPE_BOOL or bool(r["finished"]) != finished:
			r["finished"] = finished
		var attempts := maxi(0, int(_num(r.get("attempts"), 0.0)))
		if typeof(r.get("attempts")) != TYPE_INT or int(r["attempts"]) != attempts:
			r["attempts"] = attempts
		for k in r.keys():
			if not ["best", "medals", "finished", "attempts"].has(k):
				r.erase(k)
	d["courses"] = courses
	var stamps: Array = d["stamps"] if typeof(d.get("stamps")) == TYPE_ARRAY else []
	for s in stamps.duplicate():
		if typeof(s) != TYPE_DICTIONARY or GameData.course(str(s.get("course", ""))).is_empty():
			stamps.erase(s)
	while stamps.size() > STAMP_WALL:
		stamps.pop_front()
	d["stamps"] = stamps


static func _num(v: Variant, fallback: float) -> float:
	if typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT:
		return float(v) if is_finite(float(v)) else fallback
	return fallback


# ---- parts and the bench --------------------------------------------------------------------
static func owns(d: Dictionary, part_id: String) -> bool:
	return (d["owned"] as Array).has(part_id)


static func build(d: Dictionary) -> Dictionary:
	return d["build"]


## Puts an owned part into its slot ("" empties the slot).
static func set_part(d: Dictionary, slot: String, part_id: String) -> Dictionary:
	if not Robot.SLOTS.has(slot):
		return {"ok": false, "text": "There is no such slot."}
	if part_id.is_empty():
		d["build"][slot] = ""
		return {"ok": true}
	var p := GameData.part(part_id)
	if p.is_empty() or str(p["slot"]) != slot:
		return {"ok": false, "text": "That part does not go in the %s slot." % str(Robot.SLOT_NAMES[slot]).to_lower()}
	if not owns(d, part_id):
		return {"ok": false, "text": "%s is in the shop for %d scrap." % [str(p["name"]), int(p["cost"])]}
	d["build"][slot] = part_id
	return {"ok": true}


static func buy(d: Dictionary, part_id: String) -> Dictionary:
	var p := GameData.part(part_id)
	if p.is_empty():
		return {"ok": false, "text": "There is no such part."}
	if owns(d, part_id):
		return {"ok": false, "text": "%s is already in the garage." % str(p["name"])}
	if int(d["scrap"]) < int(p["cost"]):
		return {"ok": false, "text": "%s costs %d scrap. You have %d." % [str(p["name"]), int(p["cost"]), int(d["scrap"])]}
	d["scrap"] = int(d["scrap"]) - int(p["cost"])
	(d["owned"] as Array).append(part_id)
	return {"ok": true, "cost": int(p["cost"])}


# ---- courses ---------------------------------------------------------------------------------
static func record(d: Dictionary, course_id: String) -> Dictionary:
	return (d["courses"] as Dictionary).get(course_id, {"best": 0.0, "medals": [], "finished": false, "attempts": 0})


static func course_open(d: Dictionary, course_id: String) -> bool:
	var needs := str(GameData.tuning()["course_unlock"].get(course_id, ""))
	return needs.is_empty() or bool(record(d, needs)["finished"])


static func locked_text(course_id: String) -> String:
	var needs := str(GameData.tuning()["course_unlock"].get(course_id, ""))
	return "Finish %s to open %s." % [str(GameData.course(needs).get("name", needs)), str(GameData.course(course_id).get("name", course_id))]


static func best_medal(d: Dictionary, course_id: String) -> String:
	var medals: Array = record(d, course_id)["medals"]
	for m in ["gold", "silver", "bronze"]:
		if medals.has(m):
			return m
	return ""


static func medal_count(d: Dictionary) -> int:
	var n := 0
	for c in GameData.courses():
		n += (record(d, str(c["id"]))["medals"] as Array).size()
	return n


## A run is counted when it starts; its id makes paying out idempotent.
static func begin_run(d: Dictionary, course_id: String) -> int:
	var id := int(d["next_run"])
	d["next_run"] = id + 1
	d["tests"] = int(d["tests"]) + 1
	var r := record(d, course_id)
	r["attempts"] = int(r["attempts"]) + 1
	d["courses"][course_id] = r
	return id


## Pays for a finished run, once. A timeout or a crash pays nothing (no medal, no finish: T04)
## and leaves a stamp on the garage wall.
static func bank(d: Dictionary, run_id: int, course_id: String, result: Dictionary, build_used: Dictionary) -> Dictionary:
	var out := {"banked": false, "scrap": 0, "new_medals": [], "first": false, "best": false}
	if run_id <= int(d["last_banked_run"]):
		return out
	d["last_banked_run"] = run_id
	out["banked"] = true
	var rw: Dictionary = GameData.tuning()["rewards"]
	var r := record(d, course_id)
	var scrap := int(rw["token"]) * int(result.get("tokens", 0))
	if str(result["outcome"]) == "finish":
		scrap += int(rw["finish"])
		if not bool(r["finished"]):
			r["finished"] = true
			out["first"] = true
			scrap += int(rw["first_finish"])
		if float(r["best"]) <= 0.0 or float(result["time"]) < float(r["best"]):
			r["best"] = float(result["time"])
			out["best"] = true
		var medal := str(result["medal"])
		var upto := MEDALS.find(medal)
		for i in upto + 1:
			var m := MEDALS[i]
			if not (r["medals"] as Array).has(m):
				(r["medals"] as Array).append(m)
				(out["new_medals"] as Array).append(m)
				scrap += int(rw["medal"][m])
	else:
		var stamps: Array = d["stamps"]
		stamps.append({"course": course_id, "outcome": str(result["outcome"]), "head": str(build_used.get("head", "")), "body": str(build_used.get("body", "")), "base": str(build_used.get("base", ""))})
		while stamps.size() > STAMP_WALL:
			stamps.pop_front()
	d["courses"][course_id] = r
	d["scrap"] = int(d["scrap"]) + scrap
	out["scrap"] = scrap
	return out


## The next course worth trying: the first open one without gold.
static func next_course(d: Dictionary) -> String:
	for c in GameData.courses():
		var id := str(c["id"])
		if course_open(d, id) and not (record(d, id)["medals"] as Array).has("gold"):
			return id
	return ""


static func has_played(d: Dictionary) -> bool:
	return int(d["tests"]) > 0 or bool(d.get("tutorial_complete", false))
