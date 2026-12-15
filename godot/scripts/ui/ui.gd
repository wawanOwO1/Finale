class_name Ui
## Small builders for the HUD so every panel, chip and icon shares one look
## (the GDScript side of the old style.css). Static layout lives in the .tscn files.

const ICON_DIR := "res://assets/icons/%s.svg"
## Pixel-art icons (ART_DIRECTION §3): used instead of the flat SVG when one exists for the name.
const PIXEL_ICON_DIR := "res://assets/pixel/icons/%s.png"
## Pixel-art picture of one ingredient card: icon name "card:<id>" (falls back to its tag icon).
const CARD_ART_DIR := "res://assets/pixel/card_art/%s.png"
## Cuisine emblems: icon name "cuisine:<BREAKFAST|...|unknown>".
const CUISINE_DIR := "res://assets/pixel/cuisine/%s.png"

## Keyword / tooltip box width (detail text stays at least ~20 px at 1080p).
const TIP_W_EM := 22.2

## Pixel UI pieces from the approved canvas kit (art/canvas/export_ui.mjs), drawn at 3x so one grid pixel
## is 3 px on the 1920x1080 town Stage.
const PX_DIR := "res://assets/ui/px/%s.png"
const PX_SCALE := 3
## 9-patch margins of each piece family in grid pixels: [left, top, right, bottom] (shadow included).
const PX_MARGINS := {
	"frame": [5, 5, 6, 7], "frame_board": [8, 8, 9, 10], "chip": [3, 3, 4, 5], "button": [3, 3, 4, 5],
	"big_button": [4, 4, 5, 7], "paper": [4, 4, 5, 6], "poster": [3, 3, 5, 6], "tag": [2, 2, 3, 4],
	"pill": [3, 3, 3, 3], "tab": [3, 3, 4, 5], "banner": [26, 0, 27, 0], "day_page": [4, 31, 5, 6], "frame_tip": [3, 3, 4, 5], "stamp": [2, 2, 2, 3],
}

static var _icons := {}


## A pixel piece as a 9-patch (frame_wood, button_gold, banner_red, ...). The content margin is the
## piece's border plus pad_x / pad_y (stage px).
static func px_box(name: String, pad_x := 0.0, pad_y := 0.0) -> StyleBoxTexture:
	var key := name
	while not PX_MARGINS.has(key) and key.contains("_"):
		key = key.substr(0, key.rfind("_"))
	var m: Array = PX_MARGINS.get(key, [3, 3, 3, 3])
	var s := StyleBoxTexture.new()
	s.texture = load(PX_DIR % name)
	for i in 4:
		s.set_texture_margin(i as Side, m[i] * PX_SCALE)
		s.set_content_margin(i as Side, m[i] * PX_SCALE + (pad_x if i % 2 == 0 else pad_y))
	return s


## Pixel button: kind "tan" | "gold" (small sign buttons) or "big" (the gold call-to-action).
## Hover uses the lighter piece; pressed sinks the label one grid pixel.
static func px_button(b: Button, kind := "tan", font_size := 15, pad_x := 24.0, pad_y := 3.0) -> void:
	var base := "big_button" if kind == "big" else "button_" + kind
	var normal := px_box(base, pad_x, pad_y)
	var hover := px_box(base + "_hover", pad_x, pad_y)
	var pressed := px_box(base + "_hover", pad_x, pad_y)
	pressed.content_margin_top += PX_SCALE
	pressed.content_margin_bottom -= PX_SCALE
	var disabled := px_box(base, pad_x, pad_y)
	disabled.modulate_color = Color(0.55, 0.55, 0.55)
	for pair in [["normal", normal], ["hover", hover], ["pressed", pressed], ["disabled", disabled],
			["focus", StyleBoxEmpty.new()], ["hover_pressed", pressed]]:
		b.add_theme_stylebox_override(pair[0], pair[1])
	var ink := Pal.CREAM if kind == "big" else Color("#f0e2c8")
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, ink)
	b.add_theme_color_override("font_disabled_color", Color(ink, 0.5))
	b.add_theme_font_size_override("font_size", font_size)
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


## Flat rounded box with the cartoon "ink" border and a hard drop shadow below.
static func box(bg: Color, border := Pal.INK, border_em := 0.16, radius_em := 0.6, shadow_em := 0.22) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(roundi(Pal.em(border_em)))
	# Pixel look (ART_DIRECTION §1): corners stay nearly square whatever radius is asked for.
	s.set_corner_radius_all(mini(roundi(Pal.em(radius_em)), 4))
	if shadow_em > 0.0:
		s.shadow_color = Pal.INK
		s.shadow_size = 1
		s.shadow_offset = Vector2(0, Pal.em(shadow_em) - 1.0)
	s.anti_aliasing = false
	return s


static func pad(s: StyleBox, x_em: float, y_em: float) -> StyleBox:
	s.content_margin_left = Pal.em(x_em)
	s.content_margin_right = Pal.em(x_em)
	s.content_margin_top = Pal.em(y_em)
	s.content_margin_bottom = Pal.em(y_em)
	return s


static func icon_tex(name: String) -> Texture2D:
	if not _icons.has(name):
		var path := _pixel_path(name)
		if path == "":
			path = ICON_DIR % name
		_icons[name] = load(path) if ResourceLoader.exists(path) else null
	return _icons[name]


## Pixel PNG for an icon name, or "" (then the flat SVG is used).
static func _pixel_path(name: String) -> String:
	var path := PIXEL_ICON_DIR % name
	if name.begins_with("card:"):
		var id := name.substr(5)
		path = CARD_ART_DIR % id
		if not ResourceLoader.exists(path):
			var def := GameDB.card(id)
			path = PIXEL_ICON_DIR % (def.first_tag() if def and def.is_ingredient() else "technique")
	elif name.begins_with("cuisine:"):
		path = CUISINE_DIR % name.substr(8).to_lower()
	return path if ResourceLoader.exists(path) else ""


static func is_pixel_icon(name: String) -> bool:
	return _pixel_path(name) != ""


## A square icon, `size_em` wide. Pixel icons keep their own colors (only the alpha of `color`
## is used, and a dark color still darkens them into a silhouette); flat SVG icons are tinted.
static func icon(name: String, color: Color, size_em := 1.2) -> TextureRect:
	var t := TextureRect.new()
	t.texture = icon_tex(name)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2.ONE * Pal.em(size_em)
	t.self_modulate = color
	if is_pixel_icon(name):
		t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if color.get_luminance() > 0.3:
			t.self_modulate = Color(1, 1, 1, color.a)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return t


## Picture of an ingredient card (pixel art by card id), or its tag icon when none exists.
static func ingredient_icon(card_id: String, color: Color, size_em := 1.2) -> TextureRect:
	return icon("card:" + card_id, color, size_em)


## Icon with a hard ink drop shadow (CSS drop-shadow(0 Y 0 ink)), for big badges.
static func icon_shadowed(name: String, color: Color, size_em: float, shadow_em := 0.15) -> Control:
	var holder := Control.new()
	holder.custom_minimum_size = Vector2.ONE * Pal.em(size_em)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shadow := icon(name, Pal.INK, size_em)
	fill(shadow, Pal.em(shadow_em))
	var top := icon(name, color, size_em)
	top.name = "Icon"
	fill(top)
	holder.add_child(shadow)
	holder.add_child(top)
	return holder


## Stretch a control over its parent (anchors 0..1, zero offsets), optionally shifted down.
## Use this instead of set_anchors_and_offsets_preset() on nodes whose parent has no size yet.
static func fill(c: Control, down := 0.0) -> void:
	c.anchor_left = 0.0
	c.anchor_top = 0.0
	c.anchor_right = 1.0
	c.anchor_bottom = 1.0
	c.offset_left = 0.0
	c.offset_right = 0.0
	c.offset_top = down
	c.offset_bottom = down


static func label(text: String, size_em := 1.0, color := Pal.INK, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", roundi(Pal.em(size_em)))
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## White text with an ink outline (floaters, numbers on badges).
static func outlined(text: String, size_em: float, color := Color.WHITE, outline_em := 0.12) -> Label:
	var l := label(text, size_em, color, HORIZONTAL_ALIGNMENT_CENTER)
	l.add_theme_color_override("font_outline_color", Pal.INK)
	l.add_theme_constant_override("outline_size", roundi(Pal.em(outline_em)))
	pixel_shadow(l, Pal.INK, roundi(Pal.em(size_em)))
	return l


## The pixel font is a bitmap font, which draws no outline: text over art gets a hard drop shadow
## one font pixel down-right instead (the font draws at round(size / 5) x its 5 px glyphs).
static func pixel_shadow(l: Control, color: Color, font_size: int) -> void:
	var k := maxi(1, roundi(font_size / 5.0))
	l.add_theme_color_override("font_shadow_color", color)
	l.add_theme_constant_override("shadow_offset_x", k)
	l.add_theme_constant_override("shadow_offset_y", k)


static func rich(bbcode: String, size_em := 1.0, color := Pal.INK, centered := false) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_theme_font_size_override("normal_font_size", roundi(Pal.em(size_em)))
	r.add_theme_color_override("default_color", color)
	r.text = ("[center]%s[/center]" % bbcode) if centered else bbcode
	return r


static func hbox(sep_em := 0.3) -> HBoxContainer:
	var b := HBoxContainer.new()
	b.add_theme_constant_override("separation", roundi(Pal.em(sep_em)))
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.alignment = BoxContainer.ALIGNMENT_CENTER
	return b


static func vbox(sep_em := 0.3) -> VBoxContainer:
	var b := VBoxContainer.new()
	b.add_theme_constant_override("separation", roundi(Pal.em(sep_em)))
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.alignment = BoxContainer.ALIGNMENT_CENTER
	return b


static func panel(style: StyleBox, child: Control = null) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", style)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if child:
		p.add_child(child)
	return p


## Status badge: big status icon + stacks on a cream tag with a colored rim (purple debuff,
## green buff), readable from across the screen (art/focus_mockup step 9).
static func status_chip(id: String, stacks: int) -> PanelContainer:
	var row := hbox(0.15)
	var color := Pal.PURPLE if StatusDefs.is_debuff(id) else Pal.GREEN
	row.add_child(icon(id, color, 2.0))
	var n := label(str(stacks), 1.45)
	n.add_theme_color_override("font_outline_color", Pal.CREAM)
	n.add_theme_constant_override("outline_size", 2)
	row.add_child(n)
	var chip := panel(pad(box(Pal.CREAM, color.darkened(0.25), 0.2, 0.45, 0.15), 0.35, 0.1), row)
	chip.mouse_filter = Control.MOUSE_FILTER_STOP
	return chip


## Recipe requirement chip (Recipe Book): tag, or key ingredient by name on gold.
static func req_chip(req: String) -> PanelContainer:
	var row := hbox(0.2)
	var tag := req
	var text := req
	var bg := Pal.CREAM
	if req.begins_with("card:"):
		var def := GameDB.card(req.substr(5))
		tag = def.first_tag()
		text = def.name
		bg = Pal.GOLD
	row.add_child(icon(tag, Pal.tag_color(tag), 1.0))
	row.add_child(label(text, 0.8))
	return panel(pad(box(bg, Pal.INK, 0.13, 0.45, 0.0), 0.4, 0.1), row)


## Dark keyword tooltip box (title with icon in gold, text below).
static func tip_box(title: String, text: String, icon_name: String, width_em := TIP_W_EM) -> PanelContainer:
	# The canvas tooltip (duel_hud.html): a tan pixel frame, dark inside, 5 px font at x3 (size 15).
	var col := vbox(0.0)
	col.add_theme_constant_override("separation", 6)
	col.alignment = BoxContainer.ALIGNMENT_BEGIN
	var head := hbox(0.0)
	head.add_theme_constant_override("separation", 9)
	head.alignment = BoxContainer.ALIGNMENT_BEGIN
	head.add_child(icon(icon_name, Pal.GOLD, 1.3))
	var t := label(title.to_upper(), 1.0, Color("#f0c56a"))
	t.add_theme_font_size_override("font_size", 15)
	pixel_shadow(t, Color("#100d0d"), 15)
	head.add_child(t)
	col.add_child(head)
	var body := rich(Keywords.highlight(text, Pal.GOLD), 1.0, Color("#f0e2c8"))
	body.add_theme_font_size_override("normal_font_size", 15)
	body.add_theme_font_size_override("bold_font_size", 15)
	body.add_theme_constant_override("line_separation", 6)
	body.custom_minimum_size.x = Pal.em(width_em) - 48.0
	col.add_child(body)
	var p := panel(px_box("frame_tip", 15, 9), col)
	p.custom_minimum_size.x = Pal.em(width_em)
	return p


## Cartoon button: colored fill, ink border, hard shadow that "presses" in.
static func style_button(b: Button, bg: Color, fg: Color, font_em := 1.1, pad_x_em := 1.3, pad_y_em := 0.5) -> void:
	var normal := pad(box(bg), pad_x_em, pad_y_em)
	var hover := pad(box(bg.lightened(0.08)), pad_x_em, pad_y_em)
	var pressed := pad(box(bg.darkened(0.05), Pal.INK, 0.16, 0.6, 0.08), pad_x_em, pad_y_em)
	pressed.content_margin_top += Pal.em(0.14)
	var disabled := pad(box(Color(bg, 0.45), Color(Pal.INK, 0.45), 0.16, 0.6, 0.22), pad_x_em, pad_y_em)
	disabled.shadow_color = Color(Pal.INK, 0.45)
	for pair in [["normal", normal], ["hover", hover], ["pressed", pressed], ["disabled", disabled],
			["focus", StyleBoxEmpty.new()], ["hover_pressed", pressed]]:
		b.add_theme_stylebox_override(pair[0], pair[1])
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, fg)
	b.add_theme_color_override("font_disabled_color", Color(fg, 0.45))
	b.add_theme_font_size_override("font_size", roundi(Pal.em(font_em)))
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

