class_name Hud
extends Control
## In-run HUD. The cat's face is the zoomies meter: its ring fills with fish.
## Words have one place on screen and wait their turn: shouts, then goals, then hints.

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
var shout := []          # [text, colour, size, priority, age]
var press_jump := 0.0
var press_slide := 0.0

var _t := 0.0
var _bump := 0.0
var _heart_hit := 0.0
var _last_hearts := 3
var _mult_pop := 0.0
var _last_mult := 1
var _last_fish := 0


func jump_center() -> Vector2:
	return Vector2(size.x - 250, size.y - 105)


func slide_center() -> Vector2:
	return Vector2(size.x - 100, size.y - 105)


func pause_rect() -> Rect2:
	return Rect2(size.x - 92, 22, 66, 66)


func reset() -> void:
	toasts.clear()
	shout = []
	_last_fish = 0
	_last_hearts = 3
	_last_mult = 1
	hint = ""


## One shout at a time. A bigger event replaces a smaller one, never the reverse.
func say(s: String, col := CREAM, size_ := Lettering.L, priority := 1) -> void:
	if shout.is_empty() or priority >= shout[3]:
		shout = [s, col, size_, priority, 0.0]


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
	if fish != _last_fish:
		_bump = 1.0
		_last_fish = fish
	if not shout.is_empty():
		shout[4] += d
		if shout[4] > (0.75 if shout[3] < 2 else 1.15):
			shout = []
	elif toasts.size() > 0:
		toasts[0][1] += d
		if toasts[0][1] > 2.6:
			toasts.pop_front()
	queue_redraw()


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
	# Distance: digits in fixed cells, the unit small beside them.
	var m := str(metres)
	var mw := Lettering.num_width(m, 50)
	Lettering.num(self, Vector2(cx - mw * 0.5 - 10, 70), m, 50, CREAM)
	Lettering.put(self, Vector2(cx + mw * 0.5 - 4, 70), "m", Lettering.M, CREAM)
	if mult > 1:
		var fs := int(30 + 8 * _mult_pop)
		Lettering.put(self, Vector2(cx, 106), "x%d" % mult, fs, GOLD, 0.5)
		draw_rect(Rect2(cx - 32, 115, 64, 6), Color(Ink.LINE, 0.7))
		draw_rect(Rect2(cx - 30, 117, 60 * chain_k, 2), GOLD)
	var fx := size.x - 262
	Fish.paint(self, Vector2(fx, 54), 1.35 + 0.18 * _bump)
	Lettering.put(self, Vector2(fx + 38, 68), "x", Lettering.M, CREAM)
	Lettering.num(self, Vector2(fx + 60, 71), "%03d" % fish, Lettering.L, CREAM)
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
	if not shout.is_empty():
		_shout()
	elif toasts.size() > 0:
		_toast(toasts[0][0], toasts[0][1])
	elif hint != "":
		Lettering.put(self, Vector2(cx, 178), hint, Lettering.L - 4, CREAM, 0.5)
	if zoom_k > 0.0:
		_speed_lines()


func _shout() -> void:
	var t: float = shout[4]
	var life := 0.75 if shout[3] < 2 else 1.15
	var pop := 1.0 + 0.35 * exp(-t * 18.0) if t > 0.05 else lerpf(0.6, 1.14, t / 0.05)
	var c := Vector2(size.x * 0.5, 172.0 + shout[2] * 0.2)
	draw_set_transform(c, 0.0, Vector2(pop, pop))
	Lettering.put(self, Vector2.ZERO, shout[0], shout[2], Color(shout[1], clampf((life - t) * 6.0, 0.0, 1.0)), 0.5)
	draw_set_transform(Vector2.ZERO)


func _toast(s: String, t: float) -> void:
	var k := 1.0 - pow(1.0 - clampf(t * 4.0, 0.0, 1.0), 3.0)
	k *= clampf((2.6 - t) * 5.0, 0.0, 1.0)
	var tw := Lettering.width(s, Lettering.S, Lettering.BODY)
	# Opens in place like a shutter, so it never crosses the distance counter.
	draw_set_transform(Vector2(size.x * 0.5, 161), 0.0, Vector2(lerpf(0.9, 1.0, k), maxf(k, 0.01)))
	var r := Rect2(-tw * 0.5 - 33, -23, tw + 66, 46)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.10, 0.36, 0.38)
	sb.border_color = Ink.LINE
	sb.set_border_width_all(4)
	sb.set_corner_radius_all(12)
	draw_style_box(sb, r)
	var c := r.position + Vector2(25, 23)
	draw_polyline(Ink.pts([c + Vector2(-8, 0), c + Vector2(-2, 7), c + Vector2(9, -7)]), GOLD, 5.0, true)
	Lettering.put(self, r.position + Vector2(44, 32), s, Lettering.S, CREAM, 0.0, false, Lettering.BODY)
	draw_set_transform(Vector2.ZERO)


## A few long streaks along the bottom, sliding steadily. The lane stays clean.
func _speed_lines() -> void:
	var a := minf(zoom_k * 4.0, 1.0)
	for i in 5:
		var y := size.y * (0.80 + 0.045 * i)
		var span := size.x + 700.0
		var x := span - fposmod(_t * (1500.0 + 170.0 * i) + i * 431.0, span) - 350.0
		draw_colored_polygon(Ink.pts([Vector2(x, y), Vector2(x + 330, y - 1.6), Vector2(x + 330, y + 1.6)]), Color(1, 0.96, 0.82, 0.38 * a))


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
