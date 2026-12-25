class_name CatShadow
extends Node2D
## Contact shadow on the roof below the cat. It shrinks with height, which is
## what lets the eye judge a landing.

var height := 0.0
var on_roof := true


func _process(_dt: float) -> void:
	visible = on_roof
	queue_redraw()


func _draw() -> void:
	var k := clampf(1.0 - height / 340.0, 0.22, 1.0)
	draw_colored_polygon(Ink.ellipse(Vector2(-7, 1), 60.0 * k, 6.5 * k, 22), Color(0.12, 0.04, 0.06, 0.48 * k))
