class_name AlmanacView
extends Control
## The Almanac window (GRAND_DESIGN §6), drawn like the approved canvas page (art/canvas/almanac.html):
## a leather book over the paused duel, bookmark tabs on top, the entry list on the left page, the
## selected entry on the right page; the Recipes tab adds the combination finder and chapter ribbons.
## Undiscovered entries are dark "?" tiles. Opening it pauses the game (this node runs while
## paused). DuelUI decides *when* it may open (never in the middle of the rival's turn).
##
## Lives in duel_ui.tscn (node "Almanac" on its own layer, so the hub can open it too): the book, tabs and page slots are scene nodes; the
## entries are built here on the 640x360 grid (G stage px per grid px).

signal closed

const G := 3.0
const TABS: PackedStringArray = ["Ingredients", "Techniques", "Recipes", "Rivals", "Keywords"]
## Rules words that are not in Keywords.BASE (GRAND_DESIGN §6.1).
const EXTRA_KEYWORDS := [
	{name = "Dish", icon = "check",
			text = "A recipe's steps side by side on the Counter, in its exact order. Each dish adds Base and Mult."},
	{name = "Link", icon = "serve",
			text = "The last card of one dish is also the first card of the next. +1 Mult."},
	{name = "Chain", icon = "hype",
			text = "Two dishes of the same kind next to each other, like two Breakfast dishes. Mult x1.5."},
	{name = "Overcook", icon = "burnt",
			text = "Every card on the Counter heats it. A full meter sets it On Fire: Serve before you end the turn."},
	{name = "Chef's Flow", icon = "crown",
			text = "Dishes you Serve fill the Flow meter. When it is full, pick 1 of 3 modifiers for the rest of the duel."},
]

# Canvas colors (lib/pixel.js K, almanac.html).
const INKP := Color("#2f2724")
const INKS := Color("#6e5848")
const PAGE := Color("#e4cba6")
const PAGE_DK := Color("#d2b48b")
const PAGE_LO := Color("#b89a74")
const TEXT := Color("#f0e2c8")
const PAPER := {base = Color("#f0e2c8"), hi = Color("#fff4dc"), lo = Color("#b89a74")}
const LOCKED := {base = Color("#4a3322"), hi = Color("#6e4e38"), lo = Color("#35241a")}
const GOLD := {base = Color("#d9a23e"), hi = Color("#f0c56a"), lo = Color("#a06e2b")}
const REDT := {base = Color("#a24c43"), hi = Color("#bf6359"), lo = Color("#76352f")}
const SAGE := {base = Color("#73875a"), hi = Color("#8ca06e"), lo = Color("#57693f")}
const TEALT := {base = Color("#4c716c"), hi = Color("#5f8a84"), lo = Color("#3a5652")}
const PLUMT := {base = Color("#76598a"), hi = Color("#8f72a3"), lo = Color("#5a4369")}
const BRASS := {base = Color("#e2ad5e"), hi = Color("#f3cf8c"), lo = Color("#a8743c")}
const GREY := {base = Color("#8b705b"), hi = Color("#a8896f"), lo = Color("#6e5848")}
const SPICE := {base = Color("#b5653c"), hi = Color("#cc7e52"), lo = Color("#8a4a2a")}
const DAIRY := {base = Color("#c9c0a8"), hi = Color("#e2dac4"), lo = Color("#a39a84")}
const PINK := {base = Color("#b0566e"), hi = Color("#cc7a8c"), lo = Color("#843d52")}
const TAGT := {PROTEIN = REDT, CARB = BRASS, VEGGIE = SAGE, FAT = GOLD, DAIRY = DAIRY, SPICE = SPICE, SAUCE = PLUMT, SWEET = PINK}
const BOOKT := {basics = SAGE, grill = REDT, comfort = BRASS, bakery = PINK}
## Card art shown for a recipe without a key ingredient: one card per tag.
const TAG_ART := {PROTEIN = "beef", CARB = "bread", VEGGIE = "tomato", FAT = "butter", DAIRY = "cheese",
		SPICE = "chili", SAUCE = "tomatoSauce", SWEET = "sugar"}
## Right page origin and width (grid px).
const DX := 334.0
const DW := 248.0

## Most tags/ingredients the combination finder takes at once.
@export_range(1, 5) var max_picks := 3

var almanac: Almanac
var tab := "Ingredients"
## Recipe Book chapter shown on the Recipes tab ("" = every book). The finder ignores it.
var chapter := "basics"
## Combination finder picks: tags ("FAT") or key ingredients ("card:beef").
var picks: PackedStringArray = []
## Selected entry: "card:<id>", "recipe:<id>", "rival:<id>", "keyword:<name>".
var selected := ""
var _was_paused := false
var _closing := false


func _ready() -> void:
	hide()
	process_mode = Node.PROCESS_MODE_ALWAYS
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	%AlmanacClose.pressed.connect(close)
	for b: TextureButton in %AlmanacTabs.get_children():
		b.pressed.connect(show_tab.bind(String(b.name)))


func open(a: Almanac) -> void:
	almanac = a
	_was_paused = get_tree().paused
	get_tree().paused = true
	_closing = false
	show_tab(tab)
	Pop.open(self)


func close() -> void:
	if not visible or _closing:
		return
	_closing = true
	get_tree().paused = _was_paused
	await Pop.close(self).finished
	closed.emit()


func _input(event: InputEvent) -> void:
	if not visible or _closing:
		return
	var key := event as InputEventKey
	if key and key.pressed and not key.echo and key.keycode in [KEY_TAB, KEY_ESCAPE]:
		get_viewport().set_input_as_handled()
		close()


# ================================================================ tabs

func show_tab(name: String) -> void:
	tab = name
	if not selected.begins_with(_kind(name) + ":"):
		selected = ""
	# Bookmark tabs: the open one is page colored, sits higher and joins the page; a red dot = NEW.
	var i := 0
	for b: TextureButton in %AlmanacTabs.get_children():
		var on := String(b.name) == tab
		b.texture_normal = load("res://assets/ui/duel/alm_tab_%s.png" % ("on" if on else "off"))
		b.position = Vector2(56 + i * 86, 24 if on else 28) * G
		var l: Label = b.get_node("Label")
		l.add_theme_color_override("font_color", INKP if on else Color("#c3a284"))
		b.get_node("New").visible = not on and _tab_has_new(String(b.name))
		i += 1
	%AlmanacFinder.visible = tab == "Recipes"
	%AlmanacChapters.visible = tab == "Recipes"
	_rebuild()


func _rebuild() -> void:
	for c in %AlmanacList.get_children():
		%AlmanacList.remove_child(c)
		c.queue_free()
	for c in %DetailBox.get_children():
		%DetailBox.remove_child(c)
		c.queue_free()
	var entries := _entries(tab)
	if selected == "" and not entries.is_empty():
		selected = entries[0]
	%PageTitle.text = tab.to_upper()
	var top := 126.0 if tab == "Recipes" else 84.0
	var scroll: ScrollContainer = %AlmanacScroll
	scroll.position = Vector2(56, top) * G
	scroll.size = Vector2(256, 340 - top) * G
	var found := 0
	for key in entries:
		if _known(key):
			found += 1
	%AlmanacProgress.text = ("%d/%d MET" if tab == "Rivals" else "%d/%d FOUND") % [found, entries.size()]
	match tab:
		"Recipes":
			%AlmanacProgress.text = ""
			_fill_chapters()
			_fill_finder()
			_fill_recipes()
		"Keywords":
			%AlmanacProgress.text = "%d WORDS" % entries.size()
			_fill_keywords()
		_:
			var cols := 4 if tab == "Ingredients" else 3
			var tw := 58.0 if cols == 4 else 78.0
			var th := 106.0 if tab == "Rivals" else 57.0
			var sx := 62.0 if cols == 4 else 83.0
			var sy := 112.0 if tab == "Rivals" else th + 4.0
			for n in entries.size():
				var t := _tile(entries[n], tw, th)
				t.position = Vector2(4 + (n % cols) * sx, 4 + (n / cols) * sy) * G
				%AlmanacList.add_child(t)
			var bottom := 4 + ceili(entries.size() / float(cols)) * sy
			if tab == "Rivals":
				_label(%AlmanacList, "Grunts are not listed: they roll a new face every day.", 4, bottom + 4, INKS, 244)
				bottom += 24
			%AlmanacList.custom_minimum_size.y = bottom * G
	_fill_detail()
	# The NEW badges show this once; next time these entries are known.
	for key in entries:
		var parts := key.split(":", true, 1)
		almanac.mark_seen(parts[0], parts[1])


## Entry keys of a tab, in display order.
func _entries(name: String) -> PackedStringArray:
	var out: PackedStringArray = []
	match name:
		"Ingredients", "Techniques":
			var want := CardDef.Type.INGREDIENT if name == "Ingredients" else CardDef.Type.TECHNIQUE
			var list: Array = GameDB.all("cards").filter(func(c: CardDef) -> bool: return c.type == want)
			list.sort_custom(func(a: CardDef, b: CardDef) -> bool: return a.name < b.name)
			for c: CardDef in list:
				out.append("card:" + c.id)
		"Recipes":
			for r in _all_recipes():
				out.append("recipe:" + r.id)
		"Rivals":
			var list: Array = GameDB.all("enemies")
			list.sort_custom(func(a: EnemyDef, b: EnemyDef) -> bool: return a.confidence < b.confidence)
			for e: EnemyDef in list:
				out.append("rival:" + e.id)
		"Keywords":
			for k in _keywords():
				out.append("keyword:" + k.name)
	return out


func _kind(tab_name: String) -> String:
	match tab_name:
		"Recipes":
			return "recipe"
		"Rivals":
			return "rival"
		"Keywords":
			return "keyword"
	return "card"


func _tab_has_new(name: String) -> bool:
	if almanac == null or name == "Keywords":
		return false
	for key in _entries(name):
		var parts := key.split(":", true, 1)
		if almanac.is_new(parts[0], parts[1]):
			return true
	return false


## Every recipe in Recipe Book order (then any recipe outside the books).
func _all_recipes() -> Array[RecipeDef]:
	var out := GameDB.book_recipes(GameDB.ALL_BOOKS)
	for r: RecipeDef in GameDB.all("recipes"):
		if not out.has(r):
			out.append(r)
	return out


func _keywords() -> Array:
	var out: Array = Keywords.all().values()
	out.append_array(EXTRA_KEYWORDS)
	return out


func _known(key: String) -> bool:
	var parts := key.split(":", true, 1)
	match parts[0]:
		"card":
			return almanac.knows_card(parts[1])
		"recipe":
			return almanac.knows_recipe(parts[1])
		"rival":
			return almanac.knows_rival(parts[1])
	return true


func _select(key: String) -> void:
	selected = key
	_rebuild()


func _keyword(name: String) -> Dictionary:
	for k in _keywords():
		if k.name == name:
			return k
	return {name = name, icon = "tips", text = ""}


# ================================================================ drawing helpers

## A Label in the pixel font with its glyph top at grid (x, y) (canvas text()); `w` > 0 gives it a
## width for wrapping (align 0) or centring / right alignment (1 / 2).
func _label(parent: Node, text: String, x: float, y: float, color: Color, w := 0.0, align := 0) -> Label:
	var l := Label.new()
	l.text = text.to_upper()
	l.add_theme_font_size_override("font_size", 15)
	l.add_theme_color_override("font_color", color)
	l.add_theme_constant_override("line_spacing", 12)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.position = Vector2(x, y - 1) * G
	if w > 0.0:
		# Width first, size after add_child: a Label sized before it is in the tree keeps its one-line width.
		l.custom_minimum_size.x = w * G
		l.horizontal_alignment = align as HorizontalAlignment
		if align == 0:
			l.autowrap_mode = TextServer.AUTOWRAP_WORD
	parent.add_child(l)
	if w > 0.0:
		l.size.x = w * G
	return l


## flatBig(): pixel caps k grid px per font px; with `w` it is centred in that width (cflatBig).
func _big(parent: Node, text: String, x: float, y: float, k: int, color: Color, w := 0.0) -> PixelText:
	var t := PixelText.new()
	t.style = PixelText.Style.FLAT
	t.k = k
	t.text = text.to_upper()
	t.base = color
	t.align = 1 if w > 0.0 else 0
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.position = Vector2(x, y) * G
	parent.add_child(t)
	if w > 0.0:
		t.size.x = w * G
	return t


## A plain Control at grid (x, y, w, h) whose shapes are drawn by `fn(c)` (PxDraw calls).
func _shape(parent: Node, x: float, y: float, w: float, h: float, fn: Callable) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.position = Vector2(x, y) * G
	c.size = Vector2(w, h) * G
	c.draw.connect(fn.bind(c))
	parent.add_child(c)
	return c


## A card's art window (cards/art/<id>.png, 54x40) at k x, cropped to `clip` grid px.
func _art(parent: Node, id: String, x: float, y: float, k: int, clip := Vector2.ZERO) -> void:
	var path := "res://assets/ui/cards/art/%s.png" % id
	if not ResourceLoader.exists(path):
		return
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.clip_contents = true
	holder.position = Vector2(x, y) * G
	holder.size = (clip if clip != Vector2.ZERO else Vector2(54, 40) * k) * G
	var t := TextureRect.new()
	t.texture = load(path)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.size = Vector2(54, 40) * k * G
	holder.add_child(t)
	parent.add_child(holder)


func _pill(parent: Node, x: float, y: float, text: String, t: Dictionary, ink: Color) -> float:
	var tw := PixelText.text_w(text.to_upper())
	_shape(parent, x, y, tw + 8, 12, func(c: Control) -> void: PxDraw.pill(c, 0, 0, tw, t))
	_label(parent, text, x + 4, y + 3, ink)
	return tw + 8


## rule(): an optional small label, then a thin line to the end of the width.
func _rule(parent: Node, x: float, y: float, w: float, label := "") -> void:
	if label != "":
		_label(parent, label, x, y, INKS)
		var lw := PixelText.text_w(label.to_upper()) + 4
		x += lw
		w -= lw
	var rr := ColorRect.new()
	rr.color = PAGE_LO
	rr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rr.position = Vector2(x, y + 2) * G
	rr.size = Vector2(w, 1) * G
	parent.add_child(rr)


func _tag_tone(tag: String) -> Dictionary:
	return TAGT.get(tag, PxDraw.tone(Pal.tag_color(tag)))


func _card_art_id(req: String) -> String:
	if req.begins_with("card:"):
		return req.substr(5)
	return TAG_ART.get(req, "tomato")


## The art of a recipe: its key ingredient, else its first step's tag.
func _recipe_art(r: RecipeDef) -> String:
	for req in r.requires:
		if req.begins_with("card:"):
			return req.substr(5)
	return _card_art_id(r.requires[0]) if not r.requires.is_empty() else "tomato"


func _chibi(parent: Node, id: String, feet: Vector2, dark := false) -> void:
	var look := ChefLook.named(id)
	if look.is_empty():
		return
	var pic := ChefPortrait.new()
	pic.whole = true
	pic.pixel_size = 6
	pic.show_look(look, "full")
	pic.size = Vector2(ChibiArt.SIZE) * 6
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# drawChibi(cx, fy, L, 2): 2 grid px per chibi px = 6 stage px.
	pic.position = feet * G - Vector2(ChibiArt.FEET) * 6
	if dark:
		pic.modulate = Color(0.2, 0.14, 0.1)
	parent.add_child(pic)


# ================================================================ tiles

## entryTile(): paper tile (or the dark locked one), gold rim when selected, card art or a chibi.
func _tile(key: String, w: float, h: float) -> Button:
	var parts := key.split(":", true, 1)
	var known := _known(key)
	var on := key == selected
	var b := Button.new()
	b.name = parts[1].validate_node_name()
	b.set_meta("key", key)
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.size = Vector2(w, h) * G
	b.custom_minimum_size = b.size
	var t: Dictionary = PAPER if known else LOCKED
	_shape(b, 0, 0, w + 1, h + 2, func(c: Control) -> void:
		PxDraw.s(c, 1, 2, w, h, Color("#a88a66"), 2)
		PxDraw.s(c, 0, 0, w, h, GOLD.lo if on else t.lo, 2)
		PxDraw.s(c, 0, 0, w, h - 1, GOLD.base if on else t.lo, 2)
		PxDraw.s(c, 2, 2, w - 4, h - 4, t.base, 1))
	var title := "???"
	if parts[0] == "card":
		title = GameDB.card(parts[1]).name
	elif parts[0] == "rival":
		title = GameDB.enemy(parts[1]).name
	if parts[0] == "rival":
		var win := Control.new()
		win.clip_contents = true
		win.mouse_filter = Control.MOUSE_FILTER_IGNORE
		win.position = Vector2(3, 3) * G
		win.size = Vector2(w - 6, h - 16) * G
		var bg := ColorRect.new()
		bg.color = Color("#3a2a22") if known else LOCKED.lo
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bg.size = win.size
		win.add_child(bg)
		# drawChibi(x + 39, y + 88, L, 2), inside the window that starts at (3, 3).
		_chibi(win, parts[1], Vector2(36, 85), not known)
		b.add_child(win)
	elif known:
		_art(b, parts[1], 4, 4, 1, Vector2(w - 8, h - 18))
	else:
		_big(b, "?", 0, floorf((h - 26) / 2.0), 3, LOCKED.hi, w)
	_label(b, title if known else "???", 0, h - 11, INKP if known else Color("#8a6a52"), w, 1)
	if known and almanac.is_new(parts[0], parts[1]):
		_pill(b, 3, 3, "NEW", REDT, TEXT)
	b.pressed.connect(_select.bind(key))
	return b


# ================================================================ recipes + finder (§6.3)

func _fill_finder() -> void:
	for c in %FinderChips.get_children():
		%FinderChips.remove_child(c)
		c.queue_free()
	var options: PackedStringArray = CardDef.TAGS.duplicate()
	# Key ingredients (recipe slots by name) you have discovered.
	for r in _all_recipes():
		for slot in r.requires:
			if slot.begins_with("card:") and not options.has(slot) and almanac.knows_card(slot.substr(5)):
				options.append(slot)
	var fx := 60.0
	var fy := 86.0
	for opt in options:
		var label := GameDB.card(opt.substr(5)).name.to_upper() if opt.begins_with("card:") else opt
		var w := PixelText.text_w(label) + 8
		if fx + w > 268:
			fx = 60.0
			fy += 14.0
		%FinderChips.add_child(_finder_chip(opt, label, fx, fy))
		fx += w + 4
	var clear := Button.new()
	clear.name = "Clear"
	clear.flat = true
	clear.focus_mode = Control.FOCUS_NONE
	clear.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	clear.disabled = picks.is_empty()
	var cw := PixelText.text_w("CLEAR") + 8
	clear.position = Vector2(304 - cw, fy) * G
	clear.size = Vector2(cw, 12) * G
	_pill(clear, 0, 0, "CLEAR", PAPER, INKP)
	clear.pressed.connect(func() -> void:
		picks = []
		_rebuild())
	%FinderChips.add_child(clear)
	%FinderHint.position.y = (fy + 16) * G
	%FinderHint.text = ("PICK UP TO %d TAGS OR INGREDIENTS TO FIND RECIPES." % max_picks) if picks.is_empty() \
			else "GREEN STEPS ARE YOUR PICKS, ORANGE ARE NEEDED."


func _finder_chip(opt: String, label: String, x: float, y: float) -> Button:
	var on := picks.has(opt)
	var tag := GameDB.card(opt.substr(5)).first_tag() if opt.begins_with("card:") else opt
	var b := Button.new()
	b.name = opt.replace(":", "_").validate_node_name()
	b.set_meta("pick", opt)
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var w := PixelText.text_w(label) + 8
	b.position = Vector2(x, y) * G
	b.size = Vector2(w, 12) * G
	if on:
		_shape(b, -1, -1, w + 2, 13, func(c: Control) -> void: PxDraw.s(c, 0, 0, w + 2, 13, SAGE.lo, 2))
	_pill(b, 0, 0, label, _tag_tone(tag) if on else {base = PAGE_DK, hi = PAGE, lo = PAGE_LO}, TEXT if on else INKS)
	b.disabled = not on and picks.size() >= max_picks
	b.pressed.connect(_toggle_pick.bind(opt))
	return b


func _toggle_pick(opt: String) -> void:
	if picks.has(opt):
		picks.remove_at(picks.find(opt))
	elif picks.size() < max_picks:
		picks.append(opt)
	_rebuild()


## Chapter ribbons out of the book's right edge (All + one per Recipe Book), color + icon; the open
## chapter sticks out further.
func _fill_chapters() -> void:
	for c in %AlmanacChapters.get_children():
		%AlmanacChapters.remove_child(c)
		c.queue_free()
	var ids: PackedStringArray = [""]
	ids.append_array(GameDB.ALL_BOOKS)
	for i in ids.size():
		var id := ids[i]
		var b := TextureButton.new()
		b.name = ("Chapter_" + (id if id != "" else "all")).validate_node_name()
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var on := picks.is_empty() and id == chapter
		b.texture_normal = load("res://assets/ui/duel/alm_ribbon_%s%s.png" % [id if id != "" else "all", "_on" if on else ""])
		b.ignore_texture_size = true
		b.stretch_mode = TextureButton.STRETCH_SCALE
		b.position = Vector2(598, 70 + i * 30) * G
		b.size = Vector2(43, 24) * G
		if not picks.is_empty():
			b.modulate = Color(0.75, 0.72, 0.7)
		var bk := GameDB.book(id) if id != "" else null
		b.tooltip_text = bk.name if bk else "All recipes"
		b.pressed.connect(_set_chapter.bind(id))
		%AlmanacChapters.add_child(b)


func _set_chapter(id: String) -> void:
	chapter = id
	picks = []
	selected = ""
	_rebuild()


func _fill_recipes() -> void:
	var shown: Array[RecipeDef] = []
	var covered := {}
	if picks.is_empty():
		for r in _all_recipes():
			if chapter == "" or r.book == chapter:
				shown.append(r)
		var book := GameDB.book(chapter) if chapter != "" else null
		%PageTitle.text = book.name.to_upper() if book else "ALL RECIPES"
	else:
		var pool: Array[RecipeDef] = []
		for r in _all_recipes():
			if almanac.knows_recipe(r.id):
				pool.append(r)
		for h in Almanac.find(pool, picks):
			shown.append(h.recipe)
			covered[h.recipe.id] = h.covered
		%PageTitle.text = "RECIPES WITH YOUR PICKS"
	if shown.is_empty():
		_label(%AlmanacList, "No recipe you know uses all of these.", 4, 8, INKS, 244)
	elif not shown.any(func(r: RecipeDef) -> bool: return "recipe:" + r.id == selected):
		selected = "recipe:" + shown[0].id
	for n in shown.size():
		var r := shown[n]
		var cov: Array[bool] = []
		if covered.has(r.id):
			cov.assign(covered[r.id])
		var row := _recipe_row(r, cov)
		row.position = Vector2(4, 4 + n * 68) * G
		%AlmanacList.add_child(row)
	%AlmanacList.custom_minimum_size.y = (8 + shown.size() * 68) * G


## One recipe entry (almanac.html recipes()): the dish plate in its chapter color, the dark name
## ribbon, the step tiles in order (left = bottom of the stack) and what it does.
## `covered` (finder): which steps your picks fill (green ring); the rest are still needed (orange).
func _recipe_row(r: RecipeDef, covered: Array[bool]) -> Button:
	var key := "recipe:" + r.id
	var known := almanac.knows_recipe(r.id)
	var on := key == selected
	var bt: Dictionary = BOOKT.get(r.book, GREY)
	var b := Button.new()
	b.name = r.id.validate_node_name()
	b.set_meta("key", key)
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.size = Vector2(245, 64) * G
	b.custom_minimum_size = b.size
	_shape(b, 0, 0, 245, 64, func(c: Control) -> void:
		PxDraw.s(c, 1, 2, 244, 62, Color("#a88a66"), 2)
		PxDraw.s(c, 0, 0, 244, 62, GOLD.lo if on else PAGE_LO, 2)
		PxDraw.s(c, 0, 0, 244, 61, GOLD.base if on else PAGE_LO, 2)
		PxDraw.s(c, 2, 2, 240, 57, PAGE_DK if known else LOCKED.base, 1)
		PxDraw.s(c, 6, 8, 46, 46, bt.lo if known else LOCKED.lo, 2)
		PxDraw.s(c, 8, 10, 42, 42, TEXT if known else LOCKED.lo, 1)
		PxDraw.s(c, 58, 6, 178, 12, INKP, 1))
	if known:
		_art(b, _recipe_art(r), 8, 10, 1, Vector2(42, 42))
	else:
		_big(b, "?", 8, 20, 3, LOCKED.hi, 42)
	_label(b, r.name if known else "???", 63, 9, TEXT)
	if known and almanac.is_new("recipe", r.id):
		_pill(b, 232 - PixelText.text_w("NEW") - 8, 7, "NEW", REDT, TEXT)
	for j in r.requires.size():
		var ring := Color.TRANSPARENT
		if not covered.is_empty():
			ring = SAGE.base if covered[j] else BRASS.base
		var st := _step_tile(b, 58 + j * 47, 21, r.requires[j], known, ring)
		if not covered.is_empty():
			st.set_meta("covered", covered[j])
	_label(b, _stats_line(r) if known else _source_text(r), 58, 50, INKS)
	b.pressed.connect(_select.bind(key))
	return b


## stepTile(): 44x24 in the tag's tone (gold for a key ingredient), icon over the name, optional ring.
func _step_tile(parent: Node, x: float, y: float, req: String, known := true, ring := Color.TRANSPARENT) -> Control:
	var key := req.begins_with("card:")
	var tag := GameDB.card(req.substr(5)).first_tag() if key else req
	var t: Dictionary = GOLD if key else _tag_tone(tag)
	if not known:
		t = LOCKED
	var c := _shape(parent, x - 1, y - 1, 46, 26, func(cc: Control) -> void:
		if ring.a > 0.0:
			PxDraw.s(cc, 0, 0, 46, 26, ring, 2)
		PxDraw.s(cc, 1, 1, 44, 24, t.lo, 1)
		PxDraw.s(cc, 1, 1, 44, 23, t.base, 1)
		PxDraw.r(cc, 2, 1, 42, 1, t.hi))
	if known:
		var ic := Ui.icon(req if key else tag, Color.WHITE if Ui.is_pixel_icon(tag) else TEXT, 1.0)
		ic.size = Vector2(12, 12) * G
		ic.position = Vector2(17, 2) * G
		c.add_child(ic)
		var s := (GameDB.card(req.substr(5)).name if key else tag).to_upper()
		_label(c, s, 23 - floorf(PixelText.text_w(s) / 2.0), 17, INKP if key else TEXT)
	else:
		_label(c, "?", 21, 9, LOCKED.hi)
	return c


## "10 PRESSURE · 5 COMPOSURE · +25 HYPE"
func _stats_line(r: RecipeDef) -> String:
	var parts: PackedStringArray = []
	for e in r.effects:
		parts.append(_effect_words(e).to_upper())
	parts.append("+%d HYPE" % r.hype)
	return " · ".join(parts)


func _effect_words(e: EffectDef) -> String:
	match e.kind:
		EffectDef.Kind.PRESSURE:
			return "%d Pressure" % e.amount
		EffectDef.Kind.COMPOSURE:
			return "%d Composure" % e.amount
		EffectDef.Kind.HEAL:
			return "Heal %d" % e.amount
		EffectDef.Kind.DRAW:
			return "Draw %d" % e.amount
		EffectDef.Kind.HYPE:
			return "Hype +%d" % e.amount
		EffectDef.Kind.STATUS:
			return "%s %d" % [e.status.capitalize(), e.amount]
		EffectDef.Kind.CLEANSE:
			return "Cleanse"
	return ""


func _effect_tone(e: EffectDef) -> Dictionary:
	match e.kind:
		EffectDef.Kind.PRESSURE, EffectDef.Kind.COMPOSURE, EffectDef.Kind.DRAW:
			return TEALT
		EffectDef.Kind.HEAL:
			return REDT
		EffectDef.Kind.HYPE:
			return GOLD
		EffectDef.Kind.STATUS:
			return SPICE
	return GREY


## "Basics Cookbook", "Seen from Tony", or the hint for an undiscovered recipe.
func _source_text(r: RecipeDef) -> String:
	var book := GameDB.book(r.book) if r.book != "" else null
	var book_name := book.name if book else "a Recipe Book"
	var src := almanac.recipe_source(r.id)
	if src == "":
		return "Found in %s" % book_name
	if src == Almanac.MASTERED:
		return book_name
	var e := GameDB.enemy(src)
	return "Seen from %s" % (e.name if e else src)


# ================================================================ keywords

## Keyword chips in two columns per group (BASICS, then the cooking rules), the selected one gold.
func _fill_keywords() -> void:
	var y := 4.0
	var groups := [["BASICS", Keywords.all().values()], ["COOKING", EXTRA_KEYWORDS]]
	for gr in groups:
		var gname: String = gr[0]
		_label(%AlmanacList, gname, 4, y + 2, GOLD.lo)
		var gw := PixelText.text_w(gname) + 6
		var line := ColorRect.new()
		line.color = PAGE_LO
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.position = Vector2(4 + gw, y + 4) * G
		line.size = Vector2(244 - gw, 1) * G
		%AlmanacList.add_child(line)
		y += 12
		var rows: Array = gr[1]
		for i in rows.size():
			var k: Dictionary = rows[i]
			var key: String = "keyword:" + k.name
			var on: bool = key == selected
			var b := Button.new()
			b.name = String(k.name).validate_node_name()
			b.set_meta("key", key)
			b.flat = true
			b.focus_mode = Control.FOCUS_NONE
			b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			b.position = Vector2(4 + (i % 2) * 124, y + (i / 2) * 18) * G
			b.size = Vector2(122, 17) * G
			_shape(b, 0, 0, 122, 17, func(c: Control) -> void:
				if on:
					PxDraw.s(c, 0, 0, 122, 17, GOLD.lo, 2)
					PxDraw.s(c, 1, 1, 120, 15, GOLD.base, 2)
				else:
					PxDraw.s(c, 1, 1, 120, 15, PAGE_DK, 2))
			var ic := Ui.icon(k.icon, INKP, 1.0)
			ic.size = Vector2(11, 11) * G
			ic.position = Vector2(4, 3) * G
			b.add_child(ic)
			_label(b, k.name, 21, 6, INKP)
			b.pressed.connect(_select.bind(key))
			%AlmanacList.add_child(b)
		y += ceili(rows.size() / 2.0) * 18 + 8
	_label(%AlmanacList, "Hover a word on any card to see it here.", 4, y + 4, INKS)
	%AlmanacList.custom_minimum_size.y = (y + 20) * G


# ================================================================ detail (right page)

func _fill_detail() -> void:
	if selected == "":
		return
	var parts := selected.split(":", true, 1)
	if not _known(selected):
		_detail_locked(parts[0], parts[1])
		return
	match parts[0]:
		"card":
			_detail_card(GameDB.card(parts[1]))
		"recipe":
			_detail_recipe(GameDB.recipe(parts[1]))
		"rival":
			_detail_rival(GameDB.enemy(parts[1]))
		"keyword":
			_detail_keyword(_keyword(parts[1]))


## Name in k 3 caps at (x, y); a name wider than `w` goes on two lines. Returns the height used.
func _name_block(text: String, x: float, y: float, w: float, color: Color) -> float:
	var words := text.to_upper().split(" ")
	if PixelText.text_w(text) * 3 <= w or words.size() < 2:
		_big(%DetailBox, text, x, y, 3 if PixelText.text_w(text) * 3 <= w else 2, color)
		return 21.0
	var cut := ceili(words.size() / 2.0)
	_big(%DetailBox, " ".join(words.slice(0, cut)), x, y, 3, color)
	_big(%DetailBox, " ".join(words.slice(cut)), x, y + 21, 3, color)
	return 42.0


func _detail_locked(kind: String, id: String) -> void:
	var box: Control = %DetailBox
	var hint := ""
	match kind:
		"card":
			hint = "Not in your deck yet."
			for r in _all_recipes():
				if r.requires.has("card:" + id):
					var bk := GameDB.book(r.book)
					hint = "A key ingredient in %s." % (bk.name if bk else "a Recipe Book")
					break
		"recipe":
			hint = _source_text(GameDB.recipe(id)) + ". Master the book, or watch a rival serve it."
		"rival":
			hint = "Meet them in town."
	_shape(box, DX, 64, 112, 84, func(c: Control) -> void:
		PxDraw.s(c, 0, 0, 112, 84, LOCKED.lo, 2)
		PxDraw.s(c, 2, 2, 108, 80, LOCKED.base, 1))
	_big(box, "?", DX, 94, 3, LOCKED.hi, 112)
	_label(box, "Undiscovered", DX + 122, 68, INKS)
	_big(box, "???", DX + 122, 80, 3, INKP)
	_label(box, hint, DX, 160, INKP, DW)


func _detail_card(c: CardDef) -> void:
	var box: Control = %DetailBox
	var ing := c.is_ingredient()
	_shape(box, DX, 64, 112, 84, func(cc: Control) -> void: PxDraw.s(cc, 0, 0, 112, 84, INKP, 2))
	_art(box, c.id, DX + 2, 66, 2)
	_label(box, "Ingredient" if ing else "Technique", DX + 122, 68, SAGE.lo if ing else TEALT.lo)
	var nh := _name_block(c.name, DX + 122, 80, DW - 122, INKP)
	var py := 80 + nh + 3
	var pills := [["COST %d HEAT" % c.cost, BRASS, INKP]]
	if ing:
		for t in c.tags:
			pills.append([t, _tag_tone(t), TEXT])
		pills.append(["QUALITY %d" % c.quality, GOLD, INKP])
	else:
		for e in c.effects.slice(0, 1):
			pills.append([_effect_words(e), REDT, TEXT])
	if c.retain:
		pills.append(["RETAIN", TEALT, TEXT])
	if c.exhaust:
		pills.append(["EXHAUST", GREY, TEXT])
	for p in pills:
		if py > 140:
			break
		_pill(box, DX + 122, py, p[0], p[1], p[2])
		py += 15
	_label(box, c.text, DX, 160, INKP, DW)
	if ing:
		_rule(box, DX, 202, DW, "USED IN")
		var hidden := 0
		var n := 0
		for r in Almanac.uses_of(c, _all_recipes()):
			if not almanac.knows_recipe(r.id) or n >= 3:
				hidden += 1
				continue
			var y := 214 + n * 16
			var bt: Dictionary = BOOKT.get(r.book, GREY)
			_shape(box, DX, y, DW, 13, func(cc: Control) -> void:
				PxDraw.s(cc, 0, 0, DW, 13, PAGE_DK, 1)
				PxDraw.r(cc, 0, 0, 3, 13, bt.base))
			_label(box, r.name, DX + 8, y + 4, INKP)
			var bk := GameDB.book(r.book)
			_label(box, bk.name if bk else "", DX, y + 4, INKS, DW - 6, 2)
			n += 1
		if n == 0:
			_label(box, "No recipe you know needs it.", DX, 214, INKS)
		if hidden > 0:
			_label(box, "+ %d undiscovered" % hidden, DX, 266, INKS)
	else:
		_rule(box, DX, 202, DW, "HOW IT PLAYS")
		var rows := [["PLAY", "DRAG IT UP AND OUT OF THE HAND"], ["EFFECT", "AT ONCE, NOT ON THE COUNTER"],
				["AFTER", "LEAVES THE DECK FOR THIS DUEL" if c.exhaust else "GOES TO THE DISCARD PILE"]]
		for i in rows.size():
			var y := 214 + i * 16
			_shape(box, DX, y, DW, 13, func(cc: Control) -> void:
				PxDraw.s(cc, 0, 0, DW, 13, PAGE_DK, 1)
				PxDraw.r(cc, 0, 0, 3, 13, TEALT.base))
			_label(box, rows[i][0], DX + 8, y + 4, INKP)
			_label(box, rows[i][1], DX, y + 4, INKS, DW - 6, 2)


## Right page for a recipe: source + cuisine, the name between red diamonds, the dish art, the
## cooking order as a stack (step 1 at the bottom), the effect dots, the Quality rule.
func _detail_recipe(r: RecipeDef) -> void:
	var box: Control = %DetailBox
	var cx := DX + DW / 2.0
	var bt: Dictionary = BOOKT.get(r.book, GREY)
	_label(box, "%s · %s" % [_source_text(r), RecipeDef.cuisine_name(r.cuisine)], DX, 64, INKS, DW, 1)
	var k := 3 if PixelText.text_w(r.name) * 3 <= DW - 30 else 2
	_big(box, r.name, DX, 76 if k == 3 else 79, k, REDT.lo, DW)
	var tw := PixelText.text_w(r.name.to_upper()) * k
	for dx in [-ceilf(tw / 2.0) - 13, floorf(tw / 2.0) + 6]:
		_shape(box, cx + dx, 80, 7, 7, func(c: Control) -> void:
			for j in 7:
				PxDraw.r(c, absi(3 - j), j, 7 - 2 * absi(3 - j), 1, REDT.hi if j < 3 else REDT.base))
	_shape(box, cx - 56, 94, 112, 84, func(c: Control) -> void: PxDraw.s(c, 0, 0, 112, 84, bt.lo, 2))
	_art(box, _recipe_art(r), cx - 54, 96, 2)
	_rule(box, DX, 186, DW, "COOKING ORDER, STEP 1 FIRST")
	var n := r.requires.size()
	var dy := 19 if n <= 3 else floori(57.0 / n)
	for i in n:
		var step := n - 1 - i
		var req := r.requires[step]
		var key := req.begins_with("card:")
		var tag := GameDB.card(req.substr(5)).first_tag() if key else req
		var t: Dictionary = GOLD if key else _tag_tone(tag)
		var y := 197 + i * dy
		var inset := 3 - mini(n, 3) + i
		var sx := DX + 30 + inset * 6
		var sw := DW - 60 - inset * 12
		var h := dy - 2
		_shape(box, sx, y, sw, h, func(c: Control) -> void:
			PxDraw.s(c, 0, 0, sw, h, t.lo, 2)
			PxDraw.s(c, 0, 0, sw, h - 1, t.base, 2)
			PxDraw.r(c, 2, 0, sw - 4, 1, t.hi)
			PxDraw.ellipse(c, 10, h / 2.0, 5, 5, PAPER.lo)
			PxDraw.ellipse(c, 9.5, h / 2.0 - 0.5, 4.2, 4.2, PAPER.base))
		_label(box, str(step + 1), sx + 8, y + floorf(h / 2.0) - 2, INKP)
		_label(box, GameDB.card(req.substr(5)).name if key else "Any " + req, sx + 20, y + floorf(h / 2.0) - 2,
				INKP if key else TEXT)
	var rr := ColorRect.new()
	rr.color = PAGE_LO
	rr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rr.position = Vector2(DX + 22, 255) * G
	rr.size = Vector2(DW - 44, 3) * G
	box.add_child(rr)
	var stats := []
	for e in r.effects:
		stats.append([_effect_words(e), _effect_tone(e)])
	stats.append(["Hype +%d" % r.hype, GOLD])
	stats.append(["Mult +%d" % r.combo_mult(), SAGE])
	for i in mini(stats.size(), 6):
		var sx := DX + (i % 2) * 126
		var y := 264 + (i / 2) * 12
		var t: Dictionary = stats[i][1]
		_shape(box, sx, y, 10, 10, func(c: Control) -> void:
			PxDraw.ellipse(c, 5, 5, 4, 4, t.lo)
			PxDraw.ellipse(c, 4.5, 4.5, 3.2, 3.2, t.base))
		_label(box, stats[i][0], sx + 22, y + 3, INKP)
	_label(box, "Lay the steps side by side on the Counter in this exact order. Any other order is not the dish.",
			DX, 302, INKS, DW)


func _detail_rival(e: EnemyDef) -> void:
	var box: Control = %DetailBox
	_shape(box, DX, 64, 96, 108, func(c: Control) -> void: PxDraw.s(c, 0, 0, 96, 108, INKP, 2))
	var win := Control.new()
	win.clip_contents = true
	win.mouse_filter = Control.MOUSE_FILTER_IGNORE
	win.position = Vector2(DX + 2, 66) * G
	win.size = Vector2(92, 104) * G
	var bg := ColorRect.new()
	bg.color = Color("#3a2a22")
	bg.size = win.size
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	win.add_child(bg)
	_shape(win, 0, 0, 92, 104, func(c: Control) -> void: PxDraw.ellipse(c, 46, 94, 36, 6, PxDraw.SHADOW))
	_chibi(win, e.id, Vector2(46, 96))
	box.add_child(win)
	_label(box, e.title, DX + 104, 66, REDT.lo)
	_big(box, e.name, DX + 104, 78, 3, INKP)
	# The rival's name as text too (screen readers, tests): an invisible Label under the big caps.
	var plain := _label(box, "", DX + 104, 78, Color.TRANSPARENT)
	plain.text = e.name
	var py := 100.0
	var pills := [["CONFIDENCE %d" % e.confidence, REDT, TEXT]]
	if e.drafts():
		pills.append(["HEAT %d" % e.max_heat, BRASS, INKP])
		pills.append(["HAND %d" % e.hand_size, TEALT, TEXT])
	if e.boss:
		pills.append(["BOSS", GOLD, INKP])
	for p in pills:
		_pill(box, DX + 104, py, p[0], p[1], p[2])
		py += 15
	_label(box, "Beaten" if almanac.rival_finished(e.id) else "Not beaten yet", DX + 104, 160, SAGE.lo)
	_rule(box, DX, 182, DW, "KITCHEN")
	var weak := almanac.known_weaknesses(e.id)
	var weak_text := "???"
	if not weak.is_empty():
		weak_text = ", then ".join(Array(weak).map(func(cc: String) -> String: return RecipeDef.cuisine_name(cc)))
	elif e.weakness == RecipeDef.HOME:
		weak_text = "None"
	var home := RecipeDef.cuisine_name(e.specialty)
	_label(box, "Home: %s. Your %s dishes hit for less." % [home, home], DX, 194, INKP, DW)
	_label(box, "Weak to: %s" % weak_text, DX, 215, REDT.lo, DW)
	_rule(box, DX, 232, DW, "GIMMICK")
	var gimmick := (e.gimmick if e.gimmick != "" else "No tricks. Just cooking.") if almanac.rival_finished(e.id) \
			else "??? Finish a duel with %s to find out." % e.name
	_label(box, gimmick, DX, 244, INKP, DW)
	_rule(box, DX, 294, DW, "SEEN SERVING")
	var served := almanac.served_by(e.id)
	if served.is_empty():
		_label(box, "None seen yet.", DX, 308, INKS)
	for i in mini(served.size(), 2):
		var r := GameDB.recipe(served[i])
		if r == null:
			continue
		var sx := DX + i * 124
		_shape(box, sx, 306, 26, 22, func(c: Control) -> void:
			PxDraw.s(c, 0, 0, 26, 22, SAGE.lo, 1)
			PxDraw.s(c, 0, 0, 26, 21, TEXT, 1))
		_art(box, _recipe_art(r), sx + 2, 308, 1, Vector2(22, 17))
		_label(box, r.name, sx + 32, 314, INKP)


func _detail_keyword(k: Dictionary) -> void:
	var box: Control = %DetailBox
	var rule := EXTRA_KEYWORDS.any(func(x: Dictionary) -> bool: return x.name == k.name)
	_label(box, "Cooking rule" if rule else "Keyword", DX, 68, GOLD.lo)
	var ic := Ui.icon(k.icon, INKP, 1.0)
	ic.size = Vector2(13, 13) * G
	ic.position = Vector2(DX, 82) * G
	box.add_child(ic)
	var nh := _name_block(k.name, DX + 20, 80, DW - 20, INKP)
	_label(box, k.text, DX, 92 + nh, INKP, DW)
