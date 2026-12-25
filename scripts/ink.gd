class_name Ink
extends RefCounted
## Hand-drawn comic helpers for CanvasItem._draw(): wobbly ink lines, plaster,
## cracks, exposed brick, union-outlined blobs (clouds, foliage).

const LINE := Color(0.075, 0.055, 0.06)
const W := 3.0
const TEKO := preload("res://assets/fonts/Teko-Bold.woff2")


static func pts(arr: Array) -> PackedVector2Array:
	return PackedVector2Array(arr)


static func rect_pts(r: Rect2) -> PackedVector2Array:
	return pts([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])


## Subdivide and jitter a path perpendicular to each segment.
static func wobble(rng: RandomNumberGenerator, p: PackedVector2Array, closed: bool, amp := 1.1, step := 14.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := p.size()
	var segs := n if closed else n - 1
	for i in segs:
		var a := p[i]
		var b := p[(i + 1) % n]
		var k := maxi(1, int(a.distance_to(b) / step))
		var nrm := (b - a).orthogonal().normalized()
		for j in k:
			var off := 0.0 if j == 0 else rng.randf_range(-amp, amp)
			out.append(a.lerp(b, float(j) / k) + nrm * off)
	if closed:
		out.append(out[0])
	else:
		out.append(p[n - 1])
	return out


static func line(ci: CanvasItem, rng: RandomNumberGenerator, p: PackedVector2Array, closed := false, width := W, col := LINE) -> void:
	ci.draw_polyline(wobble(rng, p, closed), col, width * rng.randf_range(0.85, 1.15), true)


static func poly(ci: CanvasItem, rng: RandomNumberGenerator, p: PackedVector2Array, fill: Color, width := W) -> void:
	ci.draw_colored_polygon(p, fill)
	if width > 0.0:
		line(ci, rng, p, true, width)


static func box(ci: CanvasItem, rng: RandomNumberGenerator, r: Rect2, fill: Color, width := W) -> void:
	poly(ci, rng, rect_pts(r), fill, width)


static func vgrad(ci: CanvasItem, r: Rect2, top: Color, bottom: Color) -> void:
	ci.draw_polygon(rect_pts(r), PackedColorArray([top, top, bottom, bottom]))


static func ellipse(c: Vector2, rx: float, ry: float, n := 20, from := 0.0, to := TAU) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in n + 1:
		var a := lerpf(from, to, float(i) / n)
		out.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return out
