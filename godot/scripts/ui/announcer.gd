class_name Announcer
extends Control
## Match flow text, the approved canvas key frames (art/canvas/duel_start.html): 3 · 2 · 1 in a gold
## ring, FIGHT! on a red slash band, and the turn banners (YOUR TURN on teal, the rival's on red,
## modifier calls on gold). The end of the duel (YOU WINS! / LOSER) lives in DuelUI's Overlay.
## Everything sits on the 640x360 HUD grid (`g` stage px per grid px). Full-screen; blocks clicks.
##   await announcer.intro(2)      await announcer.turn_banner(…)

const DIR := "res://assets/ui/duel/%s.png"
const CREAM := {base = Color("#f0e2c8"), hi = Color("#fff4dc"), lo = Color("#c3a284")}
const GOLD_HI := Color("#f0c56a")
const GOLD_LO := Color("#a06e2b")
const TXT := Color("#f0e2c8")
const L1 := Color("#a8896f")
const RED_LO := Color("#76352f")
const DEEP := Color("#1d1817")

var g := 3.0
var _layer: Control
## The current dim layer (tests read it).
var _dim: Control
## The big word on screen ("3", "FIGHT!", "YOUR TURN"…), "" when hidden (tests read it).
var showing := ""


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	Ui.fill(self)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hide()


func intro(round_n: int) -> void:
	_open()
	var dim := _tex("dim_count", 0, 0)
	_dim = dim
	dim.modulate.a = 0.0
	create_tween().tween_property(dim, "modulate:a", 1.0, 0.3)
	var ring := _tex("count_ring_3", 320 - 64, 160 - 64)
	_text("ROUND %d" % round_n, 320, 76, 1, PixelText.Style.FLAT, {base = GOLD_HI}, true)
	_rect(286, 86, 68, 1, GOLD_LO)
	_text("DRAWING YOUR HAND...", 320, 240, 1, PixelText.Style.FLAT, {base = L1}, false, true)
	var digit: PixelText = null
	for n in [3, 2, 1]:
		ring.texture = load(DIR % ("count_ring_%d" % n))
		if digit:
			digit.queue_free()
		digit = _text(str(n), 318, 128, 12, PixelText.Style.SLAM, CREAM)
		showing = str(n)
		digit.depth = 4
		_sfx("turn", -6.0, 1.0 + (3 - n) * 0.12)
		await _pop(digit, 0.62)
	_clear()
	_dim = _tex("dim_fight", 0, 0)
	_tex("fight_band", 0, 126 - 18)
	_text("ROUND %d" % round_n, 320, 106, 1, PixelText.Style.FLAT, {base = GOLD_HI}, true)
	_box(208, 204, 224, 15, DEEP)
	_text("COOK, SERVE, BREAK THEIR CONFIDENCE", 320, 209, 1, PixelText.Style.FLAT, {base = TXT}, true)
	var fight := _text("FIGHT!", 318, 136, 10, PixelText.Style.SLAM, CREAM)
	showing = "FIGHT!"
	fight.shadow = RED_LO
	fight.slant = 2.0
	fight.position.x -= 4.0 * g
	fight.depth = 5
	_sfx("bell")
	await _pop(fight, 0.95)
	await _close()


## Turn hand-over banner (GRAND_DESIGN §1.2 P1 / E1): "YOUR TURN" on teal, the rival's on red, a
## modifier call on gold; `kicker` is the small line under it. ~1.1 s.
func turn_banner(text: String, color: Color, kicker := "", sfx := true) -> void:
	_open()
	var dim := ColorRect.new()
	dim.color = Color(Color("#161312"), 0.3)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Ui.fill(dim)
	_layer.add_child(dim)
	var mine := text.begins_with("YOUR")
	var band := "turn_band" if mine else ("turn_band_red" if color == Pal.RED else "turn_band_gold")
	var y := 111
	var b := _tex(band, 0, y)
	b.pivot_offset = Vector2(0, b.size.y / 2.0)
	b.scale.y = 0.0
	create_tween().tween_property(b, "scale:y", 1.0, 0.12)
	var word := _text(text, 320, y + 8, 5, PixelText.Style.SLAM, CREAM)
	showing = text
	word.shadow = Color("#22322f") if mine else (Color("#3a1f1c") if band == "turn_band_red" else Color("#4a3418"))
	if kicker != "":
		_text(kicker, 320, y + 44, 1, PixelText.Style.FLAT, {base = TXT}, true)
	if mine:
		_tex("turn_pointer", 320 - 6, 236)
	if sfx:
		_sfx("turn")
	await _pop(word, 0.55)
	await _close()


## The end of the duel is DuelUI's Overlay (YOU WINS! / LOSER over the result box); kept so old
## callers still await something sensible.
func result(_won: bool) -> void:
	await get_tree().process_frame


# ---------------------------------------------------------------- internals

func _open() -> void:
	g = maxf(1.0, get_parent_area_size().y / 360.0)
	if _layer:
		_layer.queue_free()
	_layer = Control.new()
	_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Ui.fill(_layer)
	add_child(_layer)
	show()
	modulate.a = 1.0


func _clear() -> void:
	for c in _layer.get_children():
		c.queue_free()


func _close() -> void:
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.25)
	await tw.finished
	hide()
	showing = ""


## A canvas export at grid (x, y), 1 texel = 1 grid px.
func _tex(name: String, x: float, y: float) -> TextureRect:
	var t := TextureRect.new()
	t.texture = load(DIR % name)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_SCALE
	t.position = Vector2(x, y) * g
	t.size = t.texture.get_size() * g
	_layer.add_child(t)
	return t


func _rect(x: float, y: float, w: float, h: float, c: Color) -> ColorRect:
	var r := ColorRect.new()
	r.color = c
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.position = Vector2(x, y) * g
	r.size = Vector2(w, h) * g
	_layer.add_child(r)
	return r


## Canvas S(x, y, w, h, c, 2): a box with stepped corners.
func _box(x: float, y: float, w: float, h: float, c: Color) -> void:
	_rect(x + 2, y, w - 4, 1, c)
	_rect(x + 1, y + 1, w - 2, 1, c)
	_rect(x, y + 2, w, h - 4, c)
	_rect(x + 1, y + h - 2, w - 2, 1, c)
	_rect(x + 2, y + h - 1, w - 4, 1, c)


## Canvas text centred on grid x `cx` (ctext / cbig / slamText rounding), top at `y`.
func _text(s: String, cx: float, y: float, k: int, style: PixelText.Style, tone: Dictionary, shadow := false,
		round_center := false) -> PixelText:
	var t := PixelText.new()
	t.style = style
	t.k = k
	t.grid = g
	t.text = s
	t.align = 0
	t.base = tone.base
	t.hi = tone.get("hi", tone.base)
	t.lo = tone.get("lo", tone.base)
	t.flat_shadow = shadow
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var w := PixelText.text_w(s) * k
	var x := roundf(cx - w / 2.0) if (style == PixelText.Style.FLAT and k == 1) else cx - floorf(w / 2.0)
	if style == PixelText.Style.SLAM:
		x -= 2.0 * absf(t.slant)
	t.position = Vector2(x, y) * g
	_layer.add_child(t)
	return t


## The big word pops in with squash & stretch and holds.
func _pop(node: Control, hold: float) -> void:
	await get_tree().process_frame
	node.pivot_offset = node.size / 2.0
	node.scale = Vector2(1.6, 0.5)
	var tw := create_tween()
	tw.tween_property(node, "scale", Vector2(0.92, 1.12), 0.12).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(node, "scale", Vector2.ONE, 0.1)
	tw.tween_interval(hold)
	await tw.finished


func _sfx(key: String, volume_db := 0.0, pitch := 1.0) -> void:
	var audio := get_node_or_null("/root/Audio")
	if audio:
		audio.sfx(key, volume_db, pitch)
