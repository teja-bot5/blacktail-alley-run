class_name Lettering
extends RefCounted
## The whole type system. Two faces, five sizes, one way to draw them.
## DISPLAY matches the hand lettering in the art reference; BODY is for reading.

const DISPLAY := preload("res://assets/fonts/LilitaOne.woff2")
const BODY := preload("res://assets/fonts/Baloo2-Bold.woff2")
const S := 25       # labels, prices
const M := 32       # rows, buttons with little room
const L := 46       # HUD numbers, messages
const XL := 72      # one shout at a time
const HERO := 104   # screen titles, the score
const CREAM := Color(1, 0.97, 0.89)


static func width(s: String, size: int, font: Font = DISPLAY) -> float:
	return font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


## Baseline text. ink > 0 adds the comic outline, weighted low like a real shadow.
static func put(ci: CanvasItem, p: Vector2, s: String, size: int, col: Color, align := 0.0, ink := true, font: Font = DISPLAY) -> void:
	p = (p - Vector2(width(s, size, font) * align, 0)).round()  # whole units: no shimmer
	if ink:
		var o := maxi(int(size * 0.20), 7)
		var line := Color(Ink.LINE, col.a)
		ci.draw_string_outline(font, p + Vector2(0, size * 0.055), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, o, line)
		ci.draw_string_outline(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, o, line)
	ci.draw_string(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


static func num_width(s: String, size: int) -> float:
	return s.length() * _cell(size)


static func _cell(size: int) -> float:
	return roundf(width("0", size) * 1.02)


## Running numbers: every digit owns an equal cell, so nothing jiggles.
static func num(ci: CanvasItem, p: Vector2, s: String, size: int, col: Color, align := 0.0, ink := true) -> void:
	var cell := _cell(size)
	var x := p.x - num_width(s, size) * align
	for pass_ in ([0, 1] if ink else [1]):  # all outlines first, so none cuts into a neighbour
		for i in s.length():
			var q := Vector2(x + cell * (i + 0.5) - width(s[i], size) * 0.5, p.y).round()
			if pass_ == 0:
				var o := maxi(int(size * 0.20), 7)
				ci.draw_string_outline(DISPLAY, q + Vector2(0, size * 0.055), s[i], HORIZONTAL_ALIGNMENT_LEFT, -1, size, o, Ink.LINE)
				ci.draw_string_outline(DISPLAY, q, s[i], HORIZONTAL_ALIGNMENT_LEFT, -1, size, o, Ink.LINE)
			else:
				ci.draw_string(DISPLAY, q, s[i], HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


## 12571 -> "12,571"
static func group(n: int) -> String:
	var s := str(n)
	var out := ""
	for i in s.length():
		if i > 0 and (s.length() - i) % 3 == 0:
			out += ","
		out += s[i]
	return out
