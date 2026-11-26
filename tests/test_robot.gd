extends TestCase
## The robot rules and the test course: the blueprint tests (T01-T05; T06 is
## the play-through's funny-failure checks and a manual test) and the rules
## around them - stats, the physics, rewards, the garage, save repair.


func _run(course_id: String, build: Dictionary, boost_at: float = INF) -> TestRun:
	var run := TestRun.new(GameData.course(course_id), build, GameData.parts(), GameData.tuning())
	run.run_to_end(boost_at)
	return run


func _fresh_save() -> Dictionary:
	var d: Dictionary = Progress.DEFAULTS.duplicate(true)
	d["tutorial_complete"] = false
	Progress.sanitize(d)
	return d


func test_the_content_matches_the_blueprint() -> void:
	var starters := {"head": 0, "body": 0, "base": 0}
	var unlockable := 0
	for p in GameData.part_list():
		if int(p["cost"]) == 0:
			starters[str(p["slot"])] = int(starters[str(p["slot"])]) + 1
		else:
			unlockable += 1
	eq(starters, {"head": 3, "body": 2, "base": 3}, "3 heads, 2 bodies and 3 bases to start")
	eq(unlockable, 8, "8 unlockable parts")
	eq(GameData.courses().size(), 3, "three courses")
	var kinds: Array = []
	for c in GameData.courses():
		kinds.append(str(c["id"]))
	eq(kinds, ["ramp", "gap", "push"], "a ramp course, a gap course and a push challenge")
	eq(float(GameData.tuning()["time_limit"]), 15.0, "15-second tests")
	var r := Robot.ratings(Robot.stats({"head": "bucket", "body": "barrel", "base": "wheels"}, GameData.parts(), GameData.tuning()))
	ok(r.has("speed") and r.has("grip") and r.has("balance"), "three performance stats (and the battery)")


# ---- T01 ------------------------------------------------------------------------------------
func test_t01_a_missing_part_blocks_the_test_with_feedback() -> void:
	var c := Robot.check({"head": "bucket", "body": "barrel", "base": ""}, GameData.parts())
	no(bool(c["ok"]), "no base: the robot cannot be tested")
	eq(c["missing"], ["base"], "the missing slot is named")
	ok(str(c["text"]).contains("base"), "and the text says what is missing: %s" % str(c["text"]))
	c = Robot.check({"head": "", "body": "", "base": "wheels"}, GameData.parts())
	eq(c["missing"], ["head", "body"], "two missing")
	ok(str(c["text"]).contains("head and a body"), "both named: %s" % str(c["text"]))
	c = Robot.check({"head": "wheels", "body": "barrel", "base": "treads"}, GameData.parts())
	eq(c["missing"], ["head"], "a part in the wrong slot does not count")
	ok(bool(Robot.check({"head": "bucket", "body": "barrel", "base": "treads"}, GameData.parts())["ok"]), "a complete robot may be tested")


# ---- T02 --------------------------------------------------------------------------------------
func test_t02_a_part_swap_changes_what_the_robot_can_do() -> void:
	var p := GameData.parts()
	var t := GameData.tuning()
	var wheels := Robot.stats({"head": "bucket", "body": "barrel", "base": "wheels"}, p, t)
	var treads := Robot.stats({"head": "bucket", "body": "barrel", "base": "treads"}, p, t)
	ok(float(treads["grip"]) > float(wheels["grip"]) and float(treads["speed"]) < float(wheels["speed"]), "treads grip more and go slower than wheels")
	var fridge := Robot.stats({"head": "bucket", "body": "fridge", "base": "treads"}, p, t)
	ok(float(fridge["push"]) > float(treads["push"]), "a heavier body pushes harder (%d > %d)" % [int(fridge["push"]), int(treads["push"])])
	var gyro := Robot.stats({"head": "gyro", "body": "barrel", "base": "wheels"}, p, t)
	ok(float(gyro["tip_deg"]) > float(wheels["tip_deg"]), "a Gyro Dome makes it steadier")
	# and the course shows it: one part changed, a different ending, for the reason given
	var slid := _run("ramp", {"head": "bucket", "body": "barrel", "base": "wheels"})
	eq(slid.outcome, "slid", "pram wheels slide back down the ramp")
	ok(slid.reason.contains("grip"), "because of grip: %s" % slid.reason)
	var climbed := _run("ramp", {"head": "bucket", "body": "barrel", "base": "treads"})
	eq(climbed.outcome, "finish", "treads climb it")
	var stuck := _run("push", {"head": "bucket", "body": "barrel", "base": "treads"})
	eq(stuck.outcome, "stuck", "a light robot cannot move the crate")
	ok(stuck.reason.contains("needs more than"), "and says how much push it lacks: %s" % stuck.reason)
	eq(_run("push", {"head": "bucket", "body": "fridge", "base": "treads"}).outcome, "finish", "the fridge body moves it")
	var fell := _run("gap", {"head": "bucket", "body": "barrel", "base": "treads"}, 4.0)
	eq(fell.outcome, "fell", "slow treads fall into the gap")
	eq(_run("gap", {"head": "bucket", "body": "barrel", "base": "wheels"}, 4.0).outcome, "finish", "boosted wheels jump it")


# ---- T03 ------------------------------------------------------------------------------------------
func test_t03_a_reset_puts_everything_back_exactly() -> void:
	var c := GameData.course("push")
	var run := TestRun.new(c, {"head": "toaster", "body": "fridge", "base": "treads"}, GameData.parts(), GameData.tuning())
	var start := run.snapshot()
	for i in 150:
		if i == 30:
			run.boost()
		run.step()
	ne(run.snapshot(), start, "the run has moved on (the crate too: %.2f)" % run.crate_x)
	run.reset()
	eq(run.snapshot(), start, "after a reset every value is as it was at the start")
	# a reset run and a new run do exactly the same thing
	var again := TestRun.new(c, {"head": "toaster", "body": "fridge", "base": "treads"}, GameData.parts(), GameData.tuning())
	var a := run.run_to_end(4.0)
	var b := again.run_to_end(4.0)
	eq(a, b, "a reset run ends exactly like a new one")
	# a crashed run resets cleanly too, also from the air
	var crash := TestRun.new(GameData.course("gap"), {"head": "lamp", "body": "fridge", "base": "treads"}, GameData.parts(), GameData.tuning())
	crash.run_to_end(4.0)
	ok(crash.dead, "this one fell")
	crash.reset()
	eq(crash.snapshot(), TestRun.new(GameData.course("gap"), {"head": "lamp", "body": "fridge", "base": "treads"}, GameData.parts(), GameData.tuning()).snapshot(), "reset after a fall: as new")
	ok(crash.grounded and not crash.dead and crash.outcome.is_empty(), "standing on the ground, running again")


func test_every_robot_on_every_course_ends_sanely() -> void:
	var bad: PackedStringArray = []
	var n := 0
	for c in GameData.courses():
		for h in GameData.part_list():
			if str(h["slot"]) != "head":
				continue
			for b in GameData.part_list():
				if str(b["slot"]) != "body":
					continue
				for s in GameData.part_list():
					if str(s["slot"]) != "base":
						continue
					var build := {"head": str(h["id"]), "body": str(b["id"]), "base": str(s["id"])}
					var run := TestRun.new(c, build, GameData.parts(), GameData.tuning())
					run.run_to_end(float(c["boost_at"].get(str(run.robot["boost"]), INF)))
					n += 1
					var finite := is_finite(run.x) and is_finite(run.y) and is_finite(run.lean)
					if not run.dead or run.outcome.is_empty() or run.reason.is_empty() or not finite or run.time > 15.0 + TestRun.DT:
						bad.append("%s %s: %s %s" % [str(c["id"]), JSON.stringify(build), run.outcome, run.reason])
	ok(bad.is_empty(), "all %d robot-and-course tests end within 15 s, for a stated reason%s" % [n, "" if bad.is_empty() else ": " + ", ".join(bad.slice(0, 3))])


func test_the_same_run_at_30_and_60_fps_and_after_a_pause() -> void:
	# the run is stepped at a fixed 1/60 s whatever the frame rate: the screen feeds whole steps
	var build := {"head": "toaster", "body": "barrel", "base": "pogo"}
	var a := TestRun.new(GameData.course("gap"), build, GameData.parts(), GameData.tuning())
	var b := TestRun.new(GameData.course("gap"), build, GameData.parts(), GameData.tuning())
	var clock_a := SimClock.new()
	var clock_b := SimClock.new()
	var pressed_a := false
	var pressed_b := false
	for frame in 900:
		for i in clock_a.advance(1.0 / 60.0):
			if not pressed_a and a.x >= 8.1:
				pressed_a = a.boost()
			a.step()
		if frame % 2 == 0:
			for i in clock_b.advance(1.0 / 30.0):
				if not pressed_b and b.x >= 8.1:
					pressed_b = b.boost()
				b.step()
	eq(a.result(), b.result(), "the same ending at 60 and 30 frames a second")


# ---- T04 -------------------------------------------------------------------------------------------
func test_t04_no_medal_after_a_timeout() -> void:
	var d := _fresh_save()
	var slow := {"outcome": "timeout", "reason": "Too slow", "time": 15.0, "medal": "", "tokens": 2, "progress": 0.8}
	var run_id := Progress.begin_run(d, "ramp")
	var b := Progress.bank(d, run_id, "ramp", slow, Progress.build(d))
	eq(b["new_medals"], [], "a timeout earns no medal")
	no(bool(Progress.record(d, "ramp")["finished"]), "and does not count as a finish")
	eq(int(b["scrap"]), 2 * int(GameData.tuning()["rewards"]["token"]), "only the bolts it picked up are paid")
	eq((d["stamps"] as Array).size(), 1, "and it leaves a stamp on the wall")
	# a real run that times out says so, with no medal
	var run := _run("push", {"head": "bucket", "body": "barrel", "base": "wheels"})
	ok(run.outcome in ["timeout", "stuck"], "a stuck robot ends without finishing (%s)" % run.outcome)
	eq(str(run.result()["medal"]), "", "and with no medal")
	# medals are paid once each, and a gold also gives the silver and bronze below it
	var gold := {"outcome": "finish", "reason": "Over the line!", "time": 3.0, "medal": "gold", "tokens": 0, "progress": 1.0}
	var scrap := int(d["scrap"])
	b = Progress.bank(d, Progress.begin_run(d, "ramp"), "ramp", gold, Progress.build(d))
	eq(b["new_medals"], ["bronze", "silver", "gold"], "a first gold brings all three medals")
	var rw: Dictionary = GameData.tuning()["rewards"]
	eq(int(d["scrap"]) - scrap, int(rw["finish"]) + int(rw["first_finish"]) + int(rw["medal"]["bronze"]) + int(rw["medal"]["silver"]) + int(rw["medal"]["gold"]), "paid as the tuning file says")
	scrap = int(d["scrap"])
	var id := Progress.begin_run(d, "ramp")
	Progress.bank(d, id, "ramp", gold, Progress.build(d))
	eq(int(d["scrap"]) - scrap, int(rw["finish"]), "the next gold pays only the finish")
	scrap = int(d["scrap"])
	b = Progress.bank(d, id, "ramp", gold, Progress.build(d))
	no(bool(b["banked"]), "the same run is never paid twice")
	eq(int(d["scrap"]), scrap, "nothing more")


# ---- T05 ---------------------------------------------------------------------------------------------
func test_t05_the_save_restores_the_exact_robot() -> void:
	var d := _fresh_save()
	d["scrap"] = 500
	Progress.buy(d, "gyro")
	Progress.buy(d, "monster")
	Progress.set_part(d, "head", "gyro")
	Progress.set_part(d, "body", "fridge")
	Progress.set_part(d, "base", "monster")
	d["tutorial_complete"] = true
	var text := JSON.stringify(d)
	var back: Dictionary = JSON.parse_string(text)
	Progress.sanitize(back)
	eq(back["build"], {"head": "gyro", "body": "fridge", "base": "monster"}, "the robot on the bench is exactly as it was")
	ok((back["owned"] as Array).has("gyro") and (back["owned"] as Array).has("monster"), "and the parts bought")
	eq(int(back["scrap"]), 500 - 40 - 55, "and the scrap")
	# a half-built robot stays half-built (it is not refilled)
	Progress.set_part(back, "base", "")
	var again: Dictionary = JSON.parse_string(JSON.stringify(back))
	Progress.sanitize(again)
	eq(again["build"], {"head": "gyro", "body": "fridge", "base": ""}, "an empty slot stays empty")


# ---- the garage ------------------------------------------------------------------------------------------
func test_a_new_garage() -> void:
	var d := _fresh_save()
	eq(d["build"], {"head": "bucket", "body": "barrel", "base": ""}, "a head and a body on the bench, the base to choose")
	eq((d["owned"] as Array).size(), 8, "the eight starter parts")
	ok(Progress.course_open(d, "ramp"), "the ramp course is open")
	no(Progress.course_open(d, "gap"), "the gap opens after the ramp")
	ok(Progress.locked_text("gap").contains("Ramp Run"), "and says so: %s" % Progress.locked_text("gap"))


func test_parts_are_bought_once_with_scrap() -> void:
	var d := _fresh_save()
	d["scrap"] = 30
	var r := Progress.buy(d, "gyro")
	no(bool(r["ok"]), "not enough scrap")
	ok(str(r["text"]).contains("40") and str(r["text"]).contains("30"), "the text says the price and what you have: %s" % str(r["text"]))
	eq(int(d["scrap"]), 30, "nothing was spent")
	eq(str(Progress.set_part(d, "head", "gyro")["text"]).contains("shop"), true, "a part not owned cannot go on the robot")
	d["scrap"] = 100
	ok(bool(Progress.buy(d, "gyro")["ok"]), "bought")
	no(bool(Progress.buy(d, "gyro")["ok"]), "and only once")
	eq(int(d["scrap"]), 60, "for its price")
	no(bool(Progress.set_part(d, "base", "gyro")["ok"]), "a head does not go in the base slot")


func test_bad_save_data_is_repaired() -> void:
	var d := {"scrap": -5, "owned": ["gyro", "gyro", "laser", 3], "build": {"head": "laser", "body": "fridge", "base": "jets", "tail": "x"},
		"courses": {"ramp": {"best": -1, "medals": ["gold", "platinum"], "finished": "yes"}, "moon": {}}, "stamps": ["x", {"course": "gap", "outcome": "fell"}], "next_run": "7", "tests": 3}
	Progress.sanitize(d)
	eq(int(d["scrap"]), 0, "negative scrap becomes zero")
	ok((d["owned"] as Array).count("gyro") == 1 and not (d["owned"] as Array).has("laser"), "owned parts: real ones, once")
	eq(d["build"], {"head": "", "body": "fridge", "base": ""}, "an unknown head and an unowned base are taken off; the extra slot dropped")
	eq(d["courses"]["ramp"], {"best": 0.0, "medals": ["gold"], "finished": false, "attempts": 0}, "a course record is repaired field by field")
	no(d["courses"].has("moon"), "an unknown course is dropped")
	eq((d["stamps"] as Array).size(), 1, "only real stamps are kept")
