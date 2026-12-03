@tool
class_name ChefRig2D
extends Control
## A chef drawn as flat 2D shapes (ART_DIRECTION §2.4): ink outline, one cel shade, one shine.
## Draws a ChefLook dictionary; the same rig for Apis, the named rivals and every grunt.
## Port of art/character_mockup/index.html. Character units ≈ pixels at scale 1, feet at y = 0.
## Put it in a ChefPortrait to get the pixel look.

const INK := Color("#1e1410")
const LW := 4.5
const SHADE := Color("#2a1020")
const TALL_HATS: PackedStringArray = ["toque", "bandana", "cap", "beanie", "hairnet", "sombrero", "cowboy", "paper", "beret"]
## "full" framing: the height (feet to hat) and width every chef is fitted against.
const FULL_HEIGHT := 365.0
const FULL_WIDTH := 250.0
## "bust" framing: the height (chest to hat) every chef is fitted against (Apis in his toque).
const BUST_HEIGHT := 240.0
const BODIES := {
	normal = {tw = 86.0, bw = 90.0, bulge = 4.0, th = 78.0, lh = 44.0, lw = 26.0, gap = 18.0, hr = 60.0, aw = 22.0},
	thin = {tw = 66.0, bw = 68.0, bulge = 0.0, th = 86.0, lh = 54.0, lw = 21.0, gap = 14.0, hr = 56.0, aw = 17.0},
	round = {tw = 100.0, bw = 126.0, bulge = 18.0, th = 84.0, lh = 36.0, lw = 30.0, gap = 24.0, hr = 60.0, aw = 24.0},
	buff = {tw = 150.0, bw = 102.0, bulge = 2.0, th = 92.0, lh = 46.0, lw = 32.0, gap = 22.0, hr = 55.0, aw = 32.0},
	short = {tw = 82.0, bw = 88.0, bulge = 6.0, th = 60.0, lh = 30.0, lw = 26.0, gap = 17.0, hr = 62.0, aw = 21.0},
	tall = {tw = 80.0, bw = 82.0, bulge = 0.0, th = 100.0, lh = 68.0, lw = 23.0, gap = 16.0, hr = 54.0, aw = 19.0},
	huge = {tw = 210.0, bw = 160.0, bulge = 12.0, th = 150.0, lh = 74.0, lw = 46.0, gap = 36.0, hr = 68.0, aw = 46.0},
}

## The look to draw (ChefLook.make / named / grunt). Empty = Apis.
@export var look: Dictionary = {}:
	set(v):
		look = v
		queue_redraw()
## "full" = head to feet; "bust" = head and shoulders, filling the rect.
@export_enum("full", "bust") var framing := "full":
	set(v):
		framing = v
		queue_redraw()
## Extra zoom on top of the fit.
@export_range(0.3, 3.0, 0.05) var zoom := 1.0:
	set(v):
		zoom = v
		queue_redraw()
## Mirror the chef (rivals face Apis). Combined with the look's own `flip`.
@export var mirror := false:
	set(v):
		mirror = v
		queue_redraw()

var s: Dictionary
var B: Dictionary
var top: float
var bot: float
var r: float
var hy: float


func _ready() -> void:
	clip_contents = true
	resized.connect(queue_redraw)


func _draw() -> void:
	s = look if not look.is_empty() else ChefLook.named("apis")
	B = BODIES.get(s.body, BODIES.normal)
	top = -B.lh - B.th
	bot = -B.lh
	r = B.hr
	hy = top - r * 0.74
	# fit: feet at the bottom ("full") or the head and chest filling the rect ("bust")
	var head_top := hy - r * 1.45 - (r * (float(s.hat.h) + 1.0) if s.hat.type == "toque" else (r * 0.6 if s.hat.type in ["sombrero", "cowboy"] else 0.0))
	var sc: float
	var origin: Vector2
	if framing == "bust":
		var h: float = (top + B.th * 0.45) - head_top
		# Same shared scale idea as "full": heads stay the same size side by side.
		sc = size.y / maxf(h, BUST_HEIGHT) * zoom
		origin = Vector2(size.x / 2, -head_top * sc + 4)
	else:
		# One shared scale for everyone (a normal chef in a toque fills the rect), so a short chef
		# stands shorter than Bruno; only taller chefs shrink to fit.
		sc = minf(size.y / maxf(18.0 - head_top, FULL_HEIGHT), size.x / FULL_WIDTH) * zoom
		origin = Vector2(size.x / 2, size.y - 10.0 * sc)
	var fx := -1.0 if bool(s.flip) != mirror else 1.0
	draw_set_transform(origin, 0.0, Vector2(sc * fx, sc))
	_chef()
	draw_set_transform(Vector2.ZERO)


func _chef() -> void:
	_shape(_ell(Vector2(0, 2), B.bw * 0.8 + 10, 13), Color(0.16, 0.06, 0.03, 0.32))
	if s.aura != "":
		_aura(Color(s.aura))
	if _has("flames"):
		_flames()
	_hair_back()
	_legs()
	_torso()
	_apron()
	_body_extras()
	_neck()
	_arms()
	if _has("pads"):
		_pads()
	_head()
	if _has("steam"):
		_steam()


# ================================================================ helpers

func _has(x: String) -> bool:
	return (s.extras as Array).has(x)


static func dark(c: Variant, t := 0.28) -> Color:
	return (Color(c) if c is String else c as Color).lerp(SHADE, t)


static func light(c: Variant, t := 0.3) -> Color:
	return (Color(c) if c is String else c as Color).lerp(Color.WHITE, t)


func _ell(c: Vector2, rx: float, ry: float, rot := 0.0, n := 36) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in n:
		var a := TAU * i / n
		out.append(c + Vector2(cos(a) * absf(rx), sin(a) * absf(ry)).rotated(rot))
	return out


func _rr(x: float, y: float, w: float, h: float, rad: float) -> PackedVector2Array:
	rad = minf(rad, minf(w, h) / 2)
	var out := PackedVector2Array()
	for corner in [[x + w - rad, y + rad, -PI / 2], [x + w - rad, y + h - rad, 0.0], [x + rad, y + h - rad, PI / 2], [x + rad, y + rad, PI]]:
		for i in 7:
			var a: float = corner[2] + PI / 2 * i / 6
			out.append(Vector2(corner[0] + cos(a) * rad, corner[1] + sin(a) * rad))
	return out


func _poly(pts: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in pts:
		out.append(Vector2(p[0], p[1]))
	return out


## Path builder: move, line, quadratic (sampled).
class P:
	var pts := PackedVector2Array()
	func m(x: float, y: float) -> P:
		pts.append(Vector2(x, y))
		return self
	func l(x: float, y: float) -> P:
		pts.append(Vector2(x, y))
		return self
	func q(cx: float, cy: float, x: float, y: float, n := 10) -> P:
		var p0 := pts[pts.size() - 1]
		for i in range(1, n + 1):
			var t := float(i) / n
			pts.append(p0.lerp(Vector2(cx, cy), t).lerp(Vector2(cx, cy).lerp(Vector2(x, y), t), t))
		return self


func _bbox(poly: PackedVector2Array) -> Rect2:
	var rect := Rect2(poly[0], Vector2.ZERO)
	for p in poly:
		rect = rect.expand(p)
	return rect


## A filled shape with one cel shade (lower right), a shine (upper left) and an ink outline.
func _part(poly: PackedVector2Array, color: Variant, shade := true, lw := LW, shine := true, outline := true) -> void:
	var c: Color = Color(color) if color is String else color
	if poly.size() < 3:
		return
	_fill(poly, c)
	if shade:
		var b := _bbox(poly)
		var lit := _ell(b.position + b.size * Vector2(0.4, 0.4), b.size.x * 0.64, b.size.y * 0.78)
		for piece in Geometry2D.clip_polygons(poly, lit):
			if not Geometry2D.is_polygon_clockwise(piece) == Geometry2D.is_polygon_clockwise(poly):
				continue
			_fill(piece, dark(c))
		if shine:
			var sh := _ell(b.position + b.size * Vector2(0.28, 0.2), maxf(2, b.size.x * 0.14), maxf(2, b.size.y * 0.09), -0.5)
			for piece in Geometry2D.intersect_polygons(poly, sh):
				_fill(piece, Color(1, 1, 1, 0.25))
	if outline:
		_outline(poly, lw)


func _fill(poly: PackedVector2Array, c: Color) -> void:
	if poly.size() < 3:
		return
	if Geometry2D.triangulate_polygon(poly).is_empty():
		# self-touching shapes: fall back to the convex hull rather than drawing nothing
		poly = Geometry2D.convex_hull(poly)
	draw_colored_polygon(poly, c)


func _shape(poly: PackedVector2Array, c: Color) -> void:
	_fill(poly, c)


func _outline(poly: PackedVector2Array, lw := LW, c := INK) -> void:
	var closed := poly.duplicate()
	closed.append(poly[0])
	if closed.size() > 2:
		closed.append(poly[1])
	draw_polyline(closed, c, lw, true)


func _line(pts: Array, lw := LW, c := INK) -> void:
	var p := PackedVector2Array()
	for v in pts:
		p.append(v if v is Vector2 else Vector2(v[0], v[1]))
	draw_polyline(p, c, lw, true)
	for v in [p[0], p[p.size() - 1]]:
		draw_circle(v, lw / 2, c)


## Shapes merged into one outlined blob (puffy hats, clouds, afros).
func _union(polys: Array) -> PackedVector2Array:
	var acc: PackedVector2Array = polys[0]
	for i in range(1, polys.size()):
		var merged := Geometry2D.merge_polygons(acc, polys[i])
		# the outer outline has the biggest bounds; holes sit inside it
		var best := acc
		var best_area := -1.0
		for m in merged:
			var a := _bbox(m).get_area()
			if a > best_area:
				best = m
				best_area = a
		acc = best
	return acc


func _clip_into(poly: PackedVector2Array, region: PackedVector2Array, c: Color) -> void:
	for piece in Geometry2D.intersect_polygons(poly, region):
		_fill(piece, c)


func _limb(a: Vector2, b: Vector2, w: float, c: Color) -> void:
	draw_line(a, b, INK, w + LW * 2, true)
	draw_circle(a, w / 2 + LW, INK)
	draw_circle(b, w / 2 + LW, INK)
	draw_line(a, b, c, w, true)
	draw_circle(a, w / 2, c)
	draw_circle(b, w / 2, c)
	draw_line(a + Vector2(w * 0.22, 2), b + Vector2(w * 0.22, 0), dark(c, 0.22), w * 0.34, true)


func _dots(center: Vector2, w: float, h: float, step: float, rad: float, c: Color, inside := PackedVector2Array()) -> void:
	var y := center.y - h / 2
	var row := 0
	while y <= center.y + h / 2:
		var x := center.x - w / 2 + (step / 2 if row % 2 else 0.0)
		while x <= center.x + w / 2:
			if inside.is_empty() or Geometry2D.is_point_in_polygon(Vector2(x, y), inside):
				draw_circle(Vector2(x, y), rad, c)
			x += step
		y += step
		row += 1


func _stripe_lines(lines: Array, region: PackedVector2Array, w: float, c: Color) -> void:
	for l in lines:
		for seg in Geometry2D.intersect_polyline_with_polygon(PackedVector2Array(l), region):
			draw_polyline(seg, c, w, true)


# ================================================================ effects

func _aura(c: Color) -> void:
	var cy := (top + hy) / 2
	var big := r * 3.1
	for i in 10:
		var t := float(i) / 10
		draw_circle(Vector2(0, cy), big * (1.0 - t * 0.9), Color(c, 0.05 + t * 0.03))


func _flames() -> void:
	for i in range(-3, 4):
		var x: float = i * B.bw * 0.32
		var h := (70.0 + (posmod(i * 37, 3) + 3) * 14.0) * (1.0 - absi(i) * 0.12)
		for f in [[26.0, 1.0, "#d8342c"], [18.0, 0.72, "#e07b28"], [10.0, 0.42, "#f2b632"]]:
			var sx: float = f[0]
			var hh: float = h * f[1]
			var p := P.new().m(x - sx, 0).q(x - sx, -hh * 0.6, x + sx * 0.2, -hh).q(x + sx * 0.4, -hh * 0.45, x + sx, 0)
			_fill(p.pts, Color(f[2]))


func _steam() -> void:
	for side in [-1.0, 1.0]:
		var x: float = side * r * 1.15
		var y := hy - r * 0.85
		var blob := _union([_ell(Vector2(x, y), 16, 13), _ell(Vector2(x + side * 16, y - 14), 13, 11), _ell(Vector2(x + side * 4, y - 26), 10, 9)])
		_part(blob, Color("#fbf3e2"), false)


# ================================================================ body

func _legs() -> void:
	for side in [-1.0, 1.0]:
		var lx: float = side * B.gap
		_part(_rr(lx - B.lw / 2, bot - 8, B.lw, B.lh + 2, 9), s.pants)
		_part(_ell(Vector2(lx + side * 5, -7), B.lw * 0.74 + 3, 11), s.shoes)


func _torso_poly() -> PackedVector2Array:
	var tw: float = B.tw
	var bw: float = B.bw
	var mid := (top + bot) / 2 + 12
	return P.new().m(-tw / 2, top + 18).q(-tw / 2, top, -tw / 2 + 20, top).l(tw / 2 - 20, top) \
			.q(tw / 2, top, tw / 2, top + 18).q(bw / 2 + B.bulge, mid, bw / 2, bot + 4).l(-bw / 2, bot + 4) \
			.q(-bw / 2 - B.bulge, mid, -tw / 2, top + 18).pts


func _torso() -> void:
	var t: Dictionary = s.top
	var body := _torso_poly()
	var c := Color(t.color)
	_fill(body, c)
	var W: float = maxf(B.tw, B.bw) + B.bulge * 2
	match t.type:
		"tank":
			_clip_into(_ell(Vector2(0, top - 4), B.tw * 0.26, 22), body, Color(s.skin))
			for side in [-1.0, 1.0]:
				_clip_into(_ell(Vector2(side * B.tw * 0.5, top + 10), B.tw * 0.16, 30), body, Color(s.skin))
		"stripe":
			var y := top + 22
			while y < bot + 6:
				_clip_into(_rr(-W, y, W * 2, 7, 0), body, Color("#3a5f96"))
				y += 16
		"flannel":
			var d := Color(dark(c, 0.6), 0.35)
			var x := -W
			while x < W:
				_clip_into(_rr(x, top, 7, bot - top + 10, 0), body, d)
				_clip_into(_rr(x + 12, top, 2, bot - top + 10, 0), body, Color(1, 1, 1, 0.25))
				x += 22
			var y := top + 6
			while y < bot + 10:
				_clip_into(_rr(-W, y, W * 2, 7, 0), body, d)
				y += 22
		"vest":
			var v: Color = Color(t.get("vest", "")) if t.get("vest", "") != "" else dark(c, 0.45)
			for side in [-1.0, 1.0]:
				var panel := _poly([[side * 4, top + 30], [side * W / 2, top - 4], [side * W / 2, bot + 6], [side * 8, bot + 6]])
				for piece in Geometry2D.intersect_polygons(panel, body):
					_fill(piece, v)
					_outline(piece, 3)
				draw_circle(Vector2(side * 14, top + 50), 3.5, Color("#f2b632"))
				draw_circle(Vector2(side * 14, top + 50 + (bot - top) * 0.3), 3.5, Color("#f2b632"))
		"wrap":
			var band := _poly([[-B.tw * 0.32, top - 2], [B.tw * 0.22, bot + 6], [B.tw * 0.36, bot + 6], [-B.tw * 0.18, top - 2]])
			_clip_into(band, body, Color(t.trim) if t.trim != "" else INK)
		"tee":
			_part(_rr(-B.tw * 0.36, top + 22, 22, 20, 3), dark(c, 0.12), false, 3)
	# cel shade over the pattern, then the shine
	var b := _bbox(body)
	var lit := _ell(b.position + b.size * Vector2(0.4, 0.4), b.size.x * 0.64, b.size.y * 0.82)
	for piece in Geometry2D.clip_polygons(body, lit):
		if Geometry2D.is_polygon_clockwise(piece) == Geometry2D.is_polygon_clockwise(body):
			_fill(piece, Color(SHADE, 0.28))
	_clip_into(_ell(b.position + b.size * Vector2(0.27, 0.2), b.size.x * 0.13, b.size.y * 0.08, -0.5), body, Color(1, 1, 1, 0.22))
	if t.type == "coat":
		_coat_details(body)
	_outline(body)


func _coat_details(body: PackedVector2Array) -> void:
	var t: Dictionary = s.top
	var fx: float = B.tw * 0.1
	_line([[fx, top + 4], [fx + 2, bot + 2]], 3, dark(t.color, 0.45))
	if t.trim != "":
		_line([[fx + 5, top + 6], [fx + 7, bot]], 4, Color(t.trim))
	var n := maxi(2, roundi((bot - top) / 26))
	for i in n:
		var by := top + 22 + i * ((bot - top - 30) / maxf(1, n - 1))
		for bx in [-B.tw * 0.14 + 2, B.tw * 0.3]:
			draw_circle(Vector2(bx, by), 4.5 + 1, INK)
			draw_circle(Vector2(bx, by), 4.5, Color(t.trim) if t.trim != "" else Color("#d9c39a"))
	if t.trim != "":
		_clip_into(_rr(-200, bot - 4, 400, 9, 0), body, Color(t.trim))


func _apron() -> void:
	var a: Dictionary = s.apron
	if a.type == "none":
		return
	var bib_w: float = B.tw * 0.52
	var skirt_w: float = maxf(B.bw, B.tw * 0.8) + B.bulge + 6
	var low: float = bot + B.lh * 0.62
	var poly: PackedVector2Array
	var c := Color(a.color)
	if a.type == "waist":
		poly = P.new().m(-skirt_w / 2 + 4, bot - 16).l(skirt_w / 2 - 4, bot - 16).l(skirt_w / 2 + 2, low) \
				.q(0, low + 8, -skirt_w / 2 - 2, low).pts
	else:
		var bt := top + 16
		poly = P.new().m(-bib_w / 2, bt).l(bib_w / 2, bt).l(bib_w / 2 + 4, bot - 22).l(skirt_w / 2, bot - 14) \
				.l(skirt_w / 2 + 4, low).q(0, low + 8, -skirt_w / 2 - 4, low).l(-skirt_w / 2, bot - 14).l(-bib_w / 2 - 4, bot - 22).pts
		for side in [-1.0, 1.0]:
			_line([[side * (bib_w / 2 - 4), bt + 2], [side * B.tw * 0.18, top - 6]], 7)
			_line([[side * (bib_w / 2 - 4), bt + 2], [side * B.tw * 0.18, top - 6]], 3.5, c)
	_part(poly, c, true, LW, true, false)
	match a.type:
		"serape":
			var cols := ["#d8342c", "#f2b632", "#4d9a4a", "#3f7fae", "#e0508a", "#fbf3e2"]
			var y := top + 10
			var i := 0
			while y < low + 10:
				_clip_into(_rr(-300, y, 600, 8, 0), poly, Color(cols[i % cols.size()]))
				y += 13
				i += 1
			_clip_into(_rr(skirt_w * 0.08, top, 400, 400, 0), poly, Color(SHADE, 0.25))
		"leather":
			_dashed(_scaled(poly, Vector2(0.9, 0.97), Vector2(0, 2)), 2, Color("#c9a06a"))
			for st in [[-0.35, 0.2], [0.35, 0.2], [-0.4, 0.75], [0.4, 0.75], [0.0, 0.9]]:
				draw_circle(Vector2(st[0] * skirt_w, top + st[1] * (low - top)), 4, Color("#9aa0a8"))
		"denim":
			_dashed(_scaled(poly, Vector2(0.92, 0.98), Vector2.ZERO), 2, Color("#f2b632"))
	_outline(poly)
	if a.type != "waist":
		var py := bot - 4
		_part(_rr(-22, py, 44, 26, 5), dark(c, 0.12), false, 3)
		if _has("pens"):
			_line([[-12, py + 2], [-14, py - 22]], 5)
			_line([[-12, py + 2], [-14, py - 22]], 2.5, Color("#c9ccd2"))
			_line([[2, py + 2], [3, py - 16]], 5)
			_line([[2, py + 2], [3, py - 16]], 2.5, Color("#d8342c"))
	else:
		_line([[-skirt_w / 2, bot - 16], [skirt_w / 2, bot - 16]], 6, dark(c, 0.35))


func _scaled(poly: PackedVector2Array, k: Vector2, off: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in poly:
		out.append(p * k + off)
	return out


func _dashed(poly: PackedVector2Array, w: float, c: Color) -> void:
	for i in poly.size():
		draw_dashed_line(poly[i], poly[(i + 1) % poly.size()], c, w, 5.0)


func _body_extras() -> void:
	if _has("belt"):
		var w: float = maxf(B.bw, B.tw * 0.8) + B.bulge * 1.6 + 8
		_part(_rr(-w / 2, bot - 12, w, 13, 4), "#3b2414", false)
		_part(_rr(-9, bot - 14, 18, 17, 3), "#f2b632", false, 3)
		for kx in [-w * 0.32, -w * 0.2, w * 0.28]:
			_part(_rr(kx - 4, bot - 30, 8, 22, 3), "#5a3722", false, 3)
			_part(_poly([[kx - 3, bot + 1], [kx + 3, bot + 1], [kx, bot + 22]]), "#c9ccd2", false, 2.5)
	if _has("medal"):
		var mx: float = -B.tw * 0.2
		var my := top + 40
		_part(_poly([[mx - 9, my - 26], [mx - 2, my - 26], [mx + 4, my], [mx - 4, my]]), "#3f7fae", false, 2.5)
		_part(_poly([[mx + 9, my - 26], [mx + 2, my - 26], [mx - 4, my], [mx + 4, my]]), "#d8342c", false, 2.5)
		_part(_ell(Vector2(mx, my + 6), 11, 11), "#f2b632", true, 3)
	if _has("towel"):
		var tx: float = -B.tw / 2 + 8
		var p := P.new().m(tx - 16, top - 8).q(tx + 4, top - 18, tx + 18, top - 4).l(tx + 12, top + 62).l(tx - 20, top + 56).pts
		_part(p, "#fbf3e2", true, LW, true, false)
		_clip_into(_rr(tx - 30, top + 36, 60, 6, 0), p, Color("#3f7fae"))
		_clip_into(_rr(tx - 30, top + 46, 60, 3, 0), p, Color("#3f7fae"))
		_outline(p)


func _pads() -> void:
	for side in [-1.0, 1.0]:
		var px: float = side * (B.tw / 2 - B.aw * 0.25)
		var py := top + 10
		_part(_ell(Vector2(px, py), B.aw * 0.95, B.aw * 0.62, side * 0.3), s.get("pad_color", "#c98a3d"))
		for dx in [-0.45, 0.0, 0.45]:
			draw_circle(Vector2(px + dx * B.aw, py - 2), 3, Color("#fbf3e2"))


func _neck() -> void:
	var n: Dictionary = s.neck
	if s.top.type == "coat":
		_part(_rr(-r * 0.46, top - 12, r * 0.92, 20, 7), light(s.top.color, 0.25))
	var c := Color(n.color)
	match n.type:
		"kerchief":
			_part(_poly([[-r * 0.52, top - 8], [r * 0.52, top - 8], [r * 0.08, top + 32], [-r * 0.04, top + 32]]), c)
			_part(_ell(Vector2(0, top - 4), 11, 9), dark(c, 0.15), false, 3)
		"bowtie":
			_part(_poly([[0, top - 2], [-24, top - 14], [-24, top + 12]]), c)
			_part(_poly([[0, top - 2], [24, top - 14], [24, top + 12]]), c)
			_part(_ell(Vector2(0, top - 1), 7, 7), dark(c, 0.2), false, 3)
		"scarf":
			_part(_rr(-r * 0.55, top - 14, r * 1.1, 22, 10), c)
			var tail := _poly([[r * 0.12, top + 2], [r * 0.38, top + 2], [r * 0.46, top + 52], [r * 0.2, top + 56]])
			_part(tail, c)
			if n.get("color2", "") != "":
				_clip_into(_rr(r * 0.1, top + 22, r * 0.4, 7, 0), tail, Color(n.color2))
		"chain":
			draw_arc(Vector2(0, top + 4), r * 0.42, 0.15, PI - 0.15, 20, INK, 7, true)
			draw_arc(Vector2(0, top + 4), r * 0.42, 0.15, PI - 0.15, 20, Color("#f2b632"), 4, true)
			_part(_ell(Vector2(0, top + 32), 9, 9), "#f2b632", true, 3)


func _arms() -> void:
	var sleeve := Color(s.skin) if s.top.type == "tank" else Color(s.top.color)
	var short: bool = s.top.type in ["tee", "stripe"]
	for side in [-1.0, 1.0]:
		var sp := Vector2(side * (B.tw / 2 - B.aw * 0.35), top + 16)
		var hp := Vector2(side * (maxf(B.bw, B.tw * 0.85) / 2 + B.bulge * 0.6 + B.aw * 0.25), bot - 6)
		var tool: String = s.tool if side == 1.0 else "none"
		if side == 1.0 and s.raise:
			hp = Vector2(B.tw / 2 + 26, top - r * 0.7)
		elif tool != "none":
			hp += Vector2(10, -14)
		if short:
			_limb(sp, hp, B.aw, Color(s.skin))
			_limb(sp, sp.lerp(hp, 0.42), B.aw + 4, sleeve)
		else:
			_limb(sp, hp, B.aw, sleeve)
		if not short and s.top.type != "tank":
			_limb(sp.lerp(hp, 0.8), sp.lerp(hp, 0.84), B.aw + 3, light(sleeve, 0.25))
		if _has("guards"):
			_limb(sp.lerp(hp, 0.55), sp.lerp(hp, 0.86), B.aw + 8, Color("#5c5f66"))
			for t in [0.6, 0.72, 0.84]:
				draw_circle(sp.lerp(hp, t), 3.2, Color("#c9ccd2"))
		if side == 1.0 and tool != "none":
			_tool(tool, hp)
		if side == -1.0 and _has("mitt"):
			_part(_rr(hp.x - B.aw * 0.75, hp.y - B.aw * 0.6, B.aw * 1.5, B.aw * 1.6, B.aw * 0.6), "#d8342c")
			_part(_ell(hp + Vector2(B.aw * 0.7, -B.aw * 0.1), B.aw * 0.32, B.aw * 0.45), "#d8342c", false, 3)
			_dots(hp + Vector2(0, 2), B.aw, B.aw, 8, 1.5, Color("#fbf3e2"))
		else:
			_part(_ell(hp, B.aw * 0.66, B.aw * 0.62), s.skin)


# ================================================================ tools

func _tool(type: String, at: Vector2) -> void:
	var k: float = s.get("scale_tool", 1.0)
	var rot := {spoon = 0.3, ladle = 0.25, spatula = 0.25, whisk = 0.25, cleaver = 0.18, knife = 0.22, peel = 0.12, tongs = 0.2,
			fork = 0.2, piping = 0.2, sauce = 0.2, skewers = 0.25, mallet = 0.2}.get(type, 0.0) as float
	var xf := Transform2D(rot, Vector2(k, k), 0.0, at)
	var T := func(poly: PackedVector2Array) -> PackedVector2Array: return xf * poly
	var V := func(x: float, y: float) -> Vector2: return xf * Vector2(x, y)
	var steel := Color("#c9ccd2")
	var wood := Color("#c98a3d")
	var iron := Color("#3a3a40")
	var lwk := LW * k
	match type:
		"spoon":
			_part(T.call(_rr(-4.5, -96, 9, 104, 4)), wood, true, lwk)
			_part(T.call(_ell(Vector2(0, -110), 14, 19)), wood, true, lwk)
			_fill(T.call(_ell(Vector2(2, -108), 7, 11)), dark(wood, 0.3))
		"ladle":
			_part(T.call(_rr(-4, -104, 8, 112, 4)), steel, true, lwk)
			_part(T.call(_ell(Vector2(0, -116), 22, 15)), steel, true, lwk)
			_fill(T.call(_ell(Vector2(0, -118), 14, 7)), dark(steel, 0.4))
		"spatula":
			_part(T.call(_rr(-5, -56, 10, 64, 4)), Color("#2a2a2a"), true, lwk)
			_line([V.call(0, -56), V.call(0, -76)], 5 * k, steel)
			_part(T.call(_rr(-19, -122, 38, 48, 6)), steel, true, lwk)
			for x in [-9, 0, 9]:
				_fill(T.call(_rr(x - 2.5, -114, 5, 28, 2)), iron)
		"whisk":
			_part(T.call(_rr(-6, -46, 12, 54, 5)), wood, true, lwk)
			for w in [7.0, 13.0, 19.0]:
				var e: PackedVector2Array = T.call(_ell(Vector2(0, -90), w, 44))
				_outline(e, 5 * k)
				_outline(e, 2.5 * k, steel)
		"cleaver":
			_part(T.call(_rr(-6, -40, 12, 48, 4)), Color("#5a3722"), true, lwk)
			_part(T.call(_rr(-12, -118, 60, 80, 5)), steel, true, lwk)
			_line([V.call(-10, -114), V.call(-10, -42)], 4 * k, dark(steel, 0.4))
			_part(T.call(_ell(Vector2(34, -104), 6, 6)), "#2a1a10", false, 2.5 * k)
			_line([V.call(46, -112), V.call(46, -44)], 3 * k, Color.WHITE)
			if _has("fire_tool"):
				for f in [[0.0, 70.0, "#d8342c"], [-6.0, 52.0, "#e07b28"], [4.0, 30.0, "#f2b632"]]:
					var x: float = 16.0 + f[0]
					var y := -120.0
					var h: float = f[1]
					_fill(T.call(P.new().m(x - 26, y + 6).q(x - 24, y - h * 0.5, x + 4, y - h).q(x + 8, y - h * 0.4, x + 28, y + 6).pts), Color(f[2]))
		"knife":
			_part(T.call(_rr(-5, -38, 10, 44, 4)), INK, false, 3 * k)
			_part(T.call(_poly([[-6, -38], [10, -38], [4, -124], [-6, -96]])), steel, true, lwk)
			_line([V.call(7, -42), V.call(3, -118)], 2.5 * k, Color.WHITE)
		"rollingpin":
			_part(T.call(_rr(-78, -14, 156, 26, 13)), wood, true, lwk)
			for x in [-100, 78]:
				_part(T.call(_rr(x, -8, 22, 14, 6)), dark(wood, 0.2), false, 3 * k)
		"wok":
			_part(T.call(_rr(-6, -9, 64, 14, 6)), Color("#5a3722"), true, lwk)
			_part(T.call(P.new().m(52, -24).l(178, -24).q(115, 44, 52, -24, 16).pts), iron, true, lwk)
			for i in 5:
				var x0 := 78.0 + i * 18
				var noodle := P.new().m(x0, -22).q(x0 - 8, -48, x0 + 8, -74 - (i % 2) * 8).pts
				draw_polyline(T.call(noodle), INK, 7 * k, true)
				draw_polyline(T.call(noodle), Color("#f2d27a"), 4 * k, true)
			_part(T.call(_ell(Vector2(102, -36), 9, 6)), "#4d9a4a", false, 2.5 * k)
			_part(T.call(_ell(Vector2(130, -34), 8, 5)), "#d8342c", false, 2.5 * k)
		"pan":
			_part(T.call(_rr(-6, -8, 66, 14, 6)), INK, false, 3 * k)
			_part(T.call(_ell(Vector2(112, -6), 56, 17)), iron, true, lwk)
			_part(T.call(_ell(Vector2(108, -14), 30, 9)), "#fbf3e2", false, 2.5 * k)
			_part(T.call(_ell(Vector2(112, -16), 10, 6)), "#f2b632", false, 2.5 * k)
		"peel":
			_part(T.call(_rr(-5, -150, 10, 158, 4)), wood, true, lwk)
			_part(T.call(_rr(-42, -228, 84, 84, 14)), light(wood, 0.15), true, lwk)
			_part(T.call(_ell(Vector2(0, -186), 32, 32)), "#e8c46a", true, lwk, false)
			_part(T.call(_ell(Vector2(0, -186), 24, 24)), "#d8342c", false, 2 * k)
			for pp in [[-9, -194], [10, -190], [0, -176], [-12, -178], [12, -205]]:
				_part(T.call(_ell(Vector2(pp[0], pp[1]), 5, 5)), "#a8231d", false, 1.5 * k)
		"tongs":
			for pts in [[V.call(-2, 8), V.call(-14, -116)], [V.call(2, 8), V.call(16, -116)]]:
				_line(pts, 9 * k)
				_line(pts, 5 * k, steel)
			_part(T.call(_ell(Vector2(1, -124), 18, 10)), "#7a4e30", false, 3 * k)
		"fork":
			_part(T.call(_rr(-6, -48, 12, 56, 5)), Color("#5a3722"), true, lwk)
			for pts in [[V.call(0, -48), V.call(0, -78)], [V.call(0, -78), V.call(-12, -84), V.call(-12, -128)], [V.call(0, -78), V.call(12, -84), V.call(12, -128)]]:
				_line(pts, 8 * k)
				_line(pts, 4.5 * k, steel)
		"piping":
			_part(T.call(_poly([[-24, -66], [24, -66], [7, 24], [-7, 24]])), "#fbf3e2", true, lwk)
			_part(T.call(_poly([[-6, 24], [6, 24], [0, 40]])), steel, false, 3 * k)
			_part(T.call(_union([_ell(Vector2(-12, -70), 12, 9), _ell(Vector2(6, -76), 14, 11), _ell(Vector2(16, -66), 9, 8)])), "#e0508a", false, lwk)
			_line([V.call(-18, -48), V.call(18, -40)], 3 * k, Color("#e0508a"))
		"sauce":
			_part(T.call(_rr(-14, -64, 28, 70, 8)), "#d8342c", true, lwk)
			_part(T.call(_rr(-7, -86, 14, 24, 4)), "#d8342c", false, lwk)
			_part(T.call(_rr(-8, -98, 16, 14, 4)), "#4d9a4a", false, 3 * k)
			_part(T.call(_rr(-12, -46, 24, 26, 3)), "#fbf3e2", false, 2.5 * k)
			_part(T.call(P.new().m(-6, -40).q(8, -42, 6, -24).q(-2, -32, -6, -40).pts), "#a8231d", false, 1.5 * k)
		"skewers":
			_line([V.call(0, 10), V.call(0, -134)], 7 * k)
			_line([V.call(0, 10), V.call(0, -134)], 3.5 * k, wood)
			for ch in [["#7a4e30", -36], ["#4d9a4a", -58], ["#fbf3e2", -78], ["#d8342c", -98], ["#7a4e30", -118]]:
				_part(T.call(_rr(-12, ch[1] - 9, 24, 18, 5)), ch[0], true, lwk)
		"dough":
			for rr in [70.0, 84.0]:
				var arc := PackedVector2Array()
				for i in 13:
					var a := PI * (1.1 + 0.8 * i / 12.0)
					arc.append(Vector2(cos(a) * rr, -46 + sin(a) * 24))
				draw_polyline(T.call(arc), Color(1, 1, 1, 0.6), 3 * k, true)
			_part(T.call(_ell(Vector2(0, -38), 60, 17)), "#e8c46a", true, lwk)
			_part(T.call(_ell(Vector2(0, -40), 46, 11)), "#d8342c", false, 2.5 * k)
			for pp in [[-20, -42], [8, -38], [26, -42], [-4, -45]]:
				_part(T.call(_ell(Vector2(pp[0], pp[1]), 6, 3.5)), "#fbf3e2", false, 1.5 * k)
		"mallet":
			_part(T.call(_rr(-6, -80, 12, 88, 5)), Color("#5a3722"), true, lwk)
			_part(T.call(_rr(-34, -116, 68, 40, 6)), "#5c5f66", true, lwk)


# ================================================================ head

func _head_poly() -> PackedVector2Array:
	match s.get("jaw", "round"):
		"square":
			return _rr(-r, hy - r * 0.95, r * 2, r * 1.92, r * 0.62)
		"long":
			return _ell(Vector2(0, hy + 2), r * 0.9, r * 1.04)
	return _ell(Vector2(0, hy), r, r * 0.95)


func _skull() -> PackedVector2Array:
	return _ell(Vector2(0, hy), r * 1.07, r * 1.02, 0.0, 48)


func _head() -> void:
	for side in [-1.0, 1.0]:
		_part(_ell(Vector2(side * r * 0.97, hy + r * 0.14), r * 0.17, r * 0.22), s.skin)
	_part(_head_poly(), s.skin)
	_face()
	_hair_front()
	_hat()
	if s.face.glasses == "top":
		_shades(hy - r * 0.6)
	if _has("hoops"):
		for side in [-1.0, 1.0]:
			var e := _ell(Vector2(side * r * 0.98, hy + r * 0.48), 9, 12)
			_outline(e, 6)
			_outline(e, 3, Color("#f2b632"))
	if _has("crown"):
		var cy := hy - r * (0.95 if s.hat.type == "none" else 1.0)
		_part(_poly([[-26, cy], [26, cy], [30, cy - 26], [14, cy - 12], [0, cy - 30], [-14, cy - 12], [-30, cy - 26]]), "#f2b632")
		_part(_ell(Vector2(0, cy - 8), 4.5, 4.5), "#d8342c", false, 2)


func _face() -> void:
	var f: Dictionary = s.face
	var ex := r * 0.36
	var ey := hy + r * 0.12
	var brow_c := dark(Color("#3b2414") if s.hair.style == "bald" else Color(s.hair.color), 0.3)
	if f.freckles:
		_dots(Vector2(0, ey + r * 0.24), r * 0.9, r * 0.08, 9, 1.8, dark(s.skin, 0.35))
	if f.blush:
		for side in [-1.0, 1.0]:
			_fill(_ell(Vector2(side * r * 0.56, hy + r * 0.38), r * 0.16, r * 0.09), Color(0.88, 0.31, 0.43, 0.32))
	for side in [-1.0, 1.0]:
		_eye(f, side, Vector2(side * ex, ey))
	if f.brow > 0:
		for side in [-1.0, 1.0]:
			var by: float = ey - r * 0.27 - (f.raise * r * 0.1 if side == 1.0 else 0.0)
			var inner: float = f.angry * r * 0.09
			_line([[side * (ex - r * 0.17), by + inner], [side * (ex + r * 0.17), by - inner * 0.4]], f.brow, brow_c)
	if f.nose == "dot":
		_fill(_ell(Vector2(0, hy + r * 0.3), r * 0.06, r * 0.04), dark(s.skin, 0.3))
	elif f.nose == "big":
		_part(_ell(Vector2(0, hy + r * 0.3), r * 0.15, r * 0.12), dark(s.skin, 0.06), true, 3)
	if f.mole:
		draw_circle(Vector2(r * 0.34, hy + r * 0.5), 2.6, INK)
	if f.scar:
		var sx := -ex
		_line([[sx - r * 0.18, ey - r * 0.38], [sx + r * 0.14, ey + r * 0.34]], 5, Color("#a85a4a"))
		var t := 0.2
		while t < 0.9:
			var p := Vector2(sx - r * 0.18 + r * 0.32 * t, ey - r * 0.38 + r * 0.72 * t)
			_line([p + Vector2(-6, 2), p + Vector2(6, -2)], 2.4, Color("#7a3a30"))
			t += 0.22
	_beard()
	_mouth()
	_mustache()
	match f.glasses:
		"round":
			for side in [-1.0, 1.0]:
				_outline(_ell(Vector2(side * ex, ey), r * 0.19, r * 0.18), 4)
			_line([[-ex + r * 0.19, ey], [ex - r * 0.19, ey]], 4)
		"shades":
			_shades(ey)
		"patch":
			_line([[-r * 1.0, ey - r * 0.4], [r * 1.0, ey - r * 0.05]], 4)
			_part(_ell(Vector2(ex, ey), r * 0.18, r * 0.16), INK, false, 2)


func _shades(y: float) -> void:
	for side in [-1.0, 1.0]:
		_part(_rr(side * r * 0.36 - r * 0.22, y - r * 0.13, r * 0.44, r * 0.27, 7), INK, false, 3.5)
		_fill(_rr(side * r * 0.36 - r * 0.15, y - r * 0.08, r * 0.1, r * 0.05, 0), Color(1, 1, 1, 0.4))
	_line([[-r * 0.16, y - r * 0.05], [r * 0.16, y - r * 0.05]], 4)


func _eye(f: Dictionary, side: float, p: Vector2) -> void:
	var t: String = f.eyes
	if t == "wink":
		t = "happy" if side == 1.0 else "dot"
	match t:
		"happy":
			draw_arc(p + Vector2(0, r * 0.06), r * 0.11, PI * 1.1, PI * 1.9, 12, INK, 5, true)
			return
		"shut":
			draw_arc(p + Vector2(0, -r * 0.04), r * 0.11, PI * 0.15, PI * 0.85, 12, INK, 5, true)
			return
		"squint":
			_line([p + Vector2(-side * r * 0.1, -r * 0.09), p + Vector2(side * r * 0.08, 0), p + Vector2(-side * r * 0.1, r * 0.09)], 5)
			return
		"glow":
			for i in 8:
				draw_circle(p, r * 0.3 * (1.0 - i / 8.0), Color(1.0, 0.35 + i * 0.07, 0.16 + i * 0.05, 0.12 + i * 0.08))
			_part(_ell(p, r * 0.09, r * 0.07), "#ffe14a", false, 3)
			return
		"wide":
			_part(_ell(p, r * 0.13, r * 0.15), Color.WHITE, false, 3)
			_fill(_ell(p + Vector2(side * 2, 2), r * 0.065, r * 0.085), INK)
		_:
			_fill(_ell(p, r * 0.075, r * 0.11), INK)
	draw_circle(p + Vector2(-r * 0.025, -r * 0.045), r * 0.03, Color.WHITE)
	if t == "sleepy":
		_fill(_rr(p.x - r * 0.16, p.y - r * 0.2, r * 0.32, r * 0.17, 0), Color(s.skin))
		_line([p + Vector2(-r * 0.12, -r * 0.03), p + Vector2(r * 0.12, -r * 0.03)], 4.5)
	if f.lashes:
		_line([p + Vector2(side * r * 0.07, -r * 0.08), p + Vector2(side * r * 0.17, -r * 0.14)], 3.2)
		_line([p + Vector2(side * r * 0.08, -r * 0.02), p + Vector2(side * r * 0.18, -r * 0.04)], 3.2)


func _mouth() -> void:
	var my := hy + r * 0.5
	match s.face.mouth:
		"smile":
			draw_arc(Vector2(0, my - r * 0.1), r * 0.15, PI * 0.2, PI * 0.8, 12, INK, 4.5, true)
		"grin":
			var p := P.new().m(-r * 0.22, my - r * 0.06).l(r * 0.22, my - r * 0.06).q(r * 0.2, my + r * 0.22, 0, my + r * 0.22) \
					.q(-r * 0.2, my + r * 0.22, -r * 0.22, my - r * 0.06).pts
			_fill(p, Color("#7a1f1a"))
			_clip_into(_rr(-r * 0.25, my - r * 0.08, r * 0.5, r * 0.08, 0), p, Color.WHITE)
			_clip_into(_ell(Vector2(0, my + r * 0.22), r * 0.1, r * 0.08), p, Color("#e0508a"))
			_outline(p, 4)
		"frown":
			draw_arc(Vector2(0, my + r * 0.14), r * 0.14, PI * 1.2, PI * 1.8, 12, INK, 4.5, true)
		"o":
			_part(_ell(Vector2(0, my + r * 0.04), r * 0.08, r * 0.1), "#7a1f1a", false, 3.5)
		"smirk":
			var p := P.new().m(-r * 0.14, my + r * 0.02).q(r * 0.06, my + r * 0.08, r * 0.18, my - r * 0.06).pts
			draw_polyline(p, INK, 4.5, true)
		"flat":
			_line([[-r * 0.12, my + r * 0.02], [r * 0.12, my + r * 0.02]], 4.5)
		"snarl":
			var p := _rr(-r * 0.24, my - r * 0.06, r * 0.48, r * 0.18, 5)
			_fill(p, Color("#7a1f1a"))
			for i in 4:
				var x := -r * 0.2 + i * r * 0.13
				_fill(_poly([[x, my - r * 0.06], [x + r * 0.11, my - r * 0.06], [x + r * 0.055, my + r * 0.04]]), Color.WHITE)
			_outline(p, 4)


func _facial_color() -> Color:
	return Color(s.face.facial) if s.face.get("facial", "") != "" else Color(s.hair.color)


func _mustache() -> void:
	var m: String = s.face.mustache
	if m == "none":
		return
	var c := _facial_color()
	var y := hy + r * 0.38
	match m:
		"pencil":
			_line([[-r * 0.2, y + 2], [-r * 0.04, y - 1]], 4, c)
			_line([[r * 0.04, y - 1], [r * 0.2, y + 2]], 4, c)
		"chevron":
			_part(_rr(-r * 0.26, y - r * 0.06, r * 0.52, r * 0.15, 6), c, false, 3.5)
		"walrus":
			_part(P.new().m(-r * 0.34, y + r * 0.2).q(-r * 0.3, y - r * 0.12, 0, y - r * 0.06).q(r * 0.3, y - r * 0.12, r * 0.34, y + r * 0.2) \
					.q(r * 0.12, y + r * 0.08, 0, y + r * 0.1).q(-r * 0.12, y + r * 0.08, -r * 0.34, y + r * 0.2).pts, c, true, 3.5)
		"handlebar":
			for side in [-1.0, 1.0]:
				_part(P.new().m(0, y - r * 0.02).q(side * r * 0.22, y - r * 0.12, side * r * 0.34, y + r * 0.02) \
						.q(side * r * 0.44, y - r * 0.08, side * r * 0.4, y - r * 0.2).q(side * r * 0.5, y - r * 0.04, side * r * 0.34, y + r * 0.1) \
						.q(side * r * 0.18, y + r * 0.08, 0, y + r * 0.06).pts, c, false, 3.5)


func _beard() -> void:
	var b: String = s.face.beard
	if b == "none":
		return
	var c := _facial_color()
	match b:
		"stubble":
			var inside := Geometry2D.intersect_polygons(_head_poly(), _rr(-r, hy + r * 0.3, 2 * r, r, 0))
			if not inside.is_empty():
				_dots(Vector2(0, hy + r * 0.7), r * 1.8, r * 0.8, 7, 1.5, dark(s.skin, 0.45), inside[0])
		"goatee":
			_part(P.new().m(-r * 0.16, hy + r * 0.66).q(0, hy + r * 0.6, r * 0.16, hy + r * 0.66).q(r * 0.1, hy + r * 1.06, 0, hy + r * 1.12) \
					.q(-r * 0.1, hy + r * 1.06, -r * 0.16, hy + r * 0.66).pts, c, true, 3.5)
		"chinstrap":
			var arc := PackedVector2Array()
			for i in 21:
				var a := 0.12 + (PI - 0.24) * i / 20.0
				arc.append(Vector2(cos(a) * r * 0.98, hy + r * 0.05 + sin(a) * r * 0.98))
			draw_polyline(arc, INK, 13, true)
			draw_polyline(arc, c, 8, true)
		_:
			_part(P.new().m(-r * 0.98, hy + r * 0.02).q(-r * 0.92, hy + r * 1.3, 0, hy + r * 1.34).q(r * 0.92, hy + r * 1.3, r * 0.98, hy + r * 0.02) \
					.q(r * 0.7, hy + r * 0.5, r * 0.3, hy + r * 0.42).q(0, hy + r * 0.72, -r * 0.3, hy + r * 0.42).q(-r * 0.7, hy + r * 0.5, -r * 0.98, hy + r * 0.02).pts, c)
			for i in range(-2, 3):
				_line([[i * r * 0.22, hy + r * 0.9], [i * r * 0.2, hy + r * 1.12]], 2.5, dark(c, 0.35))


# ================================================================ hair

func _hair_back() -> void:
	var c := Color(s.hair.color)
	match s.hair.style:
		"long":
			_part(_rr(-r * 1.12, hy - r * 0.9, r * 2.24, r * 2.3, r * 0.9), c)
		"bob":
			_part(_rr(-r * 1.1, hy - r * 0.9, r * 2.2, r * 1.75, r * 0.8), c)
		"afro":
			_part(_union([_ell(Vector2(0, hy - r * 0.25), r * 1.32, r * 1.18), _ell(Vector2(-r * 0.95, hy - r * 0.6), r * 0.55, r * 0.5),
					_ell(Vector2(r * 0.95, hy - r * 0.6), r * 0.55, r * 0.5), _ell(Vector2(0, hy - r * 1.15), r * 0.7, r * 0.45)]), c, false)
		"ponytail":
			_part(P.new().m(r * 0.6, hy - r * 0.5).q(r * 1.6, hy - r * 0.3, r * 1.25, hy + r * 1.05).q(r * 1.05, hy + r * 0.3, r * 0.5, hy - r * 0.05).pts, c)


func _fringe(st: String) -> Callable:
	match st:
		"spiky":
			return func(x: float) -> float: return hy - r * 0.42 + pow(x / r, 2) * r * 0.45 + (absf(fposmod((x + r * 2) / (r * 0.3), 1.0) - 0.5) - 0.25) * r * 0.36
		"topknot":
			return func(x: float) -> float: return hy - r * 0.55 + pow(x / r, 2) * r * 0.5
		"bun":
			return func(x: float) -> float: return hy - r * 0.5 + pow(x / r, 2) * r * 0.55
		"bangs":
			return func(x: float) -> float: return hy - r * 0.18 + pow(x / r, 2) * r * 0.25 + absf(fposmod((x + r * 2) / (r * 0.22), 1.0) - 0.5) * r * 0.08
		"slick", "ponytail":
			return func(x: float) -> float: return hy - r * 0.55 + pow(x / r, 2) * r * 0.55 + (r * 0.12 if x < -r * 0.25 else 0.0)
		"bob":
			return func(x: float) -> float: return minf(hy + r * 0.6, hy - r * 0.24 + pow(x / r, 2) * r * 0.2 + maxf(0, absf(x) / r - 0.62) * r * 4)
		"long":
			return func(x: float) -> float: return hy - r * 0.35 + pow(x / r, 2) * r * 0.4 + (r * 0.12 if x > r * 0.1 else 0.0)
		"curly", "afro":
			return func(x: float) -> float: return hy - r * 0.45 + pow(x / r, 2) * r * 0.4 - absf(sin(x / (r * 0.16))) * r * 0.12
	return func(x: float) -> float: return hy - r * 0.5 + pow(x / r, 2) * r * 0.5


func _hair_front() -> void:
	var c := Color(s.hair.color)
	var st: String = s.hair.style
	var hat_tall: bool = TALL_HATS.has(s.hat.type)
	if st == "bald":
		_fill(_ell(Vector2(-r * 0.3, hy - r * 0.6), r * 0.2, r * 0.1, -0.5), Color(1, 1, 1, 0.35))
		return
	if hat_tall and st in ["spiky", "topknot", "mohawk", "bun", "afro"]:
		st = "short"
	if st == "spiky":
		var pts := PackedVector2Array()
		for i in 8:
			var a := PI * (1.08 + 0.84 * i / 7.0)
			var rr := r * 1.32 if i % 2 else r * 0.92
			pts.append(Vector2(cos(a) * rr, hy + sin(a) * rr * 0.98))
		pts.append(Vector2(r * 0.6, hy - r * 0.2))
		pts.append(Vector2(-r * 0.6, hy - r * 0.2))
		_part(pts, c)
	elif st == "topknot":
		_part(_ell(Vector2(0, hy - r * 1.12), r * 0.3, r * 0.28), c)
		_part(_rr(-r * 0.2, hy - r * 0.94, r * 0.4, r * 0.12, 4), Color(s.hat.color) if s.hat.type == "headband" else dark(c, 0.3), false, 3)
	elif st == "bun":
		_part(_ell(Vector2(0, hy - r * 1.05), r * 0.42, r * 0.34), c)
	elif st == "mohawk":
		var pts := PackedVector2Array([Vector2(-r * 0.2, hy - r * 0.5)])
		for i in 7:
			var a := PI * (1.15 + 0.7 * i / 6.0)
			var k := 1.12 if i % 2 else 1.42
			pts.append(Vector2(cos(a) * r * k * 0.35, hy + sin(a) * r * k))
		pts.append(Vector2(r * 0.2, hy - r * 0.5))
		_part(pts, c)
		_dots(Vector2(0, hy - r * 0.45), r * 1.5, r * 0.5, 9, 1.6, Color(dark(c, 0.2), 0.5), _head_poly())
		return
	elif st == "buzz":
		_clip_into(_ell(Vector2(0, hy - r * 0.55), r * 1.1, r * 0.6), _head_poly(), Color(c, 0.6))
		_dots(Vector2(0, hy - r * 0.6), r * 1.8, r * 0.5, 8, 1.4, dark(c, 0.3), _head_poly())
		return
	_cap(_fringe(st), c)
	if st == "slick":
		_line([[-r * 0.1, hy - r * 0.92], [r * 0.5, hy - r * 0.62]], 3, Color(1, 1, 1, 0.33))


## The skull above a fringe line, as one outlined shape (hair, bandanas, caps, beanies).
func _cap(fringe: Callable, c: Color, alpha := 1.0) -> PackedVector2Array:
	var cap := PackedVector2Array([Vector2(-r * 1.3, hy - r * 1.5), Vector2(r * 1.3, hy - r * 1.5)])
	var x := r * 1.3
	while x >= -r * 1.3:
		cap.append(Vector2(x, fringe.call(x)))
		x -= r * 0.05
	var pieces := Geometry2D.intersect_polygons(_skull(), cap)
	if pieces.is_empty():
		return PackedVector2Array()
	var shape: PackedVector2Array = pieces[0]
	for p in pieces:
		if _bbox(p).get_area() > _bbox(shape).get_area():
			shape = p
	_fill(shape, Color(c, alpha))
	_clip_into(_ell(Vector2(r * 0.75, hy - r * 0.2), r * 0.6, r * 0.9), shape, Color(dark(c, 0.25), alpha))
	_clip_into(_ell(Vector2(-r * 0.4, hy - r * 0.75), r * 0.25, r * 0.09, -0.4), shape, Color(1, 1, 1, 0.25))
	_outline(shape)
	return shape


# ================================================================ hats

func _hat() -> void:
	var h: Dictionary = s.hat
	var c := Color(h.color)
	var band := Color(h.band)
	match h.type:
		"toque":
			var lift: float = r * float(h.get("h", 0.25))
			var bt := hy - r * 0.86
			var puff := _union([_rr(-r * 0.78, bt - lift - r * 0.2, r * 1.56, lift + r * 0.4, 10),
					_ell(Vector2(-r * 0.58, bt - lift - r * 0.35), r * 0.5, r * 0.44), _ell(Vector2(0, bt - lift - r * 0.55), r * 0.62, r * 0.52),
					_ell(Vector2(r * 0.58, bt - lift - r * 0.35), r * 0.5, r * 0.44)])
			_fill(puff, c)
			_clip_into(_rr(r * 0.15, bt - lift - r * 1.3, r * 1.3, lift + r * 1.4, 0), puff, dark(c, 0.14))
			_outline(puff)
			for x in [-0.3, 0.3]:
				_line([[x * r, bt - lift - r * 0.1], [x * r * 1.1, bt - 4]], 3, dark(c, 0.25))
			_line([[-r * 0.2, bt - lift - r * 0.62], [r * 0.15, bt - lift - r * 0.75]], 3, Color(1, 1, 1, 0.66))
			_part(_rr(-r * 0.86, bt, r * 1.72, r * 0.34, 8), band)
			if h.get("knot", false):
				for d in [[0.9, 0.05, 1.35, 0.4], [0.9, 0.1, 1.2, 0.55]]:
					_part(_poly([[r * d[0], bt + r * d[1]], [r * d[2], bt + r * d[3]], [r * (d[2] - 0.12), bt + r * (d[3] + 0.08)]]), band, false, 3.5)
		"bandana":
			var shape := _cap(func(x: float) -> float: return hy - r * 0.3 + pow(x / r, 2) * r * 0.38, c)
			_dots(Vector2(0, hy - r * 0.7), r * 2, r * 0.8, r * 0.28, r * 0.045, Color(1, 1, 1, 0.8) if h.band == h.color else band, shape)
			var kx := r * 0.98
			var ky := hy - r * 0.28
			_part(_poly([[kx - 6, ky], [kx + r * 0.42, ky + r * 0.12], [kx + r * 0.3, ky + r * 0.36]]), c, false, 3.5)
			_part(_poly([[kx - 6, ky], [kx + r * 0.3, ky - r * 0.08], [kx + r * 0.42, ky + r * 0.1]]), dark(c, 0.15), false, 3.5)
			_part(_ell(Vector2(kx, ky), r * 0.1, r * 0.1), dark(c, 0.2), false, 3)
		"headband":
			var y1 := hy - r * 0.62
			var y2 := hy - r * 0.38
			var strip := P.new().m(-r * 1.2, y1 + r * 0.08).q(0, y1 - r * 0.1, r * 1.2, y1 + r * 0.08).l(r * 1.2, y2 + r * 0.08) \
					.q(0, y2 - r * 0.08, -r * 1.2, y2 + r * 0.08).pts
			for piece in Geometry2D.intersect_polygons(strip, _ell(Vector2(0, hy), r * 1.08, r * 1.03, 0.0, 48)):
				_part(piece, c, false)
			var kx := r * 1.0
			var ky := (y1 + y2) / 2 + r * 0.06
			_part(P.new().m(kx - 4, ky - 6).q(kx + r * 0.5, ky - r * 0.3, kx + r * 0.85, ky + r * 0.05).l(kx + r * 0.7, ky + r * 0.2) \
					.q(kx + r * 0.4, ky, kx, ky + 6).pts, c, false, 3.5)
			_part(P.new().m(kx - 4, ky).q(kx + r * 0.35, ky + r * 0.2, kx + r * 0.55, ky + r * 0.55).l(kx + r * 0.38, ky + r * 0.6) \
					.q(kx + r * 0.2, ky + r * 0.3, kx - 4, ky + 8).pts, dark(c, 0.15), false, 3.5)
			if h.band != h.color:
				draw_circle(Vector2(0, (y1 + y2) / 2 - r * 0.02), r * 0.09, band)
		"cap":
			_cap(func(x: float) -> float: return hy - r * 0.32 + pow(x / r, 2) * r * 0.2, c)
			_part(_ell(Vector2(0, hy - r * 0.97), r * 0.09, r * 0.06), dark(c, 0.2), false, 3)
			_part(_ell(Vector2(r * 0.1, hy - r * 0.32), r * 0.98, r * 0.17, -0.04), dark(c, 0.1))
			_part(_ell(Vector2(-r * 0.02, hy - r * 0.62), r * 0.2, r * 0.17), band, false, 3)
		"beret":
			_part(_ell(Vector2(-r * 0.12, hy - r * 0.78), r * 1.08, r * 0.36, -0.14), c)
			_part(_rr(-r * 0.2, hy - r * 1.22, r * 0.1, r * 0.14, 3), c, false, 3)
		"paper":
			var p := _poly([[-r * 0.98, hy - r * 0.42], [r * 0.98, hy - r * 0.42], [r * 0.72, hy - r * 1.05], [-r * 0.72, hy - r * 1.05]])
			_part(p, c, true, LW, true, false)
			_clip_into(_rr(-r * 0.9, hy - r * 0.62, r * 1.8, r * 0.1, 0), p, band)
			_outline(p)
		"sombrero":
			_part(_ell(Vector2(0, hy - r * 0.6), r * 2.0, r * 0.36), c)
			var trim := _ell(Vector2(0, hy - r * 0.6), r * 1.8, r * 0.28)
			for i in range(0, trim.size(), 2):
				draw_line(trim[i], trim[(i + 1) % trim.size()], band, 6, true)
			_part(P.new().m(-r * 0.62, hy - r * 0.62).q(-r * 0.6, hy - r * 1.6, 0, hy - r * 1.62).q(r * 0.6, hy - r * 1.6, r * 0.62, hy - r * 0.62).pts, c)
			_part(_rr(-r * 0.64, hy - r * 0.86, r * 1.28, r * 0.18, 4), band, false, 3.5)
			for i in 3:
				draw_circle(Vector2((i - 1) * 0.4 * r, hy - r * 0.77), 4, Color(["#d8342c", "#4d9a4a", "#3f7fae"][i]))
		"cowboy":
			_part(P.new().m(-r * 1.55, hy - r * 0.8).q(-r * 1.3, hy - r * 0.42, 0, hy - r * 0.44).q(r * 1.3, hy - r * 0.42, r * 1.55, hy - r * 0.8) \
					.q(r * 1.2, hy - r * 0.58, 0, hy - r * 0.64).q(-r * 1.2, hy - r * 0.58, -r * 1.55, hy - r * 0.8).pts, c)
			_part(P.new().m(-r * 0.7, hy - r * 0.62).q(-r * 0.75, hy - r * 1.45, -r * 0.3, hy - r * 1.4).q(0, hy - r * 1.22, r * 0.3, hy - r * 1.4) \
					.q(r * 0.75, hy - r * 1.45, r * 0.7, hy - r * 0.62).pts, c)
			_part(_rr(-r * 0.7, hy - r * 0.84, r * 1.4, r * 0.15, 3), band, false, 3.5)
		"hairnet":
			var shape := _cap(func(x: float) -> float: return hy - r * 0.35 + pow(x / r, 2) * r * 0.4, Color("#c9ccd2"), 0.75)
			_dots(Vector2(0, hy - r * 0.7), r * 2.2, r * 0.8, 9, 1.4, Color(1, 1, 1, 0.7), shape)
		"beanie":
			var shape := _cap(func(x: float) -> float: return hy - r * 0.22 + pow(x / r, 2) * r * 0.3, c)
			var ribs := []
			var x := -r
			while x <= r:
				ribs.append([Vector2(x, hy - r * 1.1), Vector2(x * 1.02, hy - r * 0.4)])
				x += 11
			_stripe_lines(ribs, shape, 2.5, dark(c, 0.25))
			_part(_rr(-r * 1.02, hy - r * 0.44, r * 2.04, r * 0.26, 8), band)
			_part(_union([_ell(Vector2(0, hy - r * 1.08), r * 0.2, r * 0.18), _ell(Vector2(-9, hy - r * 1.14), r * 0.12, r * 0.12),
					_ell(Vector2(9, hy - r * 1.14), r * 0.12, r * 0.12)]), band)
