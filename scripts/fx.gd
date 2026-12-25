class_name Fx
extends Node2D
## All transient world effects in one node: dust, debris, sparks, jump arcs,
## zoomies streak, popup words and the contact shadow under the cat.

const ARC_LIFE := 0.34

var rim := Color.WHITE
var _puffs: Array = []   # [pos, vel, age, life, radius, Color]
var _bits: Array = []    # [pos, vel, age, life, size, Color, rot, spin, floor_y]
var _pops: Array = []    # [pos, text, age, size, Color]
var _arc: Array = []     # [pos, age]
var _eye: Array = []     # [pos, age]


func clear() -> void:
	for a in [_puffs, _bits, _pops, _arc, _eye]:
		a.clear()


func puff(at: Vector2, count: int, strength := 1.0) -> void:
	for i in count:
		var v := Vector2(randf_range(-110, -20), randf_range(-34, -8)) * strength
		var life := randf_range(0.26, 0.42)
		for k in 3:  # a little cloud, not a dot
			_puffs.append([at + Vector2(k * 8.0 - 12.0 + randf_range(-2, 2), -3.0 - 4.0 * (k % 2)), v, 0.0, life, randf_range(4.6, 7.6) * strength + 1.6 * (k % 2), Color(0.99, 0.96, 0.89)])


## Landing: dust kicked out sideways in both directions.
func thud(at: Vector2, strength: float) -> void:
	for i in 9:
		var s := -1.0 if i % 2 else 1.0
		var v := Vector2(s * randf_range(70, 210), randf_range(-46, -6)) * strength
		_puffs.append([at + Vector2(s * randf_range(4, 22), -3), v, 0.0, randf_range(0.3, 0.52), randf_range(6, 11) * strength, Color(0.99, 0.96, 0.89)])


func debris(r: Rect2, cols: Array, vx: float, floor_y: float) -> void:
	for i in 16:
		var p := r.position + Vector2(randf() * r.size.x, randf() * r.size.y)
		_bits.append([p, Vector2(vx * randf_range(0.7, 1.5) + randf_range(-60, 160), randf_range(-620, -120)), 0.0, randf_range(0.7, 1.1), randf_range(7, 18), cols[i % cols.size()], randf() * TAU, randf_range(-14, 14), floor_y])


func sparkle(at: Vector2, col: Color, n := 6) -> void:
	for i in n:
		var a := TAU * i / n + randf_range(-0.3, 0.3)
		_puffs.append([at + Vector2.from_angle(a) * 10, Vector2.from_angle(a) * randf_range(90, 190), 0.0, randf_range(0.18, 0.32), randf_range(2.4, 4.2), col])


func pop(at: Vector2, text: String, col: Color, size_px := 40) -> void:
	for p in _pops:
		if absf(p[0].x - at.x) < 130.0 and absf(p[0].y - at.y) < 34.0:
			at.y -= 40.0
	_pops.append([at, text, 0.0, size_px, col])


func trail(at: Vector2) -> void:
	_arc.append([at, 0.0])


func eye(at: Vector2) -> void:
	_eye.append([at, 0.0])


func _process(dt: float) -> void:
	for p in _puffs:
		p[2] += dt
		p[0] += p[1] * dt
		p[1] *= exp(-5.0 * dt)
	for b in _bits:
		b[2] += dt
		b[1].y += 1900.0 * dt
		b[0] += b[1] * dt
		b[6] += b[7] * dt
		if b[0].y > b[8] - 4.0 and b[1].y > 0.0:
			b[0].y = b[8] - 4.0
			b[1] = Vector2(b[1].x * 0.6, -b[1].y * 0.35)
			b[7] *= 0.5
	for p in _pops:
		p[2] += dt
	for a in _arc:
		a[1] += dt
	for a in _eye:
		a[1] += dt
	_puffs = _puffs.filter(func(p): return p[2] < p[3])
	_bits = _bits.filter(func(p): return p[2] < p[3])
	_pops = _pops.filter(func(p): return p[2] < 0.9)
	_arc = _arc.filter(func(p): return p[1] < ARC_LIFE)
	_eye = _eye.filter(func(p): return p[1] < 0.42)
	queue_redraw()


func _ribbon(src: Array, life: float, off: Vector2, col: Color, width: float) -> void:
	for i in src.size() - 1:
		if src[i][0].distance_to(src[i + 1][0]) > 90.0:
			continue
		var k: float = 1.0 - src[i][1] / life
		draw_line(src[i][0] + off, src[i + 1][0] + off, Color(col, k * col.a), maxf(width * k, 0.6), true)


func _draw() -> void:
	_ribbon(_arc, ARC_LIFE, Vector2(-25, 13), Color(Ink.LINE, 0.75), 4.6)
	_ribbon(_arc, ARC_LIFE, Vector2(-13, 29), Color(Ink.LINE, 0.6), 3.4)
	_ribbon(_arc, ARC_LIFE, Vector2(-26, 10), Color(1, 0.99, 0.94, 0.9), 4.2)
	_ribbon(_arc, ARC_LIFE, Vector2(-14, 26), Color(1, 0.99, 0.94, 0.7), 2.8)
	_ribbon(_eye, 0.42, Vector2.ZERO, Color(1.0, 0.62, 0.10, 0.5), 15.0)
	_ribbon(_eye, 0.42, Vector2.ZERO, Color(1.0, 0.86, 0.36, 0.95), 5.0)
	for p in _puffs:
		if p[4] > 4.5:
			var k0: float = p[2] / p[3]
			draw_circle(p[0], p[4] * (0.55 + 0.7 * k0) + 1.6, Color(Ink.LINE, 0.55 * (1.0 - k0 * k0)), true, -1.0, true)
	for p in _puffs:
		var k: float = p[2] / p[3]
		draw_circle(p[0], p[4] * (0.55 + 0.7 * k), Color(p[5], 0.85 * (1.0 - k * k)), true, -1.0, true)
	for b in _bits:
		var h: float = b[4] * 0.5
		var a := clampf((b[3] - b[2]) * 5.0, 0.0, 1.0)
		var q := Transform2D(b[6], b[0]) * Ink.pts([Vector2(-h, -h * 0.6), Vector2(h, -h * 0.7), Vector2(h * 0.8, h * 0.6), Vector2(-h * 0.9, h * 0.5)])
		draw_colored_polygon(q, Color(b[5], a))
		q.append(q[0])
		draw_polyline(q, Color(Ink.LINE, a), 2.0, true)
	for p in _pops:
		var t: float = p[2]
		var s := 1.0 + 0.5 * exp(-t * 16.0) * cos(t * 26.0) if t > 0.05 else lerpf(0.3, 1.5, t / 0.05)
		var a := clampf((0.9 - t) * 4.0, 0.0, 1.0)
		var fs: int = p[3]
		var tw := Ink.TEKO.get_string_size(p[1], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_set_transform(p[0] + Vector2(0, -46.0 * (1.0 - exp(-t * 5.0))), -0.05, Vector2(s, s))
		draw_string_outline(Ink.TEKO, Vector2(-tw * 0.5, 0), p[1], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 11, Color(Ink.LINE, a))
		draw_string(Ink.TEKO, Vector2(-tw * 0.5, 0), p[1], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(p[4], a))
	draw_set_transform(Vector2.ZERO)
