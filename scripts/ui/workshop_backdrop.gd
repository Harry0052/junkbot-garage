class_name WorkshopBackdrop
extends Control
## The garage wall behind everything: paper, pegboard dots and a few hanging tools.

func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Pal.PAPER)
	var step := 28.0
	var y := 14.0
	while y < size.y:
		var x := 14.0
		while x < size.x:
			draw_circle(Vector2(x, y), 2.2, Draw.alpha(Pal.PAPER_DEEP, 0.9))
			x += step
		y += step
	# a spanner and a hammer hanging on the pegboard
	var s := Vector2(size.x * 0.85, size.y * 0.16)
	draw_line(s, s + Vector2(0, 70), Draw.alpha(Pal.METAL_PALE, 0.7), 8.0, true)
	draw_circle(s, 12.0, Draw.alpha(Pal.METAL_PALE, 0.7))
	draw_circle(s, 6.0, Pal.PAPER)
	var h := Vector2(size.x * 0.1, size.y * 0.22)
	draw_line(h, h + Vector2(0, 62), Draw.alpha(Pal.CARD_DEEP, 0.6), 7.0, true)
	draw_rect(Rect2(h + Vector2(-18, -8), Vector2(36, 16)), Draw.alpha(Pal.METAL_PALE, 0.7))
