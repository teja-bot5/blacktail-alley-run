class_name Missions
extends RefCounted
## Three goals at a time. Clear all three to earn fish and move to the next set;
## each cleared set also raises the base score multiplier (max x5).

const REWARD := 60
# [text, run-stat key, target]
const SETS := [
	[["Run 150 m", "m", 150], ["Collect 25 fish", "fish", 25], ["Do 3 air flips", "flips", 3]],
	[["Run 300 m", "m", 300], ["Get 3 close calls", "close", 3], ["Bounce on 2 charpais", "bounce", 2]],
	[["Trigger zoomies", "zoomies", 1], ["Slide under 6 things", "slid", 6], ["Reach a x3 combo", "combo", 3]],
	[["See the sunset (400 m)", "m", 400], ["Smash 4 things in zoomies", "smash", 4], ["Scare 3 pigeon flocks", "scare", 3]],
	[["Collect 90 fish", "fish", 90], ["Run 250 m without a hit", "clean", 250], ["Get 8 close calls", "close", 8]],
	[["Run through the night (850 m)", "m", 850], ["Zoomies twice in a run", "zoomies", 2], ["Reach a x5 combo", "combo", 5]],
]

var save: Save


func _init(s: Save) -> void:
	save = s


func current() -> Array:
	return SETS[save.mission_set % SETS.size()]


## Later laps through the list ask for half as much again.
func target(i: int) -> int:
	var lap := save.mission_set / SETS.size()
	return int(current()[i][2] * (1.0 + 0.5 * lap)) if current()[i][1] != "combo" else current()[i][2]


func label(i: int) -> String:
	return current()[i][0] if save.mission_set < SETS.size() else "%s: %d" % [current()[i][0].get_slice(" (", 0), target(i)]


func base_mult() -> int:
	return mini(1 + save.mission_set, 5)


## Call during a run. Returns the labels completed just now.
func check(run: Dictionary) -> Array:
	var fresh := []
	for i in 3:
		if not save.mission_done[i] and run.get(current()[i][1], 0) >= target(i):
			save.mission_done[i] = true
			fresh.append(label(i))
	return fresh


## Call between runs. True when a full set was cashed in.
func settle() -> bool:
	if save.mission_done.count(true) < 3:
		return false
	save.bank += REWARD
	save.mission_set += 1
	save.mission_done = [false, false, false]
	return true
