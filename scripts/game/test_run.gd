class_name TestRun
extends RefCounted
## One 15-second test of a robot on a course: a small, deterministic physics
## model stepped at a fixed 1/60 s. The robot is a single body that drives
## along the ground (as fast and as hard as its base and its grip allow),
## leans with a springy wobble, flies when it leaves the ground, and falls
## over when it leans further than its balance allows.
##
## No engine physics: the same build on the same course always does the same
## thing, a restart is a fresh object (blueprint T03), and every ending comes
## with the reason for it.

const DT := 1.0 / 60.0

var course: Dictionary
var robot: Dictionary          ## Robot.stats() of the build
var build: Dictionary
var tuning: Dictionary

var time: float = 0.0
var x: float = 0.0
var y: float = 0.0
var v: float = 0.0             ## speed along the ground (on the ground)
var vx: float = 0.0            ## velocity in the air
var vy: float = 0.0
var grounded: bool = true
var lean: float = 0.0          ## body angle relative to the ground, radians
var lean_v: float = 0.0
var angle: float = 0.0         ## the ground's angle under the robot (or the last one)
var battery: float = 0.0
var boosts_left: int = 0
var boost_t: float = 0.0       ## seconds of burst or jet left
var boosts_used: int = 0
var tokens: Array = []         ## collected token indices
var crate_x: float = 0.0
var crate_v: float = 0.0
var pushing: bool = false
var max_x: float = 0.0
var dead: bool = false
var outcome: String = ""       ## "" while running, then "finish" | "tipped" | "fell" | "battery" | "timeout" | "stuck"
var reason: String = ""
var events: Array[Dictionary] = []
var steps: int = 0

var _g: float = 9.8
var _stuck_t: float = 0.0
var _slid_back: bool = false
var _slide_t: float = 0.0


func _init(p_course: Dictionary, p_build: Dictionary, parts: Dictionary, p_tuning: Dictionary) -> void:
	course = p_course
	build = p_build.duplicate()
	tuning = p_tuning
	robot = Robot.stats(build, parts, tuning)
	_g = float(tuning["gravity"])
	reset()


## Puts everything back where it starts (blueprint T03): the same state as a new run.
func reset() -> void:
	time = 0.0
	x = float(course["start_x"])
	var gr := ground(x)
	y = float(gr["y"])
	angle = float(gr["angle"])
	v = 0.0
	vx = 0.0
	vy = 0.0
	grounded = true
	lean = 0.0
	lean_v = 0.0
	battery = float(robot["battery"])
	boosts_left = int(robot["boosts"])
	boost_t = 0.0
	boosts_used = 0
	tokens = []
	crate_x = float(course["crate"]["x"]) if course.has("crate") else 0.0
	crate_v = 0.0
	pushing = false
	max_x = x
	dead = false
	outcome = ""
	reason = ""
	events.clear()
	steps = 0
	_stuck_t = 0.0
	_slid_back = false
	_slide_t = 0.0


## Everything that changes during a run, for comparing two runs (and a run with a reset one).
func snapshot() -> Dictionary:
	return {"time": time, "x": x, "y": y, "v": v, "vx": vx, "vy": vy, "grounded": grounded, "lean": lean, "lean_v": lean_v,
		"battery": battery, "boosts_left": boosts_left, "boost_t": boost_t, "tokens": tokens.duplicate(), "crate_x": crate_x,
		"crate_v": crate_v, "dead": dead, "outcome": outcome, "steps": steps}


# ---- the course ---------------------------------------------------------------------------
func in_gap(px: float) -> bool:
	for gap in course["gaps"]:
		if px > float(gap[0]) and px < float(gap[1]):
			return true
	return false


## The ground at x: {"has", "y", "angle"}. No ground in a gap or past the ends.
func ground(px: float) -> Dictionary:
	var pts: Array = course["ground"]
	if in_gap(px) or px < float(pts[0][0]) or px > float(pts[pts.size() - 1][0]):
		return {"has": false, "y": -100.0, "angle": 0.0}
	for i in range(pts.size() - 1):
		var a: Array = pts[i]
		var b: Array = pts[i + 1]
		var ax := float(a[0])
		var bx := float(b[0])
		if px >= ax and px <= bx and bx > ax:
			var k := (px - ax) / (bx - ax)
			var gy := lerpf(float(a[1]), float(b[1]), k)
			return {"has": true, "y": gy, "angle": atan2(float(b[1]) - float(a[1]), bx - ax)}
	return {"has": true, "y": float(pts[pts.size() - 1][1]), "angle": 0.0}


# ---- the player -----------------------------------------------------------------------------
func can_boost() -> bool:
	return not dead and boosts_left > 0 and battery >= float(tuning["boost_battery"]) and boost_t <= 0.0 and (grounded or robot["boost"] == "jet")


## The BOOST button: a burst of speed, a hop, or a jet, depending on the base.
func boost() -> bool:
	if not can_boost():
		return false
	boosts_left -= 1
	boosts_used += 1
	battery -= float(tuning["boost_battery"])
	var power := float(robot["boost_power"])
	match str(robot["boost"]):
		"burst":
			boost_t = float(tuning["burst"]["seconds"])
		"hop":
			var h: Dictionary = tuning["hop"]
			vx = v * cos(angle) + float(h["forward"]) * power
			vy = v * sin(angle) + float(h["up"]) * power
			grounded = false
		"jet":
			boost_t = float(tuning["jet"]["seconds"]) * power
			if grounded:
				vx = v * cos(angle)
				vy = v * sin(angle) + 1.0
				grounded = false
	events.append({"type": "boost", "kind": str(robot["boost"])})
	return true


# ---- one step -------------------------------------------------------------------------------
func step() -> void:
	if dead:
		return
	steps += 1
	time += DT
	var driving := battery > 0.0
	if driving:
		battery = maxf(0.0, battery - float(tuning["battery_per_second"]) * DT)
		if battery <= 0.0:
			events.append({"type": "battery_out"})
	var power := float(robot["boost_power"])
	var burst := boost_t > 0.0 and str(robot["boost"]) == "burst"
	var jet := boost_t > 0.0 and str(robot["boost"]) == "jet"
	boost_t = maxf(0.0, boost_t - DT)
	var wob: Dictionary = tuning["wobble"]

	if grounded:
		var gr := ground(x)
		angle = float(gr["angle"])
		var top := float(robot["speed"]) * (float(tuning["burst"]["speed"]) * power if burst else 1.0)
		var motor := float(robot["force"]) * (float(tuning["burst"]["force"]) * power if burst else 1.0) if driving else 0.0
		var m := float(robot["mass"])
		var grip_max := float(robot["grip"]) * m * _g * cos(angle)
		var drive := minf(motor, grip_max) if v < top else 0.0
		var slope_pull := m * _g * sin(angle)
		# the crate: pushed when the robot's front reaches it
		var front := x + 0.55
		var load := 0.0
		var was_pushing := pushing
		pushing = false
		var stalled := false
		if course.has("crate") and front >= crate_x - float(course["crate"]["size"]) * 0.5 - 0.01:
			pushing = true
			var cm := float(course["crate"]["mass"])
			var friction := float(course["crate"]["friction"]) * cm * _g
			if not was_pushing and v > 0.0:
				v *= m / (m + cm)          # bumping into it shares the speed with the crate
				events.append({"type": "bump"})
			if drive - slope_pull > friction:
				load = friction
				m += cm
			else:
				stalled = true             # it does not move: the robot is held where it is
		var a := (drive - slope_pull - load) / m
		if not driving and absf(v) > 0.0:
			a -= signf(v) * 2.0     # rolling to a stop
		var before := v
		v += a * DT
		if stalled:
			v = minf(v, 0.0)
		if not driving and signf(v) != signf(before) and before != 0.0:
			v = 0.0
		if pushing and v > 0.0:
			var cx := x + 0.55 + float(course["crate"]["size"]) * 0.5
			crate_x = maxf(crate_x, cx + v * cos(angle) * DT)
			crate_v = v
		elif pushing:
			v = minf(v, 0.0)
			crate_v = 0.0
		if v < -0.3 and angle > 0.05:
			_slid_back = true
			_slide_t += DT
			if _slide_t > 0.8:
				_end("slid", "It slid back down the ramp: not enough grip. Treads or legs grip better, or take the ramp at full speed with a BOOST.")
		x += v * cos(angle) * DT
		if pushing:
			x = minf(x, crate_x - float(course["crate"]["size"]) * 0.5 - 0.55)
		var now := ground(x)
		if not bool(now["has"]):
			_take_off(v * cos(angle), v * sin(angle))
		else:
			# leaving a crest (the end of a kicker) at speed: fly
			var dy := float(now["y"]) - y
			y = float(now["y"])
			var new_angle := float(now["angle"])
			if new_angle < angle - 0.15 and v > 3.0:
				_take_off(v * cos(angle), v * sin(angle))
			else:
				# a change of slope gives the body a nudge
				lean_v += -(new_angle - angle) * 1.2
				angle = new_angle
		# the springy wobble: it leans back while it speeds up, and springs about that
		var target := clampf(-a * float(wob["accel_kick"]), -0.3, 0.3)
		lean_v += (float(wob["spring"]) * (target - lean) - float(wob["damping"]) * lean_v) * DT
		lean += lean_v * DT
		if absf(lean) > deg_to_rad(float(robot["tip_deg"])):
			_end("tipped", "It leaned too far and fell over. A steadier base, a lower body or a Gyro Dome helps.")
	else:
		vy -= _g * DT
		if jet:
			vy += float(tuning["jet"]["lift"]) * DT
			vx = maxf(vx, float(tuning["jet"]["forward"]) + float(robot["speed"]) * 0.6)
		var prev_y := y
		x += vx * DT
		y += vy * DT
		lean_v *= 0.995
		lean += lean_v * DT
		var gr := ground(x)
		# it lands only from above: a robot below the edge of a ledge hits its wall and keeps falling
		if bool(gr["has"]) and y <= float(gr["y"]) and prev_y >= float(gr["y"]) - 0.12:
			# landing
			y = float(gr["y"])
			angle = float(gr["angle"])
			var impact := maxf(0.0, -vy)
			v = vx * cos(angle) + vy * sin(angle)
			grounded = true
			vx = 0.0
			vy = 0.0
			lean_v += impact * float(wob["landing_kick"]) * (1.0 if lean >= 0.0 else -1.0) * 0.5
			events.append({"type": "land", "impact": impact})
			if absf(lean) > deg_to_rad(float(robot["tip_deg"])):
				_end("tipped", "It landed at a tilt and toppled. A steadier base or a Gyro Dome helps.")
		elif y < -2.5:
			_end("fell", "It fell into the gap. It needs more speed off the kicker, a hop, or jets.")
	max_x = maxf(max_x, x)
	# bolts
	for i in (course["tokens"] as Array).size():
		if tokens.has(i):
			continue
		var tk: Array = course["tokens"][i]
		var d := Vector2(float(tk[0]) - x, float(tk[1]) - (y + float(robot["height"]) * 0.5)).length()
		if d < 0.75 + float(robot["magnet"]):
			tokens.append(i)
			events.append({"type": "token", "index": i})
	if dead:
		return
	# the finish
	if str(course["kind"]) == "push":
		if crate_x >= float(course["finish"]):
			_end("finish", "The crate is in the zone!")
	elif x >= float(course["finish"]) and grounded:
		_end("finish", "Over the line!")
	if dead:
		return
	# no progress for a while: it is stuck (a slope it cannot climb, a crate it cannot move)
	if grounded and absf(v) < 0.05:
		_stuck_t += DT
	else:
		_stuck_t = 0.0
	if time >= float(tuning["time_limit"]):
		_end("timeout", _why_slow())
	elif battery <= 0.0 and grounded and absf(v) < 0.02:
		_end("battery", "The battery ran out before the end. A bigger body has a bigger battery.")
	elif _stuck_t > 2.5 and battery > 0.0:
		_end("stuck", _why_slow())


func _take_off(p_vx: float, p_vy: float) -> void:
	grounded = false
	vx = p_vx
	vy = p_vy
	events.append({"type": "takeoff"})


## Why a robot did not get there in time, from what it was up against.
func _why_slow() -> String:
	if pushing or (course.has("crate") and crate_x < float(course["finish"]) and str(course["kind"]) == "push"):
		var cm := float(course["crate"]["mass"])
		var need := float(course["crate"]["friction"]) * cm * _g
		if float(robot["push"]) <= need:
			return "The crate did not budge: this robot pushes %d, the crate needs more than %d. Weight and a strong base push harder." % [int(robot["push"]), int(need)]
		return "Too slow to get the crate there in time. A faster or stronger base helps."
	if _slid_back:
		return "It slid back down the ramp: not enough grip. Treads or legs grip better, or take the ramp at full speed."
	return "Too slow: it did not reach the flag in %d seconds. A faster base or a boost helps." % int(tuning["time_limit"])


func _end(how: String, why: String) -> void:
	if dead:
		return
	dead = true
	outcome = how
	reason = why
	events.append({"type": "end", "outcome": how})


## Runs to the end. `boost_at`: press BOOST when x first passes it (the reference player).
func run_to_end(boost_at: float = INF) -> Dictionary:
	var pressed := false
	var guard := 0
	while not dead and guard < 60 * 60:
		guard += 1
		if not pressed and x >= boost_at:
			pressed = boost()
		step()
	return result()


func result() -> Dictionary:
	var medal := ""
	if outcome == "finish":
		var m: Dictionary = course["medals"]
		medal = "gold" if time <= float(m["gold"]) else ("silver" if time <= float(m["silver"]) else "bronze")
	var progress := clampf((crate_x - float(course["crate"]["x"])) / (float(course["finish"]) - float(course["crate"]["x"])) if course.has("crate") else (max_x - float(course["start_x"])) / (float(course["finish"]) - float(course["start_x"])), 0.0, 1.0)
	return {"outcome": outcome, "reason": reason, "time": time, "medal": medal, "tokens": tokens.size(), "progress": progress}
