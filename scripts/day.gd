class_name Day
extends RefCounted
## Colour script. One warm world that moves from afternoon to night and back
## as the cat covers distance. Every colour the scene reacts to lives here.

const LOOP := 1200.0  # metres for a full day
const KEYS := [
	[0.0, {"top": Color(0.40, 0.76, 0.96), "hor": Color(0.80, 0.90, 0.88), "haze": Color(0.72, 0.84, 0.88), "tint": Color(1.0, 1.0, 1.0),
		"rim": Color(1.0, 0.90, 0.66), "sun": Color(1.0, 0.95, 0.78), "pos": Vector2(0.80, -0.22), "lights": 0.0, "stars": 0.0, "moon": 0.0}],
	[130.0, {"top": Color(0.38, 0.72, 0.92), "hor": Color(0.90, 0.90, 0.78), "haze": Color(0.80, 0.85, 0.80), "tint": Color(1.02, 0.99, 0.94),
		"rim": Color(1.0, 0.86, 0.56), "sun": Color(1.0, 0.92, 0.70), "pos": Vector2(0.79, -0.06), "lights": 0.0, "stars": 0.0, "moon": 0.0}],
	[260.0, {"top": Color(0.35, 0.47, 0.66), "hor": Color(1.0, 0.70, 0.36), "haze": Color(0.97, 0.72, 0.48), "tint": Color(1.08, 0.86, 0.66),
		"rim": Color(1.0, 0.72, 0.32), "sun": Color(1.0, 0.82, 0.48), "pos": Vector2(0.76, 0.46), "lights": 0.15, "stars": 0.0, "moon": 0.0}],
	[400.0, {"top": Color(0.17, 0.16, 0.38), "hor": Color(0.95, 0.44, 0.34), "haze": Color(0.62, 0.37, 0.47), "tint": Color(0.78, 0.56, 0.66),
		"rim": Color(1.0, 0.52, 0.40), "sun": Color(1.0, 0.50, 0.30), "pos": Vector2(0.73, 0.60), "lights": 0.8, "stars": 0.25, "moon": 0.0}],
	[430.0, {"top": Color(0.12, 0.13, 0.33), "hor": Color(0.70, 0.36, 0.38), "haze": Color(0.45, 0.31, 0.46), "tint": Color(0.66, 0.54, 0.70),
		"rim": Color(0.92, 0.58, 0.60), "sun": Color(0.8, 0.32, 0.28), "pos": Vector2(0.72, 0.78), "lights": 1.0, "stars": 0.5, "moon": 0.0}],
	[480.0, {"top": Color(0.05, 0.08, 0.21), "hor": Color(0.23, 0.26, 0.46), "haze": Color(0.19, 0.24, 0.43), "tint": Color(0.52, 0.56, 0.80),
		"rim": Color(0.62, 0.78, 1.0), "sun": Color(0.45, 0.50, 0.66), "pos": Vector2(0.24, 0.50), "lights": 1.0, "stars": 0.9, "moon": 1.0}],
	[760.0, {"top": Color(0.05, 0.07, 0.19), "hor": Color(0.24, 0.28, 0.48), "haze": Color(0.20, 0.25, 0.44), "tint": Color(0.52, 0.56, 0.80),
		"rim": Color(0.62, 0.78, 1.0), "sun": Color(0.45, 0.50, 0.66), "pos": Vector2(0.30, 0.20), "lights": 1.0, "stars": 1.0, "moon": 1.0}],
	[830.0, {"top": Color(0.16, 0.22, 0.42), "hor": Color(0.80, 0.52, 0.52), "haze": Color(0.52, 0.45, 0.56), "tint": Color(0.70, 0.66, 0.80),
		"rim": Color(1.0, 0.74, 0.72), "sun": Color(0.42, 0.36, 0.42), "pos": Vector2(0.31, 0.72), "lights": 0.7, "stars": 0.3, "moon": 1.0}],
	[840.0, {"top": Color(0.18, 0.25, 0.46), "hor": Color(0.86, 0.56, 0.54), "haze": Color(0.58, 0.49, 0.58), "tint": Color(0.73, 0.68, 0.80),
		"rim": Color(1.0, 0.76, 0.72), "sun": Color(0.7, 0.42, 0.36), "pos": Vector2(0.84, 0.80), "lights": 0.6, "stars": 0.2, "moon": 0.0}],
	[930.0, {"top": Color(0.34, 0.50, 0.72), "hor": Color(1.0, 0.76, 0.62), "haze": Color(0.86, 0.76, 0.75), "tint": Color(0.95, 0.88, 0.89),
		"rim": Color(1.0, 0.84, 0.72), "sun": Color(1.0, 0.80, 0.62), "pos": Vector2(0.83, 0.50), "lights": 0.1, "stars": 0.0, "moon": 0.0}],
	[1200.0, {}],
]


static func sample(metres: float) -> Dictionary:
	var m := fposmod(metres, LOOP)
	for i in KEYS.size() - 1:
		if m <= KEYS[i + 1][0]:
			var a: Dictionary = KEYS[i][1]
			var b: Dictionary = KEYS[i + 1][1]
			if b.is_empty():
				b = KEYS[0][1]
			var t: float = (m - KEYS[i][0]) / (KEYS[i + 1][0] - KEYS[i][0])
			var out := {}
			for k in a:
				out[k] = lerp(a[k], b[k], t)
			return out
	return KEYS[0][1]


static func v3(c: Color) -> Vector3:
	return Vector3(c.r, c.g, c.b)


static func material(amt: float, mist: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://scripts/grade.gdshader")
	m.set_shader_parameter("amt", amt)
	m.set_shader_parameter("mist", mist)
	return m


static func apply(m: ShaderMaterial, d: Dictionary, lift := 0.0) -> void:
	m.set_shader_parameter("tint", v3(d.tint.lerp(Color.WHITE, lift)))
	m.set_shader_parameter("haze", v3(d.haze))
