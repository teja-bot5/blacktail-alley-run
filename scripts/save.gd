class_name Save
extends RefCounted
## Everything that survives between runs. Old v1 saves (best score only) load fine.

var path := "user://save.cfg"
const COLLARS := [
	["Lal", 0, Color(0.80, 0.16, 0.14)], ["Banthi", 150, Color(0.98, 0.56, 0.10)], ["Nemali", 400, Color(0.06, 0.52, 0.54)],
	["Malle", 800, Color(0.95, 0.93, 0.86)], ["Bangaram", 1500, Color(1.0, 0.78, 0.18)],
]

var best := 0
var best_m := 0
var bank := 0
var collar := 0
var owned: Array = [0]
var sound := 0
var taught := false
var mission_set := 0
var mission_done: Array = [false, false, false]
var ephemeral := false  # tests never touch the player's real save


func load_file() -> void:
	if ephemeral:
		return
	var c := ConfigFile.new()
	if c.load(path) != OK and c.load(path + ".bak") != OK:
		return
	best = _int(c, "score", "best", 0, 0, 1 << 40)
	best_m = _int(c, "score", "best_m", 0, 0, 1 << 40)
	bank = _int(c, "meta", "bank", 0, 0, 1 << 40)
	sound = _int(c, "meta", "sound", 0, 0, 2)
	taught = c.get_value("meta", "taught", false) == true
	mission_set = _int(c, "missions", "set", 0, 0, 1 << 20)
	owned = [0]
	var raw = c.get_value("meta", "owned", [])
	if raw is Array:
		for i in raw:
			if (i is int or i is float) and int(i) > 0 and int(i) < COLLARS.size() and not int(i) in owned:
				owned.append(int(i))
	collar = _int(c, "meta", "collar", 0, 0, COLLARS.size() - 1)
	if not collar in owned:
		collar = 0
	mission_done = [false, false, false]
	raw = c.get_value("missions", "done", [])
	if raw is Array and raw.size() == 3:
		for i in 3:
			mission_done[i] = raw[i] is bool and raw[i]


func _int(c: ConfigFile, sec: String, key: String, def: int, lo: int, hi: int) -> int:
	var v = c.get_value(sec, key, def)
	return clampi(int(v), lo, hi) if v is int or (v is float and is_finite(v)) else def


func store() -> void:
	if ephemeral:
		return
	var c := ConfigFile.new()
	c.set_value("score", "best", best)
	c.set_value("score", "best_m", best_m)
	c.set_value("meta", "bank", bank)
	c.set_value("meta", "collar", collar)
	c.set_value("meta", "owned", owned)
	c.set_value("meta", "sound", sound)
	c.set_value("meta", "taught", taught)
	c.set_value("missions", "set", mission_set)
	c.set_value("missions", "done", mission_done)
	# Write aside, then swap: a kill mid-write can never eat the player's progress.
	if c.save(path + ".new") != OK:
		return
	var dir := path.get_base_dir()
	var d := DirAccess.open(dir)
	if d == null:
		return
	if d.file_exists(path):
		d.rename(path, path + ".bak")
	d.rename(path + ".new", path)


## Equip if owned, buy if affordable. Returns "worn", "bought" or "short".
func pick_collar(i: int) -> String:
	if i in owned:
		collar = i
		store()
		return "worn"
	if bank < COLLARS[i][1]:
		return "short"
	bank -= COLLARS[i][1]
	owned.append(i)
	collar = i
	store()
	return "bought"
