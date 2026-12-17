@tool
class_name PixelText
extends Control
## Big canvas text drawn block by block from the 5 px font (art/canvas/lib/pixel.js FONT, exported
## as assets/fonts/pixel5_glyphs.json): FLAT = flatBig, BIG = bigText (1 px bevel, drop shadow),
## SLAM = slamText (2 px bevel, deep colored shadow, optional slant). Sizes are in canvas grid
## pixels; `grid` is the stage pixels per grid pixel (3 at 1080p for the HUD grid).

enum Style { FLAT, BIG, SLAM }

const GLYPHS_PATH := "res://assets/fonts/pixel5_glyphs.json"
static var _glyphs: Dictionary

@export var text := "TEXT":
	set(v):
		text = v
		_refit()
## Font pixel size in grid pixels (the canvas `k`).
@export_range(1, 16) var k := 2:
	set(v):
		k = v
		_refit()
@export var grid := 3.0:
	set(v):
		grid = v
		_refit()
@export var style := Style.BIG:
	set(v):
		style = v
		_refit()
@export var base := Color("#f0e2c8"):
	set(v):
		base = v
		queue_redraw()
@export var hi := Color("#fff4dc"):
	set(v):
		hi = v
		queue_redraw()
@export var lo := Color("#c3a284"):
	set(v):
		lo = v
		queue_redraw()
@export var shadow := Color("#100d0d"):
	set(v):
		shadow = v
		queue_redraw()
## FLAT only: a 1 grid px drop shadow (the canvas stext).
@export var flat_shadow := false:
	set(v):
		flat_shadow = v
		_refit()
## SLAM: shadow depth in grid px, slant in grid px per font row.
@export var depth := 3:
	set(v):
		depth = v
		_refit()
@export var slant := 0.0:
	set(v):
		slant = v
		_refit()
@export_enum("Left", "Center", "Right") var align := 1:
	set(v):
		align = v
		queue_redraw()


## Tone shortcut: {base, hi, lo} (canvas tone sets).
func set_tone(t: Dictionary) -> void:
	base = t.base
	hi = t.hi
	lo = t.lo


static func glyphs() -> Dictionary:
	if _glyphs.is_empty():
		_glyphs = JSON.parse_string(FileAccess.get_file_as_string(GLYPHS_PATH))
	return _glyphs


## Upper case, accents the font has no glyph for dropped ("Élodie" → "ELODIE").
static func plain(s: String) -> String:
	return s.to_upper().replace("É", "E")


## Width of `s` in font pixels (canvas textW).
static func text_w(s: String) -> int:
	var g := glyphs()
	var w := 0
	for ch in plain(s):
		w += (2 if ch == " " else (g[ch][0].length() if g.has(ch) else 3)) + 1
	return maxi(0, w - 1)


func _extra() -> Vector2:
	match style:
		Style.BIG:
			return Vector2(1, 2)
		Style.SLAM:
			return Vector2(depth + 4.0 * absf(slant), depth + 1)
	return Vector2(0, 1 if flat_shadow else 0)


func _refit() -> void:
	var e := _extra()
	custom_minimum_size = Vector2(text_w(text) * k + e.x, 5 * k + e.y) * grid
	update_minimum_size()
	queue_redraw()


func _draw() -> void:
	var g := glyphs()
	var s := plain(text)
	var e := _extra()
	var w_px := (text_w(s) * k + e.x) * grid
	var ox := 0.0
	if align == 1:
		ox = floorf((size.x - w_px) / 2.0 / grid) * grid
	elif align == 2:
		ox = size.x - w_px
	ox += (2.0 * absf(slant)) * grid if style == Style.SLAM else 0.0
	var cells: Array = []
	var x := 0
	for ch in s:
		if ch == " ":
			x += 3 * k
			continue
		if not g.has(ch):
			x += 4 * k
			continue
		var rows: Array = g[ch]
		for j in 5:
			var row: String = rows[j]
			for i in row.length():
				if row[i] == "#":
					var sx := roundf((2 - j) * slant) if style == Style.SLAM else 0.0
					cells.append([x + i * k + sx, j * k, j, i, rows])
		x += (rows[0].length() + 1) * k
	var sz := Vector2(k, k) * grid
	var at := func(px: float, py: float) -> Vector2: return Vector2(ox + px * grid, py * grid)
	match style:
		Style.FLAT:
			if flat_shadow:
				for c in cells:
					draw_rect(Rect2(at.call(c[0], c[1] + 1), sz), shadow)
			for c in cells:
				draw_rect(Rect2(at.call(c[0], c[1]), sz), base)
		Style.BIG, Style.SLAM:
			var slam := style == Style.SLAM
			if slam:
				for dd in range(depth, 0, -1):
					for c in cells:
						draw_rect(Rect2(at.call(c[0] + dd, c[1] + dd + 1), sz), shadow)
			else:
				for c in cells:
					draw_rect(Rect2(at.call(c[0] + 1, c[1] + 2), sz), shadow)
			for c in cells:
				draw_rect(Rect2(at.call(c[0], c[1]), sz), base)
			var line := 2 if slam else 1
			for c in cells:
				var j: int = c[2]
				var i: int = c[3]
				var rows: Array = c[4]
				if j == 0 or String(rows[j - 1]).length() <= i or String(rows[j - 1])[i] != "#":
					draw_rect(Rect2(at.call(c[0], c[1]), Vector2(k, line) * grid), hi)
				if j == 4 or String(rows[j + 1]).length() <= i or String(rows[j + 1])[i] != "#":
					draw_rect(Rect2(at.call(c[0], c[1] + k - line), Vector2(k, line) * grid), lo)
