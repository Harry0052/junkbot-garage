extends SceneTree
## Every robot on every course: what each combination does, with the reference
## player pressing BOOST where the course suggests. Shows the courses can be
## beaten with the starter parts, that parts matter, and why things fail.
##   godot --headless --path . --script res://tools/robot_report.gd
## Writes docs/robot_report.txt.

var _out: PackedStringArray = []


func _initialize() -> void:
	GameData.load_all()
	var parts := GameData.parts()
	var t := GameData.tuning()
	var starters: Array = []
	var all: Array = []
	for p in GameData.part_list():
		all.append(str(p["id"]))
		if int(p["cost"]) == 0:
			starters.append(str(p["id"]))
	_say("Junkbot Garage robot report. Each line: a head, a body and a base, and what happens in one 15-second test (BOOST pressed where the course suggests).")
	_say("")
	var ok_all := true
	for c in GameData.courses():
		_say("COURSE %s (%s): finish at %s, gold within %.1f s, silver within %.1f s." % [str(c["id"]), str(c["name"]), str(c["finish"]), float(c["medals"]["gold"]), float(c["medals"]["silver"])])
		for label in ["starters", "every part"]:
			var pool: Array = starters if label == "starters" else all
			var counts := {}
			var best := {}
			var lines: PackedStringArray = []
			for h in pool:
				if str(parts[h]["slot"]) != "head":
					continue
				for b in pool:
					if str(parts[b]["slot"]) != "body":
						continue
					for s in pool:
						if str(parts[s]["slot"]) != "base":
							continue
						var build := {"head": h, "body": b, "base": s}
						var run := TestRun.new(c, build, parts, t)
						var r := run.run_to_end(float(c["boost_at"].get(str(run.robot["boost"]), INF)))
						var key := str(r["outcome"])
						counts[key] = int(counts.get(key, 0)) + 1
						if key == "finish" and (best.is_empty() or float(r["time"]) < float(best["time"])):
							best = {"time": float(r["time"]), "build": "%s + %s + %s" % [h, b, s], "medal": str(r["medal"])}
						if label == "starters":
							lines.append("    %-28s %-8s %5.1f s %-6s %d bolts  %s" % ["%s + %s + %s" % [h, b, s], key, float(r["time"]), str(r["medal"]), int(r["tokens"]), str(r["reason"]).left(70)])
			var finished := int(counts.get("finish", 0))
			_say("  %s: %d finish, %s; best %s" % [label, finished, JSON.stringify(counts), "none" if best.is_empty() else "%s in %.1f s (%s)" % [str(best["build"]), float(best["time"]), str(best["medal"])]])
			for l in lines:
				_say(l)
			if label == "starters" and finished == 0:
				ok_all = false
		_say("")
	_say("RESULT: %s" % ("every course can be finished with the starter parts" if ok_all else "a course cannot be finished with the starter parts"))
	var f := FileAccess.open("res://docs/robot_report.txt", FileAccess.WRITE)
	f.store_string("\n".join(_out) + "\n")
	f.close()
	quit(0 if ok_all else 1)


func _say(line: String) -> void:
	_out.append(line)
	print(line)
