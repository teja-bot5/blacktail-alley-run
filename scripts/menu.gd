class_name Menu
extends Control
## Home, pause and results screens. Game talks to it through show_*().

signal play
signal home
signal sound
signal collar(i: int)

var save: Save
var missions: Missions
var mode := "title"
var play_btn: InkButton
var home_btn: InkButton
var sound_btn: InkButton
var collar_btns: Array[InkButton] = []
var logo: TitleLogo
var card := {}      # results: death, score, m, fish, combo, new_best, set_done
var _t := 0.0


func _init(s: Save, m: Missions) -> void:
	save = s
	missions = m
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _ready() -> void:
	logo = TitleLogo.new()
	add_child(logo)
	play_btn = InkButton.new("PLAY", Vector2(290, 104))
	play_btn.pressed.connect(func(): play.emit())
	add_child(play_btn)
	home_btn = InkButton.new("", Vector2(96, 92))
	home_btn.icon_kind = "home"
	home_btn.fill = Color(0.95, 0.88, 0.72)
	home_btn.pressed.connect(func(): home.emit())
	add_child(home_btn)
	sound_btn = InkButton.new("", Vector2(76, 74))
	sound_btn.icon_kind = "sound"
	sound_btn.fill = Color(0.95, 0.88, 0.72)
	sound_btn.pressed.connect(func(): sound.emit())
	add_child(sound_btn)
	for i in Save.COLLARS.size():
		var b := InkButton.new("", Vector2(84, 96))
		b.icon_kind = "collar"
		b.data = i
		b.pressed.connect(func(): collar.emit(i))
		add_child(b)
		collar_btns.append(b)
	resized.connect(refresh)


func show_mode(m: String, data := {}) -> void:
	mode = m
	card = data
	_t = 0.0
	visible = m != "run" and m != "dying"
	refresh()


func refresh() -> void:
	if logo == null:
		return
	var title := mode == "title"
	logo.visible = title
	logo.position = Vector2(size.x * 0.44, 0)
	logo.size = Vector2(size.x * 0.54, size.y)
	logo.best = save.best
	logo.queue_redraw()
	play_btn.label = {"title": "PLAY", "paused": "RESUME", "over": "RUN AGAIN"}.get(mode, "PLAY")
	play_btn.size = Vector2(290 if title else 350, 104)
	home_btn.visible = not title
	sound_btn.visible = mode != "over"
	sound_btn.data = save.sound
	sound_btn.position = Vector2(30, size.y - 100) if title else Vector2(size.x - 100, 22)
	var cx := size.x * 0.71
	if title:
		play_btn.position = Vector2(cx - play_btn.size.x * 0.5, size.y * 0.56)
	else:
		play_btn.position = Vector2(size.x * 0.5 - 175 + 56, size.y - 150)
		home_btn.position = Vector2(play_btn.position.x - 112, size.y - 146)
	for i in collar_btns.size():
		var b := collar_btns[i]
		b.visible = title
		b.position = Vector2(cx - 5 * 44 + i * 88 + 2, size.y - 138)
		var price: int = Save.COLLARS[i][1]
		var own: bool = i in save.owned
		b.tag = "WORN" if i == save.collar else ("OWNED" if own else str(price))
		b.dim = not own and save.bank < price
		b.queue_redraw()
	for b in [play_btn, home_btn, sound_btn]:
		b.queue_redraw()
	queue_redraw()


func _process(dt: float) -> void:
	_t += dt
	if visible and mode == "over":
		play_btn.pivot_offset = play_btn.size * 0.5
		play_btn.scale = Vector2.ONE * (1.0 + 0.02 * sin(_t * 5.0) * float(_t > 1.4))
		queue_redraw()
	else:
		play_btn.scale = Vector2.ONE


func _text(p: Vector2, s: String, fs: int, col: Color, align := 0.0, ink := false) -> void:
	Lettering.put(self, p, s, fs, col, align, ink)


func _body(p: Vector2, s: String, fs: int, col: Color, align := 0.0) -> void:
	Lettering.put(self, p, s, fs, col, align, false, Lettering.BODY)


func _draw() -> void:
	match mode:
		"title":
			var cx := size.x * 0.71
			Fish.paint(self, Vector2(cx - 34, size.y - 160), 1.0)
			_text(Vector2(cx - 6, size.y - 147), Lettering.group(save.bank), Lettering.M, Lettering.CREAM, 0.0, true)
			_goals(Vector2(34, 30), 330.0)
		"paused":
			draw_rect(Rect2(Vector2(-400, 0), size + Vector2(800, 0)), Color(0.10, 0.04, 0.06, 0.62))
			_text(Vector2(size.x * 0.5, 190), "PAUSED", Lettering.HERO, Color(1, 0.94, 0.78), 0.5, true)
			_goals(Vector2(size.x * 0.5 - 200, 250), 400.0)
		"over":
			_results()


## The three current goals on a pinned paper slip.
func _goals(p: Vector2, w: float) -> void:
	draw_set_transform(p, -0.012)
	var r := Rect2(0, 0, w, 176)
	draw_rect(Rect2(5, 8, w, 176), Color(0, 0, 0, 0.35))
	_paper(r)
	_text(Vector2(18, 36), "GOALS", 27, Color(0.62, 0.17, 0.12))
	_body(Vector2(w - 18, 36), "Set %d" % (save.mission_set + 1), 23, Color(0.35, 0.24, 0.18), 1.0)
	draw_line(Vector2(18, 46), Vector2(w - 18, 46), Color(Ink.LINE, 0.5), 2.0)
	for i in 3:
		var y := 78.0 + i * 38.0
		var done: bool = save.mission_done[i]
		draw_rect(Rect2(18, y - 20, 22, 22), Color(1, 1, 1, 0.5))
		draw_rect(Rect2(18, y - 20, 22, 22), Ink.LINE, false, 2.6)
		if done:
			draw_polyline(Ink.pts([Vector2(21, y - 10), Vector2(28, y - 2), Vector2(44, y - 26)]), Color(0.08, 0.46, 0.40), 5.0, true)
		_body(Vector2(52, y), missions.label(i), Lettering.S, Color(Ink.LINE, 0.5 if done else 1.0))
	draw_set_transform(Vector2.ZERO)


func _paper(r: Rect2) -> void:
	var q := Ink.rect_pts(r)
	draw_polygon(q, PackedColorArray([Color(0.99, 0.94, 0.81), Color(0.97, 0.90, 0.74), Color(0.92, 0.82, 0.63), Color(0.96, 0.88, 0.71)]))
	q.append(q[0])
	draw_polyline(q, Ink.LINE, 4.0, true)
	for c in [Vector2(r.position.x + r.size.x * 0.5, r.position.y)]:
		draw_colored_polygon(Transform2D(0.05, c) * Ink.rect_pts(Rect2(-38, -11, 76, 22)), Color(0.93, 0.80, 0.46, 0.85))


func _results() -> void:
	var k := 1.0 - pow(1.0 - clampf(_t * 2.8, 0.0, 1.0), 3.0)
	draw_rect(Rect2(Vector2(-400, 0), size + Vector2(800, 0)), Color(0.10, 0.04, 0.06, 0.58 * k))
	var cx := size.x * 0.5
	_text(Vector2(cx, lerpf(20.0, 118.0, k)), card.get("death", ""), Lettering.XL + 12, Color(1.0, 0.76, 0.16), 0.5, true)
	var w := 430.0
	var o := Vector2(cx - w - 14, lerpf(size.y, 160.0, k))
	draw_set_transform(o, -0.015)
	draw_rect(Rect2(6, 9, w, 380), Color(0, 0, 0, 0.35))
	_paper(Rect2(0, 0, w, 380))
	var red := Color(0.62, 0.17, 0.12)
	var ink := Color(0.24, 0.15, 0.12)
	_text(Vector2(26, 48), "SCORE", 28, red)
	var up := clampf((_t - 0.35) / 0.8, 0.0, 1.0)
	var shown := roundi(card.get("score", 0) * (1.0 - pow(1.0 - up, 3.0)))
	var big := Lettering.group(shown)
	var fit := Lettering.HERO
	while Lettering.width(Lettering.group(card.get("score", 0)), fit) > w - 60.0:
		fit -= 2
	_text(Vector2(24, 152), big, fit, Ink.LINE)
	draw_line(Vector2(26, 186), Vector2(w - 26, 186), Color(Ink.LINE, 0.45), 2.0)
	var rows := [["Distance", "%d m" % card.get("m", 0)], ["Fish", Lettering.group(card.get("fish", 0))], ["Best combo", "x%d" % card.get("combo", 1)], ["Best score", Lettering.group(save.best)]]
	for i in 4:
		var y := 226.0 + i * 41.0
		_body(Vector2(26, y), rows[i][0], 27, ink)
		_text(Vector2(w - 26, y), rows[i][1], 29, Ink.LINE, 1.0)
	if card.get("new_best", false) and _t > 1.2:
		var s := 1.0 + 1.4 * exp(-(_t - 1.2) * 13.0)
		draw_set_transform(o + Vector2(w - 106, 44), 0.2, Vector2(s, s))
		draw_rect(Rect2(-84, -27, 168, 54), red, false, 5.0)
		_text(Vector2(0, 11), "NEW BEST", 30, red, 0.5)
	draw_set_transform(Vector2.ZERO)
	_goals(Vector2(cx + 22, lerpf(size.y + 60.0, 172.0, k)), 420.0)
	var bank := Vector2(cx + 40, lerpf(size.y + 200, 410.0, k))
	Fish.paint(self, bank, 1.3)
	_text(bank + Vector2(40, 16), "%s in the bank" % Lettering.group(save.bank), Lettering.M, Lettering.CREAM, 0.0, true)
	if card.get("set_done", false):
		_text(bank + Vector2(-20, 72), "Set cleared: +%d fish, score x%d" % [Missions.REWARD, missions.base_mult()], Lettering.S, Color(1.0, 0.80, 0.24), 0.0, true)
	else:
		var nxt := _next_collar()
		if nxt >= 0:
			var need: int = Save.COLLARS[nxt][1] - save.bank
			_text(bank + Vector2(-20, 72), "New collar ready at home" if need <= 0 else "%d more for the next collar" % need, Lettering.S, Color(1, 0.93, 0.78), 0.0, true)


func _next_collar() -> int:
	for i in Save.COLLARS.size():
		if not i in save.owned:
			return i
	return -1
