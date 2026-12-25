class_name Prop
extends Node2D
## One interactive rooftop object. Origin = its left foot on the roof line.
## Bold ink, saturated fill and a grounded shadow mark it as "this one is real".

var kind := "crate"
var wall := Color.WHITE
var squash := 0.0     # charpai: 1 on bounce, springs back
var smashed := false
var _sv := 0.0
var _seed := 0
var _t := 0.0
var rng := RandomNumberGenerator.new()


func setup(k: String, seed_value: int, wall_color: Color) -> void:
	kind = k
	_seed = seed_value
	wall = wall_color
	_t = float(seed_value % 100)
	set_process(k == "kite" or k == "charpai")


func bounce() -> void:
	squash = 1.0
	_sv = 0.0


func smash() -> void:
	smashed = true
	queue_redraw()


## Colours for the debris when this breaks.
func shards() -> Array:
	return {"crate": [Color(0.72, 0.48, 0.26), Color(0.52, 0.33, 0.18)], "wall": [Color(0.70, 0.30, 0.20), wall],
		"tank": [Color(0.14, 0.38, 0.68), Color(0.55, 0.78, 0.92)], "ac": [Color(0.92, 0.90, 0.84), Color(0.3, 0.3, 0.32)],
		"rug": [Color(0.14, 0.36, 0.62), Color(0.9, 0.64, 0.24)], "cable": [Color(0.95, 0.74, 0.26), Color(0.2, 0.12, 0.1)],
		"kite": [Color(0.85, 0.2, 0.32), Color(0.96, 0.8, 0.3)]}.get(kind, [Color.WHITE])


func _process(dt: float) -> void:
	_t += dt
	if kind == "charpai":
		_sv += (-420.0 * squash - 16.0 * _sv) * dt
		squash += _sv * dt
		if absf(squash) < 0.004 and absf(_sv) < 0.05:
			return
	queue_redraw()


func _draw() -> void:
	if smashed:
		return
	rng.seed = _seed
	call("_" + kind)


func _shadow(wid: float) -> void:  # sun is on the right: shadow falls left
	draw_colored_polygon(Ink.ellipse(Vector2(wid * 0.40, 2), wid * 0.66, 6.0, 22), Color(0.12, 0.05, 0.06, 0.40))


func _fit(n: String) -> void:
	var sz: Vector2 = Rooftop.KINDS[kind].size
	_shadow(sz.x)
	draw_texture_rect(Art.T[n], Rect2(0, 2 - sz.y, sz.x, sz.y), false)


func _crate() -> void:
	_fit("crate")


func _wall() -> void:
	_fit("stub")


func _tank() -> void:
	_fit("tank")
	if _seed % 3 == 0:
		Art.stand(self, "crow", Vector2(50, -78), 0.6)


func _ac() -> void:
	_fit("ac")


func _rug() -> void:
	var sz: Vector2 = Rooftop.KINDS.rug.size
	var top := -sz.y - Rooftop.CLEAR
	for px in [-24.0, sz.x + 24.0]:
		draw_texture_rect_region(Art.T.pole, Rect2(px - 6, top - 70, 12, -top + 66), Rect2(66, 400, 40, 300))
	var rope := PackedVector2Array()
	for i in 15:
		var t := i / 14.0
		rope.append(Vector2(lerpf(-24, sz.x + 24, t), top + 1 - pow(absf(t - 0.5) * 2.0, 2.0) * 58.0))
	draw_polyline(rope, Ink.LINE, 2.8, true)
	draw_texture_rect(Art.T.rug_blue, Rect2(0, top, sz.x, sz.y), false)  # blue = duck; red rugs are scenery


func _cable() -> void:
	var sz: Vector2 = Rooftop.KINDS.cable.size
	var top := -sz.y - Rooftop.CLEAR
	for k in 3:
		var line := PackedVector2Array()
		for i in 41:
			var t := i / 40.0
			line.append(Vector2(-560 + (sz.x + 1120) * t, -1000 + k * 8 + pow(sin(t * PI), 0.8) * (1000 + top - 22 + k * 3)))
		draw_polyline(line, Ink.LINE, 2.4, true)
	for sx in [16.0, sz.x - 16]:
		draw_line(Vector2(sx, top - 24), Vector2(sx, top + 2), Ink.LINE, 2.6, true)
	draw_texture_rect(Art.T.danger, Rect2(0, top, sz.x, sz.y), false)


## Patang on a string. Hovers above a running cat, punishes a needless jump.
func _kite() -> void:
	var sz: Vector2 = Rooftop.KINDS.kite.size
	var c := Vector2(sz.x * 0.5, -Rooftop.KITE_LOW - sz.y * 0.5) + Vector2(sin(_t * 1.7) * 3.0, sin(_t * 2.6) * 3.0)
	var line := PackedVector2Array()
	for i in 17:
		var t := i / 16.0
		line.append(c + Vector2(360.0 * t, -330.0 * t + sin(t * PI) * 46.0))
	draw_polyline(line, Color(0.97, 0.95, 0.88, 0.75), 1.6, true)
	var xf := Transform2D(0.10 * sin(_t * 1.7) + 0.1, c)
	var l := xf * Vector2(-35, -4)
	var r := xf * Vector2(35, -4)
	var up := xf * Vector2(0, -42)
	var dn := xf * Vector2(0, 40)
	draw_colored_polygon(Ink.pts([up, r, dn]), Color(0.93, 0.26, 0.34))
	draw_colored_polygon(Ink.pts([up, dn, l]), Color(0.72, 0.13, 0.28))
	draw_colored_polygon(Ink.pts([up.lerp(l, 0.5), up, up.lerp(r, 0.5)]), Color(0.98, 0.80, 0.28))
	draw_line(up, dn, Ink.LINE, 2.0, true)
	draw_polyline(Ink.pts([l, xf * Vector2(0, -20), r]), Ink.LINE, 2.0, true)
	draw_polyline(Ink.pts([up, r, dn, l, up]), Ink.LINE, 4.0, true)
	var tail := PackedVector2Array([dn])
	for i in range(1, 9):
		tail.append(dn + Vector2(-i * 5.0, i * 3.4 + sin(_t * 6.0 - i * 0.8) * 4.0))
	draw_polyline(tail, Ink.LINE, 3.6, true)
	draw_polyline(tail, Color(0.98, 0.80, 0.28), 1.8, true)


## Rope cot: run into it and it throws you at the sky.
func _charpai() -> void:
	var sz := Rooftop.PAD
	_shadow(sz.x)
	for lx in [2.0, sz.x - 14.0]:
		draw_texture_rect_region(Art.T.pole, Rect2(lx, -sz.y - 6, 12, sz.y + 7), Rect2(66, 420, 40, 120))
	var sag := 7.0 + 22.0 * squash
	var top := PackedVector2Array()
	var bot := PackedVector2Array()
	for i in 15:
		var t := i / 14.0
		top.append(Vector2(8 + (sz.x - 16) * t, -sz.y + sin(t * PI) * sag))
		bot.append(Vector2(8 + (sz.x - 16) * t, -sz.y + 14 + sin(t * PI) * sag))
	var net := PackedVector2Array(top)
	var rb := PackedVector2Array(bot)
	rb.reverse()
	net.append_array(rb)
	var uv := PackedVector2Array()
	for i in 15:
		uv.append(Vector2(lerpf(0.10, 0.90, i / 14.0), 0.70))
	for i in 15:
		uv.append(Vector2(lerpf(0.90, 0.10, i / 14.0), 0.86))
	draw_colored_polygon(net, Color.WHITE, uv, Art.T.rug_flat)  # an old rug for a mattress
	Ink.line(self, rng, net, true, 3.2)
	# Up-chevrons painted in fish-gold: this one helps you.
	for k in 2:
		var y := -sz.y - 15.0 - k * 13.0 - 4.0 * absf(sin(_t * 4.0))
		var mid := sz.x * 0.5
		var ch := Ink.pts([Vector2(mid - 15, y), Vector2(mid, y - 11), Vector2(mid + 15, y)])
		draw_polyline(ch, Ink.LINE, 9.0, true)
		draw_polyline(ch, Color(1.0, 0.80, 0.20), 5.0, true)
