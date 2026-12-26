class_name Cat2D
extends Node2D
## Illustrated black cat drawn procedurally in 2D: slim athletic silhouette,
## amber eye, union ink outline. Origin = ground point under the cat, +x = forward.
##
## Motion: planted-foot rotary gallop (stance feet are locked to the roof, so
## they never slide), anticipation/takeoff/tuck/reach/landing jump poses, belly
## slide, sitting idle (breathing, blinking, looking around), spring-chain tail.
## Poses are blended, then legs are solved with 2-bone IK.

signal footfall(world_pos: Vector2)

const BODY := Color(0.098, 0.090, 0.094)  # matches the painted head
const FAR := Color(0.075, 0.066, 0.072)
const LIFT := Color(0.125, 0.116, 0.122)  # soft top plane so the black still has form
const EYE := Color(1.0, 0.84, 0.08)
const OUT := 1.7
const HEAD_K := 0.25      # head sprite px -> units
const HEAD_C := Vector2(106, 100)  # skull centre in the sprite
const EYE_C := Vector2(4.6, -0.6)  # eye, relative to the skull centre
# Gallop: a foot is planted for DUTY of the stride, then follows these keys
# [time in stride, x from its anchor, y, paw angle]. Hind legs drive and trail,
# front legs fold and reach; between them the cat is fully airborne twice.
const HIND_DUTY := 0.26
const FRONT_DUTY := 0.24
const HIND_AIR := [[0.40, -50.0, -11.0, 2.2], [0.62, -4.0, -25.0, 1.5], [0.86, 35.0, -12.0, 0.2]]
const FRONT_AIR := [[0.42, -25.0, -18.0, 2.0], [0.66, 10.0, -29.0, 1.4], [0.87, 49.0, -17.0, -0.3]]
const TAIL_N := 9
const TAIL_LEN := 8.6
# Leg indices: 0 hind-near, 1 hind-far, 2 front-near, 3 front-far.
const OFFS := [0.0, 0.93, 0.54, 0.46]

# Inputs (set by the game every frame)
var speed := 0.0
var vy := 0.0
var grounded := true
var sliding := false
var sitting := true
var crouch := 0.0
var flinch := 0.0
var spin := 0.0            # air-flip angle (radians)
var zoom := 0.0            # 0..1 zoomies glow
var night := 0.0           # 0..1: moonlit outline so black never drowns in dark
var frozen := false        # hit-stop: hold the pose
var rim := Color(1.0, 0.9, 0.66)
var collar := Color(0.80, 0.16, 0.14)
var eye_pos := Vector2.ZERO  # global, for the zoomies eye streak

var phase := 0.0
var stride := 150.0        # px covered per gallop cycle
var land := 0.0
var _t := 0.0
var _w := {"sit": 1.0, "air": 0.0, "slide": 0.0, "crouch": 0.0, "tuck": 0.0}
var _was_grounded := true
var _prev_vy := 0.0
var _tail_base := PI - 0.2
var _tail_base_v := 0.0
var _tail: Array = []  # [rel_angle, vel]
var _blink := 0.0
var _blink_in := 2.0
var _look := 0.0
var _look_to := 0.0
var _look_in := 1.5
var _was_stance := [false, false, false, false]
var _pose := {}
var _bell := 0.0
var _body_xf := Transform2D.IDENTITY


func _ready() -> void:
	for i in TAIL_N:
		_tail.append([0.0, 0.0])


# ---------------- Poses ----------------
# feet: per leg [x, y, paw_angle, hock_dx, hock_dy]   (hock only used by hind legs)

func _foot(i: int) -> Array:
	var hind := i < 2
	var duty := HIND_DUTY if hind else FRONT_DUTY
	var air: Array = HIND_AIR if hind else FRONT_AIR
	var anchor := -30.0 if hind else 34.0
	var travel := stride * duty  # exactly what the roof moves: no skating
	var p := fposmod(phase + OFFS[i], 1.0)
	var down := 22.0 if hind else 26.0
	if p < duty:
		return [anchor + down - travel * p / duty, 0.0, 0.0, -7.0, -13.0]
	var k := [[duty, down - travel, 0.0, 0.35], air[0], air[1], air[2], [1.0, down, 0.0, 0.0]]
	var n := 0
	while n < 3 and p > k[n + 1][0]:
		n += 1
	var a: Array = k[n]
	var b: Array = k[n + 1]
	var t: float = (p - a[0]) / (b[0] - a[0])
	var pre: Array = k[n - 1] if n > 0 else [a[0] - 0.12, a[1] + travel * 0.4, 0.0, 0.0]
	var post: Array = k[n + 2] if n < 3 else [1.1, down - travel * 0.4, 0.0, 0.0]
	var o := [0.0, 0.0, 0.0]
	for j in 3:
		o[j] = cubic_interpolate(a[j + 1], b[j + 1], pre[j + 1], post[j + 1], t)
	var lift := clampf(-o[1] / 20.0, 0.0, 1.0)
	return [anchor + o[0], minf(o[1], -9.0 * maxf(sin(o[2]), 0.0)), o[2], -7.0 - 6.0 * lift, -13.0 + 6.0 * lift]


func _run_pose() -> Dictionary:
	var reach := cos(TAU * (phase - 0.38))          # +1 flat-out, -1 bunched up
	var hop := cos(TAU * 2.0 * (phase - 0.38))      # +1 in both flights
	var rock := cos(TAU * (phase - 0.60))           # rump high while the front lands
	var feet := []
	for i in 4:
		feet.append(_foot(i))
	var hip := Vector2(-34.0 - 5.0 * reach, -46.0 - 2.0 * hop - 2.4 * rock)
	var sh := Vector2(30.0 + 4.5 * reach, -48.0 - 1.8 * hop + 2.4 * rock)
	return {
		"hip": hip, "sh": sh, "arch": 1.5 - 7.0 * reach,
		"head": Vector2(23.0 - 2.5 * reach, -19.0 - 2.4 * rock + 1.8 * hop), "hang": 0.05 * rock - 0.05 * reach, "feet": feet,
		"tail": PI + 0.20 + 0.16 * rock, "curl": [0.0, -0.05, -0.07, -0.05, 0.02 + 0.05 * reach, 0.09, 0.13, 0.15, 0.13],
		"ear": 0.2, "lid": 1.0,
	}


func _air_pose(rise: float, fall: float) -> Dictionary:
	var apex := clampf(1.0 - rise - fall, 0.0, 1.0)
	var r := {  # takeoff / extension
		"hip": Vector2(-40, -48), "sh": Vector2(31, -60), "arch": -8.0, "head": Vector2(25, -20), "hang": -0.22,
		"feet": [[-84, -8, 2.7, -11, -5], [-76, -3, 2.6, -11, -5], [72, -50, -0.4, 0, 0], [64, -42, -0.2, 0, 0]],
		"tail": PI - 0.1, "curl": [0.0, 0.02, 0.04, 0.05, 0.05, 0.06, 0.08, 0.1, 0.1], "ear": 0.4, "lid": 1.15,
	}
	var a := {  # tuck
		"hip": Vector2(-32, -52), "sh": Vector2(27, -55), "arch": 11.0, "head": Vector2(23, -19), "hang": 0.0,
		"feet": [[-12, -24, 1.4, -14, -4], [-8, -22, 1.4, -14, -4], [14, -26, 1.6, 0, 0], [10, -24, 1.6, 0, 0]],
		"tail": PI + 0.65, "curl": [0.0, 0.08, 0.12, 0.14, 0.14, 0.12, 0.1, 0.06, 0.0], "ear": 0.3, "lid": 1.15,
	}
	var f := {  # reach for landing
		"hip": Vector2(-37, -50), "sh": Vector2(30, -46), "arch": -3.0, "head": Vector2(25, -15), "hang": 0.16,
		"feet": [[-34, -16, 0.9, -12, -8], [-28, -12, 0.9, -12, -8], [52, 0, -0.2, 0, 0], [46, -2, -0.1, 0, 0]],
		"tail": PI + 0.45, "curl": [0.0, 0.04, 0.08, 0.1, 0.12, 0.12, 0.1, 0.08, 0.04], "ear": 0.3, "lid": 1.1,
	}
	var out := _mix(a, r, rise / maxf(rise + apex, 0.001) if rise > 0.0 else 0.0)
	return _mix(out, f, fall)


## Curled up for the flip: a tight shape turns cleanly, loose legs flail.
func _tuck_pose() -> Dictionary:
	return {
		"hip": Vector2(-21, -42), "sh": Vector2(19, -46), "arch": 15.0, "head": Vector2(19, -9), "hang": 0.42,
		"feet": [[2, -21, 0.9, -14, -4], [6, -20, 0.9, -14, -4], [10, -24, 1.9, 0, 0], [14, -22, 1.9, 0, 0]],
		"tail": PI + 0.5, "curl": [-0.15, -0.28, -0.34, -0.36, -0.36, -0.34, -0.3, -0.26, -0.2], "ear": 0.6, "lid": 1.0,
	}


func _crouch_pose(base: Dictionary) -> Dictionary:
	var c := base.duplicate(true)
	c.hip += Vector2(1, 9)
	c.sh += Vector2(-1, 8)
	c.arch += 3.0
	c.head += Vector2(-1, 4)
	c.hang += 0.12
	for f in c.feet:
		if f[1] > -1.0:  # planted feet stay planted
			continue
		f[1] = minf(f[1] + 10.0, 0.0)
	return c


func _slide_pose() -> Dictionary:
	return {
		"hip": Vector2(-40, -20), "sh": Vector2(32, -22), "arch": -5.0, "head": Vector2(27, -9), "hang": 0.10,
		"feet": [[-84, 0, 2.6, -12, -2], [-78, 0, 2.6, -12, -2], [70, 0, -0.1, 0, 0], [64, 0, -0.1, 0, 0]],
		"tail": PI + 0.06, "curl": [0.0, 0.0, 0.01, 0.02, 0.02, 0.03, 0.04, 0.05, 0.06], "ear": 1.0, "lid": 0.75,
	}


func _sit_pose() -> Dictionary:
	var breathe := sin(_t * 1.7)
	return {
		"hip": Vector2(-20, -17), "sh": Vector2(6, -60 - 1.2 * breathe), "arch": 5.0 + breathe, "head": Vector2(11, -17),
		"hang": -0.08 + _look,
		"feet": [[2, 0, 0.0, -18, -2], [-2, 0, 0.0, -17, -2], [14, 0, 0.0, 0, 0], [8, 0, 0.0, 0, 0]],
		"tail": PI - 0.25, "curl": [0.35, 0.25, 0.12, 0.0, -0.08, -0.15, -0.25, -0.38 + 0.25 * sin(_t * 2.3), -0.45 + 0.4 * sin(_t * 2.3 - 0.6)],
		"ear": 0.0 + 0.4 * maxf(sin(_t * 0.9) - 0.92, 0.0) * 10.0, "lid": 1.0,
	}


func _mix(a: Dictionary, b: Dictionary, w: float) -> Dictionary:
	if w <= 0.0:
		return a
	if w >= 1.0:
		return b
	var o := {}
	for k in a:
		var va = a[k]
		var vb = b[k]
		if k == "feet":
			var feet := []
			for i in 4:
				var f := []
				for j in 5:
					f.append(lerpf(va[i][j], vb[i][j], w))
				feet.append(f)
			o[k] = feet
		elif k == "curl":
			var c := []
			for j in TAIL_N:
				c.append(lerpf(va[j], vb[j], w))
			o[k] = c
		elif k == "tail" or k == "hang":
			o[k] = lerp_angle(va, vb, w)
		else:
			o[k] = lerp(va, vb, w)
	return o


# ---------------- Update ----------------

func _process(delta: float) -> void:
	if frozen:
		return
	delta = minf(delta, 0.05)
	_bell = lerpf(_bell, clampf(-vy * 0.0006 + sin(phase * TAU * 2.0) * 0.25, -0.8, 0.8), 1.0 - exp(-14.0 * delta))
	_t += delta
	if grounded and not _was_grounded:
		land = clampf(_prev_vy / 1100.0, 0.35, 1.0)
		phase = 0.46  # come down on the front paws and roll straight into the stride
	_was_grounded = grounded
	land = move_toward(land, 0.0, delta * 4.0)
	var acc_up := -(vy - _prev_vy) / maxf(delta, 0.001) if not grounded else 0.0
	_prev_vy = vy

	var ws := _approach("sit", 1.0 if sitting else 0.0, 7.0, delta)
	var wa := _approach("air", 0.0 if grounded else 1.0, 16.0, delta)
	var wsl := _approach("slide", 1.0 if sliding else 0.0, 16.0, delta)
	var wc := _approach("crouch", maxf(crouch, land), 26.0, delta)
	var freq := lerpf(2.8, 3.9, clampf((speed - 430.0) / 560.0, 0.0, 1.0))
	stride = speed / freq / scale.x
	phase = fposmod(phase + delta * freq * (1.0 if speed > 1.0 else 0.0), 1.0)

	var pose := _run_pose()
	pose = _mix(pose, _air_pose(clampf(-vy / 900.0, 0.0, 1.0), clampf(vy / 900.0, 0.0, 1.0)), wa)
	pose = _mix(pose, _tuck_pose(), _approach("tuck", 1.0 if spin != 0.0 else 0.0, 22.0, delta))
	pose = _mix(pose, _slide_pose(), wsl)
	pose = _mix(pose, _crouch_pose(pose), wc * (1.0 - wa))
	pose = _mix(pose, _sit_pose(), ws)
	_pose = pose

	_idle_update(delta)
	_tail_update(delta, acc_up)
	_emit_footfalls(ws, wa, wsl)
	flinch = move_toward(flinch, 0.0, delta * 3.0)
	queue_redraw()


func _approach(key: String, target: float, rate: float, delta: float) -> float:
	_w[key] = lerpf(_w[key], target, 1.0 - exp(-rate * delta))
	return _w[key]


func _idle_update(delta: float) -> void:
	_blink_in -= delta
	if _blink_in <= 0.0:
		_blink = 1.0
		_blink_in = randf_range(1.8, 4.2)
	_blink = move_toward(_blink, 0.0, delta * 7.0)
	_look_in -= delta
	if _look_in <= 0.0:
		_look_to = [-0.25, -0.1, 0.0, 0.12][randi() % 4]
		_look_in = randf_range(1.2, 3.0)
	_look = lerpf(_look, _look_to, 1.0 - exp(-4.0 * delta))


func _tail_update(delta: float, acc_up: float) -> void:
	var k0 := 90.0
	_tail_base_v += (k0 * angle_difference(_tail_base, _pose.tail) - 2.0 * sqrt(k0) * 0.6 * _tail_base_v) * delta
	_tail_base += _tail_base_v * delta
	var drive := clampf(-acc_up * 0.00004, -0.25, 0.25)
	for i in TAIL_N:
		var s: Array = _tail[i]
		var k := 140.0 - 9.0 * i
		var target: float = _pose.curl[i] + drive * (0.3 + 0.12 * i)
		s[1] += (k * (target - s[0]) - 2.0 * sqrt(k) * 0.42 * s[1]) * delta
		s[0] += s[1] * delta


func _emit_footfalls(ws: float, wa: float, wsl: float) -> void:
	for i in 4:
		var p := fposmod(phase + OFFS[i], 1.0)
		var stance := p < (HIND_DUTY if i < 2 else FRONT_DUTY)
		if stance and not _was_stance[i] and i % 2 == 0 and grounded and ws < 0.5 and wa < 0.5 and wsl < 0.5 and speed > 1.0:
			footfall.emit(to_global(Vector2(_pose.feet[i][0], 0)))
		_was_stance[i] = stance


# ---------------- Drawing ----------------

func _ik(a: Vector2, target: Vector2, l1: float, l2: float, bend: float) -> PackedVector2Array:
	var d := clampf(a.distance_to(target), absf(l1 - l2) + 0.5, l1 + l2 - 0.5)
	var base := (target - a).angle()
	var ang := base + bend * acos(clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0))
	var j := a + Vector2.from_angle(ang) * l1
	var e := j + (target - j).normalized() * l2
	return PackedVector2Array([a, j, e])


## Catmull-Rom through the joints: legs bend, they do not fold.
func _smooth(p: PackedVector2Array, w: Array) -> Array:
	var q := PackedVector2Array()
	var v := []
	var n := p.size()
	for i in n - 1:
		for j in 5:
			var t := j / 5.0
			q.append(p[i].cubic_interpolate(p[i + 1], p[maxi(i - 1, 0)], p[mini(i + 2, n - 1)], t))
			v.append(lerpf(w[i], w[i + 1], t))
	q.append(p[n - 1])
	v.append(w[n - 1])
	return [q, v]


## Tapered limb as a ready-made triangle strip: nothing to triangulate, so no
## pose can ever produce an invalid polygon, and it is cheap at 120 fps.
func _strip(p: PackedVector2Array, widths: Array, grow: float, col: Color) -> void:
	var n := p.size()
	var v := PackedVector2Array()
	var c := PackedColorArray()
	var idx := PackedInt32Array()
	for i in n:
		var d := (p[mini(i + 1, n - 1)] - p[maxi(i - 1, 0)]).normalized()
		var o: Vector2 = Vector2(-d.y, d.x) * (widths[i] * 0.5 + grow)
		v.append(p[i] + o)
		v.append(p[i] - o)
		c.append(col)
		c.append(col)
		if i > 0:
			var k := i * 2
			idx.append_array([k - 2, k - 1, k, k - 1, k + 1, k])
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), idx, v, c)


func _torso_fill(t: PackedVector2Array, grow: float, col: Color) -> void:
	var mid := PackedVector2Array()
	var w := []
	for i in 25:
		mid.append((t[i] + t[49 - i]) * 0.5)
		w.append(t[i].distance_to(t[49 - i]))
	_strip(mid, w, grow, col)


func _leg(i: int) -> Dictionary:
	var f: Array = _pose.feet[i]
	var hind := i < 2
	var toe := Vector2(f[0], minf(f[1], 0.0) - 3.0)
	var paw_dir := Vector2.from_angle(f[2])
	if hind:
		var root: Vector2 = _pose.hip + Vector2(3, 8)
		var hock := toe + Vector2(f[3], f[4])
		var chain := _ik(root, hock, 21.0, 21.0, -1.0)
		if chain[1].y > -2.0:  # never let a knee poke through the roof
			chain = _ik(root, hock, 21.0, 21.0, 1.0)
		var pts := PackedVector2Array([chain[0], chain[1], chain[2], toe, toe + paw_dir * 8.0])
		return _limb(pts, [21.0, 9.0, 5.0, 4.6, 5.6])
	var root2: Vector2 = _pose.sh + Vector2(0, 12)
	var c2 := _ik(root2, toe, 21.0, 20.0, 1.0)
	return _limb(PackedVector2Array([c2[0], c2[1], c2[2], c2[2] + paw_dir * 8.0]), [13.0, 7.2, 5.0, 5.8])


func _limb(p: PackedVector2Array, w: Array) -> Dictionary:
	var c := _smooth(p, w)
	return {"pts": c[0], "w": c[1]}


func _torso() -> PackedVector2Array:
	var hip: Vector2 = _pose.hip
	var sh: Vector2 = _pose.sh
	var dir := (sh - hip).normalized()
	var up := Vector2(dir.y, -dir.x)
	var a := hip - dir * 12.0
	var b := sh + dir * 9.0
	var ctrl: Vector2 = (a + b) * 0.5 + up * _pose.arch
	var top := PackedVector2Array()
	var bot := PackedVector2Array()
	var tk := [6.5, 9.0, 7.6, 7.2, 8.8, 9.0]
	var bk := [8.0, 12.0, 9.0, 11.0, 16.5, 12.0]
	for i in 25:
		var u := i / 24.0
		var p := a.lerp(ctrl, u).lerp(ctrl.lerp(b, u), u)
		var k := u * 5.0
		var n := mini(int(k), 4)
		var f := k - n
		var q0 := maxi(n - 1, 0)
		var q3 := mini(n + 2, 5)
		top.append(p + up * cubic_interpolate(tk[n], tk[n + 1], tk[q0], tk[q3], f))
		bot.append(p - up * cubic_interpolate(bk[n], bk[n + 1], bk[q0], bk[q3], f))
	bot.reverse()
	return top + bot


func _head_xf() -> Transform2D:
	return Transform2D(_pose.hang + 0.15 * flinch, _pose.sh + _pose.head)


func _draw() -> void:
	if _pose.is_empty():
		return
	# Squash on landing, stretch along fast vertical moves; flip around the belly.
	var st: float = clampf(absf(vy) / 1400.0, 0.0, 1.0) * 0.07 * _w.air - land * 0.07 * (1.0 - _w.sit)
	var xf := Transform2D(0.0, Vector2(1.0 - st * 0.7, 1.0 + st), 0.0, Vector2.ZERO)
	if spin != 0.0:
		var piv := Vector2(0, -44)
		xf = Transform2D(spin, piv) * Transform2D(0.0, -piv)
	_body_xf = xf
	draw_set_transform_matrix(xf)
	eye_pos = to_global(xf * (_head_xf() * EYE_C))
	var edge := Ink.LINE.lerp(rim.darkened(0.18), night * 0.85)
	for i in [1, 3]:  # far legs sit behind the body
		var lg := _leg(i)
		_limb_fill(lg, OUT, edge)
		_limb_fill(lg, 0.0, FAR)
	var torso := _torso()
	var hx := _head_xf()
	var neck := PackedVector2Array([_pose.sh + Vector2(-2, -3), hx.origin + Vector2(-4, 4)])
	var tail := PackedVector2Array([_pose.hip + Vector2(-10, -6)])
	var ang := _tail_base
	var tw := []
	for i in TAIL_N:
		ang += _tail[i][0]
		tail.append(tail[i] + Vector2.from_angle(ang) * TAIL_LEN)
	for i in tail.size():
		tw.append(lerpf(6.4, 4.4, float(i) / tail.size()))
	var near := [_leg(0), _leg(2)]
	var lumps := [[_pose.hip + Vector2(-3, 3.5), 12.6], [_pose.hip + Vector2(3, 9), 11.0], [_pose.sh + Vector2(-2, 5), 13.0],
		[_pose.sh + Vector2(2, -1), 9.0], [_pose.sh + Vector2(-3, -3), 8.6], [tail[-1], 2.4]]
	# Ink pass, then fill pass: the overlap leaves one clean outer line.
	for pass_ in [[OUT, edge], [0.0, BODY]]:
		var g: float = pass_[0]
		var col: Color = pass_[1]
		_strip(tail, tw, g, col)
		_torso_fill(torso, g, col)
		_strip(neck, [19.0, 17.0], g, col)
		for l in lumps:
			draw_circle(l[0], l[1] + g, col, true, -1.0, g > 0.0)
		for lg in near:
			_limb_fill(lg, g, col)
	_details(torso)


func _limb_fill(lg: Dictionary, grow: float, col: Color) -> void:
	_strip(lg.pts, lg.w, grow, col)
	for i in [0, 5, 10, lg.pts.size() - 1]:
		draw_circle(lg.pts[i], lg.w[i] * 0.5 + grow, col, true, -1.0, grow > 0.0)


func _details(torso: PackedVector2Array) -> void:
	# Form: a slightly lifted top plane, then a bright rim where the sun grazes.
	var plane := PackedVector2Array()
	var under := PackedVector2Array()
	for i in range(3, 22):
		plane.append(torso[i])
		under.append(torso[i].lerp(torso[49 - i], 0.26))
	under.reverse()
	draw_colored_polygon(plane + under, LIFT.lerp(BODY, _w.sit))
	var back := PackedVector2Array()
	var cols := PackedColorArray()
	for i in range(2, 23):
		back.append(torso[i] + Vector2(0, -0.4))
		cols.append(Color(rim, sin((i - 2) / 20.0 * PI) * 0.9 * (1.0 - _w.sit)))
	draw_polyline_colors(back, cols, 1.5, true)
	var haunch: Vector2 = _pose.hip + Vector2(-2, 3)
	draw_arc(haunch, 13.5, -1.9, -0.5, 10, Color(rim, 0.35 * (1.0 - _w.sit)), 1.6, true)
	var xf := _head_xf()
	_collar(xf)
	# Painted head from the art reference, with a live eye on top.
	draw_set_transform_matrix(_body_xf * xf)
	draw_texture_rect(Art.T.head, Rect2(-HEAD_C * HEAD_K, Art.T.head.get_size() * HEAD_K), false)
	var lid: float = clampf(_pose.lid, 0.2, 1.15) * (1.0 - sin(_blink * PI) * 0.95)
	var wide := 1.0 + 0.16 * clampf(_w.air + flinch + zoom, 0.0, 1.0)
	draw_colored_polygon(Ink.ellipse(EYE_C, 6.6, 6.0, 20), BODY)
	if lid > 0.12:
		var eye := Ink.ellipse(EYE_C, 5.0 * wide, 5.0 * wide * lid, 24)
		draw_colored_polygon(eye, EYE)
		draw_polyline(eye, Ink.LINE, 1.2, true)
		draw_colored_polygon(Ink.ellipse(EYE_C + Vector2(1.7 + _look * 2.0, 0), 1.25 + 1.5 * zoom, 4.3 * lid * wide, 14), Ink.LINE)
		draw_circle(EYE_C + Vector2(-1.4, -1.8 * lid), 1.0, Color(1, 1, 0.9), true, -1.0, true)
	else:
		draw_line(EYE_C + Vector2(-4.6, 0.4), EYE_C + Vector2(4.8, 0.8), EYE.darkened(0.45), 1.4, true)
	draw_set_transform_matrix(_body_xf)


func _collar(xf: Transform2D) -> void:
	var a: Vector2 = _pose.sh + Vector2(-2, -3)
	var b := xf.origin + Vector2(-4, 4)
	var d := (b - a).normalized()
	var n := Vector2(-d.y, d.x)
	var c := a.lerp(b, 0.62)
	var top := c - n * 8.0
	var low := c + n * 8.4
	draw_line(top, low, Ink.LINE, 7.4, true)
	draw_line(top, low, collar, 4.6, true)
	draw_line(top, top.lerp(low, 0.4), collar.lightened(0.45), 1.6, true)
	var bell := low + Vector2(1.5 + 5.0 * _bell, 3.6)
	draw_circle(bell, 4.4, Ink.LINE, true, -1.0, true)
	draw_circle(bell, 3.1, Color(1.0, 0.80, 0.24), true, -1.0, true)
	draw_circle(bell + Vector2(0.9, -1.0), 1.0, Color(1, 1, 0.85))
