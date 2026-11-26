class_name Robot
extends RefCounted
## A robot is three parts: a head, a body and a base. This works out what
## that combination can do (the numbers the garage shows and the test course
## uses), and checks that a build is complete (blueprint T01).

const SLOTS: PackedStringArray = ["head", "body", "base"]
const SLOT_NAMES := {"head": "Head", "body": "Body", "base": "Base"}


## Is anything missing? {"ok", "missing": [slots], "text"}.
static func check(build: Dictionary, parts: Dictionary) -> Dictionary:
	var missing: Array = []
	for slot in SLOTS:
		var id := str(build.get(slot, ""))
		if id.is_empty() or not parts.has(id) or str(parts[id]["slot"]) != slot:
			missing.append(slot)
	if missing.is_empty():
		return {"ok": true, "missing": [], "text": ""}
	var names: PackedStringArray = []
	for slot in missing:
		names.append(str(SLOT_NAMES[slot]).to_lower())
	return {"ok": false, "missing": missing, "text": "The robot needs a %s. Drag one into the empty slot." % " and a ".join(names)}


## What a complete build can do.
##   speed (m/s), force (N), grip (friction), mass (kg), battery (s), height (m), balance,
##   tip_deg (how far it can lean before it falls), boost (kind), boosts (charges), magnet (m), push (N)
static func stats(build: Dictionary, parts: Dictionary, tuning: Dictionary) -> Dictionary:
	var head: Dictionary = parts.get(str(build.get("head", "")), {})
	var body: Dictionary = parts.get(str(build.get("body", "")), {})
	var base: Dictionary = parts.get(str(build.get("base", "")), {})
	var g := float(tuning["gravity"])
	var mass := 12.0 + float(head.get("mass", 0.0)) + float(body.get("mass", 0.0))
	var height := float(base.get("height", 0.3)) + float(body.get("height", 0.6)) + float(head.get("height", 0.3))
	var balance := float(base.get("stability", 0.0)) + float(body.get("stability", 0.0)) + float(head.get("balance", 0.0))
	var t: Dictionary = tuning["tip"]
	var tip := clampf(float(t["base_deg"]) + float(t["per_balance_deg"]) * balance - float(t["per_metre_deg"]) * maxf(0.0, height - 1.2), float(t["min_deg"]), float(t["max_deg"]))
	var force := float(base.get("force", 0.0)) * float(body.get("push", 1.0))
	var grip := float(base.get("grip", 0.5))
	return {
		"speed": float(base.get("speed", 0.0)),
		"force": force,
		"grip": grip,
		"mass": mass,
		"battery": float(body.get("battery", 0.0)),
		"height": height,
		"balance": balance,
		"tip_deg": tip,
		"boost": str(base.get("boost", "burst")),
		"boosts": int(head.get("boosts", 1)),
		"boost_power": float(body.get("boost_power", 1.0)),
		"magnet": float(head.get("magnet", 0.0)),
		# the most it can push on the flat: what the motor gives, or what grip allows
		"push": minf(force, grip * mass * g),
	}


## The three performance stats the garage shows, each 0..10 (and the battery in seconds).
static func ratings(s: Dictionary) -> Dictionary:
	return {
		"speed": clampf(float(s["speed"]) / 6.0 * 10.0, 0.0, 10.0),
		"grip": clampf(float(s["grip"]) / 1.1 * 10.0, 0.0, 10.0),
		"balance": clampf((float(s["tip_deg"]) - 14.0) / (75.0 - 14.0) * 10.0, 0.0, 10.0),
		"battery": float(s["battery"]),
	}
