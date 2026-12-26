class_name Game
extends Node2D
## BLACKTAIL: ALLEY RUN. Rooftop runner: rules, level stream, input, camera.
## Drawing lives in the other scripts. Autopilot and tests: tests/harness.gd.

const GRAVITY := 2900.0
const JUMP_V := 1010.0         # fixed arc: same height every jump (predictable)
const FLIP_V := 860.0          # second jump, in the air
const BOUNCE_V := 1380.0       # charpai
const ANTIC := 0.06            # crouch before takeoff; also the time a tap has to turn into a swipe
const ANTIC_BUTTON := 0.025    # a button press cannot be a swipe: go at once
const COYOTE := 0.1
const BUFFER := 0.14
const FLIP_WAIT := 0.07        # a touch in the air waits this long to prove it is not a swipe
const SLIDE_TIME := 0.62
const STAND_H := 62.0
const SLIDE_H := 34.0
const CAT_W := 56.0            # torso width; legs/tail are forgiven
const FORGIVE := 6.0           # obstacle hitboxes shrink by this much
const FOOT := 20.0             # half foot width for ledge support
const LEDGE := 26.0            # clip the lip by less than this and the cat scrambles up
const SPEED0 := 430.0
const SPEED_MAX := 780.0      # reached after 70 s ...
const SPEED_TOP := 920.0      # ... then a slow climb for experts
const LAUNCH := 0.6            # seconds to accelerate from a sit to full run
const CAT_SCREEN_X := 330.0
const PX_PER_M := 100.0
const HIT_STOP := 0.07
const ZOOM_TIME := 5.0
const ZOOM_BOOST := 1.3
const CATCH := 58.0            # fish are generous: near enough counts
const CHAIN_STEPS := [0, 4, 9, 15, 22]  # clean moves needed for x1..x5
const DEATH_TIME := 0.95

var state := "title"           # title, run, paused, dying, over
var rng := RandomNumberGenerator.new()
var buildings: Array[Rooftop] = []
var fish_nodes: Array[Fish] = []
var next_x := -400.0
var next_top := 500.0

var save := Save.new()
var missions: Missions
var cat: Cat2D
var shadow: CatShadow
var fx: Fx
var sfx: Sfx
var cam: Camera2D
var world: Node2D
var hud: Hud
var menu: Menu
var harness: Node

var speed := 0.0
var x := 0.0
var y := 500.0
var vy := 0.0
var grounded := true
var coyote := 0.0
var buffer := 0.0
var antic := -1.0
var antic_len := ANTIC
var slide_t := 0.0
var slide_x := 0.0
var flips_left := 1
var flip_wait := -1.0
var spin := 0.0
var invuln := 0.0
var hearts := 3
var fish := 0
var points := 0
var chain := 0
var meter := 0.0
var meter_need := 32.0
var zoom_t := 0.0
var magnet_t := 0.0            # outlasts zoomies, so the last arc is never lost
var freeze := 0.0
var stagger := 0.0
var run_time := 0.0
var launch_t := LAUNCH
var death := ""
var run := {}                  # stats missions look at
var stats := {}                # lifetime counters for tests

var fixed_speed := 0.0
var custom_level: Callable     # tests can lay out their own roofs

var _layers := {}              # kind -> [left Backdrop, right Backdrop]
var _mats := {}
var _world_mat: ShaderMaterial
var _prop_mat: ShaderMaterial
var _decor_mat: ShaderMaterial
var _sky: ShaderMaterial
var _vig: ShaderMaterial
var _day := {}
var _cloud_t := 0.0
var _intro := 0.0              # 0 = home framing, 1 = run framing
var _zoom := 1.0
var _cam_y := 360.0
var _shake := 0.0
var _shake_t := 0.0
var _dip := 0.0
var _flash := 0.0
var _die_t := 0.0
var _streak := 0
var _streak_t := 0.0
var _last_roof: Rooftop
var _flagged := false
var _touch_id := -1
var _held_back := false
var _touch_start := Vector2.ZERO


func _ready() -> void:
	_zero_stats()
	var args := OS.get_cmdline_user_args()
	if not args.is_empty() and ResourceLoader.exists("res://tests/harness.gd"):
		harness = load("res://tests/harness.gd").new()
		save.ephemeral = true
		harness.setup(self, args)
	save.load_file()
	missions = Missions.new(save)
	process_mode = Node.PROCESS_MODE_ALWAYS  # input must reach us while paused
	_build_scene()
	_build_ui()
	sfx.set_level(save.sound)
	_fit_safe_area()
	get_viewport().size_changed.connect(_fit_safe_area)
	go_home()
	if harness:
		add_child(harness)


func _zero_stats() -> void:
	stats = {"jumps": 0, "slides": 0, "flips": 0, "gaps": 0, "hits": 0, "deaths": 0, "restarts": 0, "fish": 0, "zoomies": 0, "smash": 0, "bounce": 0, "close": 0, "milk": 0, "nan": false}


func _build_scene() -> void:
	var back := CanvasLayer.new()
	back.layer = -10
	add_child(back)
	var sky := ColorRect.new()
	sky.set_anchors_preset(Control.PRESET_FULL_RECT)
	sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sky = ShaderMaterial.new()
	_sky.shader = preload("res://scripts/sky.gdshader")
	sky.material = _sky
	back.add_child(sky)
	for kind in ["clouds", "far", "mid", "near", "wires"]:
		_add_layer(kind)
	_world_mat = Day.material(0.0, 0.0)
	_prop_mat = Day.material(0.0, 0.0)
	_decor_mat = Day.material(0.10, 0.0)
	world = Node2D.new()
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(world)
	shadow = CatShadow.new()
	add_child(shadow)
	fx = Fx.new()
	fx.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(fx)
	cat = Cat2D.new()
	cat.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(cat)
	sfx = Sfx.new()
	add_child(sfx)
	cat.footfall.connect(func(p: Vector2):
		fx.puff(p, 1, 0.6)
		sfx.play("step", -13.0, 0.12))
	_add_layer("front")
	cam = Camera2D.new()
	add_child(cam)


func _add_layer(kind: String) -> void:
	var spec: Array = Backdrop.LAYERS[kind]
	var m := Day.material(spec[1], 0.0)
	_mats[kind] = m
	var pair := []
	for i in 2:
		var b := Backdrop.new(kind)
		b.material = m
		add_child(b)
		pair.append(b)
	_layers[kind] = pair


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	var v := ColorRect.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vig = ShaderMaterial.new()
	_vig.shader = preload("res://scripts/vignette.gdshader")
	v.material = _vig
	layer.add_child(v)
	hud = Hud.new()
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(hud)
	menu = Menu.new(save, missions)
	layer.add_child(menu)
	menu.play.connect(_on_play)
	menu.home.connect(func():
		sfx.play("tap")
		go_home())
	menu.sound.connect(func():
		save.sound = sfx.cycle_level()
		save.store()
		sfx.play("tap")
		menu.refresh())
	menu.collar.connect(func(i: int):
		var r := save.pick_collar(i)
		sfx.play({"worn": "tap", "bought": "mission", "short": "hit"}[r], -6.0)
		cat.collar = Save.COLLARS[save.collar][2]
		menu.refresh())


## Keep the HUD and buttons out from under camera cut-outs.
func _fit_safe_area() -> void:
	var win := Vector2(DisplayServer.window_get_size())
	var safe := DisplayServer.get_display_safe_area()
	if win.x <= 0.0 or safe.size.x <= 0 or not OS.has_feature("mobile"):
		return
	set_insets(maxf(safe.position.x, 0.0) / win.x, maxf(win.x - safe.end.x, 0.0) / win.x)


func set_insets(left: float, right: float) -> void:
	var vw := get_viewport_rect().size.x
	for c: Control in [hud, menu]:
		c.offset_left = clampf(left, 0.0, 0.12) * vw
		c.offset_right = -clampf(right, 0.0, 0.12) * vw


# ---------------- Run lifecycle ----------------

func go_home() -> void:
	get_tree().paused = false
	state = "title"
	_reset()
	_intro = 0.0
	_show()


func _reset() -> void:
	for b in buildings:
		b.queue_free()
	for f in fish_nodes:
		if is_instance_valid(f):
			f.queue_free()
	buildings.clear()
	fish_nodes.clear()
	fx.clear()
	hud.reset()
	if harness == null:
		rng.seed = randi()
	next_x = -900.0
	next_top = 500.0
	speed = 0.0
	x = 0.0
	y = next_top
	vy = 0.0
	grounded = true
	coyote = 0.0
	buffer = 0.0
	antic = -1.0
	slide_t = 0.0
	flips_left = 1
	flip_wait = -1.0
	spin = 0.0
	invuln = 0.0
	hearts = 3
	fish = 0
	points = 0
	chain = 0
	meter = 0.0
	meter_need = 32.0
	zoom_t = 0.0
	magnet_t = 0.0
	freeze = 0.0
	stagger = 0.0
	run_time = 0.0
	_die_t = 0.0
	_streak = 0
	_cam_y = 360.0
	_zoom = 1.0
	_flagged = false
	_last_roof = null
	_touch_id = -1
	_held_back = false
	run = {"m": 0, "fish": 0, "flips": 0, "close": 0, "bounce": 0, "zoomies": 0, "slid": 0, "combo": 1, "smash": 0, "scare": 0, "clean": 0}
	cat.collar = Save.COLLARS[save.collar][2]
	cat.rotation = 0.0
	if custom_level.is_valid():
		custom_level.call()
	else:
		_spawn()
	_update_view(0.0)


func _on_play() -> void:
	if state == "paused":
		toggle_pause()
	elif state in ["title", "over"]:
		sfx.play("tap")
		start()


func start() -> void:
	# From home the cat stands up out of its sit; restarts are instant.
	launch_t = 0.0 if state == "title" else LAUNCH * 0.5
	if state == "over":
		stats.restarts += 1
		_reset()
		_intro = 1.0
	state = "run"
	get_tree().paused = false
	_show()


func toggle_pause() -> void:
	if state == "run":
		state = "paused"
	elif state == "paused":
		state = "run"
	get_tree().paused = state == "paused"
	_show()


func _notification(what: int) -> void:
	# A call or the home button mid-run must not cost the player a life.
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT] and state == "run" and harness == null:
		toggle_pause()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if state in ["run", "paused"]:
			toggle_pause()
		elif state == "over":
			go_home()
		elif state == "title":
			get_tree().quit()


func _show(card := {}) -> void:
	hud.visible = state in ["run", "dying"]
	menu.show_mode(state, card)


func metres() -> int:
	return int(maxf(x, 0.0) / PX_PER_M)


func score() -> int:
	return metres() + points


func chain_mult() -> int:
	var m := 1
	for i in CHAIN_STEPS.size():
		if chain >= CHAIN_STEPS[i]:
			m = i + 1
	return m


func mult() -> int:
	return chain_mult() + missions.base_mult() - 1


# ---------------- Level ----------------

func _spawn() -> void:
	var sp := maxf(base_speed(), SPEED0)
	while next_x < x + 2800.0:
		var first := buildings.is_empty()
		var hard := clampf((sp - SPEED0) / (SPEED_MAX - SPEED0), 0.0, 1.0)
		var w := 1900.0 if first else rng.randf_range(700.0, 1250.0) + sp * (0.5 + 1.2 * hard)
		if not first and rng.randf() < 0.3:
			w += sp * 1.8  # long roofs make room for a charpai
		var top := next_top
		# Gap sized to one plain jump at the speed the cat will have here; the
		# air flip is always a spare, never required.
		var reach := (sp + 40.0) * 2.0 * JUMP_V / GRAVITY
		var gap := rng.randf_range(0.3, lerpf(0.52, 0.62, clampf((sp - SPEED0) / 350.0, 0.0, 1.0))) * reach
		next_top = clampf(top + rng.randf_range(-60.0, 50.0), 430.0, 540.0)
		add_building(next_x, top, w, gap, not first, sp + 40.0)
		next_x += w + gap
	while buildings.size() > 2 and buildings[0].position.x + buildings[0].w < x - 900.0:
		buildings.pop_front().queue_free()


func add_building(bx: float, top: float, w: float, gap: float, obstacles: bool, sp: float) -> Rooftop:
	var b := Rooftop.new()
	b.position = Vector2(bx, top)
	b.gap_after = gap
	b.material = _world_mat
	world.add_child(b)
	b.setup(w, rng.randi(), obstacles, sp, _prop_mat, hearts < 3 and rng.randf() < lerpf(0.32, 0.14, clampf(run_time / 150.0, 0.0, 1.0)), _decor_mat)
	buildings.append(b)
	for s in b.fish_spots:
		_add_fish(b.position + s)
	for s in b.milk_spots:
		_add_fish(b.position + s, true)
	if gap > 0.0 and rng.randf() < 0.65:
		# Real jump curve, leaving a stride before the ledge.
		var x0 := bx + w - sp * 0.04 - 10.0
		for i in 5:
			var t := 0.10 + i * 0.125
			var p := Vector2(x0 + sp * t, top - Rooftop.MID - (JUMP_V * t - 0.5 * GRAVITY * t * t))
			if p.x > bx + w + gap and p.y > next_top - 60.0:
				break
			_add_fish(p)
	return b


func _add_fish(p: Vector2, milk := false) -> void:
	var f := Fish.new()
	f.position = p
	f.milk = milk
	world.add_child(f)
	fish_nodes.append(f)


func building_at(px: float) -> Rooftop:
	for b in buildings:
		if px >= b.position.x - FOOT and px <= b.position.x + b.w + FOOT:
			return b
	return null


# ---------------- Input ----------------

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var k: int = event.keycode
		if k in [KEY_UP, KEY_W, KEY_SPACE]:
			if state == "run":
				jump(true)
			else:
				_on_play()
		elif k in [KEY_DOWN, KEY_S]:
			slide()
		elif k in [KEY_P, KEY_ESCAPE]:
			toggle_pause()
		elif k == KEY_ENTER:
			_on_play()
	elif event is InputEventScreenTouch and state == "run":
		if event.pressed:
			var at: Vector2 = event.position - hud.global_position
			if hud.pause_rect().grow(14).has_point(at):
				toggle_pause()
			elif at.distance_to(hud.slide_center()) < Hud.BTN_R * 1.25:
				slide()
			elif at.distance_to(hud.jump_center()) < Hud.BTN_R * 1.25:
				jump(true)
			else:  # anywhere else: tap = jump, swipe down = slide
				_touch_id = event.index
				_held_back = false
				_touch_start = event.position
				if grounded or coyote > 0.0:
					jump()
				else:
					flip_wait = FLIP_WAIT
		elif event.index == _touch_id:
			_touch_id = -1
			if flip_wait >= 0.0 or _held_back:  # it was a tap after all
				flip_wait = -1.0
				_held_back = false
				jump()
	elif event is InputEventScreenDrag and event.index == _touch_id and state == "run":
		var move: Vector2 = event.position - _touch_start
		if move.y > 34.0:
			_touch_id = -1
			flip_wait = -1.0
			_held_back = false
			slide()  # also cancels the jump the touch queued
		elif move.y > 8.0 and move.y > absf(move.x) and grounded and (antic >= 0.0 or buffer > 0.0):
			# The finger is heading down: hold the jump until we know it is a swipe.
			antic = -1.0
			buffer = 0.0
			_held_back = true


func jump(from_button := false) -> void:
	if state != "run":
		return
	antic_len = ANTIC_BUTTON if from_button else ANTIC
	hud.press_jump = 1.0
	if not grounded and coyote <= 0.0 and flips_left > 0 and not _about_to_land():
		_flip()
	else:
		buffer = BUFFER


## Tapping just before touchdown means "jump again", not "flip".
func _about_to_land() -> bool:
	if vy <= 0.0:
		return false
	var b := building_at(x)
	return b != null and (b.position.y - y) / vy < 0.09


func _flip() -> void:
	flips_left -= 1
	vy = -FLIP_V
	spin = TAU
	slide_t = 0.0
	stats.flips += 1
	run.flips += 1
	fx.sparkle(Vector2(x, y - 20), Color(1, 0.97, 0.86), 7)
	sfx.play("flip", -4.0, 0.05)


func slide() -> void:
	if state != "run":
		return
	hud.press_slide = 1.0
	if slide_t <= 0.0:
		stats.slides += 1
		slide_x = x
		sfx.play("slide", -9.0, 0.06)
	slide_t = SLIDE_TIME
	buffer = 0.0
	antic = -1.0
	spin = 0.0
	if not grounded:
		vy = maxf(vy, 1150.0)  # dive down into the slide


# ---------------- Simulation ----------------

func base_speed() -> float:
	if fixed_speed > 0.0:
		return fixed_speed
	var v := SPEED0 + run_time * 5.0
	return v if v < SPEED_MAX else minf(SPEED_MAX + (v - SPEED_MAX) * 0.25, SPEED_TOP)


func _physics_process(dt: float) -> void:
	if harness:
		harness.step(dt)
	if freeze > 0.0 and state in ["run", "dying"]:
		freeze -= dt
		cat.frozen = freeze > 0.0
		return
	if state == "dying":
		_dying(dt)
	elif state == "run":
		_simulate(dt)
	_update_view(dt)


func _simulate(dt: float) -> void:
	run_time += dt
	launch_t += dt
	stagger = move_toward(stagger, 0.0, dt * 2.2)
	magnet_t = maxf(magnet_t - dt, 0.0)
	if zoom_t > 0.0:
		zoom_t = maxf(zoom_t - dt, 0.0)
		if zoom_t == 0.0:
			invuln = 1.2
	var boost := lerpf(1.0, ZOOM_BOOST, clampf(minf(ZOOM_TIME - zoom_t, zoom_t) * 3.0, 0.0, 1.0)) if zoom_t > 0.0 else 1.0
	speed = base_speed() * smoothstep(0.0, LAUNCH, launch_t) * boost * (1.0 - 0.3 * stagger)
	x += speed * dt
	if not custom_level.is_valid():
		_spawn()
	buffer = maxf(buffer - dt, 0.0)
	coyote = maxf(coyote - dt, 0.0)
	invuln = maxf(invuln - dt, 0.0)
	if flip_wait >= 0.0:
		flip_wait -= dt
		if flip_wait < 0.0:
			jump()
	if spin > 0.0:
		spin = maxf(spin - TAU * dt / 0.46, 0.0)

	var b := building_at(x)
	if zoom_t > 0.0 and grounded and b != null and b.position.x + b.w - x < speed * 0.09 + 8.0:
		buffer = maxf(buffer, 0.02)  # zoomies never throw the cat off a roof
	if buffer > 0.0 and antic < 0.0 and (grounded or coyote > 0.0) and launch_t > LAUNCH * 0.5:
		antic = 0.0 if grounded else antic_len  # no crouch when leaving a ledge late
		buffer = 0.0
		slide_t = 0.0
	if antic >= 0.0:
		antic += dt
		if antic >= antic_len:
			antic = -1.0
			_leave_ground(-JUMP_V)
			stats.jumps += 1
			sfx.play("jump", -7.0, 0.07)
	if grounded:
		if b == null:
			grounded = false
			coyote = COYOTE
		else:
			y = b.position.y
			if slide_t > 0.0:
				slide_t = maxf(slide_t - dt, 0.0)
				if fmod(slide_t, 0.05) < dt:
					fx.puff(Vector2(x - 24, y), 1, 0.9)
			_try_pads(b)
	if not grounded:
		vy += GRAVITY * dt
		var ny := y + vy * dt
		if b != null and vy >= 0.0 and ny >= b.position.y:
			if y <= b.position.y + LEDGE:
				_touch_down(b)
			else:
				_die("SPLAT!")  # ran into the side of a taller building
				return
		else:
			y = ny
		if y > 860.0:
			_die("MISSED IT!")
			return
	if grounded and b != null:
		if _last_roof != null and b != _last_roof:
			stats.gaps += 1
		_last_roof = b
	run.m = metres()
	run.clean = int(run.m - run.get("hit_at", 0))
	_collide()
	if state != "run":
		return
	_scare_birds()
	_best_flag()
	for done in missions.check(run):
		hud.toast(done)
		sfx.play("mission", -5.0)
	if not save.taught:
		_teach()


func _leave_ground(v: float) -> void:
	vy = v
	grounded = false
	coyote = 0.0
	flips_left = 1


func _touch_down(b: Rooftop) -> void:
	var f := clampf(vy / 1000.0, 0.5, 1.3)
	y = b.position.y
	grounded = true
	flips_left = 1
	spin = 0.0
	fx.thud(Vector2(x, y), f)
	_dip = f * 3.0
	sfx.play("land", -8.0 + 3.0 * f, 0.08)
	vy = 0.0


func _try_pads(b: Rooftop) -> void:
	for p in b.pads:
		if x > b.position.x + p.x + 8.0 and x < b.position.x + p.x + Rooftop.PAD.x:
			y = b.position.y - Rooftop.PAD.y
			antic = -1.0
			buffer = 0.0
			slide_t = 0.0
			_leave_ground(-BOUNCE_V)
			spin = TAU
			p.node.bounce()
			stats.bounce += 1
			run.bounce += 1
			_skill(25, "BOING!", Color(1.0, 0.80, 0.24))
			sfx.play("boing", -4.0, 0.04)
			return


func cat_box() -> Rect2:
	var h := SLIDE_H if slide_t > 0.0 else STAND_H
	return Rect2(x - CAT_W * 0.5, y - h, CAT_W, h)


func _collide() -> void:
	var box := cat_box()
	for b in buildings:
		for o in b.obstacles:
			if o.passed:
				continue
			var r := Rect2(b.position + o.rect.position, o.rect.size)
			if o.hit or box.position.x > r.end.x:
				o.passed = true
				if not o.hit:
					_cleared(o)
				continue
			if box.end.x < r.position.x:
				continue
			o["near"] = minf(o.get("near", 999.0), _gap(box, r))
			if not box.intersects(r.grow(-FORGIVE)):
				continue
			if zoom_t > 0.0:
				_smash(o, r)
			elif invuln <= 0.0:
				_hurt(o)
				if state != "run":
					return
	_collect(box.get_center())


## Vertical daylight between the cat and the obstacle it is passing.
func _gap(box: Rect2, r: Rect2) -> float:
	return maxf(r.position.y - box.end.y, box.position.y - r.end.y)


func _cleared(o: Dictionary) -> void:
	if o.act == "slide":
		run.slid += 1
	var close := false
	if o.act == "jump":
		close = o.get("near", 99.0) < 11.0
	elif o.act == "slide":
		close = _world_x(o) - (slide_x + CAT_W * 0.5) < speed * 0.09
	if close and invuln <= 0.0:
		stats.close += 1
		run.close += 1
		chain += 1
		_skill(30, "CLOSE!", Color(1.0, 0.97, 0.88))
		sfx.play("close", -6.0)
	else:
		_skill(10)


func _world_x(o: Dictionary) -> float:
	return o.node.global_position.x


func _skill(pts: int, word := "", col := Color.WHITE) -> void:
	var before := mult()
	chain += 1
	points += pts * mult()
	run.combo = maxi(run.combo, chain_mult())
	if mult() > before:
		hud.say("COMBO x%d" % mult(), Hud.GOLD, Lettering.L, 2)
		sfx.play("fish", -4.0, 0.0, 1.5)
	elif word != "":
		hud.say(word, col, Lettering.L - 6, 1)


func _smash(o: Dictionary, r: Rect2) -> void:
	o.hit = true
	o.passed = true
	stats.smash += 1
	run.smash += 1
	var seen := r
	if o.act == "slide":  # the hitbox runs up the rope; the debris should not
		var h: float = Rooftop.KINDS[o.kind].size.y
		seen = Rect2(r.position.x, r.end.y - h, r.size.x, h)
	fx.debris(seen, o.node.shards(), speed * 1.1, _last_roof.position.y if _last_roof else y)
	o.node.smash()
	_shake = maxf(_shake, 0.55)
	freeze = 0.02
	_skill(20, "SMASH!", Color(1.0, 0.80, 0.24))
	sfx.play("smash", -4.0, 0.08)
	_buzz(25)


func _hurt(o: Dictionary) -> void:
	o.hit = true
	hearts -= 1
	stats.hits += 1
	run["hit_at"] = metres()
	chain = 0
	invuln = 1.3
	stagger = 1.0
	freeze = HIT_STOP
	cat.flinch = 1.0
	_shake = 1.0
	_flash = 1.0
	fx.sparkle(Vector2(x + 24, y - 34), Color(1, 0.95, 0.8), 9)
	sfx.play("hit", -2.0)
	_buzz(60)
	if hearts <= 0:
		_die("KNOCKED OUT!")


func _collect(centre: Vector2) -> void:
	_streak_t += get_physics_process_delta_time()
	for f in fish_nodes:
		if not is_instance_valid(f) or f.collected:
			continue
		var d := f.position.distance_to(centre)
		if magnet_t > 0.0 and d < 300.0:
			f.position = f.position.move_toward(centre, get_physics_process_delta_time() * 1500.0)
		if d > CATCH:
			continue
		f.collected = true
		if f.milk:
			hearts = mini(hearts + 1, 3)
			stats.milk += 1
			hud.say("+1 LIFE", Lettering.CREAM, Lettering.L, 3)
			fx.sparkle(f.position, Color(1, 1, 1), 10)
			sfx.play("milk", -3.0)
			continue
		_streak = _streak + 1 if _streak_t < 0.6 else 0
		_streak_t = 0.0
		fish += 1
		run.fish = fish
		stats.fish += 1
		points += 2 * mult()
		fx.sparkle(f.position, Color(1.0, 0.84, 0.3), 4)
		# Each fish in a line rings one step higher (same raga as the music).
		var step: int = [0, 3, 5, 8, 10, 12][mini(_streak, 5)]
		sfx.play("fish", -9.0, 0.0, pow(2.0, step / 12.0))
		if zoom_t <= 0.0:
			meter += 1.0
			if meter >= meter_need:
				_zoomies()
	fish_nodes = fish_nodes.filter(func(f): return is_instance_valid(f) and f.position.x > x - 900.0)


func _zoomies() -> void:
	meter = 0.0
	meter_need = minf(meter_need + 12.0, 96.0)
	zoom_t = ZOOM_TIME
	magnet_t = ZOOM_TIME + 1.0
	stats.zoomies += 1
	run.zoomies += 1
	_shake = 0.4
	hud.say("ZOOMIES!", Hud.GOLD, Lettering.XL, 4)
	sfx.play("zoom", -3.0)
	_buzz(90)


func _scare_birds() -> void:
	for b in buildings:
		for f in b.flocks:
			if is_instance_valid(f) and not f.fled and f.global_position.x - x < Flock.SCARE * speed / 600.0:
				f.scare()
				run.scare += 1
				sfx.play("flap", -10.0, 0.08)


func _best_flag() -> void:
	if not _flagged and save.best_m > 60 and metres() > save.best_m:
		_flagged = true
		hud.say("NEW BEST DISTANCE", Lettering.CREAM, Lettering.L, 3)
		sfx.play("mission", -4.0)


## First run only: name each move when it is needed, and stop once it is learned.
func _teach() -> void:
	var h := ""
	for b in buildings:
		var edge := b.position.x + b.w - x
		if edge > 0.0 and edge < speed * 0.9 and b.gap_after > 0.0 and stats.jumps < 3:
			h = "TAP TO JUMP"
		for o in b.obstacles:
			var d: float = b.position.x + o.x - x
			if d > 0.0 and d < speed:
				if o.act == "jump" and stats.jumps < 3:
					h = "TAP TO JUMP"
				elif o.act == "slide" and stats.slides < 2:
					h = "SWIPE DOWN TO SLIDE"
				elif o.act == "stay":
					h = "STAY LOW"
	if h == "" and not grounded and stats.flips == 0 and stats.jumps >= 3 and stats.jumps < 7:
		h = "TAP AGAIN TO FLIP"
	hud.hint = h if zoom_t <= 0.0 else ""
	if metres() > 170:
		save.taught = true
		hud.hint = ""
		save.store()


func _buzz(ms: int) -> void:
	if harness == null and save.sound < 2:
		Input.vibrate_handheld(ms)


func _die(reason: String) -> void:
	death = reason
	state = "dying"
	_die_t = 0.0
	stats.deaths += 1
	_shake = 1.0
	_flash = 1.0
	hud.hint = ""
	zoom_t = 0.0
	slide_t = 0.0
	sfx.play("over", -4.0)
	if y < 800.0:  # tumble off the screen instead of freezing in place
		freeze = 0.12
		vy = -760.0
		grounded = false


func _dying(dt: float) -> void:
	_die_t += dt
	speed = move_toward(speed, 0.0, dt * 900.0)
	x += speed * 0.4 * dt * (-1.0 if death == "SPLAT!" else 1.0)
	vy += GRAVITY * 0.8 * dt
	y = minf(y + vy * dt, 1300.0)
	cat.rotation -= dt * 9.0
	if _die_t > DEATH_TIME:
		_finish_run()


func _finish_run() -> void:
	state = "over"
	var card := {"death": death, "score": score(), "m": metres(), "fish": fish, "combo": run.combo, "new_best": score() > save.best and save.best > 0}
	save.best = maxi(save.best, score())
	save.best_m = maxi(save.best_m, metres())
	save.bank += fish
	card["set_done"] = missions.settle()
	save.store()
	_show(card)


# ---------------- View ----------------

func _update_view(dt: float) -> void:
	var live := state == "run"
	cat.position = Vector2(x, y)
	cat.scale = Vector2.ONE * 1.1
	cat.speed = speed if live else 0.0
	cat.vy = vy
	cat.grounded = grounded
	cat.sliding = slide_t > 0.0
	cat.sitting = state == "title" or (live and launch_t < LAUNCH * 0.35)
	cat.crouch = 1.0 if antic >= 0.0 else 0.0
	cat.spin = -TAU * smoothstep(0.0, 1.0, spin / TAU)
	cat.frozen = false
	cat.zoom = 1.0 if zoom_t > 0.0 else 0.0
	cat.modulate.a = 0.0 if live and invuln > 0.0 and fmod(invuln, 0.18) < 0.07 else 1.0
	if live and not grounded and zoom_t <= 0.0:
		fx.trail(Vector2(x, y - 30))
	if live and zoom_t > 0.0:
		fx.eye(cat.eye_pos)
	var roof := building_at(x)
	shadow.on_roof = roof != null and y <= roof.position.y + 2.0
	if roof:
		shadow.position = Vector2(x, roof.position.y)
		shadow.height = roof.position.y - y
	_shake = move_toward(_shake, 0.0, dt * 3.4)
	_dip = move_toward(_dip, 0.0, dt * 34.0)
	_flash = move_toward(_flash, 0.0, dt * 3.0)
	_intro = move_toward(_intro, 0.0 if state == "title" else 1.0, dt * 1.1)
	_camera(dt, roof)
	_light()
	_stems(live)
	hud.hearts = hearts
	hud.fish = fish
	hud.metres = metres()
	hud.mult = mult()
	var cm := chain_mult()
	hud.chain_k = 1.0 if cm >= 5 else float(chain - CHAIN_STEPS[cm - 1]) / (CHAIN_STEPS[cm] - CHAIN_STEPS[cm - 1])
	hud.meter = meter / meter_need
	hud.zoom_k = zoom_t / ZOOM_TIME
	hud.show_controls = live
	if is_nan(x) or is_nan(y):
		stats.nan = true


func _camera(dt: float, roof: Rooftop) -> void:
	var vs := get_viewport_rect().size
	var fast := clampf((speed - SPEED0) / (SPEED_MAX * ZOOM_BOOST - SPEED0), 0.0, 1.0)
	var high := clampf(((roof.position.y if roof else 500.0) - y - 215.0) / 170.0, 0.0, 1.0)
	_zoom = lerpf(_zoom, 1.0 - 0.08 * fast - 0.05 * high, 1.0 - exp(-3.0 * dt))
	_cam_y = lerpf(_cam_y, 360.0 - 46.0 * high, 1.0 - exp(-5.0 * dt))
	var e := smoothstep(0.0, 1.0, _intro)
	var z := lerpf(1.55, _zoom, e)
	var run_pos := Vector2(x + (vs.x * 0.5 - CAT_SCREEN_X) / _zoom, _cam_y)
	var home_pos := Vector2(x + vs.x * 0.235 / 1.55, 500.0 - vs.y * 0.25 / 1.55)
	cam.zoom = Vector2(z, z)
	cam.position = home_pos.lerp(run_pos, e)
	var s := _shake * _shake * 8.0
	_shake_t += dt
	cam.offset = Vector2(sin(_shake_t * 47.0) * s, sin(_shake_t * 39.0 + 1.0) * s * 0.8 + _dip)  # a wave, not static
	_cloud_t += dt * 7.0
	for kind in _layers:
		var f: float = Backdrop.LAYERS[kind][0]
		var tw: float = Backdrop.LAYERS[kind][3]
		var seen := cam.position.x * f + (_cloud_t if kind == "clouds" else 0.0)  # layer-local x at screen centre
		# Foreground leaves hug the bottom of whatever screen this is.
		var sink := cam.position.y + vs.y * 0.5 / z - 720.0 if kind == "front" else (cam.position.y - 360.0) * (1.0 - f) * 0.7
		var k := floorf((seen - vs.x * 0.5 / z) / tw)
		for i in 2:
			_layers[kind][i].position = Vector2(cam.position.x - seen + (k + i) * tw, sink)


func _light() -> void:
	_day = Day.sample(metres_f())
	for kind in _mats:
		Day.apply(_mats[kind], _day)
		_mats[kind].set_shader_parameter("amt", Backdrop.LAYERS[kind][1] + Backdrop.LAYERS[kind][2] * minf(_day.lights + _day.stars, 1.0))
	Day.apply(_world_mat, _day)
	Day.apply(_decor_mat, _day)
	Day.apply(_prop_mat, _day, 0.38)  # hazards never sink into the dark
	for kind in _layers:
		for b in _layers[kind]:
			b.glow.modulate.a = _day.lights * (1.0 - Backdrop.LAYERS[kind][2])
	for b in buildings:
		b.glow.modulate.a = _day.lights
	cat.rim = _day.rim
	cat.night = clampf(_day.stars * 1.2, 0.0, 1.0)
	var asp := get_viewport_rect().size.aspect()
	_sky.set_shader_parameter("aspect", asp)
	_sky.set_shader_parameter("top", Day.v3(_day.top))
	_sky.set_shader_parameter("hor", Day.v3(_day.hor))
	_sky.set_shader_parameter("sun_col", Day.v3(_day.sun))
	_sky.set_shader_parameter("sun_pos", _day.pos)
	_sky.set_shader_parameter("moon", _day.moon)
	_sky.set_shader_parameter("stars", _day.stars)
	var hurt := _flash if state == "run" or state == "dying" else 0.0
	_vig.set_shader_parameter("flash", Vector3(0.75, 0.10, 0.08) if zoom_t <= 0.0 else Vector3(1.0, 0.70, 0.15))
	_vig.set_shader_parameter("flash_amt", maxf(hurt * 0.55, 0.16 * float(zoom_t > 0.0)))


func metres_f() -> float:
	return maxf(x, 0.0) / PX_PER_M


## Home: drone and tabla under the city. Run: the veena joins. Speed and
## zoomies bring in the dhol.
func _stems(live: bool) -> void:
	if state == "title":
		sfx.mix = [0.45, 0.0, 0.0]
	elif live:
		sfx.mix = [1.0, 0.85, 1.0 if zoom_t > 0.0 else clampf((speed - 520.0) / 260.0, 0.0, 0.6)]
	else:
		sfx.mix = [0.3, 0.0, 0.0]
