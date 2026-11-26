class_name RobotArt
extends RefCounted
## The robots and their world, drawn with plain shapes: cardboard and tin,
## sticker labels and googly eyes. `feet` is the point between the robot's
## feet on the ground, `u` is pixels per metre. Parts stack up from the feet:
## base, body, head; the whole robot leans by `tilt` (radians) and the head
## lags behind on a spring (`head_lag`).

## The whole robot. look: tilt, head_lag, t, ghost (a blueprint outline), spin (wheels), crushed.
static func robot(ci: CanvasItem, feet: Vector2, u: float, build: Dictionary, look: Dictionary = {}) -> void:
	var parts := GameData.parts()
	var base: Dictionary = parts.get(str(build.get("base", "")), {})
	var body: Dictionary = parts.get(str(build.get("body", "")), {})
	var head: Dictionary = parts.get(str(build.get("head", "")), {})
	var tilt := float(look.get("tilt", 0.0))
	var ghost := bool(look.get("ghost", false))
	var t := float(look.get("t", 0.0))
	# shadow
	if not ghost:
		Draw.ellipse(ci, feet + Vector2(0, u * 0.03), Vector2(u * 0.55, u * 0.08), Draw.alpha(Pal.SHADOW, 0.18), 16)
	ci.draw_set_transform(feet, tilt, Vector2.ONE)
	var o := Vector2.ZERO
	var bh := float(base.get("height", 0.3)) * u
	var dh := float(body.get("height", 0.6)) * u
	var hh := float(head.get("height", 0.3)) * u
	if not base.is_empty():
		_base(ci, o, u, str(base["id"]), look, ghost)
	else:
		_empty(ci, Rect2(-u * 0.5, -u * 0.3, u * 1.0, u * 0.3), "BASE", u, ghost)
	var body_bottom := o + Vector2(0, -bh)
	if not body.is_empty():
		_body(ci, body_bottom, u, str(body["id"]), dh, ghost)
	else:
		_empty(ci, Rect2(-u * 0.38, -bh - u * 0.6, u * 0.76, u * 0.6), "BODY", u, ghost)
	var neck := body_bottom + Vector2(0, -(dh if not body.is_empty() else u * 0.6))
	var lag := float(look.get("head_lag", 0.0))
	ci.draw_set_transform(feet + neck.rotated(tilt), tilt + lag, Vector2.ONE)
	if not head.is_empty():
		_head(ci, Vector2.ZERO, u, str(head["id"]), hh, t, ghost, look)
	else:
		_empty(ci, Rect2(-u * 0.22, -u * 0.36, u * 0.44, u * 0.36), "HEAD", u, ghost)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Where each slot sits on screen for a standing robot (for dropping parts on it).
static func slot_rects(feet: Vector2, u: float, build: Dictionary) -> Dictionary:
	var parts := GameData.parts()
	var bh := float(parts.get(str(build.get("base", "")), {}).get("height", 0.3)) * u
	var dh := float(parts.get(str(build.get("body", "")), {}).get("height", 0.6)) * u
	var hh := float(parts.get(str(build.get("head", "")), {}).get("height", 0.36)) * u
	return {
		"base": Rect2(feet.x - u * 0.7, feet.y - bh - u * 0.1, u * 1.4, bh + u * 0.2),
		"body": Rect2(feet.x - u * 0.6, feet.y - bh - dh, u * 1.2, dh),
		"head": Rect2(feet.x - u * 0.5, feet.y - bh - dh - hh - u * 0.15, u * 1.0, hh + u * 0.15),
	}


static func _empty(ci: CanvasItem, r: Rect2, label: String, u: float, ghost: bool) -> void:
	var col := Pal.BLUEPRINT if ghost else Pal.INK_SOFT
	var pts := Draw.rounded_points(r, u * 0.06)
	for i in pts.size():
		if i % 2 == 0:
			ci.draw_line(pts[i], pts[(i + 1) % pts.size()], col, maxf(1.5, u * 0.025), true)
	if UI.font_bold != null:
		var px := maxi(10, int(u * 0.14))
		var w := UI.font_bold.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		ci.draw_string(UI.font_bold, Vector2(r.get_center().x - w * 0.5, r.get_center().y + px * 0.35), label, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)


static func _c(col: Color, ghost: bool) -> Color:
	return Draw.alpha(Pal.BLUEPRINT_PALE, 0.25) if ghost else col


static func _line(ghost: bool) -> Color:
	return Pal.WHITE if ghost else Pal.INK


static func _wheel(ci: CanvasItem, c: Vector2, r: float, spin: float, tyre: Color, hub: Color, ghost: bool) -> void:
	ci.draw_circle(c, r, _c(tyre, ghost))
	Draw.ring(ci, c, r, _line(ghost), maxf(1.5, r * 0.12))
	ci.draw_circle(c, r * 0.45, _c(hub, ghost))
	for k in 3:
		var a := spin + float(k) * TAU / 3.0
		ci.draw_line(c, c + Vector2(cos(a), sin(a)) * r * 0.75, _line(ghost), maxf(1.0, r * 0.1), true)


static func _base(ci: CanvasItem, o: Vector2, u: float, id: String, look: Dictionary, ghost: bool) -> void:
	var spin := float(look.get("spin", 0.0))
	var t := float(look.get("t", 0.0))
	var lw := maxf(1.5, u * 0.025)
	match id:
		"wheels", "monster":
			var big := id == "monster"
			var r := u * (0.2 if big else 0.13)
			var y := -r
			ci.draw_rect(Rect2(-u * 0.42, -r * 1.6 - u * 0.05, u * 0.84, u * 0.08), _c(Pal.METAL, ghost))
			for x in [-0.32, 0.32]:
				_wheel(ci, o + Vector2(float(x) * u, y), r, spin, Pal.METAL_DEEP if big else Pal.STEEL, Pal.CORAL if big else Pal.YELLOW, ghost)
		"treads", "plough":
			var r := Rect2(-u * 0.5, -u * 0.28, u * 1.0, u * 0.28)
			Draw.rounded_rect(ci, r, _c(Pal.METAL_DEEP, ghost), u * 0.14)
			Draw.rounded_outline(ci, r, _line(ghost), u * 0.14, lw)
			for k in 3:
				var cx := -u * 0.32 + float(k) * u * 0.32
				ci.draw_circle(o + Vector2(cx, -u * 0.14), u * 0.08, _c(Pal.STEEL, ghost))
			var phase := fposmod(spin * 0.06, 0.14)
			for k in 8:
				var x := -u * 0.45 + float(k) * u * 0.13 + phase * u
				if x < u * 0.45:
					ci.draw_line(Vector2(x, -u * 0.28), Vector2(x, -u * 0.22), _line(ghost), lw * 0.8, true)
			if id == "plough":
				ci.draw_colored_polygon(PackedVector2Array([Vector2(u * 0.48, -u * 0.04), Vector2(u * 0.72, -u * 0.02), Vector2(u * 0.62, -u * 0.42), Vector2(u * 0.48, -u * 0.34)]), _c(Pal.YELLOW, ghost))
				ci.draw_polyline(PackedVector2Array([Vector2(u * 0.48, -u * 0.04), Vector2(u * 0.72, -u * 0.02), Vector2(u * 0.62, -u * 0.42), Vector2(u * 0.48, -u * 0.34)]), _line(ghost), lw, true)
		"pogo":
			var squash := 0.0 if App.reduced_motion() else absf(sin(t * 7.0)) * u * 0.06
			for x in [-0.2, 0.2]:
				var top := Vector2(float(x) * u, -u * 0.45 + squash)
				var pts := PackedVector2Array()
				for k in 9:
					pts.append(Vector2(top.x + (u * 0.06 if k % 2 == 0 else -u * 0.06), lerpf(top.y, -u * 0.06, float(k) / 8.0)))
				ci.draw_polyline(pts, _line(ghost) if ghost else Pal.STEEL, maxf(2.0, u * 0.035), true)
				Draw.ellipse(ci, Vector2(top.x, -u * 0.03), Vector2(u * 0.09, u * 0.04), _c(Pal.CORAL, ghost), 10)
			ci.draw_rect(Rect2(-u * 0.32, -u * 0.48 + squash, u * 0.64, u * 0.07), _c(Pal.METAL, ghost))
		"spider":
			for k in 4:
				var sx := -u * 0.36 + float(k) * u * 0.24
				var step := 0.0 if App.reduced_motion() else sin(t * 9.0 + float(k) * 1.6) * u * 0.05
				var knee := Vector2(sx + (u * 0.12 if k >= 2 else -u * 0.12), -u * 0.42 + step)
				ci.draw_polyline(PackedVector2Array([Vector2(sx * 0.4, -u * 0.32), knee, Vector2(sx * 1.2, -u * 0.01)]), _line(ghost) if ghost else Pal.METAL_DEEP, maxf(2.0, u * 0.04), true)
			Draw.ellipse(ci, Vector2(0, -u * 0.33), Vector2(u * 0.3, u * 0.1), _c(Pal.METAL, ghost), 16)
		"jets":
			ci.draw_rect(Rect2(-u * 0.45, -u * 0.18, u * 0.9, u * 0.12), _c(Pal.METAL, ghost))
			for x in [-0.25, 0.25]:
				_wheel(ci, Vector2(float(x) * u, -u * 0.06), u * 0.06, spin, Pal.STEEL, Pal.YELLOW, ghost)
			Draw.rounded_rect(ci, Rect2(-u * 0.55, -u * 0.32, u * 0.3, u * 0.14), _c(Pal.CORAL, ghost), u * 0.06)
			if bool(look.get("jet_on", false)) and not ghost:
				for k in 3:
					var f := fposmod(t * 12.0 + float(k) * 0.33, 1.0)
					ci.draw_circle(Vector2(-u * 0.6 - f * u * 0.3, -u * 0.25), u * (0.08 - 0.05 * f), Draw.alpha(Pal.YELLOW, 1.0 - f))


static func _body(ci: CanvasItem, b: Vector2, u: float, id: String, h: float, ghost: bool) -> void:
	var lw := maxf(1.5, u * 0.025)
	match id:
		"barrel", "rocket":
			var w := u * 0.62
			var r := Rect2(b.x - w * 0.5, b.y - h, w, h)
			Draw.rounded_rect(ci, r, _c(Pal.STEEL if id == "barrel" else Pal.CORAL, ghost), u * 0.12)
			for k in 2:
				var y := r.position.y + h * (0.28 + 0.44 * float(k))
				ci.draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y), _line(ghost), lw, true)
			Draw.rounded_outline(ci, r, _line(ghost), u * 0.12, lw)
			if id == "rocket":
				ci.draw_colored_polygon(PackedVector2Array([Vector2(r.position.x, r.end.y), Vector2(r.position.x - u * 0.16, r.end.y + u * 0.02), Vector2(r.position.x, r.end.y - h * 0.4)]), _c(Pal.YELLOW, ghost))
			_sticker(ci, r.get_center() + Vector2(0, -h * 0.05), u, "JUNK" if id == "barrel" else "GO!", ghost)
		"fridge", "washer":
			var w := u * (0.66 if id == "fridge" else 0.74)
			var r := Rect2(b.x - w * 0.5, b.y - h, w, h)
			Draw.rounded_rect(ci, r, _c(Pal.WHITE.lerp(Pal.PAPER, 0.3), ghost), u * 0.06)
			Draw.rounded_outline(ci, r, _line(ghost), u * 0.06, lw)
			if id == "fridge":
				ci.draw_line(Vector2(r.position.x, r.position.y + h * 0.36), Vector2(r.end.x, r.position.y + h * 0.36), _line(ghost), lw, true)
				ci.draw_rect(Rect2(r.end.x - u * 0.12, r.position.y + h * 0.1, u * 0.04, h * 0.18), _c(Pal.METAL, ghost))
				ci.draw_rect(Rect2(r.end.x - u * 0.12, r.position.y + h * 0.46, u * 0.04, h * 0.25), _c(Pal.METAL, ghost))
				_sticker(ci, Vector2(r.get_center().x - u * 0.06, r.position.y + h * 0.65), u, "COLD", ghost)
			else:
				var c := r.get_center() + Vector2(0, h * 0.08)
				ci.draw_circle(c, h * 0.3, _c(Pal.METAL, ghost))
				ci.draw_circle(c, h * 0.22, _c(Pal.BLUEPRINT_PALE, ghost))
				Draw.ring(ci, c, h * 0.3, _line(ghost), lw)
				ci.draw_rect(Rect2(r.position.x + u * 0.06, r.position.y + u * 0.05, w * 0.4, u * 0.07), _c(Pal.METAL_PALE, ghost))


static func _sticker(ci: CanvasItem, c: Vector2, u: float, text: String, ghost: bool) -> void:
	if ghost or UI.font_bold == null:
		return
	var px := maxi(8, int(u * 0.12))
	var w := UI.font_bold.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + u * 0.1
	var r := Rect2(c.x - w * 0.5, c.y - px * 0.75, w, px * 1.5)
	Draw.rounded_rect(ci, r, Pal.YELLOW, u * 0.03)
	ci.draw_string(UI.font_bold, Vector2(r.position.x + u * 0.05, c.y + px * 0.38), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Pal.INK)


static func _head(ci: CanvasItem, n: Vector2, u: float, id: String, h: float, t: float, ghost: bool, look: Dictionary) -> void:
	var lw := maxf(1.5, u * 0.025)
	var eyes_at := Vector2(0, -h * 0.5)
	match id:
		"bucket":
			ci.draw_colored_polygon(PackedVector2Array([Vector2(-u * 0.24, 0), Vector2(u * 0.24, 0), Vector2(u * 0.3, -h), Vector2(-u * 0.3, -h)]), _c(Pal.STEEL, ghost))
			ci.draw_polyline(PackedVector2Array([Vector2(-u * 0.24, 0), Vector2(u * 0.24, 0), Vector2(u * 0.3, -h), Vector2(-u * 0.3, -h), Vector2(-u * 0.24, 0)]), _line(ghost), lw, true)
			Draw.arc(ci, Vector2(0, -h), u * 0.28, PI, TAU, _line(ghost), lw)
		"lamp":
			ci.draw_line(Vector2(0, 0), Vector2(u * 0.05, -h * 0.55), _line(ghost) if ghost else Pal.METAL, maxf(2.0, u * 0.05), true)
			ci.draw_colored_polygon(PackedVector2Array([Vector2(-u * 0.22, -h * 0.5), Vector2(u * 0.3, -h * 0.5), Vector2(u * 0.12, -h), Vector2(-u * 0.06, -h)]), _c(Pal.YELLOW, ghost))
			ci.draw_polyline(PackedVector2Array([Vector2(-u * 0.22, -h * 0.5), Vector2(u * 0.3, -h * 0.5), Vector2(u * 0.12, -h), Vector2(-u * 0.06, -h), Vector2(-u * 0.22, -h * 0.5)]), _line(ghost), lw, true)
			eyes_at = Vector2(u * 0.04, -h * 0.68)
			if not ghost:
				Draw.glow(ci, Vector2(u * 0.04, -h * 0.4), u * 0.25, Draw.alpha(Pal.YELLOW, 0.25), 12)
		"toaster", "gyro", "dish":
			var col := Pal.METAL_PALE if id == "toaster" else (Pal.YELLOW if id == "gyro" else Pal.STEEL)
			if id == "gyro":
				var dome := maxf(h * 0.55, u * 0.24)
				var dc := Vector2(0, -dome)
				ci.draw_circle(dc, dome, _c(col, ghost))
				Draw.ring(ci, dc, dome, _line(ghost), lw)
				var a := 0.0 if App.reduced_motion() else t * 5.0
				Draw.ellipse(ci, dc + Vector2(0, dome * 0.45), Vector2(dome * absf(cos(a)) + 1.0, dome * 0.22), _c(Pal.CORAL, ghost), 14)
				eyes_at = dc + Vector2(0, -dome * 0.1)
			elif id == "dish":
				var r := Rect2(-u * 0.22, -h * 0.55, u * 0.44, h * 0.55)
				Draw.rounded_rect(ci, r, _c(col, ghost), u * 0.06)
				Draw.rounded_outline(ci, r, _line(ghost), u * 0.06, lw)
				Draw.arc(ci, Vector2(u * 0.1, -h * 0.75), u * 0.22, PI * 1.05, PI * 1.95, _line(ghost), maxf(2.0, u * 0.04))
				ci.draw_line(Vector2(u * 0.1, -h * 0.55), Vector2(u * 0.1, -h * 0.85), _line(ghost), lw, true)
				eyes_at = Vector2(0, -h * 0.3)
			else:
				var r := Rect2(-u * 0.27, -h, u * 0.54, h)
				Draw.rounded_rect(ci, r, _c(col, ghost), u * 0.08)
				Draw.rounded_outline(ci, r, _line(ghost), u * 0.08, lw)
				for x in [-0.1, 0.1]:
					ci.draw_rect(Rect2(float(x) * u - u * 0.05, -h - u * 0.01, u * 0.1, u * 0.03), _line(ghost))
				if bool(look.get("toast", false)) and not ghost:
					Draw.rounded_rect(ci, Rect2(-u * 0.12, -h - u * 0.2, u * 0.22, u * 0.18), Color("D9934F"), u * 0.04)
	# googly eyes, which roll with the wobble
	if not ghost:
		var roll := float(look.get("tilt", 0.0)) * 3.0 + float(look.get("head_lag", 0.0)) * 6.0
		for x in [-0.09, 0.09]:
			var c := n + eyes_at + Vector2(float(x) * u, 0)
			ci.draw_circle(c, u * 0.075, Pal.WHITE)
			Draw.ring(ci, c, u * 0.075, Pal.INK, maxf(1.0, u * 0.015))
			ci.draw_circle(c + Vector2(sin(roll + float(x) * 9.0), cos(roll + float(x) * 9.0)) * u * 0.035, u * 0.035, Pal.INK)


## A course's ground, side on: x0..x1 metres shown, `to_screen` maps metres to pixels.
static func ground(ci: CanvasItem, course: Dictionary, to_screen: Callable, bottom: float) -> void:
	# the ground is split wherever the stretch between two points lies over a gap
	var pts: Array = course["ground"]
	var segs: Array = []
	var cur := PackedVector2Array()
	for i in pts.size():
		var p := Vector2(float(pts[i][0]), float(pts[i][1]))
		if i > 0:
			var mid := (float(pts[i - 1][0]) + p.x) * 0.5
			for gap in course["gaps"]:
				if mid > float(gap[0]) and mid < float(gap[1]):
					segs.append(cur)
					cur = PackedVector2Array()
		cur.append(to_screen.call(p))
	segs.append(cur)
	for seg in segs:
		var top := PackedVector2Array(seg)
		if top.size() < 2:
			continue
		var poly := top.duplicate()
		poly.append(Vector2(top[top.size() - 1].x, bottom))
		poly.append(Vector2(top[0].x, bottom))
		ci.draw_colored_polygon(poly, Pal.CARD)
		# cardboard corrugation, then the edge
		var x := top[0].x + 12.0
		while x < top[top.size() - 1].x - 6.0:
			ci.draw_line(Vector2(x, _y_on(top, x) + 12.0), Vector2(x, bottom), Draw.alpha(Pal.CARD_DEEP, 0.45), 2.0)
			x += 22.0
		ci.draw_polyline(top, Pal.CARD_DEEP, 6.0, true)
		ci.draw_polyline(top, Pal.INK, 2.0, true)


static func _y_on(line: PackedVector2Array, x: float) -> float:
	for i in line.size() - 1:
		if x >= line[i].x and x <= line[i + 1].x and line[i + 1].x > line[i].x:
			return lerpf(line[i].y, line[i + 1].y, (x - line[i].x) / (line[i + 1].x - line[i].x))
	return line[0].y


static func flag(ci: CanvasItem, at: Vector2, h: float, t: float) -> void:
	ci.draw_line(at, at + Vector2(0, -h), Pal.INK, 3.0, true)
	var wave := 0.0 if App.reduced_motion() else sin(t * 6.0) * h * 0.04
	var top := at + Vector2(0, -h)
	for k in 4:
		for j in 2:
			var c := Pal.INK if (k + j) % 2 == 0 else Pal.WHITE
			var p := top + Vector2(float(k) * h * 0.1, float(j) * h * 0.1 + wave * float(k) * 0.3)
			ci.draw_rect(Rect2(p, Vector2(h * 0.1, h * 0.1)), c)


static func bolt(ci: CanvasItem, c: Vector2, r: float, t: float) -> void:
	var spin := 0.0 if App.reduced_motion() else t * 2.0
	Draw.regular_polygon(ci, c, r, 6, Pal.YELLOW, spin)
	Draw.ring(ci, c, r * 0.95, Pal.YELLOW_DEEP, maxf(1.5, r * 0.15), 6)
	ci.draw_circle(c, r * 0.4, Pal.PAPER)


static func crate(ci: CanvasItem, r: Rect2) -> void:
	Draw.rounded_rect(ci, r, Pal.CARD, 4.0)
	Draw.rounded_outline(ci, r, Pal.INK, 4.0, 2.5)
	ci.draw_line(r.position, r.end, Pal.CARD_DEEP, 3.0, true)
	ci.draw_line(Vector2(r.end.x, r.position.y), Vector2(r.position.x, r.end.y), Pal.CARD_DEEP, 3.0, true)
	if UI.font_bold != null:
		var px := maxi(10, int(r.size.y * 0.18))
		var text := "120 kg"
		var w := UI.font_bold.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		Draw.rounded_rect(ci, Rect2(r.get_center().x - w * 0.5 - 4.0, r.get_center().y - px * 0.7, w + 8.0, px * 1.4), Pal.PAPER, 3.0)
		ci.draw_string(UI.font_bold, Vector2(r.get_center().x - w * 0.5, r.get_center().y + px * 0.35), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Pal.INK)


## The rubber stamp a failed test leaves: a ring of words around the outcome.
static func stamp(ci: CanvasItem, c: Vector2, r: float, word: String, col: Color, angle: float = -0.2) -> void:
	ci.draw_set_transform(c, angle, Vector2.ONE)
	Draw.ring(ci, Vector2.ZERO, r, col, maxf(3.0, r * 0.08))
	Draw.ring(ci, Vector2.ZERO, r * 0.82, col, maxf(1.5, r * 0.03))
	if UI.font_display != null:
		var px := int(r * 0.42)
		var w := UI.font_display.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		while w > r * 1.6 and px > 8:
			px -= 1
			w = UI.font_display.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		ci.draw_string(UI.font_display, Vector2(-w * 0.5, px * 0.35), word, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
