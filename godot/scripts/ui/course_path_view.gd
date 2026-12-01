class_name CoursePathView
extends Control
## The Course Path screen (LEVEL_DESIGN.md §2, GDD §7 "every choice is a card"): a progress strip
## of the district's steps and the encounter cards of the current one. The same screen shows the
## Practice Kitchen choices, the card reward, the stops that are not built yet and the end of a run.
## The node lives in duel_ui.tscn (CoursePath); Main fills it, `await choose(...)` returns the pick.

signal picked(index: int)

## Encounter card size, in em.
@export var card_size_em := Vector2(12.5, 16.5)
## Strip node size, in em.
@export var node_size_em := 2.6
## Size of a reward card (CardView is drawn at 1x = 141 x 198 px).
@export var reward_card_scale := 1.5

const KIND_STYLE := {
	duel = {kicker = "DUEL", icon = "pressure", color = Pal.RED},
	elite = {kicker = "ELITE", icon = "crown", color = Pal.PURPLE},
	boss = {kicker = "BOSS", icon = "crown", color = Pal.RED_DARK},
	shop = {kicker = "SHOP", icon = "tips", color = Pal.GOLD},
	event = {kicker = "EVENT", icon = "taunt", color = Pal.BLUE},
	practice = {kicker = "PRACTICE", icon = "composure", color = Pal.GREEN},
	book = {kicker = "RECIPE BOOK", icon = "book", color = Pal.BLUE},
	tool = {kicker = "KITCHEN TOOL", icon = "buff", color = Pal.GOLD},
	# Strip only: a step whose options are different kinds (shop / event / practice).
	stop = {kicker = "", icon = "arrow", color = Pal.GOLD},
}

var _open := false


func _ready() -> void:
	hide()
	Ui.style_button(%CourseSkip, Pal.HUD_PANEL, Pal.CREAM, 1.0, 1.6, 0.5)
	%CourseSkip.pressed.connect(pick.bind(-1))


## Show a step and wait for a pick. `cards`: [{kind, name, lines: PackedStringArray, enabled}],
## `kind` picks the kicker, icon and color (KIND_STYLE; "" = a plain button-like card); `icon` overrides
## the kind's icon. `skip` shows the Skip button (returns -1).
## `strip`: [{kind, state: "done" | "current" | "locked"}]. Returns the picked card's index.
func choose(kicker: String, title: String, cards: Array[Dictionary], strip: Array[Dictionary], info: String,
		skip := false) -> int:
	_begin(kicker, title, strip, info, skip)
	for i in cards.size():
		%CourseCards.add_child(_card(i, cards[i]))
	return await _wait_pick()


## The card reward (LEVEL_DESIGN.md §4): real cards to pick 1 of, or Skip (returns -1).
## `offers`: [{card: CardDef, ribbon: String}], ribbon = "From Tony's kitchen" or "".
func choose_card(kicker: String, title: String, offers: Array[Dictionary], strip: Array[Dictionary], info: String) -> int:
	_begin(kicker, title, strip, info, true)
	for i in offers.size():
		%CourseCards.add_child(_reward_card(i, offers[i]))
	return await _wait_pick()


func _begin(kicker: String, title: String, strip: Array[Dictionary], info: String, skip: bool) -> void:
	%CourseKicker.text = kicker
	%CourseTitle.text = title
	%CourseInfo.text = info
	%CourseSkip.visible = skip
	_fill_strip(strip)
	for c in %CourseCards.get_children():
		c.queue_free()


func _wait_pick() -> int:
	show()
	_open = true
	_pop_in()
	var i: int = await picked
	_open = false
	hide()
	return i


## Click a card from code (tests): same as the player clicking it.
func pick(i: int) -> void:
	if _open:
		picked.emit(i)


func is_open() -> bool:
	return _open


func _fill_strip(strip: Array[Dictionary]) -> void:
	for c in %CourseStrip.get_children():
		c.queue_free()
	for k in strip.size():
		if k > 0:
			var line := ColorRect.new()
			line.custom_minimum_size = Vector2(Pal.em(1.2), Pal.em(0.25))
			line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			line.color = Pal.GOLD if strip[k].state != "locked" else Pal.HUD_DASH
			line.mouse_filter = Control.MOUSE_FILTER_IGNORE
			%CourseStrip.add_child(line)
		%CourseStrip.add_child(_strip_node(strip[k]))


func _strip_node(s: Dictionary) -> Control:
	var style: Dictionary = KIND_STYLE.get(s.kind, KIND_STYLE.duel)
	var state: String = s.state
	var big: bool = state == "current" or s.kind == "boss"
	var size := Pal.em(node_size_em * (1.3 if big else 1.0))
	var bg: Color = Pal.HUD_EMPTY if state == "locked" else (Pal.CREAM if state == "current" else Pal.HUD_PANEL)
	var border: Color = Pal.GOLD if state == "current" else Pal.HUD_INK
	var p := Ui.panel(Ui.box(bg, border, 0.2, 0.3, 0.15))
	p.custom_minimum_size = Vector2.ONE * size
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var icon_name: String = "check" if state == "done" else style.icon
	var icon_color: Color = Pal.GREEN if state == "done" else (style.color if state == "current" else Pal.HUD_MUTED)
	var ic := Ui.icon(icon_name, icon_color, node_size_em * (0.8 if big else 0.6))
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	p.add_child(ic)
	return p


func _card(i: int, c: Dictionary) -> Button:
	var style: Dictionary = KIND_STYLE.get(c.get("kind", ""), {kicker = "", icon = "arrow", color = Pal.INK_SOFT})
	var enabled: bool = c.get("enabled", true)
	var b := Button.new()
	b.name = "Card%d" % i
	b.custom_minimum_size = card_size_em * Pal.em(1.0)
	Ui.style_button(b, Pal.CREAM, Pal.INK, 1.0, 0.8, 0.8)
	for st in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var sb := b.get_theme_stylebox(st).duplicate() as StyleBoxFlat
		sb.border_color = style.color
		b.add_theme_stylebox_override(st, sb)
	b.disabled = not enabled
	if not enabled:
		b.modulate = Color(1, 1, 1, 0.55)
	var col := Ui.vbox(0.4)
	Ui.fill(col)
	col.offset_left = Pal.em(0.8)
	col.offset_right = -Pal.em(0.8)
	col.offset_top = Pal.em(0.8)
	col.offset_bottom = -Pal.em(0.8)
	if style.kicker != "":
		col.add_child(Ui.label(style.kicker, 0.75, style.color, HORIZONTAL_ALIGNMENT_CENTER))
	var ic := Ui.icon(c.get("icon", style.icon), style.color, 3.0)
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(ic)
	var title := Ui.label(c.get("name", ""), 1.25, Pal.INK, HORIZONTAL_ALIGNMENT_CENTER)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(title)
	for line: String in c.get("lines", PackedStringArray()):
		var l := Ui.label(line, 0.8, Pal.INK_SOFT, HORIZONTAL_ALIGNMENT_CENTER)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(l)
	for n in col.find_children("*", "Control", true, false):
		(n as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(col)
	b.pressed.connect(pick.bind(i))
	return b


const CARD_VIEW := preload("res://scenes/ui/card_view.tscn")


## A real card (CardView) in a clickable frame; the kitchen slot gets a gold ribbon above it.
func _reward_card(i: int, offer: Dictionary) -> Button:
	var def: CardDef = offer.card
	var ribbon: String = offer.get("ribbon", "")
	var card_px := Vector2(141, 198) * reward_card_scale
	var b := Button.new()
	b.name = "Reward%d" % i
	Ui.style_button(b, Pal.HUD_PANEL, Pal.CREAM, 1.0, 0.6, 0.6)
	for st in ["normal", "hover", "pressed", "hover_pressed"]:
		var sb := b.get_theme_stylebox(st).duplicate() as StyleBoxFlat
		sb.border_color = Pal.GOLD if ribbon != "" or st.begins_with("hover") else Pal.HUD_INK
		b.add_theme_stylebox_override(st, sb)
	var ribbon_h := Pal.em(2.0)
	b.custom_minimum_size = card_px + Vector2(Pal.em(1.4), Pal.em(1.4) + ribbon_h)
	var col := Ui.vbox(0.4)
	Ui.fill(col)
	col.offset_left = Pal.em(0.7)
	col.offset_right = -Pal.em(0.7)
	col.offset_top = Pal.em(0.6)
	col.offset_bottom = -Pal.em(0.6)
	var tag := Ui.label(ribbon if ribbon != "" else ("Ingredient" if def.is_ingredient() else "Technique"),
			0.8, Pal.GOLD if ribbon != "" else Pal.HUD_MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	tag.custom_minimum_size.y = ribbon_h - Pal.em(0.4)
	col.add_child(tag)
	var holder := Control.new()
	holder.custom_minimum_size = card_px
	holder.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(holder)
	var v: CardView = CARD_VIEW.instantiate()
	holder.add_child(v)
	v.setup(CardInstance.new(-1 - i, def), true, false)
	v.pivot_offset = Vector2.ZERO
	v.set_base_scale(reward_card_scale)
	for n in col.find_children("*", "Control", true, false):
		(n as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(col)
	b.pressed.connect(pick.bind(i))
	return b


func _pop_in() -> void:
	var box: Control = %CourseBox
	box.pivot_offset = box.size / 2.0
	box.scale = Vector2.ONE * 0.92
	box.modulate.a = 0.0
	var tw := create_tween().set_parallel()
	tw.tween_property(box, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(box, "modulate:a", 1.0, 0.12)
