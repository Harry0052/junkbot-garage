extends Screen
## The test course: the robot runs by itself for up to 15 seconds; the one
## control is BOOST. The run is TestRun, stepped at a fixed 1/60 s; this
## screen draws it with a camera that follows the robot, and hands the ending
## to the results (with its reason) after the stamp has landed.

var session: RunSession
var sim: TestRun
var autoplay: bool = false

var _clock := SimClock.new()
var _burst: Burst
var _boost: KitButton
var _timer: Control
var _view: Control
var _cam: float = 0.0
var _cam_y: float = 0.0
var _ready_left: float = 0.6
var _done_left: float = -1.0
var _leaving: bool = false
var _t: float = 0.0
var _head_lag: float = 0.0
var _head_lag_v: float = 0.0
var _stamp_t: float = 0.0
var _coach: Coach
var _float_host: Control


func _enter() -> void:
	var passed: Variant = screen_args.get("session")
	if not (passed is RunSession) or (passed as RunSession).run == null:
		_leaving = true
		App.go("garage", {})
		return
	session = passed
	sim = session.run
	App.set_state("TUTORIAL" if not bool(Save.data["tutorial_complete"]) else "PLAYING")
	Audio.play_music("theme")
	add_child(WorkshopBackdrop.new())
	_view = Control.new()
	_view.name = "Course"
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_view.draw.connect(_draw_course)
	add_child(_view)
	_burst = Burst.new()
	add_child(_burst)
	_float_host = Control.new()
	_float_host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_float_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_float_host)

	var safe := UI.safe_area(12.0, 560.0)
	add_child(safe)
	var col := UI.vbox(8)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	safe.add_child(col)
	var top := UI.hbox(8)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(top)
	var title := UI.fit(UI.label(str(sim.course["name"]), 20, Pal.INK, true, HORIZONTAL_ALIGNMENT_LEFT))
	title.name = "CourseName"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	var pause := UI.icon_button("pause", 52.0, "secondary")
	pause.name = "PauseButton"
	pause.pressed.connect(func() -> void: App.pause())
	top.add_child(pause)
	_timer = Control.new()
	_timer.name = "TimerBar"
	_timer.custom_minimum_size = Vector2(0, 40.0)
	_timer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_timer.draw.connect(_draw_timer)
	col.add_child(_timer)
	var tip := UI.label(str(sim.course.get("tip", "")), 14, Pal.INK_SOFT, true)
	tip.name = "CourseTip"
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(tip)
	col.add_child(UI.spacer(true))
	var row := UI.hbox(8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.alignment = BoxContainer.ALIGNMENT_END
	col.add_child(row)
	_boost = UI.button("BOOST", "accent", "skip")
	_boost.name = "BoostButton"
	_boost.custom_minimum_size = Vector2(190, 76)
	_boost.sound = ""
	_boost.pressed.connect(_on_boost)
	row.add_child(_boost)
	_coach = Coach.new()
	_coach.max_width = 240.0
	_coach.font_size = 16.0
	add_child(_coach)
	_cam = _target_cam()


func _on_boost() -> void:
	if sim.boost():
		Audio.play({"burst": "boost", "hop": "boing", "jet": "jet"}.get(str(sim.robot["boost"]), "boost"))
		App.haptic(25)
		_burst.dust(_to_screen(Vector2(sim.x, sim.y)), Pal.YELLOW, 10)
	else:
		Audio.play("nope")


# ---- the camera and the mapping -------------------------------------------------------------
func scale_px() -> float:
	return clampf(minf(App.viewport_size().x / 5.6, App.viewport_size().y / 11.0), 40.0, 110.0)


## Where height 0 is on screen: low down, rising with the robot so a climb stays in view.
func _ground_y() -> float:
	return App.viewport_size().y * 0.74 + _cam_y * scale_px()


func _target_cam() -> float:
	return sim.x - App.viewport_size().x / scale_px() * 0.38


func _to_screen(p: Vector2) -> Vector2:
	var u := scale_px()
	return Vector2((p.x - _cam) * u, _ground_y() - p.y * u)


# ---- every frame -------------------------------------------------------------------------------
func _process(delta: float) -> void:
	if _leaving or sim == null:
		return
	_t += delta
	_cam = lerpf(_cam, _target_cam(), clampf(delta * 6.0, 0.0, 1.0))
	_cam_y = lerpf(_cam_y, clampf(sim.y, -1.0, 6.0) * 0.8, clampf(delta * 4.0, 0.0, 1.0))
	if _ready_left > 0.0:
		_ready_left -= delta
	elif _done_left >= 0.0:
		_done_left -= delta
		_stamp_t += delta
		if _done_left < 0.0:
			_leaving = true
			App.go("results", {"session": session})
	else:
		for i in _clock.advance(delta):
			if autoplay:
				var at := float(sim.course["boost_at"].get(str(sim.robot["boost"]), INF))
				if sim.boosts_used == 0 and sim.x >= at:
					_on_boost()
			sim.step()
			for e in sim.events:
				_on_event(e)
			sim.events.clear()
			if sim.dead:
				break
		if sim.dead and _done_left < 0.0:
			_finish()
	# the head lags behind the body on a spring: the wobble you can see
	var push := sim.lean_v * 0.02 if sim.grounded else 0.0
	_head_lag_v += (-120.0 * _head_lag - 8.0 * _head_lag_v) * delta + push
	_head_lag += _head_lag_v * delta
	if App.reduced_motion():
		_head_lag = 0.0
	_boost.disabled = not sim.can_boost()
	_boost.text = "BOOST x%d" % sim.boosts_left if sim.boosts_left > 0 else "NO BOOST"
	_view.queue_redraw()
	_timer.queue_redraw()
	if App.state == "TUTORIAL" and not sim.dead and sim.can_boost() and _ready_left <= 0.0:
		_coach.gap = 50.0
		_coach.show_hint("Tap BOOST for a burst!", _boost.get_global_rect().get_center(), "tap", "above")
	else:
		_coach.hide_hint()


func _on_event(e: Dictionary) -> void:
	match str(e["type"]):
		"token":
			Audio.play("bolt")
			var tk: Array = sim.course["tokens"][int(e["index"])]
			var at := _to_screen(Vector2(float(tk[0]), float(tk[1])))
			_burst.sparkle(at, Pal.YELLOW, 8)
			Fx.float_text(_float_host, at + Vector2(0, -20), "+bolt", Pal.YELLOW_DEEP, 18.0, 36.0, Pal.PAPER)
		"land":
			if float(e["impact"]) > 2.0:
				Audio.play("clang")
				App.haptic(15)
				_burst.dust(_to_screen(Vector2(sim.x, sim.y)), Pal.CARD_DEEP, 8)
		"takeoff":
			Audio.play("whoosh")
		"bump":
			Audio.play("clang")
		"battery_out":
			Audio.play("powerdown")


func _finish() -> void:
	session.finish(Save.data)
	if not bool(Save.data["tutorial_complete"]):
		Save.data["tutorial_complete"] = true
	Save.flush()
	_done_left = 1.4
	_stamp_t = 0.0
	if sim.outcome == "finish":
		Audio.play("finish")
		App.haptic(30)
		_burst.confetti(_to_screen(Vector2(sim.x, sim.y + 1.0)), [Pal.YELLOW, Pal.CORAL, Pal.TEAL, Pal.WHITE], 40)
	else:
		Audio.play("crash" if sim.outcome in ["tipped", "fell"] else "sad")
		App.haptic(40)
		if sim.outcome in ["tipped", "fell"]:
			_burst.emit(_to_screen(Vector2(sim.x, sim.y + 0.5)), 10, [Pal.METAL, Pal.YELLOW, Pal.CORAL], 260.0, 0.8)


# ---- drawing -------------------------------------------------------------------------------------
func _draw_course() -> void:
	var u := scale_px()
	var vp := App.viewport_size()
	var bottom := vp.y
	RobotArt.ground(_view, sim.course, _to_screen, bottom)
	# the finish
	if str(sim.course["kind"]) == "push":
		var z0 := _to_screen(Vector2(float(sim.course["finish"]), 0.0))
		var z1 := _to_screen(Vector2(float(sim.course["finish"]) + 2.5, 0.0))
		for k in 6:
			var x := lerpf(z0.x, z1.x, float(k) / 6.0)
			_view.draw_rect(Rect2(x, z0.y - 6.0, (z1.x - z0.x) / 12.0, 6.0), Pal.YELLOW)
		Draw.dashed_line(_view, z0, z0 + Vector2(0, -u * 1.6), Pal.INK, 3.0, 8.0, 6.0)
	else:
		var fx := float(sim.course["finish"])
		RobotArt.flag(_view, _to_screen(Vector2(fx, sim.ground(fx)["y"])), u * 1.6, _t)
	# bolts
	for i in (sim.course["tokens"] as Array).size():
		if sim.tokens.has(i):
			continue
		var tk: Array = sim.course["tokens"][i]
		RobotArt.bolt(_view, _to_screen(Vector2(float(tk[0]), float(tk[1]))), u * 0.2, _t)
	# the crate
	if sim.course.has("crate"):
		var sz := float(sim.course["crate"]["size"])
		var c := _to_screen(Vector2(sim.crate_x - sz * 0.5, 0.0))
		RobotArt.crate(_view, Rect2(c.x, c.y - sz * u, sz * u, sz * u))
	# the robot: leaning with its body, the head on its spring
	var feet := _to_screen(Vector2(sim.x, sim.y))
	var tilt := -(sim.angle + sim.lean)
	var look := {"t": _t, "tilt": tilt, "head_lag": _head_lag, "spin": sim.x * 4.0, "jet_on": sim.boost_t > 0.0 and str(sim.robot["boost"]) == "jet", "toast": sim.boost_t > 0.0}
	RobotArt.robot(_view, feet, u * 0.9, session.build, look)
	# the stamp when it ends
	if sim.dead and _ready_left <= 0.0:
		var k := clampf(_stamp_t / 0.18, 0.0, 1.0)
		var r := u * (2.4 - 1.0 * k)
		var word: String = {"finish": "FINISH!", "tipped": "TIPPED!", "fell": "PLOP!", "slid": "WHEEE...", "stuck": "STUCK!", "battery": "FLAT!", "timeout": "TOO SLOW"}.get(sim.outcome, "OOPS")
		RobotArt.stamp(_view, Vector2(vp.x * 0.5, vp.y * 0.36), r, word, Pal.TEAL if sim.outcome == "finish" else Pal.CORAL_DEEP)


func _draw_timer() -> void:
	var c := _timer
	var limit := float(GameData.tuning()["time_limit"])
	var k := clampf(sim.time / limit, 0.0, 1.0)
	var bar := Rect2(0, c.size.y - 16.0, c.size.x, 14.0)
	Draw.rounded_rect(c, bar, Draw.alpha(Pal.INK, 0.14), 7.0)
	if k > 0.0:
		Draw.rounded_rect(c, Rect2(bar.position, Vector2(maxf(bar.size.y, bar.size.x * (1.0 - k)), bar.size.y)), Pal.TEAL if k < 0.7 else Pal.CORAL, 7.0)
	var m: Dictionary = sim.course["medals"]
	for key in ["gold", "silver"]:
		var x := bar.size.x * (1.0 - float(m[key]) / limit)
		c.draw_circle(Vector2(x, bar.get_center().y), 6.0, Pal.MEDAL[key])
		Draw.ring(c, Vector2(x, bar.get_center().y), 6.0, Pal.INK, 1.5)
	if UI.font_bold != null:
		var px := UI.fs(16)
		c.draw_string(UI.font_bold, Vector2(0, bar.position.y - 4.0), "%.1f s" % maxf(0.0, limit - sim.time), HORIZONTAL_ALIGNMENT_LEFT, -1, px, Pal.INK)
		var t := "bolts %d/%d  battery %d s" % [sim.tokens.size(), (sim.course["tokens"] as Array).size(), int(ceil(sim.battery))]
		var w := UI.font_bold.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, UI.fs(13)).x
		c.draw_string(UI.font_bold, Vector2(c.size.x - w, bar.position.y - 4.0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, UI.fs(13), Pal.INK_SOFT)


# ---- the pause menu -------------------------------------------------------------------------------
## Start over: a fresh run of the same robot on the same course (a reset run: blueprint T03).
func restart() -> void:
	if _leaving:
		return
	_leaving = true
	session.finish(Save.data)
	var again := RunSession.new(session.course_id, session.build)
	if bool(again.start(Save.data)["ok"]):
		App.go("test", {"session": again})
	else:
		App.go("garage", {})


func leave_to_home() -> void:
	if _leaving:
		return
	_leaving = true
	App.go("garage", {"course": session.course_id})
