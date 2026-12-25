class_name Hud
extends Control
## In-run HUD. The cat's face is the zoomies meter: its ring fills with fish.

const BTN_R := 62.0
const CREAM := Color(1, 0.97, 0.88)
const GOLD := Color(1.0, 0.76, 0.16)

var hearts := 3
var fish := 0
var metres := 0
var mult := 1
var chain_k := 0.0       # progress to the next multiplier step
var meter := 0.0
var zoom_k := 0.0        # zoomies time left, 0..1
var show_controls := true
var hint := ""
var toasts: Array = []   # [text, age]
var press_jump := 0.0
var press_slide := 0.0

var _t := 0.0
var _fly: Array = []     # [pos, age]
var _bump := 0.0
var _heart_hit := 0.0
var _last_hearts := 3
var _mult_pop := 0.0
var _last_mult := 1
var _shown_fish := 0


func jump_center() -> Vector2:
	return Vector2(size.x - 250, size.y - 105)


func slide_center() -> Vector2:
	return Vector2(size.x - 100, size.y - 105)


func pause_rect() -> Rect2:
	return Rect2(size.x - 92, 22, 66, 66)


func reset() -> void:
	_fly.clear()
	toasts.clear()
	_shown_fish = 0
	_last_hearts = 3
	_last_mult = 1
	hint = ""


## A collected fish flies from the world to the counter.
func fly(from: Vector2) -> void:
	_fly.append([from, 0.0])


func toast(text: String) -> void:
	toasts.append([text, 0.0])


func _process(d: float) -> void:
	_t += d
	_bump = move_toward(_bump, 0.0, d * 6.0)
	_heart_hit = move_toward(_heart_hit, 0.0, d * 2.4)
	_mult_pop = move_toward(_mult_pop, 0.0, d * 4.0)
	press_jump = move_toward(press_jump, 0.0, d * 6.0)
	press_slide = move_toward(press_slide, 0.0, d * 6.0)
	if hearts != _last_hearts:
		_heart_hit = 1.0
		_last_hearts = hearts
	if mult != _last_mult:
		_mult_pop = 1.0
		_last_mult = mult
	for f in _fly:
		f[1] += d * 2.6
		if f[1] >= 1.0:
			_bump = 1.0
	_fly = _fly.filter(func(f): return f[1] < 1.0)
	_shown_fish = fish - _fly.size()
	if toasts.size() > 0:
		toasts[0][1] += d
		if toasts[0][1] > 2.6:
			toasts.pop_front()
	queue_redraw()


func text(p: Vector2, s: String, fs: int, col: Color, align := 0.0, out := 10) -> void:
	var tw := Ink.TEKO.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	p.x -= tw * align
	draw_string_outline(Ink.TEKO, p + Vector2(0, 2), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, out, Ink.LINE)
	draw_string(Ink.TEKO, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


func _draw() -> void:
	_meter(Vector2(72, 66))
	for i in 3:
		var k := 1.0
		if i == hearts and _heart_hit > 0.0:
			k = 1.0 + 0.5 * _heart_hit
		elif hearts == 1 and i == 0:
			k = 1.0 + 0.10 * sin(_t * 9.0)
		_heart(Vector2(158 + i * 52, 54), i < hearts, k)
	var cx := size.x * 0.5
	text(Vector2(cx, 70), "%d m" % metres, 62, CREAM, 0.5, 12)
	if mult > 1 or chain_k > 0.0:
		var fs := int(40 + 16 * _mult_pop)
		text(Vector2(cx, 110), "x%d" % mult, fs, GOLD, 0.5, 10)
		draw_rect(Rect2(cx - 40, 120, 80, 7), Color(Ink.LINE, 0.75))
		draw_rect(Rect2(cx - 38, 122, 76 * chain_k, 3), GOLD)
	var fx := size.x - 270
	Fish.paint(self, Vector2(fx, 56), 1.35 + 0.35 * _bump)
	text(Vector2(fx + 34, 74), "x %03d" % _shown_fish, 54, CREAM)
	for f in _fly:
		var e: float = f[1] * f[1]
		var p: Vector2 = f[0].lerp(Vector2(fx, 56), e) + Vector2(0, -90.0 * sin(f[1] * PI))
		Fish.paint(self, p, lerpf(1.0, 1.35, f[1]))
	var pr := pause_rect()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.16, 0.12, 0.13, 0.85)
	sb.border_color = Ink.LINE
	sb.set_border_width_all(4)
	sb.set_corner_radius_all(14)
	draw_style_box(sb, pr)
	draw_rect(Rect2(pr.position + Vector2(20, 18), Vector2(9, 30)), CREAM)
	draw_rect(Rect2(pr.position + Vector2(37, 18), Vector2(9, 30)), CREAM)
	if show_controls:
		_button(jump_center(), true, press_jump)
		_button(slide_center(), false, press_slide)
	if hint != "" and toasts.is_empty():  # one message at a time
		var y := size.y * 0.335 + 5.0 * sin(_t * 5.0)
		text(Vector2(size.x * 0.66, y), hint, 50, CREAM, 0.5, 13)  # clear of the cat
	if toasts.size() > 0:
		_toast(toasts[0][0], toasts[0][1])
	if zoom_k > 0.0:
		_speed_lines()


func _toast(s: String, t: float) -> void:
	var k := 1.0 - pow(1.0 - clampf(t * 4.0, 0.0, 1.0), 3.0)
	k *= clampf((2.6 - t) * 5.0, 0.0, 1.0)
	var tw := Ink.TEKO.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 36).x
	var y := lerpf(-60.0, 142.0, k)
	var r := Rect2(size.x * 0.5 - tw * 0.5 - 48, y, tw + 78, 50)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.10, 0.36, 0.38)
	sb.border_color = Ink.LINE
	sb.set_border_width_all(4)
	sb.set_corner_radius_all(10)
	draw_style_box(sb, r)
	var c := r.position + Vector2(27, 25)
	draw_polyline(Ink.pts([c + Vector2(-9, 0), c + Vector2(-2, 8), c + Vector2(11, -9)]), GOLD, 6.0, true)
	draw_string(Ink.TEKO, r.position + Vector2(50, 37), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 36, CREAM)


func _speed_lines() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(_t * 24.0)
	var a := minf(zoom_k * 4.0, 1.0)
	for i in 14:
		var y := rng.randf_range(0.0, 1.0)
		if y > 0.36 and y < 0.74:  # the play lane stays clean
			continue
		var x := rng.randf_range(0.0, size.x)
		var l := rng.randf_range(160, 420)
		draw_colored_polygon(Ink.pts([Vector2(x, y * size.y), Vector2(x + l, y * size.y - 1.8), Vector2(x + l, y * size.y + 1.8)]), Color(1, 0.96, 0.82, 0.5 * a))


## The cat's face, with the zoomies charge as a thin ring around it.
func _meter(c: Vector2) -> void:
	var fill := zoom_k if zoom_k > 0.0 else meter
	var hot := zoom_k > 0.0 or meter > 0.85
	var col := GOLD.lerp(Color(1, 0.96, 0.7), 0.5 + 0.5 * sin(_t * 14.0)) if hot else GOLD
	if fill > 0.01:
		draw_arc(c, 53, -PI * 0.5, -PI * 0.5 + TAU * fill, 56, Ink.LINE, 10.0, true)
		draw_arc(c, 53, -PI * 0.5, -PI * 0.5 + TAU * fill, 56, col, 5.5, true)
	_cat_icon(c + Vector2(0, -3), 0.94 + (0.05 * sin(_t * 16.0) if zoom_k > 0.0 else 0.0))


func _cat_icon(c: Vector2, s: float) -> void:
	var z := Vector2(100, 90) * s
	draw_texture_rect(Art.T.face, Rect2(c - z * 0.5, z), false)


func _heart(c: Vector2, full: bool, k: float) -> void:
	var z := Vector2(49, 48) * k
	draw_texture_rect(Art.T.heart, Rect2(c - z * 0.5, z), false, Color.WHITE if full else Color(0.22, 0.17, 0.18, 0.75))


func _button(c: Vector2, jump: bool, k: float) -> void:
	var r := BTN_R * (1.0 - 0.08 * k)
	draw_circle(c, r, Color(0.10, 0.07, 0.08, 0.46 + 0.2 * k), true, -1.0, true)
	draw_arc(c, r, 0, TAU, 56, Color(CREAM, 0.9), 4.0, true)
	var z := Vector2(104, 104) if jump else Vector2(92, 92)
	draw_texture_rect(Art.T.jump if jump else Art.T.slide, Rect2(c - z * 0.5, z), false)
