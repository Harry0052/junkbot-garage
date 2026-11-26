extends Screen
## The trophy shelf: each course's medals and best time, and the wall of
## blueprint stamps that failed tests leave behind.

func _enter() -> void:
	App.set_state("HOME")
	add_child(WorkshopBackdrop.new())
	var safe := UI.safe_area(14.0, 560.0)
	add_child(safe)
	var col := UI.vbox(10)
	safe.add_child(col)
	var top := UI.hbox(8)
	col.add_child(top)
	var back := UI.icon_button("back", 52.0, "secondary")
	back.name = "BackButton"
	back.sound = "back"
	back.pressed.connect(func() -> void: App.go("garage", {}))
	top.add_child(back)
	var title := UI.fit(UI.title("Trophy shelf", 28, Pal.INK))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	var list := UI.vbox(10)
	list.name = "ShelfList"
	col.add_child(UI.scroll(list))
	var count := UI.label("%d of %d medals" % [Progress.medal_count(Save.data), GameData.courses().size() * 3], 17, Pal.INK, true, HORIZONTAL_ALIGNMENT_LEFT)
	count.name = "MedalCount"
	list.add_child(count)
	for c in GameData.courses():
		var cid := str(c["id"])
		var rec := Progress.record(Save.data, cid)
		var card := UI.card(12.0, Pal.WHITE.lerp(Pal.PAPER, 0.3), false)
		card.name = "Shelf%s" % cid.to_pascal_case()
		var row := UI.hbox(10)
		card.add_child(row)
		var medals := Control.new()
		medals.custom_minimum_size = Vector2(110, 44)
		medals.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var got: Array = rec["medals"]
		medals.draw.connect(func() -> void:
			for i in 3:
				var m: String = Progress.MEDALS[i]
				var at := Vector2(20.0 + float(i) * 36.0, 22.0)
				if got.has(m):
					medals.draw_circle(at, 15.0, Pal.MEDAL[m])
					Draw.ring(medals, at, 15.0, Pal.INK, 2.0)
					Draw.star(medals, at, 8.0, Pal.WHITE)
				else:
					Draw.ring(medals, at, 15.0, Draw.alpha(Pal.INK, 0.25), 2.0))
		row.add_child(medals)
		var text := UI.vbox(0)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(text)
		text.add_child(UI.label(str(c["name"]), 17, Pal.INK, true, HORIZONTAL_ALIGNMENT_LEFT))
		var best := float(rec["best"])
		var sub := ("Best %.1f s, %d tests" % [best, int(rec["attempts"])]) if best > 0.0 else ("%d tests, not finished yet" % int(rec["attempts"]) if Progress.course_open(Save.data, cid) else Progress.locked_text(cid))
		var sl := UI.label(sub, 14, Pal.INK_SOFT, false, HORIZONTAL_ALIGNMENT_LEFT)
		sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.add_child(sl)
		list.add_child(card)
	list.add_child(UI.label("THE WALL OF GLORIOUS FAILURES", 13, Pal.INK_SOFT, true, HORIZONTAL_ALIGNMENT_LEFT))
	var stamps: Array = Save.data["stamps"]
	if stamps.is_empty():
		var none := UI.label("No failed tests yet. Every robot that tips, slides or plops into a gap leaves its blueprint here.", 14, Pal.INK_SOFT, false, HORIZONTAL_ALIGNMENT_LEFT)
		none.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		list.add_child(none)
	else:
		var grid := GridContainer.new()
		grid.name = "StampWall"
		grid.columns = 3
		grid.add_theme_constant_override("h_separation", 6)
		grid.add_theme_constant_override("v_separation", 6)
		list.add_child(grid)
		for i in range(stamps.size() - 1, -1, -1):
			var st: Dictionary = stamps[i]
			var tile := Control.new()
			tile.custom_minimum_size = Vector2(100, 100)
			tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
			tile.draw.connect(func() -> void:
				var r := Rect2(Vector2.ZERO, tile.size)
				Draw.rounded_rect(tile, r, Pal.BLUEPRINT, 8.0)
				var build := {"head": str(st.get("head", "")), "body": str(st.get("body", "")), "base": str(st.get("base", ""))}
				var outcome := str(st.get("outcome", ""))
				RobotArt.robot(tile, Vector2(r.size.x * 0.4, r.size.y * 0.85), r.size.y * 0.26, build, {"ghost": true, "tilt": {"tipped": 1.2, "fell": 0.4, "slid": -0.3}.get(outcome, 0.0)})
				var word: String = {"tipped": "TIPPED", "fell": "PLOP", "slid": "WHEEE", "stuck": "STUCK", "battery": "FLAT", "timeout": "SLOW"}.get(outcome, "OOPS")
				RobotArt.stamp(tile, Vector2(r.size.x * 0.68, r.size.y * 0.32), r.size.y * 0.26, word, Pal.CORAL))
			grid.add_child(tile)


func on_back() -> bool:
	App.go("garage", {})
	return true
