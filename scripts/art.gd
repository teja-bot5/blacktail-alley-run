class_name Art
extends RefCounted
## Painted sprites cut from docs/art-reference.png (see docs/ART.md).
## Textures hold 2 px per game unit; draw() works in game units.

const K := 0.5
const T := {
	"cloud1": preload("res://assets/art/cloud1.png"), "cloud3": preload("res://assets/art/cloud3.png"), "cloud4": preload("res://assets/art/cloud4.png"),
	"tower1": preload("res://assets/art/tower1.png"), "tower2": preload("res://assets/art/tower2.png"), "mid": preload("res://assets/art/mid_a.png"),
	"tree": preload("res://assets/art/tree.png"), "bush": preload("res://assets/art/bush.png"), "house": preload("res://assets/art/house.png"),
	"pole": preload("res://assets/art/pole.png"), "wall": preload("res://assets/art/wall_b.png"), "slab": preload("res://assets/art/slab.png"),
	"cap": preload("res://assets/art/cap.png"), "tank": preload("res://assets/art/tank.png"), "ac": preload("res://assets/art/ac.png"),
	"rug": preload("res://assets/art/rug.png"), "rug_flat": preload("res://assets/art/rug_flat.png"), "rug_blue": preload("res://assets/art/rug_blue.png"), "pipe": preload("res://assets/art/pipe.png"),
	"brick1": preload("res://assets/art/brick1.png"), "brick2": preload("res://assets/art/brick2.png"), "plant": preload("res://assets/art/plant.png"),
	"crate": preload("res://assets/art/crate.png"), "stub": preload("res://assets/art/stub.png"), "danger": preload("res://assets/art/danger.png"),
	"face": preload("res://assets/art/face.png"), "heart": preload("res://assets/art/heart.png"), "fish": preload("res://assets/art/fish.png"),
	"jump": preload("res://assets/art/ico_jump.png"), "slide": preload("res://assets/art/ico_slide.png"),
	"window": preload("res://assets/art/window2.png"), "dish": preload("res://assets/art/dish.png"), "crow": preload("res://assets/art/crow.png"),
	"head": preload("res://assets/art/head.png"),
}
const BOARDS := [
	preload("res://assets/art/board0.png"), preload("res://assets/art/board1.png"), preload("res://assets/art/board2.png"), preload("res://assets/art/board3.png"),
	preload("res://assets/art/board4.png"), preload("res://assets/art/board5.png"), preload("res://assets/art/board6.png"), preload("res://assets/art/board7.png"),
]


static func size(n: String) -> Vector2:
	return T[n].get_size() * K


## Top-left at p. Negative sx mirrors in place.
static func draw(ci: CanvasItem, n: String, p: Vector2, s := 1.0, col := Color.WHITE, flip := false) -> void:
	var z := size(n) * s
	ci.draw_texture_rect(T[n], Rect2(p, Vector2(-z.x if flip else z.x, z.y)), false, col)


## Standing on p (bottom centre).
static func stand(ci: CanvasItem, n: String, p: Vector2, s := 1.0, col := Color.WHITE, flip := false) -> void:
	var z := size(n) * s
	draw(ci, n, p - Vector2(z.x * 0.5, z.y), s, col, flip)


## Repeat a texture across `r` (game units), cropping the last tile.
static func tile(ci: CanvasItem, n: String, r: Rect2, col := Color.WHITE, phase := 0.0) -> void:
	var z := size(n)
	var y := 0.0
	while y < r.size.y:
		var h := minf(z.y, r.size.y - y)
		var x := -fposmod(phase, z.x)
		while x < r.size.x:
			var a := maxf(x, 0.0)
			var b := minf(x + z.x, r.size.x)
			ci.draw_texture_rect_region(T[n], Rect2(r.position + Vector2(a, y), Vector2(b - a, h)), Rect2((a - x) / K, 0, (b - a) / K, h / K), col)
			x += z.x
		y += z.y


## Pull the bottom rows of a sprite down to y1: walls and posts have no end.
static func extend(ci: CanvasItem, n: String, p: Vector2, s: float, y1: float, col := Color.WHITE, flip := false) -> void:
	var t: Texture2D = T[n]
	var z := size(n) * s
	var y := p.y + z.y - 0.5
	if y1 > y:
		ci.draw_texture_rect_region(t, Rect2(p.x, y, -z.x if flip else z.x, y1 - y), Rect2(0, t.get_height() - 5, t.get_width(), 3), col)
