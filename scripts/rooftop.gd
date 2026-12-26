class_name Rooftop
extends Node2D
## One runnable building. Roof line = local y 0; facade below, decor above.
## Obstacles are Prop children (they can be smashed); a charpai is a bounce pad.

const TINTS := [            # painted wall texture x tint
	Color(0.52, 0.42, 0.36),  # weathered brown
	Color(0.68, 0.46, 0.18),  # turmeric
	Color(0.72, 0.42, 0.36),  # dusty pink
	Color(0.66, 0.50, 0.30),  # ochre
	Color(0.38, 0.47, 0.44),  # old teal
]
const DEPTH := 560.0
const SLAB_Y := -9.0       # paws land just inside the painted top plane
# Visible size (px) and the one answer that clears each hazard.
# "slide" hangs from a rope up to ROPE_TOP; "stay" floats: just don't jump.
const KINDS := {
	"crate": {"size": Vector2(66, 58), "act": "jump", "min_speed": 0.0},
	"wall": {"size": Vector2(56, 76), "act": "jump", "min_speed": 0.0},
	"rug": {"size": Vector2(124, 82), "act": "slide", "min_speed": 0.0},
	"tank": {"size": Vector2(108, 82), "act": "jump", "min_speed": 500.0},
	"cable": {"size": Vector2(116, 62), "act": "slide", "min_speed": 540.0},
	"kite": {"size": Vector2(70, 84), "act": "stay", "min_speed": 560.0},
	"ac": {"size": Vector2(104, 72), "act": "jump", "min_speed": 600.0},
}
const CLEAR := 46.0     # free height under slide obstacles
const ROPE_TOP := -420.0
const KITE_LOW := 118.0 # free height under a kite
const PAD := Vector2(118, 34)
const MID := 31.0       # height of a running cat's centre

var w := 800.0
var gap_after := 0.0
var obstacles: Array = []  # {kind, act, x, rect (hitbox, local), hit, passed, node}
var pads: Array = []       # x of each charpai
var fish_spots: Array = []
var milk_spots: Array = []
var flocks: Array = []
var wall: Color
var glow: Glow
var dc: Node2D          # set dressing, hazed back so it never reads as a hazard
var rng := RandomNumberGenerator.new()
var _seed := 0


## speed: run speed when the cat gets here (px/s). want_milk: a heart is missing.
func setup(width: float, seed_value: int, with_obstacles: bool, speed := 430.0, prop_mat: Material = null, want_milk := false, decor_mat: Material = null) -> void:
	w = width
	_seed = seed_value
	rng.seed = seed_value
	wall = TINTS[rng.randi() % TINTS.size()]
	glow = Glow.new()
	glow.z_index = 1
	add_child(glow)
	dc = Node2D.new()
	dc.material = decor_mat
	dc.draw.connect(_decor)
	add_child(dc)
	if with_obstacles:
		_populate(speed, prop_mat)
	_ground_pickups(speed, with_obstacles, want_milk, decor_mat)
	queue_redraw()


## Stretches of roof where a cat that plays it right has its paws down.
func _ground_spans(speed: float, landing: bool) -> Array:
	var cuts := []
	for o in obstacles:
		var sx: float = KINDS[o.kind].size.x
		var c: float = o.x + sx * 0.5
		if o.act == "jump":
			cuts.append([c - speed * 0.46, c + speed * 0.44])
		else:
			cuts.append([o.x - 90.0, o.x + sx + 90.0])
	for p in pads:
		cuts.append([p.x - 60.0, p.x + PAD.x + speed * 1.02])
	cuts.append([w - speed * 0.22, w])
	cuts.sort_custom(func(p, q): return p[0] < q[0])
	var out := []
	var x := speed * 0.56 if landing else 1250.0
	for c in cuts:
		if c[0] > x:
			out.append([x, c[0]])
		x = maxf(x, c[1])
	return out


func _ground_pickups(speed: float, landing: bool, want_milk: bool, decor_mat: Material) -> void:
	for span in _ground_spans(speed, landing):
		var x: float = span[0] + 20.0
		while x + 156.0 < span[1] - 20.0:
			var roll := rng.randf()
			if want_milk:
				want_milk = false
				milk_spots.append(Vector2(x + 60.0, -34.0))
			elif roll < 0.34:
				for i in 4:
					fish_spots.append(Vector2(x + i * 52.0, -34.0))
			elif roll < 0.46:
				var f := Flock.new(rng.randi_range(2, 4))
				f.position = Vector2(x + 70.0, 1)
				f.material = decor_mat
				add_child(f)
				flocks.append(f)
			x += 156.0 + rng.randf_range(90.0, 260.0)


func _populate(speed: float, prop_mat: Material) -> void:
	var pool := []
	for k in KINDS:
		if speed >= KINDS[k].min_speed:
			pool.append(k)
	var hard := clampf((speed - 430.0) / 350.0, 0.0, 1.0)
	# Fairness: nothing where the cat can still be landing from the gap, and
	# every hazard leaves time to land, read the next one and react.
	var x := maxf(560.0, speed * lerpf(1.25, 1.05, hard)) + rng.randf_range(0.0, 140.0)
	var last := ""
	while true:
		if rng.randf() < 0.16 and x + PAD.x + speed * 1.75 < w:
			add_pad(x, speed)
			x += PAD.x + speed * 1.75 + rng.randf_range(0.0, 80.0)
			continue
		var kind: String = pool[rng.randi() % pool.size()]
		if kind == last:
			kind = pool[rng.randi() % pool.size()]
		var sz: Vector2 = KINDS[kind].size
		if x + sz.x + speed * 0.8 + 60.0 > w:
			break
		add_obstacle(kind, x, prop_mat, speed)
		last = kind
		x += sz.x + speed * (lerpf(1.15, 0.94, hard) - 0.14 * clampf((speed - 800.0) / 150.0, 0.0, 1.0)) + rng.randf_range(0.0, lerpf(320.0, 60.0, hard))


func add_pad(x: float, speed: float) -> void:
	pads.append(x)
	var p := Prop.new()
	p.setup("charpai", rng.randi(), wall)
	p.position = Vector2(x, 0)
	add_child(p)
	pads[-1] = {"x": x, "node": p}
	# Fish hang along the real bounce arc.
	for i in 7:
		var t := 0.12 + i * 0.115
		fish_spots.append(Vector2(x + 10.0 + speed * t, -PAD.y - MID - (Game.BOUNCE_V * t - 0.5 * Game.GRAVITY * t * t)))


func add_obstacle(kind: String, x: float, prop_mat: Material = null, speed := 500.0) -> void:
	var k: Dictionary = KINDS[kind]
	var sz: Vector2 = k.size
	var hit := Rect2(x, -sz.y, sz.x, sz.y)
	if k.act == "slide":
		hit = Rect2(x, ROPE_TOP, sz.x, -CLEAR - ROPE_TOP)
	elif k.act == "stay":
		hit = Rect2(x, -KITE_LOW - sz.y, sz.x, sz.y)
	var p := Prop.new()
	p.setup(kind, rng.randi(), wall)
	p.position = Vector2(x, 0)
	if prop_mat:
		p.material = prop_mat
	add_child(p)
	obstacles.append({"kind": kind, "act": k.act, "x": x, "rect": hit, "hit": false, "passed": false, "node": p})
	# Fish mark the answer: they sit on the exact curve the cat's belly flies
	# when the jump is centred on the obstacle, or low along the slide.
	for i in 3:
		var dx := (i - 1) * 60.0
		var t := dx / speed
		var fy := -(MID + Game.JUMP_V * Game.JUMP_V / (2.0 * Game.GRAVITY)) + 0.5 * Game.GRAVITY * t * t if k.act == "jump" else -22.0
		fish_spots.append(Vector2(x + sz.x * 0.5 + dx, fy))


func _free(x: float, margin: float) -> bool:
	for o in obstacles:
		if x > o.x - margin - 180.0 and x < o.x + KINDS[o.kind].size.x + margin + 40.0:
			return false
	for f in fish_spots:
		if f.y > -90.0 and absf(f.x - x) < 46.0:
			return false
	for p in pads:
		if x > p.x - margin - 180.0 and x < p.x + PAD.x + margin + 200.0:
			return false
	return true


func _draw() -> void:
	rng.seed = _seed * 7919 + 13
	glow.panes.clear()
	glow.pools.clear()
	glow.queue_redraw()
	if gap_after > 0.0:
		_alley()
	Art.tile(self, "wall", Rect2(0, 40, w - 30, DEPTH - 40), wall, rng.randf_range(0, 270))
	_features()
	# Shade pools toward the street, and one long shadow crosses the wall.
	Ink.vgrad(self, Rect2(0, 120, w - 30, 260), Color(0.13, 0.06, 0.09, 0.0), Color(0.13, 0.06, 0.09, 0.62))
	draw_rect(Rect2(0, 380, w - 30, DEPTH - 380), Color(0.13, 0.06, 0.09, 0.62))
	var sx := rng.randf_range(0.2, 0.5) * w
	draw_colored_polygon(Ink.pts([Vector2(0, 52), Vector2(sx, 52), Vector2(sx * 0.4, DEPTH), Vector2(0, DEPTH)]), Color(0.16, 0.06, 0.09, 0.22))
	Ink.line(self, rng, Ink.pts([Vector2(0, 46), Vector2(0, DEPTH)]), false, 3.4)
	var cap := Art.size("cap")
	Art.tile(self, "slab", Rect2(0, SLAB_Y, w - cap.x + 7, Art.size("slab").y), Color.WHITE, rng.randf_range(0, 300))
	Art.extend(self, "cap", Vector2(w - cap.x + 6, SLAB_Y), 1.0, DEPTH)
	Art.draw(self, "cap", Vector2(w - cap.x + 6, SLAB_Y))
	Ink.line(self, rng, Ink.pts([Vector2(0, SLAB_Y + 3), Vector2(-1, 51)]), false, 3.6)
	if _hang_x >= 0.0:  # a rug airing over the parapet
		draw_rect(Rect2(_hang_x - 7, 12, 173, 116), Color(0.10, 0.04, 0.06, 0.30))
		Art.draw(self, "rug_flat", Vector2(_hang_x, 5))


func _alley() -> void:
	var b := Color(0.13, 0.12, 0.12, 0.80)
	Ink.vgrad(self, Rect2(w, 40, gap_after, 230), Color(b, 0.0), b)
	draw_rect(Rect2(w, 270, gap_after, DEPTH - 270), b)
	for k in 2:
		var wire := PackedVector2Array()
		for i in 13:
			var t := i / 12.0
			wire.append(Vector2(w + gap_after * t, 62.0 + k * 9.0 + sin(t * PI) * (20.0 + 5.0 * k)))
		draw_polyline(wire, Ink.LINE, 1.7, true)


var _hang_x := -1.0

func _features() -> void:
	_hang_x = -1.0
	if rng.randf() < 0.75:
		Art.draw(self, "brick2", Vector2(1, 44))
	var end := w - 160.0
	var x := rng.randf_range(70.0, 130.0)
	var last := -1
	var board := rng.randi() % Art.BOARDS.size()
	while x < end - 60.0:
		var pick := rng.randi() % 6
		if pick == last:
			pick = (pick + 1) % 6
		last = pick
		var z := 0.0
		match pick:
			0:
				z = 146.0
				if x + z < end:
					Art.draw(self, "brick1", Vector2(x, 48))
			1:
				z = 119.0
				if x + z < end:
					var y := rng.randf_range(84, 110)
					draw_rect(Rect2(x - 9, y + 12, z, 78), Color(0.08, 0.03, 0.05, 0.34))
					Art.draw(self, "ac", Vector2(x, y))
					draw_line(Vector2(x + 34, y + 84), Vector2(x + 30, DEPTH), Ink.LINE, 2.2, true)
			2:
				z = 156.0
				if x + z < end:
					var y := rng.randf_range(80, 96)
					draw_rect(Rect2(x - 7, y + 9, z, 62), Color(0.08, 0.03, 0.05, 0.34))
					board = (board + rng.randi_range(1, Art.BOARDS.size() - 1)) % Art.BOARDS.size()  # never twice in a row
					draw_texture_rect(Art.BOARDS[board], Rect2(x, y, 156, 64), false)
					glow.pools.append([Vector2(x + 78, y + 20), 150.0, Color(1.0, 0.7, 0.35, 0.40)])
			3, 4:
				z = 76.0
				if x + z < end:
					var y := rng.randf_range(82, 96)
					draw_rect(Rect2(x - 8, y + 8, 74, 92), Color(0.08, 0.03, 0.05, 0.34))
					draw_texture_rect(Art.T.window, Rect2(x, y, 74, 90), false, wall.lerp(Color.WHITE, 0.72))
					Ink.line(self, rng, Ink.rect_pts(Rect2(x, y, 74, 90)), true, 2.8)
					glow.panes.append([Rect2(x + 14, y + 14, 44, 62), Color(1.0, 0.64, 0.28, 0.60)])
			5:
				z = 172.0
				if x + z < end and _hang_x < 0.0:
					_hang_x = x
		if pick != 5 and rng.randf() < 0.3:
			Art.draw(self, "pipe", Vector2(x + z + 26, 96), 1.0)
			Art.extend(self, "pipe", Vector2(x + z + 26, 96), 1.0, DEPTH)
		x += z + rng.randf_range(60.0, 130.0)


## Set dressing at the back edge of the roof, slightly hazed: never a hazard.
func _decor() -> void:
	rng.seed = _seed * 131 + 5
	if rng.randf() < 0.34:
		_fairy_lights(SLAB_Y)
	var x := rng.randf_range(60.0, 180.0)
	while x < w - 90.0:
		if _free(x, 50.0):
			match rng.randi() % 4:
				0, 1: Art.stand(dc, "plant", Vector2(x, SLAB_Y + 6), 0.9, Color.WHITE, rng.randf() < 0.5)
				2: Art.stand(dc, "dish", Vector2(x, SLAB_Y + 4), 1.15, Color.WHITE)
				3: Art.stand(dc, "crow", Vector2(x, SLAB_Y + 5), 0.62, Color.WHITE, rng.randf() < 0.5)
		x += rng.randf_range(320.0, 620.0)


func _fairy_lights(y0: float) -> void:
	var px := 40.0
	while px + 170 < w - 20:
		dc.draw_line(Vector2(px, y0), Vector2(px, -112), Color(0.33, 0.26, 0.22, 0.9), 3.0)
		for i in 13:
			var t := i / 12.0
			var p := Vector2(px + 170 * t, -110 + sin(t * PI) * 34)
			if i > 0:
				dc.draw_line(Vector2(px + 170 * (t - 1 / 12.0), -110 + sin((t - 1 / 12.0) * PI) * 34), p, Color(0.15, 0.12, 0.12, 0.85), 1.3, true)
			if i % 2 == 1:
				var c: Color = [Color(1.0, 0.72, 0.28), Color(1.0, 0.44, 0.30), Color(0.98, 0.88, 0.60)][(i / 2) % 3]
				dc.draw_circle(p + Vector2(0, 4), 3.6, c.darkened(0.15), true, -1.0, true)
				glow.pools.append([p + Vector2(0, 4), 9.0, Color(c, 1.0)])
				glow.pools.append([p + Vector2(0, 4), 34.0, Color(c, 0.42)])
		px += 170.0
	dc.draw_line(Vector2(px, y0), Vector2(px, -112), Color(0.33, 0.26, 0.22, 0.9), 3.0)
