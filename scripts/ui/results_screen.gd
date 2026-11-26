extends Screen
## The result of a test: a stamp that says what happened, the reason in a
## sentence, the stat that mattered, the medal and scrap really earned, and
## RETRY (straight back onto the course), CHANGE PARTS, or the next course.

const HEADINGS := {"finish": "FINISHED!", "tipped": "TIPPED OVER", "fell": "INTO THE GAP", "slid": "SLID BACK", "stuck": "STUCK", "battery": "BATTERY FLAT", "timeout": "TOO SLOW"}
## Which stat each kind of ending is about.
const STAT_FOR := {"tipped": "balance", "fell": "speed", "slid": "grip", "stuck": "grip", "battery": "battery", "timeout": "speed"}

var _t: float = 0.0
var _stamp: Control
var _session: RunSession


func _enter() -> void:
	App.set_state("RESULTS")
	var passed: Variant = screen_args.get("session")
	if not (passed is RunSession) or (passed as RunSession).run == null:
		App.go("garage", {})
		return
	_session = passed
	var run := _session.run
	var result := run.result()
	var banked := _session.finish(Save.data)   # already paid by the course: this only reads it back
	var won := str(result["outcome"]) == "finish"
	add_child(WorkshopBackdrop.new())
	var safe := UI.safe_area(18.0, 520.0)
	add_child(safe)
	var page := UI.scroll_page(safe, 10.0)
	var col: VBoxContainer = page["body"]
	var actions: VBoxContainer = page["actions"]

	var heading := UI.fit(UI.title(str(HEADINGS.get(str(result["outcome"]), "THE END")), 40, Pal.TEAL if won else Pal.CORAL_DEEP))
	heading.name = "Heading"
	col.add_child(heading)
	# the blueprint stamp: the robot as it ended, drawn in blueprint ink
	_stamp = Control.new()
	_stamp.name = "BlueprintStamp"
	_stamp.custom_minimum_size = Vector2(0, 150)
	_stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stamp.draw.connect(_draw_stamp.bind(str(result["outcome"])))
	col.add_child(_stamp)
	var reason := UI.label(str(result["reason"]), 16, Pal.INK, true)
	reason.name = "ReasonLabel"
	reason.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(reason)

	var card := UI.card(14.0, Pal.WHITE.lerp(Pal.PAPER, 0.3))
	card.name = "SummaryCard"
	col.add_child(card)
	var body := UI.vbox(6)
	card.add_child(body)
	var line := "%s: %.1f s" % [str(run.course["name"]), float(result["time"])] if won else "%s: %d%% of the way" % [str(run.course["name"]), int(float(result["progress"]) * 100.0)]
	var l1 := UI.label(line, 16, Pal.INK, true, HORIZONTAL_ALIGNMENT_LEFT)
	l1.name = "TimeLabel"
	body.add_child(l1)
	if won:
		var medal := str(result["medal"])
		var m := UI.label("%s medal%s" % [medal.capitalize(), "  NEW!" if (banked.get("new_medals", []) as Array).has(medal) else ""], 16, Pal.INK, true, HORIZONTAL_ALIGNMENT_LEFT)
		m.name = "MedalLabel"
		body.add_child(m)
		if bool(banked.get("best", false)):
			body.add_child(UI.label("A new best time!", 14, Pal.TEAL, true, HORIZONTAL_ALIGNMENT_LEFT))
	else:
		# the stat this kind of ending is about, so the fix is obvious
		var stat := str(STAT_FOR.get(str(result["outcome"]), "speed"))
		var r := Robot.ratings(run.robot)
		var shown := ("%d s" % int(r["battery"])) if stat == "battery" else ("%d of 10" % int(round(float(r[stat]))))
		var s := UI.label("This robot's %s: %s" % [stat, shown], 15, Pal.CORAL_DEEP, true, HORIZONTAL_ALIGNMENT_LEFT)
		s.name = "StatLabel"
		body.add_child(s)
		var none := UI.label("No medal this time - nothing lost either. The stamp goes on the garage wall.", 14, Pal.INK_SOFT, false, HORIZONTAL_ALIGNMENT_LEFT)
		none.name = "NoMedalLabel"
		none.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_child(none)
	var scrap := int(banked.get("scrap", 0))
	var sl := UI.label("+%d scrap (%d in all)%s" % [scrap, int(Save.data["scrap"]), "  %d bolts" % int(result["tokens"]) if int(result["tokens"]) > 0 else ""] if scrap > 0 else "No scrap this time.", 15, Pal.INK, true, HORIZONTAL_ALIGNMENT_LEFT)
	sl.name = "ScrapLabel"
	body.add_child(sl)

	var retry := UI.button("RETRY", "primary" if not won else "secondary", "retry")
	retry.name = "RetryButton"
	retry.custom_minimum_size.y = 62 if not won else 54
	retry.pressed.connect(_retry)
	var next := _next_course()
	if won and not next.is_empty():
		var go := UI.button("NEXT: %s" % str(GameData.course(next)["name"]).to_upper(), "primary", "play")
		go.name = "NextButton"
		go.custom_minimum_size.y = 62
		go.pressed.connect(func() -> void: App.go("garage", {"course": next}))
		actions.add_child(go)
	actions.add_child(retry)
	var parts := UI.button("Change parts", "secondary", "shirt")
	parts.name = "PartsButton"
	parts.pressed.connect(func() -> void: App.go("garage", {"course": _session.course_id}))
	actions.add_child(parts)
	if won:
		Audio.play("medal" if not (banked.get("new_medals", []) as Array).is_empty() else "tap")


func _next_course() -> String:
	var ids: Array = []
	for c in GameData.courses():
		ids.append(str(c["id"]))
	var i := ids.find(_session.course_id)
	if i >= 0 and i + 1 < ids.size() and Progress.course_open(Save.data, str(ids[i + 1])):
		return str(ids[i + 1])
	return ""


## RETRY: straight back onto the course with the same robot (well inside two seconds).
func _retry() -> void:
	var again := RunSession.new(_session.course_id, Progress.build(Save.data))
	var r := again.start(Save.data)
	if not bool(r["ok"]):
		App.go("garage", {"course": _session.course_id})
		return
	Audio.play("start")
	App.go("test", {"session": again})


func _process(delta: float) -> void:
	_t += delta
	if _stamp != null:
		_stamp.queue_redraw()


func _draw_stamp(outcome: String) -> void:
	var c := _stamp
	var r := Rect2(Vector2.ZERO, c.size)
	Draw.rounded_rect(c, r, Pal.BLUEPRINT, 10.0)
	for k in range(1, int(r.size.x / 18.0)):
		c.draw_line(Vector2(k * 18.0, 0), Vector2(k * 18.0, r.size.y), Draw.alpha(Pal.WHITE, 0.08), 1.0)
	for k in range(1, int(r.size.y / 18.0)):
		c.draw_line(Vector2(0, k * 18.0), Vector2(r.size.x, k * 18.0), Draw.alpha(Pal.WHITE, 0.08), 1.0)
	var u := r.size.y * 0.34
	var tilt := {"tipped": 1.25, "fell": 0.5, "slid": -0.35}.get(outcome, 0.0) as float
	var feet := Vector2(r.size.x * 0.33, r.size.y * 0.86 + (u * 0.4 if outcome == "fell" else 0.0))
	var wob := 0.0 if App.reduced_motion() else sin(_t * 4.0) * 0.05
	RobotArt.robot(c, feet, u, _session.build, {"ghost": true, "tilt": tilt + wob, "t": _t})
	var k := clampf(_t / 0.25, 0.0, 1.0)
	var word: String = {"finish": "PASSED", "tipped": "TIPPED", "fell": "PLOP", "slid": "WHEEE", "stuck": "STUCK", "battery": "FLAT", "timeout": "SLOW"}.get(outcome, "OOPS")
	RobotArt.stamp(c, Vector2(r.size.x * 0.72, r.size.y * 0.5), r.size.y * (0.62 - 0.2 * k), word, Pal.TEAL if outcome == "finish" else Pal.CORAL)
