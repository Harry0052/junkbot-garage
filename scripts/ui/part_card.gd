class_name PartCard
extends Button
## One part in the garage tray: its picture and name; a price tag when it is
## still in the shop; a tick when it is on the robot.

var part_id: String
var owned: bool = false
var fitted: bool = false
var _t: float = 0.0


func _init(p_id: String) -> void:
	part_id = p_id
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(88.0, 104.0 + 12.0 * (UI.text_scale - 1.0) / 0.15)
	clip_text = true
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())


func _process(delta: float) -> void:
	_t += delta
	if not App.reduced_motion():
		queue_redraw()


func _draw() -> void:
	var p := GameData.part(part_id)
	var r := Rect2(Vector2.ZERO, size)
	Draw.shadow(self, r, 12.0, Vector2(0, 3), 5.0, 0.16)
	Draw.rounded_rect(self, r, Pal.WHITE.lerp(Pal.PAPER, 0.3) if owned else Pal.PAPER_DEEP, 12.0)
	if fitted:
		Draw.rounded_outline(self, r.grow(-1.5), Pal.TEAL, 11.0, 3.5)
	# the part alone, on a little robot outline
	var slot := str(p["slot"])
	var build := {"head": "", "body": "", "base": ""}
	build[slot] = part_id
	var u := minf(size.x * 0.55, 54.0)
	var feet := Vector2(size.x * 0.5, size.y * 0.58)
	match slot:
		"head":
			feet.y += u * 0.95
		"body":
			feet.y += u * 0.42
	_draw_part(slot, feet, u)
	if UI.font_bold == null:
		return
	var label := str(p["name"])
	var px := UI.fs(12)
	var w := UI.font_bold.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	while w > size.x - 8.0 and px > 9:
		px -= 1
		w = UI.font_bold.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	draw_string(UI.font_bold, Vector2((size.x - w) * 0.5, size.y - 8.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Pal.INK if owned else Pal.INK_SOFT)
	if not owned:
		var price := "%d" % int(p["cost"])
		var ppx := UI.fs(13)
		var pw := UI.font_bold.get_string_size(price, HORIZONTAL_ALIGNMENT_LEFT, -1, ppx).x + 24.0
		var tag := Rect2(size.x - pw - 4.0, 4.0, pw, ppx + 8.0)
		Draw.rounded_rect(self, tag, Pal.YELLOW, 8.0)
		RobotArt.bolt(self, Vector2(tag.position.x + 10.0, tag.get_center().y), 6.0, 0.0)
		draw_string(UI.font_bold, Vector2(tag.position.x + 19.0, tag.position.y + ppx + 2.0), price, HORIZONTAL_ALIGNMENT_LEFT, -1, ppx, Pal.INK)
	elif fitted:
		var c := Vector2(size.x - 14.0, 14.0)
		draw_circle(c, 10.0, Pal.TEAL)
		draw_polyline(PackedVector2Array([c + Vector2(-5, 0), c + Vector2(-1, 4), c + Vector2(5, -4)]), Pal.WHITE, 2.5, true)


func _draw_part(slot: String, feet: Vector2, u: float) -> void:
	# the part routines draw around the origin: move it to where the part goes
	draw_set_transform(feet, 0.0, Vector2.ONE)
	match slot:
		"base":
			RobotArt._base(self, Vector2.ZERO, u, part_id, {"t": _t}, false)
		"body":
			RobotArt._body(self, Vector2.ZERO, u, part_id, float(GameData.part(part_id)["height"]) * u * 0.8, false)
		"head":
			RobotArt._head(self, Vector2.ZERO, u, part_id, float(GameData.part(part_id)["height"]) * u, _t, false, {})
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
