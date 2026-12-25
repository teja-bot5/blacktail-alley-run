class_name InkButton
extends Button
## Button drawn in the game's ink style. Presses down physically when touched.

var label := ""
var fill := Color(1.0, 0.74, 0.15)
var icon_kind := ""       # "sound" | "home" | "collar"
var data := 0             # sound level, or collar index
var tag := ""             # small caption under a collar
var dim := false
var _k := 0.0


func _init(l := "", s := Vector2(260, 92)) -> void:
	label = l
	custom_minimum_size = s
	size = s
	focus_mode = Control.FOCUS_NONE
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		add_theme_stylebox_override(st, StyleBoxEmpty.new())


func _process(dt: float) -> void:
	var to := 1.0 if button_pressed or is_pressed() else 0.0
	if absf(_k - to) > 0.001:
		_k = lerpf(_k, to, 1.0 - exp(-30.0 * dt))
		queue_redraw()


func _draw() -> void:
	var off := Vector2(0, 6.0 * _k)
	if icon_kind == "collar":
		_draw_collar(off)
		return
	var r := Rect2(Vector2(3, 3), size - Vector2(6, 13))
	var hard := StyleBoxFlat.new()
	hard.set_corner_radius_all(16)
	hard.bg_color = Ink.LINE
	draw_style_box(hard, Rect2(r.position + Vector2(-3, -3) + off, r.size + Vector2(6, 13) - off))
	var face := StyleBoxFlat.new()
	face.set_corner_radius_all(13)
	face.bg_color = fill.darkened(0.1 * _k)
	draw_style_box(face, Rect2(r.position + Vector2(2, 2) + off, r.size - Vector2(4, 4)))
	draw_line(r.position + Vector2(15, 7) + off, Vector2(r.end.x - 15, r.position.y + 7) + off, fill.lightened(0.55), 3.0, true)
	var c := r.get_center() + off
	if icon_kind == "sound":
		draw_colored_polygon(Ink.pts([c + Vector2(-20, -7), c + Vector2(-11, -7), c + Vector2(0, -17), c + Vector2(0, 17), c + Vector2(-11, 7), c + Vector2(-20, 7)]), Ink.LINE)
		if data == 2:
			draw_line(c + Vector2(8, -8), c + Vector2(22, 8), Ink.LINE, 4.0, true)
			draw_line(c + Vector2(22, -8), c + Vector2(8, 8), Ink.LINE, 4.0, true)
		else:
			for k in 2 - data:
				draw_arc(c + Vector2(2, 0), 11.0 + k * 9.0, -0.8, 0.8, 12, Ink.LINE, 4.0, true)
	elif icon_kind == "home":
		draw_colored_polygon(Ink.pts([c + Vector2(-22, 0), c + Vector2(0, -20), c + Vector2(22, 0), c + Vector2(15, 0), c + Vector2(15, 18), c + Vector2(-15, 18), c + Vector2(-15, 0)]), Ink.LINE)
		draw_rect(Rect2(c + Vector2(-5, 4), Vector2(10, 14)), fill)
	else:
		var fs := int(size.y * 0.74)
		var tw := Ink.TEKO.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		if tw > size.x - 64.0:
			fs = int(fs * (size.x - 64.0) / tw)
			tw = size.x - 64.0
		draw_string(Ink.TEKO, c + Vector2(-tw * 0.5, fs * 0.31), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Ink.LINE)


func _draw_collar(off: Vector2) -> void:
	var c := Vector2(size.x * 0.5, 34) + off
	var col: Color = Save.COLLARS[data][2]
	if button_pressed or tag == "WORN":
		draw_circle(c, 33, Color(1.0, 0.78, 0.2), true, -1.0, true)
	draw_circle(c, 28, Color(0.98, 0.92, 0.78) if not dim else Color(0.62, 0.55, 0.50), true, -1.0, true)
	draw_arc(c, 28, 0, TAU, 40, Ink.LINE, 3.6, true)
	var band := Ink.ellipse(c + Vector2(0, -3), 17, 10, 28)
	draw_polyline(band, Ink.LINE, 10.0, true)
	draw_polyline(band, col.darkened(0.35) if dim else col, 5.6, true)
	draw_circle(c + Vector2(0, 12), 6.4, Ink.LINE, true, -1.0, true)
	draw_circle(c + Vector2(0, 12), 4.4, Color(1.0, 0.80, 0.24), true, -1.0, true)
	var tw := Ink.TEKO.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 27).x
	var p := Vector2(size.x * 0.5 - tw * 0.5, 88)
	draw_string_outline(Ink.TEKO, p, tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 27, 9, Ink.LINE)
	draw_string(Ink.TEKO, p, tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 27, Color(1, 0.96, 0.86))
