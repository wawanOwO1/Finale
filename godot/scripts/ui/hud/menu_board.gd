class_name MenuBoard
extends Control
## Menu Board (GDD §4.5): order tickets hanging from the rail over the rival's tray, so the dishes you
## can cook are always in sight. Each ticket shows one recipe as ingredient pictures in cooking order:
## on the Counter = green tick, in hand = full color, missing = faded. A ticket you can finish this
## turn turns bright with a gold frame. duel_ui.gd calls refresh(); hovering a ticket emits `pointed`,
## which numbers its cards in the hand.

## The pointer moved onto a ticket (its RecipeMatch.progress entry) or off every ticket ({}).
signal pointed(entry: Dictionary)

## Tickets shown at most; with more recipes the closest to done win.
@export_range(1, 8) var max_tickets := 5
@export var ticket_size := Vector2(138, 150)
@export var gap := 6.0
@export var icon_px := 40.0
@export var font_size := 15
## Tint of the paper: ready to cook, one step short, further away.
@export var paper_ready := Color("#fff4dc")
@export var paper_close := Color("#d9c3a0")
@export var paper_far := Color("#8b7660")

const INK := Color("#2f2724")
const GOLD := Color("#f2b632")
const GREEN := Color("#5d8a3f")
const SHADOW := Color("#100d0d")

var entries: Array[Dictionary] = []
var _hits: Array[Control] = []
var _over := -1


func _ready() -> void:
	for i in max_tickets:
		var h := Control.new()
		h.name = "Ticket%d" % i
		h.mouse_filter = Control.MOUSE_FILTER_PASS
		h.hide()
		h.mouse_entered.connect(_point.bind(i))
		h.mouse_exited.connect(func() -> void: if _over == i: _point(-1))
		add_child(h)
		_hits.append(h)


## Ticket hover areas, for tooltips (duel_ui.gd) and tests.
func tickets() -> Array[Control]:
	return _hits.slice(0, entries.size())


## `heat` = what may still be spent on placing cards this turn (the Serve already kept back).
func refresh(known: Array[RecipeDef], stack: Array[CardInstance], hand: Array[CardInstance], heat: int) -> void:
	var all: Array[Dictionary] = []
	for i in known.size():
		var e := RecipeMatch.progress(known[i], stack, hand, heat)
		e.order = i
		all.append(e)
	if all.size() > max_tickets:
		all.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			if a.ready != b.ready:
				return a.ready
			if a.missing != b.missing:
				return a.missing < b.missing
			if a.done != b.done:
				return a.done > b.done
			if a.recipe.requires.size() != b.recipe.requires.size():
				return a.recipe.requires.size() > b.recipe.requires.size()
			return a.order < b.order)
		all.resize(max_tickets)
		# Recipe Book order on the rail, so tickets jump around as little as possible.
		all.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.order < b.order)
	entries = all
	for i in _hits.size():
		_hits[i].visible = i < entries.size()
		_hits[i].position = _origin(i)
		_hits[i].size = ticket_size
	queue_redraw()


func _point(i: int) -> void:
	_over = i
	queue_redraw()
	pointed.emit(entries[i] if i >= 0 and i < entries.size() else {})


## The row hangs from the right end of the rail (the rival's intent bubble is on the left).
func _origin(i: int) -> Vector2:
	var w := entries.size() * ticket_size.x + maxi(0, entries.size() - 1) * gap
	return Vector2(size.x - w + i * (ticket_size.x + gap), 0)


func _draw() -> void:
	var font := get_theme_default_font()
	for i in entries.size():
		_ticket(_origin(i), entries[i], font, i == _over)


func _ticket(at: Vector2, e: Dictionary, font: Font, over: bool) -> void:
	var r: RecipeDef = e.recipe
	var box := Rect2(at + Vector2(0, 6), ticket_size - Vector2(0, 6))
	var paper := paper_ready if e.ready else (paper_close if e.missing <= 1 else paper_far)
	draw_rect(Rect2(box.position + Vector2(3, 6), box.size), SHADOW)
	if e.ready or over:
		draw_rect(box.grow(3), GOLD if e.ready else paper_ready)
	draw_rect(box, paper)
	# The clip on the rail.
	draw_rect(Rect2(at + Vector2(ticket_size.x / 2.0 - 12, 0), Vector2(24, 12)), Color("#54433a"))
	draw_rect(Rect2(at + Vector2(ticket_size.x / 2.0 - 12, 0), Vector2(24, 3)), Color("#a8896f"))
	# Name: one line, or two when it does not fit.
	var lines := _wrap(r.name.to_upper(), font)
	var y := box.position.y + (34.0 if lines.size() == 1 else 25.0)
	for l in lines:
		draw_string(font, Vector2(box.position.x, y), l, HORIZONTAL_ALIGNMENT_CENTER, box.size.x, font_size, INK)
		y += font_size + 3.0
	# Steps in cooking order, 3 to a row.
	var n := r.requires.size()
	var per_row := 3
	var rows := ceili(n / float(per_row))
	var top := box.position.y + 46.0 + (94.0 - rows * (icon_px + 4.0)) / 2.0
	for k in n:
		var row := k / per_row
		var in_row := mini(per_row, n - row * per_row)
		var x := box.get_center().x + ((k % per_row) - (in_row - 1) / 2.0) * (icon_px + 4.0)
		_step(Vector2(x - icon_px / 2.0, top + row * (icon_px + 4.0)), r.requires[k], k, e)


func _step(at: Vector2, req: String, k: int, e: Dictionary) -> void:
	var box := Rect2(at, Vector2.ONE * icon_px)
	var done: bool = k < e.done
	var have: bool = done or e.uids[k] >= 0
	var any := not req.begins_with("card:")
	draw_rect(box, Color(INK, 0.22 if have else 0.1))
	if any:
		# A step any card of the tag fills: a tag-colored frame.
		draw_rect(box.grow(-1), Color(Pal.tag_color(req), 1.0 if have else 0.5), false, 3.0)
	# A step you can fill shows the very card that fills it.
	var tex := Ui.icon_tex("card:" + e.cards[k] if e.cards[k] != "" else req)
	if tex:
		var inner := box.grow(-5 if any else -2)
		draw_texture_rect(tex, inner, false, Color(1, 1, 1, 1.0 if have else 0.3))
	if done:
		var c := box.end - Vector2(9, 9)
		draw_rect(Rect2(c - Vector2(8, 8), Vector2(16, 16)), GREEN)
		draw_polyline(PackedVector2Array([c + Vector2(-5, 0), c + Vector2(-1, 4), c + Vector2(5, -4)]), paper_ready, 3.0)


func _wrap(name: String, font: Font) -> PackedStringArray:
	if font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= ticket_size.x - 6.0 or not " " in name:
		return PackedStringArray([name])
	var cut := name.rfind(" ")
	return PackedStringArray([name.left(cut), name.substr(cut + 1)])
