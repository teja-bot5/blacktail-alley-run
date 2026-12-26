extends Node
## Autopilot and automated checks. Never exported (see export_presets.cfg).
##   -- --demo [--at=METRES] [--seed=N]   autopilot forever, for video capture
##   -- --unit                            rules, physics, economy, save files
##   -- --fair [--runs=N] [--secs=S]      bots with human timing error, many seeds
##   -- --touch                           real touch events through the real UI

var g: Game
var mode := "unit"
var opt := {}
var fails := 0
var passes := 0
var bot := false
var sigma := 0.0            # timing error of the bot, seconds
var lapse := 0.0            # chance of simply not reacting to a hazard
var bot_rng := RandomNumberGenerator.new()
var _t := 0.0
var _job := 0
var _jobs: Array = []       # [name, setup, tick -> bool done]
var _started := false


func setup(game: Game, args: PackedStringArray) -> void:
	g = game
	for a in args:
		var k := a.trim_prefix("--").get_slice("=", 0)
		opt[k] = a.get_slice("=", 1) if "=" in a else "1"
		if k in ["demo", "unit", "fair", "touch", "gallery", "monkey", "perf"]:
			mode = k
	g.rng.seed = int(opt.get("seed", "2026"))


## --snap=DIR writes the real framebuffer once a second, at the real aspect.
var _snapped := -1

func _snap() -> void:
	if opt.has("snap") and int(_t) > _snapped:
		_snapped = int(_t)
		get_viewport().get_texture().get_image().save_jpg("%s/%03d.jpg" % [opt.snap, _snapped], 0.92)


func step(dt: float) -> void:
	if g.menu == null or not is_inside_tree():
		return
	_t += dt
	_snap()
	match mode:
		"demo": _demo()
		"touch": _touch(dt)
		"gallery": _gallery()
		"monkey": _monkey()
		"perf": _perf()
		_: _run_jobs()
	if bot and g.state == "run":
		_autopilot()
		_count_missed()


func check(ok: bool, what: String) -> void:
	if ok:
		passes += 1
	else:
		fails += 1
	print(("PASS  " if ok else "FAIL  ") + what)


func _finish() -> void:
	print("RESULT %s: %d passed, %d failed" % [mode, passes, fails])
	get_tree().quit(0 if fails == 0 else 1)
	set_physics_process(false)
	mode = "done"


func _run_jobs() -> void:
	if mode == "done":
		return
	if _jobs.is_empty():
		if mode == "unit":
			_unit_jobs()
		else:
			_fair_jobs()
	if _job >= _jobs.size():
		_finish()
		return
	if not _started:
		_started = true
		bot = false
		sigma = 0.0
		lapse = 0.0
		g.custom_level = Callable()
		g.fixed_speed = 0.0
		g._zero_stats()
		g.missions.save.mission_done = [false, false, false]
		_t = 0.0
		_jobs[_job][1].call()
	elif _jobs[_job][2].call():
		_started = false
		_job += 1


func _begin(level: Callable, sp: float) -> void:
	g.custom_level = level
	g.fixed_speed = sp
	g.go_home()
	g.start()


# ---------------- Bot ----------------

var missed := 0
var seen := 0
var missed_at := {}


## A fish that slides off behind a perfect player was in the wrong place.
func _count_missed() -> void:
	for f in g.fish_nodes:
		if is_instance_valid(f) and not f.has_meta("seen") and (f.collected or f.position.x < g.x - 110.0):
			f.set_meta("seen", true)
			seen += 1
			if not f.collected:
				missed += 1
				var b := g.building_at(f.position.x)
				var where := "gap"
				if b != null:
					where = "ground" if f.position.y - b.position.y > -60.0 else "arc"
					for o in b.obstacles:
						if absf(b.position.x + o.x + 50.0 - f.position.x) < 140.0:
							where = o.kind
				if sigma == 0.0 and mode == "fair": print("  missed %s: seed %d, %.1f s, speed %d, zoom %.2f, dx %d, dy %d, vy %d" % [where, _job, g.run_time, int(g.speed), g.zoom_t, int(f.position.x - g.x), int(f.position.y - g.y), int(g.vy)])
				missed_at[where] = missed_at.get(where, 0) + 1


## Distance (cat front to hitbox) at which to press jump so the fixed arc
## clears this obstacle, centred in the safe window. window = seconds of slack.
func jump_plan(size: Vector2, sp: float) -> Dictionary:
	var h := size.y - Game.FORGIVE
	var disc := Game.JUMP_V * Game.JUMP_V - 2.0 * Game.GRAVITY * h
	if disc <= 0.0:
		return {"at": -1.0, "window": -1.0}
	var t1 := (Game.JUMP_V - sqrt(disc)) / Game.GRAVITY
	var t2 := (Game.JUMP_V + sqrt(disc)) / Game.GRAVITY
	var d_min := sp * t1
	var d_max := sp * t2 - (size.x - 2.0 * Game.FORGIVE) - Game.CAT_W
	return {"at": (d_min + d_max) * 0.5 + sp * Game.ANTIC, "window": (d_max - d_min) / sp}


func _err(o: Dictionary) -> float:
	if not o.has("err"):
		o["err"] = bot_rng.randfn(0.0, sigma)
	return o.err


func _autopilot() -> void:
	if not g.grounded or g.launch_t < Game.LAUNCH:
		return
	var b := g.building_at(g.x)
	if b != null and b.gap_after > 0.0:
		var edge := b.position.x + b.w - g.x
		if not b.has_meta("err"):
			b.set_meta("err", -absf(bot_rng.randfn(0.0, sigma)))  # people jump early at a ledge
		if edge < g.speed * (0.1 - float(b.get_meta("err"))) + 10.0:
			g.jump()
	for bb in g.buildings:
		for o in bb.obstacles:
			if o.passed or o.has("done") or o.act == "stay":
				continue
			var d: float = bb.position.x + o.x + Game.FORGIVE - (g.x + Game.CAT_W * 0.5)
			if d <= 0.0:
				continue
			var at := 0.0
			if o.act == "slide":
				at = g.speed * 0.17
			else:
				at = jump_plan(Rooftop.KINDS[o.kind].size, g.speed).at
			if d < at + _err(o) * g.speed:
				o["done"] = true
				if bot_rng.randf() < lapse:
					continue
				if o.act == "slide":
					g.slide()
				else:
					g.jump()


# ---------------- Unit checks ----------------

func _one(kind: String) -> Callable:
	return func():
		var b := g.add_building(-900.0, 500.0, 6000.0, 0.0, false, 500.0)
		b.add_obstacle(kind, 2400.0, g._prop_mat)


func _unit_jobs() -> void:
	for sp in [430.0, 600.0, 780.0, 920.0]:
		for kind in Rooftop.KINDS:
			var act: String = Rooftop.KINDS[kind].act
			if act == "jump" and sp >= Rooftop.KINDS[kind].min_speed:
				var w: float = jump_plan(Rooftop.KINDS[kind].size, sp).window
				_jobs.append(["", func(): pass, func():
					check(w > 0.18, "%s at %d px/s leaves a %d ms jump window" % [kind, sp, int(w * 1000)])
					return true])
			for right in [false, true]:
				_jobs.append(["", func():
					_begin(_one(kind), sp)
					bot = right if act != "stay" else false,
				func():
					if act == "stay" and not right and g.x > 1500.0 - sp * 0.42 and g.stats.jumps == 0:
						g.jump()
					if g.x < 2900.0 and g.state == "run":
						return false
					var hit: bool = g.stats.hits > 0
					check(hit != right, "%s at %d: %s" % [kind, sp, "right move is safe" if right else "wrong move costs a heart"])
					return true])
		for right in [false, true]:
			_jobs.append(["", func():
				_begin(func():
					var gap: float = 0.62 * (sp + 40.0) * 2.0 * Game.JUMP_V / Game.GRAVITY
					g.add_building(-900.0, 540.0, 3000.0, gap, false, sp)
					g.next_top = 430.0
					g.add_building(2100.0 + gap, 480.0, 3000.0, 0.0, false, sp), sp)
				bot = right,
			func():
				if g.x < 3000.0 and g.state == "run":
					return false
				check((g.state == "run") == right, "widest gap, 60 px up, at %d: %s" % [sp, "one jump makes it" if right else "no jump falls"])
				return true])
	_physics_jobs()
	_meta_jobs()


func _flat() -> void:
	g.add_building(-900.0, 500.0, 9000.0, 0.0, false, 500.0)


func _physics_jobs() -> void:
	_jobs.append(["", func(): _begin(_flat, 500.0), func():
		if _t > 1.0 and g.stats.jumps == 0:
			g.jump()
		if not g.grounded and g.vy > -200.0 and g.stats.flips == 0:
			g.jump()
			g.jump()
			g.jump()
		if _t < 3.2:
			return false
		check(g.stats.flips == 1 and g.grounded, "one air flip per jump, then a clean landing")
		return true])
	_jobs.append(["", func(): _begin(_flat, 500.0), func():
		if _t > 1.0 and g.stats.jumps == 0:
			g.jump()
		if g.stats.jumps == 1 and not g.grounded and g.vy > 0.0 and g._about_to_land():
			g.jump()
		if _t < 3.0:
			return false
		check(g.stats.jumps == 2 and g.stats.flips == 0, "tap just before landing queues a jump, not a flip")
		return true])
	_jobs.append(["", func(): _begin(func():
			g.add_building(-900.0, 500.0, 3000.0, 520.0, false, 500.0)
			g.next_top = 500.0
			g.add_building(2620.0, 500.0, 3000.0, 0.0, false, 500.0), 500.0), func():
		if g.grounded and g.x > 2060.0 and g.x < 2120.0:
			g.jump()
		if not g.grounded and g.vy > 250.0 and g.stats.flips == 0:
			g.jump()
		if g.x < 3000.0 and g.state == "run":
			return false
		check(g.state == "run" and g.stats.flips == 1, "air flip rescues a gap one jump cannot reach")
		return true])
	_jobs.append(["", func(): _begin(func():
			var b := g.add_building(-900.0, 500.0, 9000.0, 0.0, false, 500.0)
			b.add_pad(2000.0, 500.0), 500.0), func():
		opt["top"] = minf(opt.get("top", 999.0), g.y)
		if g.x < 3200.0 and g.state == "run":
			return false
		check(g.stats.bounce == 1 and g.grounded and opt.top < 190.0, "charpai throws the cat %d px up and it lands" % int(500.0 - opt.top))
		return true])
	_jobs.append(["", func(): _begin(func():
			var b := g.add_building(-900.0, 500.0, 4600.0, 260.0, false, 500.0)
			b.add_obstacle("crate", 2200.0)
			b.add_obstacle("cable", 2900.0)
			g.next_top = 470.0
			g.add_building(3960.0, 470.0, 6000.0, 0.0, false, 500.0), 500.0), func():
		if g.x > 1000.0 and g.stats.zoomies == 0:
			g._zoomies()
		if g.x < 4400.0 and g.state == "run":
			return false
		check(g.stats.smash == 2 and g.stats.hits == 0, "zoomies smash through crate and cable")
		check(g.stats.gaps == 1 and g.state == "run", "zoomies never run off a ledge")
		return true])
	_jobs.append(["", func():
		_begin(func():
			var b := g.add_building(-900.0, 500.0, 9000.0, 0.0, false, 500.0)
			for i in 6:
				b.add_obstacle("crate", 2000.0 + i * 700.0), 500.0)
		bot = true
		opt["hints"] = {},
	func():
		if g.hud.hint != "":
			opt.hints[g.hud.hint + str(g.stats.jumps)] = true
		if g.stats.jumps < 6 and g.state == "run" and _t < 15.0:
			return false
		check(opt.hints.has("TAP TO JUMP0") and not opt.hints.has("TAP TO JUMP3"), "tutorial teaches a move, then gets out of the way")
		return true])
	_jobs.append(["", func(): _begin(_flat, 500.0), func():
		if _t > 1.0 and g.hearts == 3 and g.stats.milk == 0:
			g.hearts = 2
			g._add_fish(Vector2(g.x + 200.0, 466.0), true)
		if _t < 2.2:
			return false
		check(g.hearts == 3 and g.stats.milk == 1, "milk gives a heart back")
		return true])
	_jobs.append(["", func(): _begin(func():
			var b := g.add_building(-900.0, 500.0, 9000.0, 0.0, false, 500.0)
			for i in 4:
				b.add_obstacle("crate", 2000.0 + i * 1100.0), 500.0), func():
		if g.state != "over" and _t < 14.0:
			return false
		check(g.stats.hits == 3 and g.death == "KNOCKED OUT!" and g.state == "over", "three hits end the run")
		g.start()
		check(g.state == "run" and g.hearts == 3 and g.points == 0 and g.fish == 0 and g.x == 0.0 and g.cat.rotation == 0.0, "restart is instant and clean")
		return true])


func _meta_jobs() -> void:
	_jobs.append(["", func(): pass, func():
		var s := Save.new()
		s.path = "user://test_save.cfg"
		var old := ConfigFile.new()
		old.set_value("score", "best", 412)
		old.save(s.path)
		s.load_file()
		check(s.best == 412 and s.bank == 0 and s.collar == 0, "v1 save file still loads")
		s.bank = 160
		check(s.pick_collar(4) == "short" and s.bank == 160, "cannot buy a collar you cannot afford")
		check(s.pick_collar(1) == "bought" and s.bank == 10 and s.collar == 1, "buying a collar charges once and wears it")
		check(s.pick_collar(1) == "worn" and s.bank == 10, "owned collars are free to wear")
		s.sound = 2
		s.store()
		var s2 := Save.new()
		s2.path = s.path
		s2.load_file()
		check(s2.owned == [0, 1] and s2.sound == 2 and s2.best == 412, "sound, collars and best survive a relaunch")
		# Hostile save files: wrong types, wrong ranges, binary junk, a lost main file.
		var bad := ConfigFile.new()
		bad.set_value("score", "best", "lots")
		bad.set_value("score", "best_m", NAN)
		bad.set_value("meta", "bank", -500)
		bad.set_value("meta", "collar", 99)
		bad.set_value("meta", "owned", ["x", 77, null, 2, 2, -1])
		bad.set_value("meta", "sound", 9)
		bad.set_value("missions", "done", [1, "y"])
		bad.set_value("missions", "set", {})
		bad.save(s.path)
		var s3 := Save.new()
		s3.path = s.path
		s3.load_file()
		check(s3.best == 0 and s3.best_m == 0 and s3.bank == 0 and s3.collar == 0 and s3.owned == [0, 2] and s3.sound == 2 and s3.mission_done == [false, false, false] and s3.mission_set == 0, "a corrupted save is cleaned, not crashed on")
		s2.store()
		s2.store()
		DirAccess.remove_absolute(ProjectSettings.globalize_path(s.path))
		var s4 := Save.new()
		s4.path = s.path
		s4.load_file()
		check(s4.best == 412 and s4.owned == [0, 1], "progress comes back from the backup if the save is lost")
		var m := Missions.new(s2)
		check(m.check({"m": 149, "fish": 25, "flips": 0}).size() == 1, "a goal completes exactly at its target")
		check(m.check({"m": 149, "fish": 99, "flips": 0}).size() == 0, "a goal is announced once")
		check(not m.settle(), "two open goals do not pay out")
		m.check({"m": 150, "fish": 0, "flips": 3})
		var before := s2.bank
		check(m.settle() and s2.bank == before + Missions.REWARD and m.base_mult() == 2, "a full set pays fish and raises the multiplier")
		s2.mission_set = 7
		check(m.target(0) == 450 and "450" in m.label(0), "goals get harder on the second lap")
		for ext in ["", ".bak", ".new"]:
			DirAccess.remove_absolute(ProjectSettings.globalize_path(s.path + ext))
		return true])
	_jobs.append(["", func(): pass, func():
		for md in range(0, 2400, 5):
			var d := Day.sample(md)
			if not d.has("top") or d.lights < 0.0:
				check(false, "day cycle at %d m" % md)
				return true
		check(Day.sample(0.0).top.is_equal_approx(Day.sample(1199.99).top), "day cycle loops without a jump")
		return true])
	_jobs.append(["", func(): pass, func():
		_audit()
		return true])


## Statistical audit of generated roofs, independent of any bot.
func _audit() -> void:
	var worst_gap := 9.0
	var worst_first := 9.0
	var worst_exit := 9.0
	var n := 0
	for sp in [430.0, 520.0, 610.0, 700.0, 780.0, 920.0]:
		for i in 160:
			var b := Rooftop.new()
			b.setup(700.0 + (i % 40) * 40.0, 9000 + n, true, sp + 40.0)
			n += 1
			var items := []
			for o in b.obstacles:
				items.append([o.x, o.x + Rooftop.KINDS[o.kind].size.x, 0.0])
			for p in b.pads:
				items.append([p.x, p.x + Rooftop.PAD.x, 0.95])  # airtime
			items.sort_custom(func(p, q): return p[0] < q[0])
			for k in items.size():
				if k == 0:
					worst_first = minf(worst_first, items[0][0] / sp)
				else:
					worst_gap = minf(worst_gap, (items[k][0] - items[k - 1][1]) / sp - items[k - 1][2])
			if items.size() > 0:
				worst_exit = minf(worst_exit, (b.w - items[-1][1]) / sp - items[-1][2])
			b.free()
	check(worst_first >= 1.05, "%d roofs: first hazard is %.2f s after the edge at worst" % [n, worst_first])
	check(worst_gap >= 0.75, "%d roofs: %.2f s between hazards at worst" % [n, worst_gap])
	check(worst_exit >= 0.7, "%d roofs: %.2f s from last hazard to the ledge at worst" % [n, worst_exit])


# ---------------- Fairness ----------------

func _fair_jobs() -> void:
	var runs := int(opt.get("runs", "12"))
	var secs := float(opt.get("secs", "150"))
	missed = 0
	seen = 0
	for spec in [["perfect", 0.0, 0.0], ["good", 0.045, 0.015], ["casual", 0.085, 0.06], ["sloppy", 0.13, 0.16]]:
		var log := {"hits": 0, "deaths": 0, "secs": 0.0, "life": [], "zoom": 0, "close": 0, "falls": 0, "score": []}
		for i in runs:
			_jobs.append(["", func():
				bot_rng.seed = 100 + i
				g.rng.seed = 5000 + i * 17
				g.go_home()
				g.start()
				bot = true
				sigma = spec[1]
				lapse = spec[2]
				for n in [g.cat, g.fx, g.hud]:
					n.visible = false,
			func():
				if g.state in ["run", "dying"] and g.run_time < secs:
					return false
				log.hits += g.stats.hits
				log.deaths += g.stats.deaths
				if g.death != "KNOCKED OUT!" and g.stats.deaths > 0:
					log.falls += 1
				log.secs += g.run_time
				log.life.append(g.run_time)
				log.score.append(g.score())
				log.zoom += g.stats.zoomies
				log.close += g.stats.close
				if g.stats.nan:
					check(false, "position went NaN")
				if i == runs - 1:
					log.life.sort()
					log.score.sort()
					print("  %s bot (+-%d ms, misses %d%% of cues): median run %.0f s, score %d, %.1f hits/min, %d falls, %.1f zoomies and %.1f close calls per run" % [spec[0], int(spec[1] * 1000), int(spec[2] * 100),
						log.life[runs / 2], log.score[runs / 2], log.hits / log.secs * 60.0, log.falls, float(log.zoom) / runs, float(log.close) / runs])
					if spec[1] == 0.0:
						print("  fish: %d met, %d missed %s" % [seen, missed, str(missed_at)])
						check(missed == 0, "a perfect player can catch every single fish (%d)" % seen)
						check(log.hits == 0 and log.deaths == 0, "perfect timing survives every seed (%d runs x %d s)" % [runs, int(secs)])
					elif spec[0] in ["good", "casual"]:
						check(log.life[runs / 2] > 45.0, "a %s player gets a proper run" % spec[0])
					else:
						check(log.life[runs / 2] > 20.0 and log.life[runs / 2] < secs, "a sloppy player gets going, then loses")
				return true])


# ---------------- Monkey ----------------

var _mk := {"presses": 0, "max_nodes": 0, "states": {}, "runs": 0, "stuck": 0.0}


## Mashes every input the player has, in every state, and checks invariants.
func _monkey() -> void:
	var secs := float(opt.get("secs", "600"))
	if not _started:
		_started = true
		bot_rng.seed = int(opt.get("seed", "1"))
	_mk.states[g.state] = _mk.states.get(g.state, 0) + 1
	for i in (1 if bot_rng.randf() < 0.10 else 0):
		_mk.presses += 1
		var r := bot_rng.randf()
		if r < 0.42: g.jump()
		elif r < 0.62: g.slide()
		elif r < 0.66: g.toggle_pause()
		elif r < 0.68 and g.state in ["run", "paused"]: g._zoomies()
		elif r < 0.70: g.go_home()
		elif r < 0.71: g.menu.collar.emit(bot_rng.randi() % 5)
		elif r < 0.72: g.menu.sound.emit()
		elif r < 0.75: g.set_insets(bot_rng.randf() * 0.2, bot_rng.randf() * 0.2)
		else: g._on_play()
	if bot_rng.randf() < 0.0004:
		g.hearts = 1
	var bad := ""
	if is_nan(g.x) or is_nan(g.y) or is_nan(g.vy) or is_nan(g.speed): bad = "NaN"
	elif g.hearts < 0 or g.hearts > 3: bad = "hearts %d" % g.hearts
	elif g.state == "run" and g.hearts == 0: bad = "running with no hearts"
	elif get_tree().paused != (g.state == "paused"): bad = "pause flag out of step in " + g.state
	elif g.hud.visible != (g.state in ["run", "dying"]): bad = "HUD wrong in " + g.state
	elif g.menu.visible != (g.state in ["title", "paused", "over"]): bad = "menu wrong in " + g.state
	elif g.state == "run" and g.grounded and g.building_at(g.x) == null and g.coyote <= 0.0 and g.speed > 0.0: bad = "standing on air"
	elif g.save.bank < 0: bad = "negative bank"
	elif g.score() < 0: bad = "negative score"
	elif not g.save.collar in g.save.owned: bad = "wearing an unowned collar"
	if bad != "":
		check(false, "monkey, %.1f s: %s" % [_t, bad])
		_finish()
		return
	_mk.max_nodes = maxi(_mk.max_nodes, int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)))
	if _t > secs:
		check(true, "%d random inputs over %d s of play, states seen: %s" % [_mk.presses, int(secs), str(_mk.states.keys())])
		check(_mk.max_nodes < 700, "node count stays bounded (peak %d)" % _mk.max_nodes)
		check(g.stats.restarts > 3 and _mk.states.size() == 5, "monkey really got around")
		_finish()


# ---------------- Frame pacing ----------------

var _last_us := 0
var _ms: Array = []
var _roofs := 0


## Wall time of every frame on this machine. Spikes are what players call "clumsy".
func _perf() -> void:
	if not _started:
		_started = true
		g.go_home()
		g.start()
	bot = true
	var now := Time.get_ticks_usec()
	if _last_us > 0 and g.run_time > 1.0:
		_ms.append((now - _last_us) / 1000.0)
	_last_us = now
	if _t > float(opt.get("secs", "60")):
		var a := _ms.duplicate()
		a.sort()
		print("  perf: median %.2f ms, p99 %.2f, p99.9 %.2f, worst %.2f, frames over 8 ms: %d of %d" % [a[a.size() / 2], a[int(a.size() * 0.99)], a[int(a.size() * 0.999)], a[-1], a.filter(func(v): return v > 8.0).size(), a.size()])
		check(a[int(a.size() * 0.99)] < 8.0, "no frame-time spikes")
		_finish()


# ---------------- Demo and touch ----------------

func _demo() -> void:
	bot = true
	if g.state == "title" and _t > float(opt.get("wait", "0.2")):
		g.start()
		if opt.has("at"):
			g.x = float(opt.at) * Game.PX_PER_M
			g.next_x = g.x - 900.0
			g.run_time = float(opt.at) / 5.5
			for b in g.buildings:
				b.queue_free()
			g.buildings.clear()
			g._spawn()
			g.y = g.building_at(g.x).position.y
	elif g.state == "over" and _t > 1e9:
		g.start()
	if opt.has("zoom") and g.state == "run" and g.stats.zoomies == 0 and _t > 1.6:
		g._zoomies()
	if opt.has("flip") and g.state == "run" and not g.grounded and g.vy > -250.0 and g.vy < 0.0 and g.flips_left > 0 and g.zoom_t <= 0.0:
		g.jump(true)
	if opt.has("die") and _t > float(opt.die):
		bot = false


## One of each prop on a single roof, at walking pace, for screenshots.
func _gallery() -> void:
	if _started:
		return
	_started = true
	g.invuln = 1e9
	_begin(func():
		var b := g.add_building(-900.0, 500.0, 6000.0, 300.0, false, 500.0)
		var x := 1250.0
		for k in Rooftop.KINDS:
			b.add_obstacle(k, x, g._prop_mat)
			x += 290.0
		b.add_pad(x, 200.0), 200.0)
	g.zoom_t = 0.0


func _send(p: Vector2, pressed: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.position = p
	e.pressed = pressed
	Input.parse_input_event(e)


func _drag(p: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.position = p
	Input.parse_input_event(e)


func _tap(c: Control) -> void:
	var p := c.get_global_rect().get_center()
	_send(p, true)
	_send(p, false)


var _ti := 0
var _mark := {}


func _touch(_dt: float) -> void:
	var vs := g.get_viewport_rect().size
	var mid := Vector2(vs.x * 0.35, vs.y * 0.45)
	var steps := [
		[0.3, func():
			check(g.state == "title" and g.x == 0.0, "home screen holds still until PLAY")
			g.custom_level = _flat
			g.go_home()
			g.save.bank = 500
			g.set_insets(0.06, 0.03)  # as if there were a camera hole
			g.menu.refresh()
			_tap(g.menu.collar_btns[1])],
		[0.6, func():
			check(g.save.collar == 1 and g.save.bank == 350, "tap buys a collar")
			_tap(g.menu.sound_btn)],
		[0.9, func():
			check(g.save.sound == 1, "tap changes sound level")
			_tap(g.menu.play_btn)],
		[2.2, func():
			check(g.state == "run" and g.speed > 300.0, "tap PLAY starts the run")
			_send(mid, true)],
		[2.25, func(): _send(mid, false)],
		[2.45, func():
			check(g.stats.jumps == 1, "tap anywhere jumps")
			_send(mid, true)
			_send(mid, false)],
		[2.55, func(): check(g.stats.flips == 1, "second tap in the air flips")],
		# A lazy, human swipe: 6 px every 1/60 s, so it takes 100 ms to be sure.
		[3.80, func(): _send(mid, true)],
		[3.82, func(): _drag(mid + Vector2(1, 6))], [3.84, func(): _drag(mid + Vector2(1, 12))], [3.86, func(): _drag(mid + Vector2(2, 18))],
		[3.88, func(): _drag(mid + Vector2(2, 24))], [3.90, func(): _drag(mid + Vector2(3, 30))], [3.92, func(): _drag(mid + Vector2(3, 38))],
		[4.05, func():
			check(g.stats.slides == 1 and g.stats.jumps == 1, "a slow swipe down slides without a stray jump")
			_send(mid + Vector2(0, 60), false)],
		[4.9, func(): _tap_at(g.hud.global_position + g.hud.jump_center())],
		[5.1, func():
			check(g.stats.jumps == 2, "jump button works")
			_send(mid, true)],
		[5.13, func():
			var d := InputEventScreenDrag.new()
			d.position = mid + Vector2(0, 60)
			Input.parse_input_event(d)],
		[5.25, func():
			check(g.stats.flips == 1 and g.stats.slides == 2, "swipe down in the air dives, no stray flip")
			_send(mid + Vector2(0, 60), false)],
		# A tap with a shaky thumb must still jump.
		[6.00, func(): _send(mid, true)], [6.03, func(): _drag(mid + Vector2(2, 12))], [6.06, func(): _send(mid + Vector2(2, 12), false)],
		[6.25, func(): check(g.stats.jumps == 3, "a wobbly tap still jumps")],
		[7.3, func(): _tap_at(g.hud.global_position + g.hud.slide_center())],
		[7.4, func():
			check(g.stats.slides == 3, "slide button works")
			_tap_at(g.hud.global_position + g.hud.pause_rect().get_center())],
		[7.6, func():
			check(g.state == "paused", "pause button works")
			_mark["x"] = g.x],
		[8.0, func():
			check(g.x == _mark.x, "nothing moves while paused")
			_tap(g.menu.play_btn)],
		[8.4, func():
			check(g.state == "run" and g.x > _mark.x, "resume works")
			g._die("SPLAT!")],
		[10.0, func():
			check(g.state == "over" and g.menu.visible, "results screen appears")
			_tap(g.menu.play_btn)],
		[10.4, func():
			check(g.state == "run", "RUN AGAIN works")
			g._die("SPLAT!")],
		[12.0, func(): _tap(g.menu.home_btn)],
		[12.4, func(): check(g.state == "title", "HOME works")],
		[12.5, func(): _finish()],
	]
	while _ti < steps.size() and _t >= steps[_ti][0]:
		_ti += 1
		steps[_ti - 1][1].call()


func _tap_at(p: Vector2) -> void:
	_send(p, true)
	_send(p, false)
