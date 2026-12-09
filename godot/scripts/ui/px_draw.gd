class_name PxDraw
## Canvas drawing primitives (art/canvas/lib/pixel.js, hud.js, fx.js) for Control._draw / draw
## callbacks: coordinates are canvas grid px, `g` stage px per grid px (3 at 1080p). Text goes in
## Labels (the pixel font at 15 px = 5 grid px), shapes come from here.

const SHADOW := Color("#100d0d")


## R(x, y, w, h, c)
static func r(ci: CanvasItem, x: float, y: float, w: float, h: float, c: Color, g := 3.0) -> void:
	ci.draw_rect(Rect2(Vector2(x, y) * g, Vector2(w, h) * g), c)


## S(x, y, w, h, c, cut): a box with stepped corners `cut` px deep.
static func s(ci: CanvasItem, x: float, y: float, w: float, h: float, c: Color, cut := 2, g := 3.0) -> void:
	for j in cut:
		var inset := cut - j
		r(ci, x + inset, y + j, w - 2 * inset, 1, c, g)
		r(ci, x + inset, y + h - 1 - j, w - 2 * inset, 1, c, g)
	r(ci, x, y + cut, w, h - 2 * cut, c, g)


## ellipse(cx, cy, rx, ry, c) filled, pixel-stepped like the canvas.
static func ellipse(ci: CanvasItem, cx: float, cy: float, rx: float, ry: float, c: Color, g := 3.0) -> void:
	for y in range(floori(cy - ry), ceili(cy + ry) + 1):
		var dy := (y + 0.5 - cy) / ry
		if absf(dy) > 1.0:
			continue
		var hw := rx * sqrt(1.0 - dy * dy)
		var x0 := roundi(cx - hw)
		var x1 := roundi(cx + hw)
		if x1 > x0:
			r(ci, x0, y, x1 - x0, 1, c, g)


## Tone dictionary {base, hi, lo} from one color (for tags and books without a canvas tone).
static func tone(c: Color) -> Dictionary:
	return {base = c, hi = c.lightened(0.18), lo = c.darkened(0.3)}


## pill(x, y, s, t): the 10 px tag box; returns its width (text_w + 8). The text is a Label.
static func pill(ci: CanvasItem, x: float, y: float, text_w: int, t: Dictionary, g := 3.0) -> int:
	var w := text_w + 8
	s(ci, x, y + 1, w, 11, t.lo, 1, g)
	s(ci, x, y, w, 10, t.base, 1, g)
	r(ci, x + 1, y, w - 2, 1, t.hi, g)
	return w
