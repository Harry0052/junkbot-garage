extends Screen
## Home: the title, the robot on the bench waving, one big PLAY / CONTINUE,
## how many medals, and the settings.

var _robot: Control
var _t: float = 0.0


func _enter() -> void:
	App.set_state("HOME")
	Audio.play_music("theme")
	add_child(WorkshopBackdrop.new())
	_robot = Control.new()
	_robot.name = "HomeRobot"
	_robot.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_robot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_robot.draw.connect(_draw_robot)
	add_child(_robot)
	var safe := UI.safe_area(20.0, 520.0)
	add_child(safe)
	var col := UI.vbox(8)
	safe.add_child(col)
	var top := UI.hbox(8)
	col.add_child(top)
	var badge := UI.card(0.0, Draw.alpha(Pal.WHITE, 0.9), false)
	badge.name = "MedalBadge"
	var bsb := badge.get_theme_stylebox("panel") as StyleBoxFlat
	bsb.set_corner_radius_all(26)
	bsb.content_margin_left = 14
	bsb.content_margin_right = 16
	bsb.content_margin_top = 8
	bsb.content_margin_bottom = 8
	var count := UI.label("%d of %d medals" % [Progress.medal_count(Save.data), GameData.courses().size() * 3], 16, Pal.INK, true)
	count.name = "MedalCount"
	badge.add_child(count)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(badge)
	top.add_child(UI.spacer(true))
	var settings := UI.icon_button("gear", 52.0, "secondary")
	settings.name = "SettingsButton"
	settings.pressed.connect(func() -> void: Panels.open_settings())
	top.add_child(settings)
	var logo := UI.vbox(0)
	logo.name = "Logo"
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(logo)
	var t1 := UI.fit(UI.title("JUNKBOT", 64.0 / UI.text_scale, Pal.METAL))
	logo.add_child(UI.snug(t1, 0.82))
	var t2 := UI.fit(UI.title("GARAGE", 56.0 / UI.text_scale, Pal.CORAL))
	logo.add_child(UI.snug(t2, 0.82))
	var tag := UI.label("Build it from junk. See if it survives.", 16, Pal.INK, true)
	tag.name = "Tagline"
	tag.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(tag)
	col.add_child(UI.spacer(true))
	var line := UI.label(_progress_line(), 15, Pal.INK, true)
	line.name = "ProgressLine"
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(line)
	var play := UI.button("CONTINUE" if Progress.has_played(Save.data) else "PLAY", "primary", "play")
	play.name = "PlayButton"
	play.custom_minimum_size.y = 68
	play.pressed.connect(func() -> void: App.go("garage", {}))
	col.add_child(play)
	Fx.rise_in(play, 0.05)


func _progress_line() -> String:
	if not Progress.has_played(Save.data):
		return "A robot with no legs is waiting on the bench."
	var next := Progress.next_course(Save.data)
	if next.is_empty():
		return "Gold on every course. A true junk genius!"
	return "Next: %s. %d scrap in the tin." % [str(GameData.course(next)["name"]), int(Save.data["scrap"])]


func _process(delta: float) -> void:
	_t += delta
	_robot.queue_redraw()


func _draw_robot() -> void:
	var vp := App.viewport_size()
	var tag := find_child("Tagline", true, false) as Control
	var line := find_child("ProgressLine", true, false) as Control
	if tag == null or line == null:
		return
	var top := tag.get_global_rect().end.y + 10.0
	var bottom := line.get_global_rect().position.y - 16.0
	var u := clampf((bottom - top) / 2.4, 50.0, 140.0)
	var feet := Vector2(vp.x * 0.5, bottom)
	Draw.rounded_rect(_robot, Rect2(feet.x - u, feet.y, u * 2.0, 10.0), Pal.METAL, 5.0)
	var sway := 0.0 if App.reduced_motion() else sin(_t * 1.6) * 0.06
	RobotArt.robot(_robot, feet, u, Progress.build(Save.data), {"t": _t, "tilt": sway, "head_lag": -sway * 1.5, "spin": _t})


func on_back() -> bool:
	return false
