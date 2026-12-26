class_name Flock
extends Node2D
## Rooftop pigeons. They peck about until the cat gets close, then burst away.

const SCARE := 300.0
var birds: Array = []  # [pos, vel, phase, flying, face]
var fled := false
var _t := randf() * 10.0


func _init(n := 5) -> void:
	for i in n:
		birds.append([Vector2((i - (n - 1) * 0.5) * 44.0 + randf_range(-9, 9), 0), Vector2.ZERO, randf() * TAU, false, 1.0 if randf() < 0.5 else -1.0])


func scare() -> void:
	if fled:
		return
	fled = true
	for b in birds:
		b[1] = Vector2(randf_range(120, 420), randf_range(-420, -250))
		b[3] = true


func _process(dt: float) -> void:
	_t += dt
	for b in birds:
		if b[3]:
			b[0] += b[1] * dt
			b[1].y -= 60.0 * dt
			b[2] += dt * 34.0
	if fled and birds[0][0].y < -700.0:
		queue_free()
	queue_redraw()


func _draw() -> void:
	for b in birds:
		if b[3]:
			var p: Vector2 = b[0]
			var flap := sin(b[2])
			if absf(flap) < 0.2:
				flap = 0.2  # a flat wing is not a polygon
			var g := Color(0.44, 0.46, 0.52)
			draw_colored_polygon(Ink.pts([p + Vector2(-3, 0), p + Vector2(-9, -17 * flap - 2), p + Vector2(6, -1)]), g.darkened(0.25))
			draw_colored_polygon(Ink.ellipse(p, 11, 5, 10), g)
			draw_circle(p + Vector2(10, -3), 4.0, Color(0.24, 0.32, 0.32))
			draw_colored_polygon(Ink.pts([p + Vector2(-2, 0), p + Vector2(-13, -20 * flap), p + Vector2(7, 0)]), g.lightened(0.25))
		else:
			var peck := maxf(sin(_t * 2.2 + b[2]) - 0.55, 0.0) * 2.0
			_pigeon(b[0], b[4], peck)


func _pigeon(p: Vector2, f: float, peck: float) -> void:
	var g := Color(0.46, 0.48, 0.54)
	var head := p + Vector2(9 * f, -19 + 13 * peck)
	draw_line(p + Vector2(1, -5), p + Vector2(1, 0), Color(0.75, 0.3, 0.25), 1.6)
	draw_colored_polygon(Ink.pts([p + Vector2(-6 * f, -12), p + Vector2(-19 * f, -6), p + Vector2(-6 * f, -5)]), g.darkened(0.3))
	draw_circle(p + Vector2(0, -10), 9.6, Ink.LINE)
	draw_circle(p + Vector2(0, -10), 8.2, g)
	draw_line(p + Vector2(5 * f, -13), head, Color(0.24, 0.42, 0.38), 7.0)
	draw_circle(head, 4.6, Color(0.24, 0.32, 0.34))
	draw_line(head + Vector2(4 * f, 1), head + Vector2(8 * f, 2.5), Color(0.85, 0.7, 0.5), 2.0)
	draw_circle(head + Vector2(1.5 * f, -1), 1.1, Color(1.0, 0.5, 0.2))
	draw_line(p + Vector2(-9 * f, -10), p + Vector2(2 * f, -8), g.darkened(0.45), 2.0)


static func crow(ci: CanvasItem, p: Vector2, f: float) -> void:
	var c := Color(0.09, 0.08, 0.1)
	ci.draw_colored_polygon(Ink.pts([p + Vector2(7 * f, -13), p + Vector2(2 * f, -15), p + Vector2(-9 * f, -4), p + Vector2(-17 * f, 3), p + Vector2(-3 * f, -2), p + Vector2(5 * f, -5)]), c)
	ci.draw_circle(p + Vector2(6 * f, -14), 3.8, c)
	ci.draw_colored_polygon(Ink.pts([p + Vector2(8 * f, -16), p + Vector2(15 * f, -13), p + Vector2(8 * f, -12)]), c)
	ci.draw_line(p + Vector2(0, -4), p, c, 1.3)
