extends Screen
## The garage: the robot on its stand, the three slots, what it can do, the
## parts tray (with the shop in it), the course to test on, and TEST.
##
## Drag a part card onto the robot (it goes into its own slot) or tap it to
## fit it; tap a part on the robot to take it off. A robot with an empty slot
## cannot be tested: TEST says which slot is empty and the slot flashes
## (blueprint T01).

const DRAG_START := 12.0

var stage: Control
var course_id: String = "ramp"
var tab: String = "base"

var _cards: Dictionary = {}
var _tray: HBoxContainer
var _tabs: Dictionary = {}
var _course_buttons: Dictionary = {}
var _stats: Control
var _scrap: Label
var _note: Label
var _note_left: float = 0.0
var _flash: Dictionary = {}
var _press: Dictionary = {}
var _drag_at: Vector2 = Vector2.ZERO
var _t: float = 0.0
var _coach: Coach
var _leaving: bool = false
var _wobble: float = 0.0
var _wobble_v: float = 0.0


func _enter() -> void:
	App.set_state("HOME" if bool(Save.data["tutorial_complete"]) else "TUTORIAL")
	Audio.play_music("theme")
	course_id = str(screen_args.get("course", Progress.next_course(Save.data)))
	if course_id.is_empty() or not Progress.course_open(Save.data, course_id):
		course_id = "ramp"
	if not bool(Save.data["tutorial_complete"]):
		tab = "base"
	add_child(WorkshopBackdrop.new())
	stage = Control.new()
	stage.name = "RobotStage"
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage.draw.connect(_draw_stage)
	add_child(stage)

	var safe := UI.safe_area(12.0, 560.0)
	add_child(safe)
	var col := UI.vbox(8)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	safe.add_child(col)
	var top := UI.hbox(8)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(top)
	var back := UI.icon_button("home", 52.0, "secondary")
	back.name = "HomeButton"
	back.sound = "back"
	back.pressed.connect(func() -> void: _leave("home", {}))
	top.add_child(back)
	var title := UI.fit(UI.title("Garage", 28, Pal.INK))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	var wallet := UI.hbox(4)
	wallet.name = "Wallet"
	var bolt := Control.new()
	bolt.custom_minimum_size = Vector2(24, 24)
	bolt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bolt.draw.connect(func() -> void: RobotArt.bolt(bolt, Vector2(12, 12), 10.0, 0.0))
	wallet.add_child(bolt)
	_scrap = UI.label("", 19, Pal.INK, true)
	_scrap.name = "ScrapCount"
	wallet.add_child(_scrap)
	top.add_child(wallet)
	var trophies := UI.icon_button("trophy", 52.0, "secondary")
	trophies.name = "TrophiesButton"
	trophies.pressed.connect(func() -> void: _leave("trophies", {}))
	top.add_child(trophies)

	# the stage: an empty space the robot is drawn in
	var space := Control.new()
	space.name = "StageSpace"
	space.mouse_filter = Control.MOUSE_FILTER_IGNORE
	space.size_flags_vertical = Control.SIZE_EXPAND_FILL
	space.custom_minimum_size.y = 170.0
	col.add_child(space)

	_stats = Control.new()
	_stats.name = "Stats"
	_stats.custom_minimum_size = Vector2(0, 58.0 + 10.0 * (UI.text_scale - 1.0) / 0.15)
	_stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stats.draw.connect(_draw_stats)
	col.add_child(_stats)

	_note = UI.label("", 14, Pal.CORAL_DEEP, true)
	_note.name = "NoteLabel"
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.custom_minimum_size.y = UI.fs(14) * 2.4
	col.add_child(_note)

	var tabs := UI.hbox(6)
	tabs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(tabs)
	for slot in ["head", "body", "base"]:
		var b := UI.button(str(Robot.SLOT_NAMES[slot]), "secondary")
		b.name = "Tab%sButton" % str(slot).to_pascal_case()
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 44
		var s := str(slot)
		b.pressed.connect(func() -> void: _show_tab(s))
		tabs.add_child(b)
		_tabs[slot] = b
	_tray = UI.hbox(8)
	_tray.name = "Tray"
	var scroll := ScrollContainer.new()
	scroll.name = "TrayScroll"
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size.y = 112.0 + 12.0 * (UI.text_scale - 1.0) / 0.15
	scroll.add_child(_tray)
	col.add_child(scroll)

	var courses := UI.hbox(6)
	courses.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(courses)
	for c in GameData.courses():
		var cid := str(c["id"])
		var b := UI.button(str(c["name"]), "secondary")
		b.name = "Course%sButton" % cid.to_pascal_case()
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 48
		b.pressed.connect(func() -> void: _pick_course(cid))
		courses.add_child(b)
		_course_buttons[cid] = b
	var test := UI.button("TEST", "primary", "play")
	test.name = "TestButton"
	test.custom_minimum_size.y = 62
	test.sound = ""
	test.pressed.connect(_on_test)
	col.add_child(test)

	_coach = Coach.new()
	_coach.max_width = 250.0
	_coach.font_size = 16.0
	add_child(_coach)
	_show_tab(tab)
	_refresh()


func _show_tab(slot: String) -> void:
	tab = slot
	for child in _tray.get_children():
		_tray.remove_child(child)
		child.queue_free()
	_cards.clear()
	for p in GameData.part_list():
		if str(p["slot"]) != slot:
			continue
		var id := str(p["id"])
		var card := PartCard.new(id)
		card.name = "Part%s" % id.to_pascal_case()
		card.pressed.connect(func() -> void: _on_card(id))
		_tray.add_child(card)
		_cards[id] = card
	for s in _tabs:
		(_tabs[s] as KitButton).set_kind("accent" if s == slot else "secondary")
	_refresh()


func _refresh() -> void:
	var d := Save.data
	_scrap.text = str(int(d["scrap"]))
	var build := Progress.build(d)
	for id in _cards:
		var card: PartCard = _cards[id]
		card.owned = Progress.owns(d, id)
		card.fitted = str(build.get(tab, "")) == id
		card.queue_redraw()
	for cid in _course_buttons:
		var b: KitButton = _course_buttons[cid]
		var open := Progress.course_open(d, cid)
		var medal := Progress.best_medal(d, cid)
		var short: String = str({"ramp": "Ramp", "gap": "Gap", "push": "Crate"}.get(cid, str(GameData.course(cid)["name"])))
		var text := str(short) if open else "Locked"
		if not medal.is_empty():
			text = "%s: %s" % [str(short), medal]
		if b.text != text:
			b.text = text
		b.set_kind("primary" if cid == course_id else ("secondary" if open else "ghost"))
	_stats.queue_redraw()


# ---- the robot stage ---------------------------------------------------------------------------
func _stage_rect() -> Rect2:
	var space := find_child("StageSpace", true, false) as Control
	return space.get_global_rect() if space != null else Rect2(0, 80, 390, 260)


func robot_feet() -> Vector2:
	var r := _stage_rect()
	return Vector2(r.get_center().x, r.end.y - 14.0)


func robot_scale() -> float:
	var r := _stage_rect()
	return clampf(minf(r.size.y / 2.3, r.size.x / 2.2), 60.0, 150.0)


func slot_rects() -> Dictionary:
	return RobotArt.slot_rects(robot_feet(), robot_scale(), Progress.build(Save.data))


func _draw_stage() -> void:
	var feet := robot_feet()
	var u := robot_scale()
	# the stand
	Draw.rounded_rect(stage, Rect2(feet.x - u * 0.9, feet.y, u * 1.8, 12.0), Pal.METAL, 6.0)
	var build := Progress.build(Save.data)
	var rects := slot_rects()
	# while a card is dragged, its slot lights up
	if not _press.is_empty() and bool(_press["dragging"]):
		var slot := str(GameData.part(str(_press["part"]))["slot"])
		Draw.rounded_rect(stage, (rects[slot] as Rect2).grow(6.0), Draw.alpha(Pal.TEAL, 0.25), 12.0)
	for slot in _flash:
		var k := clampf(float(_flash[slot]), 0.0, 1.0)
		Draw.rounded_rect(stage, (rects[slot] as Rect2).grow(6.0), Draw.alpha(Pal.CORAL, 0.45 * k), 12.0)
	RobotArt.robot(stage, feet, u, build, {"t": _t, "tilt": _wobble * 0.15, "head_lag": _wobble * 0.25, "spin": _t * 2.0})
	if not _press.is_empty() and bool(_press["dragging"]):
		var p := GameData.part(str(_press["part"]))
		var ghost := {"head": "", "body": "", "base": ""}
		ghost[str(p["slot"])] = str(_press["part"])
		Draw.ellipse(stage, _drag_at + Vector2(0, 10), Vector2(u * 0.4, u * 0.08), Draw.alpha(Pal.SHADOW, 0.2), 14)
		stage.draw_set_transform(_drag_at, 0.0, Vector2.ONE)
		match str(p["slot"]):
			"base":
				RobotArt._base(stage, Vector2.ZERO, u * 0.8, str(_press["part"]), {"t": _t}, false)
			"body":
				RobotArt._body(stage, Vector2.ZERO, u * 0.8, str(_press["part"]), float(p["height"]) * u * 0.8, false)
			"head":
				RobotArt._head(stage, Vector2.ZERO, u * 0.8, str(_press["part"]), float(p["height"]) * u * 0.8, _t, false, {})
		stage.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func ci_label(at: Vector2, text: String) -> void:
	if UI.font_bold == null:
		return
	var px := UI.fs(11)
	var w := UI.font_bold.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	stage.draw_string(UI.font_bold, Vector2(at.x - w * 0.5, at.y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Pal.INK_SOFT)


## Speed, grip and balance as bars with their own symbols, and the battery in seconds.
func _draw_stats() -> void:
	var c := _stats
	var build := Progress.build(Save.data)
	var complete := bool(Robot.check(build, GameData.parts())["ok"])
	var s := Robot.stats(build, GameData.parts(), GameData.tuning())
	var r := Robot.ratings(s)
	var names := [["speed", "Speed"], ["grip", "Grip"], ["balance", "Balance"]]
	var w := c.size.x / 4.0
	var px := UI.fs(13)
	for i in 3:
		var key := str(names[i][0])
		var x := float(i) * w + 4.0
		if UI.font_bold != null:
			c.draw_string(UI.font_bold, Vector2(x, px), str(names[i][1]), HORIZONTAL_ALIGNMENT_LEFT, -1, px, Pal.INK)
		var bar := Rect2(x, px + 10.0, w - 14.0, 12.0)
		Draw.rounded_rect(c, bar, Draw.alpha(Pal.INK, 0.12), 6.0)
		if complete:
			var k := float(r[key]) / 10.0
			Draw.rounded_rect(c, Rect2(bar.position, Vector2(maxf(bar.size.y, bar.size.x * k), bar.size.y)), [Pal.CORAL, Pal.TEAL, Pal.YELLOW_DEEP][i], 6.0)
			# notches every 2 points, so a bar can be read without its colour
			for n in range(1, 5):
				c.draw_line(Vector2(bar.position.x + bar.size.x * float(n) / 5.0, bar.position.y), Vector2(bar.position.x + bar.size.x * float(n) / 5.0, bar.end.y), Draw.alpha(Pal.WHITE, 0.6), 1.5)
	if UI.font_bold != null:
		var x := 3.0 * w + 4.0
		c.draw_string(UI.font_bold, Vector2(x, px), "Battery", HORIZONTAL_ALIGNMENT_LEFT, -1, px, Pal.INK)
		var bpx := UI.fs(18)
		c.draw_string(UI.font_bold, Vector2(x, px + 10.0 + bpx), ("%d s" % int(r["battery"])) if complete else "-", HORIZONTAL_ALIGNMENT_LEFT, -1, bpx, Pal.INK)


# ---- touches ---------------------------------------------------------------------------------
func _input(event: InputEvent) -> void:
	if _leaving or App.modal_count() > 0 or App.state == "PAUSED":
		return
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed and _press.is_empty():
			for id in _cards:
				var card: PartCard = _cards[id]
				if card.owned and card.get_global_rect().has_point(touch.position):
					_press = {"index": touch.index, "part": str(id), "from": touch.position, "dragging": false}
			if _press.is_empty() and _stage_rect().has_point(touch.position):
				_tap_robot(touch.position)
		elif not touch.pressed and not _press.is_empty() and touch.index == int(_press["index"]):
			var press := _press
			_press = {}
			if bool(press["dragging"]):
				if _stage_rect().grow(20.0).has_point(touch.position):
					_fit(str(press["part"]))
				else:
					Audio.play("back")
				stage.queue_redraw()
	elif event is InputEventScreenDrag and not _press.is_empty():
		var drag := event as InputEventScreenDrag
		if drag.index != int(_press["index"]):
			return
		if not bool(_press["dragging"]) and drag.position.distance_to(_press["from"]) > DRAG_START:
			_press["dragging"] = true
			Audio.play("pick")
		if bool(_press["dragging"]):
			_drag_at = drag.position + Vector2(0, -30.0)
			stage.queue_redraw()


## A tap on a part of the robot takes it off (after the first test: the guide needs it on).
func _tap_robot(at: Vector2) -> void:
	if not bool(Save.data["tutorial_complete"]):
		return
	var rects := slot_rects()
	for slot in ["head", "base", "body"]:
		if (rects[slot] as Rect2).has_point(at) and not str(Progress.build(Save.data).get(slot, "")).is_empty():
			Progress.set_part(Save.data, str(slot), "")
			Audio.play("unfit")
			App.haptic(10)
			say("%s taken off. Pick a new one from the tray." % str(Robot.SLOT_NAMES[slot]), false)
			_show_tab(str(slot))
			Save.commit()
			return


func _on_card(id: String) -> void:
	if not Progress.owns(Save.data, id):
		_offer(id)
		return
	_fit(id)


func _fit(id: String) -> void:
	var p := GameData.part(id)
	var slot := str(p["slot"])
	var r := Progress.set_part(Save.data, slot, id)
	if not bool(r["ok"]):
		say(str(r["text"]))
		return
	Audio.play("fit")
	App.haptic(15)
	_note.text = ""
	_note_left = 0.0
	_wobble_v += 3.0
	_flash.erase(slot)
	Save.commit()
	_refresh()


func _offer(id: String) -> void:
	var p := GameData.part(id)
	var sure: bool = await App.confirm("Buy the %s?" % str(p["name"]), "%s It costs %d scrap; you have %d." % [str(p["blurb"]), int(p["cost"]), int(Save.data["scrap"])], "Buy", "Not now")
	if not sure:
		return
	var r := Progress.buy(Save.data, id)
	if not bool(r["ok"]):
		say(str(r["text"]))
		return
	Audio.play("buy")
	App.haptic(25)
	Save.flush()
	_fit(id)


func _pick_course(cid: String) -> void:
	if not Progress.course_open(Save.data, cid):
		say(Progress.locked_text(cid))
		return
	course_id = cid
	Audio.play("tap")
	_refresh()


func _on_test() -> void:
	if _leaving:
		return
	var session := RunSession.new(course_id, Progress.build(Save.data))
	var r := session.start(Save.data)
	if not bool(r["ok"]):
		say(str(r["text"]))
		for slot in r.get("missing", []):
			_flash[slot] = 1.6
		if not (r.get("missing", []) as Array).is_empty():
			_show_tab(str(r["missing"][0]))
		return
	Audio.play("start")
	Save.flush()
	_leave("test", {"session": session})


func say(text: String, with_sound: bool = true) -> void:
	if with_sound:
		Audio.play("nope")
		App.haptic(20)
	_note.text = text
	_note_left = 4.0


func _leave(screen: String, args: Dictionary) -> void:
	if _leaving:
		return
	_leaving = true
	App.go(screen, args)


func on_back() -> bool:
	_leave("home", {})
	return true


func _process(delta: float) -> void:
	_t += delta
	for slot in _flash.keys():
		_flash[slot] = float(_flash[slot]) - delta
		if float(_flash[slot]) <= 0.0:
			_flash.erase(slot)
	if _note_left > 0.0:
		_note_left -= delta
		if _note_left <= 0.0:
			_note.text = ""
	# the robot jiggles when a part goes on
	_wobble_v += (-90.0 * _wobble - 6.0 * _wobble_v) * delta
	_wobble += _wobble_v * delta
	if App.reduced_motion():
		_wobble = 0.0
	stage.queue_redraw()
	_update_coach()


## The first visit: put a base on, then TEST.
func _update_coach() -> void:
	if App.state != "TUTORIAL" or not _press.is_empty():
		_coach.hide_hint()
		return
	var build := Progress.build(Save.data)
	if str(build.get("base", "")).is_empty():
		var card: PartCard = _cards.get("treads")
		if card == null:
			_coach.hide_hint()
			return
		_coach.path_to = (slot_rects()["base"] as Rect2).get_center() + Vector2(0, 30.0)
		# the words sit at the top of the stage, clear of the tray and the slot
		var anchor := card.get_global_rect().get_center()
		_coach.gap = _stage_rect().position.y + 2.0 - anchor.y
		_coach.show_hint("Drag the Tank Treads under the robot", anchor, "path", "below")
		return
	var test := find_child("TestButton", true, false) as Control
	if test != null:
		_coach.gap = 50.0
		_coach.show_hint("Now press TEST to try it on the course", test.get_global_rect().get_center(), "tap", "above")
