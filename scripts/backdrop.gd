class_name Backdrop
extends Node2D
## One seamless parallax strip, composed from painted sprites.
## Distance = haze in the grade shader plus how slowly the strip slides.

const H := 960.0        # below the screen, so a zoomed-out camera never sees an edge
const LAYERS := {       # scroll factor, day haze, extra haze at night/dusk, strip width
	"clouds": [0.03, 0.0, 0.0, 2300.0], "far": [0.08, 0.10, 0.35, 1700.0], "mid": [0.24, 0.13, 0.26, 2095.0],
	"near": [0.46, 0.13, 0.10, 3000.0], "wires": [0.72, 0.0, 0.05, 2700.0], "front": [1.35, 0.0, 0.0, 2900.0],
}

var kind := "far"
var rng := RandomNumberGenerator.new()
var glow: Glow


func _init(k: String) -> void:
	kind = k
	glow = Glow.new()
	add_child(glow)


func _draw() -> void:
	rng.seed = hash(kind)
	glow.panes.clear()
	glow.pools.clear()
	call("_" + kind)
	glow.queue_redraw()


func _clouds() -> void:
	Art.draw(self, "cloud1", Vector2(700, 96), 1.0)
	Art.draw(self, "cloud3", Vector2(330, 150), 1.05)
	Art.draw(self, "cloud4", Vector2(420, 66), 0.95)
	Art.draw(self, "cloud1", Vector2(1480, 150), 0.78, Color.WHITE, true)
	Art.draw(self, "cloud4", Vector2(1330, 92), 0.7, Color.WHITE, true)
	Art.draw(self, "cloud3", Vector2(2050, 205), 0.8, Color.WHITE, true)


func _far() -> void:
	for t in [["tower2", 60, 262, 1.0, false], ["tower1", 385, 275, 0.92, false], ["tower2", 560, 290, 0.84, true], ["tower1", 850, 262, 1.0, true],
			["tower2", 1000, 280, 0.92, false], ["tower1", 1300, 300, 0.8, false], ["tower2", 1410, 268, 0.96, true]]:
		var p := Vector2(t[1], t[2])
		Art.draw(self, t[0], p, t[3], Color.WHITE, t[4])
		Art.extend(self, t[0], p, t[3], H, Color.WHITE, t[4])
		for i in 14:
			glow.panes.append([Rect2(p + Vector2(rng.randf_range(4, Art.size(t[0]).x * t[3] - 8), rng.randf_range(30, 160)), Vector2(3, 4)), Color(1, 0.74, 0.4, 0.8)])


func _mid() -> void:
	var w := Art.size("mid").x
	var top := 156.0
	for k in 2:
		var p := Vector2(w * k, top)
		Art.draw(self, "mid", p, 1.0, Color.WHITE, k == 1)
		# Windows of the painted houses, lit after dark (texture px -> units).
		for r in [Rect2(66, 243, 72, 60), Rect2(4, 366, 44, 70), Rect2(286, 236, 26, 34), Rect2(1016, 318, 32, 40), Rect2(284, 304, 26, 34)]:
			var q := Rect2(r.position * 0.5, r.size * 0.5)
			if k == 1:
				q.position.x = w - q.end.x
			q.position += p
			glow.panes.append([q, Color(1.0, 0.66, 0.30, 0.75)])
	# Green valley between the houses; also hides both mirror seams.
	Ink.vgrad(self, Rect2(0, 405, w * 2, 58), Color(0.42, 0.44, 0.27, 0.0), Color(0.38, 0.42, 0.26, 1.0))
	Ink.vgrad(self, Rect2(0, 463, w * 2, 160), Color(0.38, 0.42, 0.26), Color(0.20, 0.25, 0.18))
	draw_rect(Rect2(0, 622, w * 2, H - 622), Color(0.20, 0.25, 0.18))
	for i in 26:  # low scrub along the foot of the houses
		Art.draw(self, "tree", Vector2(i * w * 2 / 26.0 - 30, 436 + 14 * (i % 3)), 0.8 + 0.1 * (i % 4), Color(0.90, 0.92, 0.84), i % 2 == 0)
	for t in [[-64, 330, 1.0], [250, 400, 0.9], [470, 430, 1.1], [760, 415, 1.0], [w - 70, 318, 1.1], [w + 300, 420, 1.0], [w + 560, 405, 1.05], [w + 800, 430, 0.9], [2 * w - 64, 330, 1.0]]:
		Art.draw(self, "tree", Vector2(t[0], t[1]), t[2], Color(0.96, 0.98, 0.94), int(t[0]) % 3 == 1)


func _near() -> void:
	for h in [[260, 1.02, false], [1500, 0.94, true]]:
		var p := Vector2(h[0], 402.0 - 266.0 * h[1])
		var z: Vector2 = Art.size("house") * h[1]
		Art.draw(self, "tree", p + Vector2(z.x - 40, 226), 1.25, Color.WHITE, h[2])
		Art.extend(self, "house", p, h[1], H, Color.WHITE, h[2])
		Art.draw(self, "house", p, h[1], Color.WHITE, h[2])
		var cut := p.x + (z.x if h[2] else 0.0)
		draw_line(Vector2(cut, p.y + 40), Vector2(cut, H), Ink.LINE, 2.6)
		glow.pools.append([p + Vector2(z.x * 0.5, 250), 190.0, Color(1.0, 0.62, 0.28, 0.35)])
	for t in [[60, 420, 1.2], [820, 430, 1.35], [980, 470, 1.1], [1240, 440, 1.25], [2020, 425, 1.3], [2240, 465, 1.15]]:
		Art.draw(self, "tree", Vector2(t[0], t[1]), t[2], Color.WHITE, int(t[0]) % 4 == 0)
	# Street-level greenery fades into shade; nothing down there has an edge.
	var w: float = LAYERS.near[3]
	Ink.vgrad(self, Rect2(0, 520, w, 170), Color(0.15, 0.18, 0.13, 0.0), Color(0.13, 0.15, 0.12, 0.96))
	draw_rect(Rect2(0, 690, w, H - 690), Color(0.13, 0.15, 0.12, 0.96))


func _wires() -> void:
	var tw: float = LAYERS.wires[3]
	var poles := [0.0, 980.0, 1850.0, tw]
	for i in range(1, poles.size()):
		var a: float = poles[i - 1] + 42
		var b: float = poles[i] + 42
		for k in 3:
			var y0: float = [106.0, 108.0, 134.0][k]
			var wire := PackedVector2Array()
			for s in 33:
				var t := s / 32.0
				wire.append(Vector2(lerpf(a + [-26, 28, 0][k], b + [-26, 28, 0][k], t), y0 + sin(t * PI) * (46.0 + 17.0 * k)))
			draw_polyline(wire, Ink.LINE, 1.6, true)
			for n in rng.randi_range(1, 2):
				var j := rng.randi_range(6, 26)
				Art.stand(self, "crow", wire[j] + Vector2(0, 2), 0.46, Color.WHITE, rng.randf() < 0.5)
	for i in poles.size() - 1:
		var p := Vector2(poles[i], 84)
		Art.extend(self, "pole", p, 1.0, H)
		Art.draw(self, "pole", p, 1.0)
		glow.pools.append([p + Vector2(50, 150), 200.0, Color(1.0, 0.64, 0.28, 0.30)])


func _front() -> void:
	for t in [[240, 690, 1.5], [1270, 700, 1.7], [2200, 694, 1.45]]:
		Art.draw(self, "bush", Vector2(t[0], t[1]), t[2], Color(0.62, 0.62, 0.55), int(t[0]) % 4 == 0)
