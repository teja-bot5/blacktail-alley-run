class_name Fish
extends Node2D
## Collectibles: golden fish-bone token, or a milk bottle that gives a heart back.

var milk := false
var collected := false
var home := Vector2.ZERO
var _t := randf() * TAU


func _ready() -> void:
	home = position


static func paint(ci: CanvasItem, at: Vector2, s: float) -> void:
	var z := Vector2(47, 38) * s
	ci.draw_texture_rect(Art.T.fish, Rect2(at - z * 0.5, z), false)


static func paint_milk(ci: CanvasItem, at: Vector2, s: float) -> void:
	var b := Ink.pts([at + Vector2(-6, -20) * s, at + Vector2(6, -20) * s, at + Vector2(6, -11) * s, at + Vector2(12, -3) * s, at + Vector2(12, 18) * s, at + Vector2(-12, 18) * s, at + Vector2(-12, -3) * s, at + Vector2(-6, -11) * s])
	var q := PackedVector2Array(b)
	q.append(b[0])
	q.append(b[1])
	ci.draw_polyline(q, Ink.LINE, 6.0 * s, true)
	ci.draw_colored_polygon(b, Color(0.97, 0.97, 0.94))
	ci.draw_rect(Rect2(at + Vector2(-12, 0) * s, Vector2(24, 11) * s), Color(0.20, 0.46, 0.66))
	ci.draw_rect(Rect2(at + Vector2(6, -2) * s, Vector2(4, 19) * s), Color(0.78, 0.80, 0.84, 0.8))
	ci.draw_rect(Rect2(at + Vector2(-8, -25) * s, Vector2(16, 6) * s), Color(0.80, 0.16, 0.14))
	ci.draw_circle(at + Vector2(-3, 5.5) * s, 3.0 * s, Color(0.97, 0.97, 0.94))


func _process(delta: float) -> void:
	_t += delta * 4.0
	rotation = sin(_t) * 0.12
	if collected:
		scale += Vector2.ONE * delta * 7.0
		modulate.a -= delta * 7.0
		if modulate.a <= 0.0:
			queue_free()


func _draw() -> void:
	if milk:
		Glow.pool(self, Vector2.ZERO, 46, Color(1, 1, 0.9, 0.5))
		paint_milk(self, Vector2(0, -4), 1.0)
	else:
		paint(self, Vector2.ZERO, 0.92)
