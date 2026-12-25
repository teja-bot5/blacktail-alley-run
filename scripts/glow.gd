class_name Glow
extends Node2D
## Additive light layer: soft pools, lit windows, fairy lights. The owner fades
## it with `modulate.a`, so light only exists when the sun is down.

static var _tex: GradientTexture2D
static var _mat: CanvasItemMaterial

var pools: Array = []    # [pos, radius, Color]
var panes: Array = []    # [Rect2, Color]


static func texture() -> GradientTexture2D:
	if _tex == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.25, 0.6, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.45), Color(1, 1, 1, 0.1), Color(1, 1, 1, 0)])
		_tex = GradientTexture2D.new()
		_tex.gradient = g
		_tex.fill = GradientTexture2D.FILL_RADIAL
		_tex.fill_from = Vector2(0.5, 0.5)
		_tex.fill_to = Vector2(1.0, 0.5)
		_tex.width = 128
		_tex.height = 128
	return _tex


static func additive() -> CanvasItemMaterial:
	if _mat == null:
		_mat = CanvasItemMaterial.new()
		_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return _mat


static func pool(ci: CanvasItem, at: Vector2, r: float, col: Color) -> void:
	ci.draw_texture_rect(texture(), Rect2(at - Vector2(r, r), Vector2(r, r) * 2.0), false, col)


func _init() -> void:
	material = additive()
	modulate.a = 0.0


func _draw() -> void:
	for p in panes:
		var r: Rect2 = p[0]
		draw_rect(r, p[1])
		pool(self, r.get_center(), maxf(r.size.x, r.size.y) * 1.5, Color(p[1], 0.5))
	for p in pools:
		pool(self, p[0], p[1], p[2])
