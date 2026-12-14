class_name ChibiArt
## The approved chibi chefs (art/canvas/lib/chibi.js, characters.html), ported line for line: one
## lineless pixel rig for every chef, drawn from the same ChefLook data (named chefs and grunts).
## texture(look) paints one chibi pixel per texel into a 112x128 image, feet at FEET; show it with
## nearest filtering at a whole-number scale (4 = the canvas VS screens on the 640 grid).

const SIZE := Vector2i(112, 128)
## Where the chibi stands in the texture (centre x, feet y).
const FEET := Vector2i(56, 118)

const K := {
	shadow = "#100d0d", text = "#f0e2c8",
	d4 = "#2f2724", d3 = "#3e332e", d2 = "#54433a", m1 = "#6e5848", m2 = "#8b705b", l1 = "#a8896f", l2 = "#c3a284",
	l3 = "#dcbf9c", gold = "#d9a23e", goldHi = "#f0c56a", goldLo = "#a06e2b", red = "#a24c43", redHi = "#bf6359",
	redLo = "#76352f", sage = "#73875a", tealHi = "#5f8a84", lit = "#e2ad5e", litHi = "#f3cf8c", litLo = "#a8743c",
}
const INKC := "#241b17"
const MOUTH := "#5a2a26"
const BLUSH := "#c98a76"
const METAL := {base = "#8a8e95", hi = "#b8bcc2", lo = "#5c5f66"}
const IRONC := {base = "#3e3634", hi = "#57504c", lo = "#2a2422"}
const WOODC := {base = "#8a6040", hi = "#a87a52", lo = "#5e3f2a"}
const GOLDT := {base = "#d9a23e", hi = "#f0c56a", lo = "#a06e2b"}
const BODY := {
	normal = {hw = 22, hh = 19, tw = 14, th = 10, arm = 3, leg = 4},
	thin = {hw = 21, hh = 19, tw = 11, th = 11, arm = 2, leg = 5},
	round = {hw = 22, hh = 19, tw = 18, th = 11, arm = 3, leg = 4},
	buff = {hw = 22, hh = 19, tw = 18, th = 11, arm = 4, leg = 4},
	short = {hw = 21, hh = 18, tw = 13, th = 8, arm = 3, leg = 3},
	tall = {hw = 21, hh = 20, tw = 13, th = 13, arm = 3, leg = 6},
	huge = {hw = 25, hh = 21, tw = 24, th = 19, arm = 6, leg = 8},
}

static var _cache := {}
static var _tones := {}
static var _img: Image


## The chibi for `look` (cached by its content).
static func texture(look: Dictionary) -> ImageTexture:
	var key := JSON.stringify(look)
	if _cache.has(key):
		return _cache[key]
	_img = Image.create(SIZE.x, SIZE.y, false, Image.FORMAT_RGBA8)
	_chibi(FEET.x, FEET.y, look)
	var t := ImageTexture.create_from_image(_img)
	_cache[key] = t
	return t


## Chibi height in chibi pixels (feet to hat top), for framing.
static func height(L: Dictionary) -> int:
	var b: Dictionary = BODY.get(L.get("body", "normal"), BODY.normal)
	var hat: Dictionary = L.get("hat", {})
	var t := String(hat.get("type", "none"))
	var extra := {toque = 8 + _round(float(hat.get("h", 0.0)) * 12), sombrero = 9, cowboy = 8, paper = 5, beanie = 3, cap = 2}
	return b.leg + b.th + b.hh + int(extra.get(t, 2))


# ---------------------------------------------------------------- primitives (lib/pixel.js)

static func _round(v: float) -> int:
	return floori(v + 0.5)


static func _c(c: Variant) -> Color:
	return c if c is Color else Color(String(c))


static func R(x: float, y: float, w: float, h: float, c: Variant) -> void:
	var x0 := floori(x)
	var y0 := floori(y)
	var ww := _round(w)
	var hh := _round(h)
	var x1 := mini(x0 + ww, SIZE.x)
	var y1 := mini(y0 + hh, SIZE.y)
	x0 = maxi(x0, 0)
	y0 = maxi(y0, 0)
	if x1 > x0 and y1 > y0:
		_img.fill_rect(Rect2i(x0, y0, x1 - x0, y1 - y0), _c(c))


static func P(x: float, y: float, c: Variant) -> void:
	R(x, y, 1, 1, c)


static func S(x: float, y: float, w: float, h: float, c: Variant, cut := 1) -> void:
	for j in int(h):
		var k := 0
		if j < cut:
			k = cut - j
		elif j >= h - cut:
			k = j - (int(h) - cut) + 1
		R(x + k, y + j, w - 2 * k, 1, c)


static func ellipse(cx: float, cy: float, rx: float, ry: float, c: Variant) -> void:
	for y in range(floori(cy - ry) - 1, floori(cy + ry + 1) + 1):
		for x in range(floori(cx - rx) - 1, floori(cx + rx + 1) + 1):
			var dx := (x + 0.5 - cx) / rx
			var dy := (y + 0.5 - cy) / ry
			if dx * dx + dy * dy <= 1.0:
				P(x, y, c)


static func rdisc2(cx: float, cy: float, r: float, t: Dictionary) -> void:
	ellipse(cx, cy, r, r, t.lo)
	ellipse(cx - 0.5, cy - 0.5, r - 0.8, r - 0.8, t.base)
	P(cx - _round(r / 2.0), cy - _round(r / 2.0), t.hi)


## A spec color muted into the canvas palette: base / hi / lo / dk (chibi.js tones()).
static func tones(hex: String) -> Dictionary:
	if _tones.has(hex):
		return _tones[hex]
	var col := Color(hex)
	var h := col.h
	var s := 0.0
	var l := 0.0
	var mx := maxf(col.r, maxf(col.g, col.b))
	var mn := minf(col.r, minf(col.g, col.b))
	l = (mx + mn) / 2.0
	if mx != mn:
		var d := mx - mn
		s = d / (2.0 - mx - mn) if l > 0.5 else d / (mx + mn)
	s *= 0.62
	l = minf(0.86, l * 0.9)
	var t := {base = _hsl(h, s, l), hi = _hsl(h, s * 0.9, minf(0.93, l + 0.09)), lo = _hsl(h, minf(1.0, s * 1.1), l * 0.72),
			dk = _hsl(h, s, l * 0.5)}
	_tones[hex] = t
	return t


static func _hsl(h: float, s: float, l: float) -> Color:
	if s == 0.0:
		return _q(Color(l, l, l))
	var q := l * (1.0 + s) if l < 0.5 else l + s - l * s
	var p := 2.0 * l - q
	var f := func(t: float) -> float:
		t = fposmod(t + 1.0, 1.0)
		if t < 1.0 / 6.0:
			return p + (q - p) * 6.0 * t
		if t < 0.5:
			return q
		if t < 2.0 / 3.0:
			return p + (q - p) * (2.0 / 3.0 - t) * 6.0
		return p
	return _q(Color(f.call(h + 1.0 / 3.0), f.call(h), f.call(h - 1.0 / 3.0)))


## Round to 8-bit like the canvas hex strings.
static func _q(c: Color) -> Color:
	return Color8(_round(clampf(c.r, 0, 1) * 255), _round(clampf(c.g, 0, 1) * 255), _round(clampf(c.b, 0, 1) * 255))


## The canvas specs leave a key out where ChefLook.DEFAULT has "": treat "" as missing.
static func _or(v: Variant, fallback: Variant) -> String:
	return String(fallback) if String(v) == "" else String(v)


static func _has(a: Array, v: String) -> bool:
	return a.has(v)


# ---------------------------------------------------------------- the rig (chibi.js chibi())

static func _chibi(cx: int, fy: int, L: Dictionary) -> void:
	var b: Dictionary = BODY.get(L.get("body", "normal"), BODY.normal)
	var hair_d: Dictionary = L.get("hair", {style = "short", color = "#3b2414"})
	var top_d: Dictionary = L.get("top", {type = "coat", color = "#fbf3e2"})
	var skin := tones(L.get("skin", "#f6d3b3"))
	var hair := tones(hair_d.get("color", "#3b2414"))
	var top := tones(top_d.get("color", "#fbf3e2"))
	var pants := tones(L.get("pants", "#3b2414"))
	var shoes := tones(L.get("shoes", "#1e1410"))
	var jaw := String(L.get("jaw", "round"))
	var hh: int = b.hh + (2 if jaw == "long" else 0)
	var cut := 3 if jaw == "square" else 6
	var tw: int = b.tw
	var th: int = b.th
	var hw: int = b.hw
	var tx: int = cx - floori(tw / 2.0)
	var ty: int = fy - b.leg - th
	var hx: int = cx - floori(hw / 2.0)
	var hy: int = ty - hh + 2
	var ex: Array = L.get("extras", [])
	var tool := String(L.get("tool", "none"))
	var raise := bool(L.get("raise", false))
	var flip := bool(L.get("flip", false))
	var hs := String(hair_d.get("style", "short"))
	var H := {type = "none", color = "#fbf3e2", band = "#fbf3e2", h = 0.25}
	H.merge(L.get("hat", {}), true)
	var hc := tones(H.color)
	var hb := tones(H.band)
	var F := {eyes = "dot", mouth = "smile", brow = 4.0, angry = 0.0, raise = 0.0, blush = true, nose = "dot",
			mustache = "none", beard = "none", glasses = "none"}
	F.merge(L.get("face", {}), true)

	# aura + ground shadow
	if String(L.get("aura", "")) != "":
		var a := tones(L.aura)
		var r := hw / 2.0 + 8
		var ry := (fy - hy) / 2.0 + 8
		ellipse(cx, fy - ry + 4, r, ry, a.dk)
		var dk: Color = a.dk
		ellipse(cx, fy - ry + 4, r - 3, ry - 3, _hsl(dk.h, _sat(dk), _light(dk) * 1.3))
	if _has(ex, "flames"):
		_rage_flames(cx, fy, b, hy)
	ellipse(cx, fy, tw / 2.0 + 5, 2, K.shadow)

	# behind the head
	if hs == "long":
		S(hx - 2, hy + 3, hw + 4, hh + 5, hair.lo, 4)
		S(hx - 2, hy + 3, hw + 3, hh + 3, hair.base, 4)
	if hs == "bob":
		S(hx - 2, hy + 2, hw + 4, hh - 3, hair.lo, 5)
	if hs == "afro":
		ellipse(cx, hy + 6, hw / 2.0 + 5, 11, hair.lo)
		ellipse(cx - 1, hy + 5, hw / 2.0 + 4, 10, hair.base)
		for i in 6:
			P(hx + 2 + i * 4, hy - 3 + (i % 2), hair.hi)
	if hs == "ponytail":
		var px := hx - 3 if flip else hx + hw - 1
		S(px, hy + 4, 4, 13, hair.lo, 2)
		R(px + 1, hy + 4, 2, 11, hair.base)
	if hs == "bun":
		rdisc2(cx, hy - 2, 5, hair)

	# legs + shoes
	for side in [-1, 1]:
		var lx: int = cx - ceili(tw / 4.0) - 1 if side < 0 else cx + floori(tw / 4.0) - 1
		# chibi.js tests b.body (never set), so every chibi has 3 px legs.
		var lw := 3
		var lo := 1 if lw > 3 else 0
		R(lx - lo, fy - b.leg - 1, lw, b.leg, pants.base)
		R(lx - lo + lw - 1, fy - b.leg - 1, 1, b.leg, pants.lo)
		var sx := lx - (1 if side < 0 else 0) - lo
		R(sx, fy - 2, lw + 1, 2, shoes.base)
		R(sx, fy - 2, lw + 1, 1, shoes.hi)

	# torso + top
	S(tx, ty, tw, th, top.lo, 2)
	S(tx, ty, tw - 2, th - 1, top.base, 2)
	R(tx + 2, ty, tw - 5, 1, top.hi)
	var tt := String(top_d.get("type", "coat"))
	if tt == "tank":
		R(tx + 3, ty, tw - 6, 2, skin.base)
		R(tx + 1, ty, 2, 3, skin.base)
		R(tx + tw - 3, ty, 2, 3, skin.lo)
	if tt == "stripe":
		for y in range(ty + 2, ty + th, 2):
			R(tx + 1, y, tw - 2, 1, top.lo)
	if tt == "coat":
		for y in range(ty + 2, ty + th - 1, 3):
			P(cx - 2, y, top.lo)
			P(cx + 1, y, top.lo)
	if tt == "wrap":
		for i in th - 1:
			P(tx + 3 + i, ty + i, top.lo)
	if tt == "vest":
		var sh := tones("#fbf3e2")
		R(cx - 2, ty, 4, th - 1, sh.base)
		R(cx - 2, ty, 4, 1, sh.hi)
		P(cx + 2, ty + 3, K.gold)
		P(cx + 2, ty + 6, K.gold)
	if tt == "flannel":
		for y in range(ty + 1, ty + th - 1, 3):
			R(tx + 1, y, tw - 3, 1, top.lo)
			for x in range(tx + 2, tx + tw - 2, 3):
				R(x, ty + 1, 1, th - 2, top.lo)
	if tt == "tee":
		R(cx - 2, ty, 4, 1, skin.lo)
	if String(top_d.get("trim", "")) != "":
		var tr := tones(top_d.trim)
		R(tx + 1, ty + th - 2, tw - 2, 1, tr.base)
		R(cx, ty + 1, 1, th - 2, tr.base)

	# apron
	var apron_d: Dictionary = L.get("apron", {})
	var ap := tones(apron_d.get("color", "#9c6a42"))
	var at := String(apron_d.get("type", "none"))
	if at in ["full", "leather", "denim"]:
		S(tx + 2, ty + 2, tw - 4, th - 1, ap.lo, 1)
		S(tx + 2, ty + 2, tw - 5, th - 2, ap.base, 1)
		R(tx + 3, ty + 2, tw - 7, 1, ap.hi)
		R(tx + 2, ty, 1, 2, ap.lo)
		R(tx + tw - 3, ty, 1, 2, ap.lo)
		if at == "full":
			R(cx - 2, ty + 5, 4, 2, ap.lo)
		if at == "denim":
			R(cx - 3, ty + 4, 6, 3, ap.lo)
			P(tx + 2, ty + 2, K.gold)
			P(tx + tw - 3, ty + 2, K.gold)
		if at == "leather":
			for x in range(tx + 3, tx + tw - 3, 4):
				P(x, ty + th - 2, ap.dk)
	elif at == "waist":
		R(tx + 1, ty + th - 4, tw - 2, 1, ap.lo)
		S(tx + 2, ty + th - 3, tw - 4, 4, ap.base, 1)
		R(tx + 2, ty + th - 3, tw - 4, 1, ap.hi)
	elif at == "serape":
		var s2 := tones("#f2b632")
		for i in th:
			R(tx + 1 + i, ty + i, 4, 1, s2.base if i % 3 == 0 else ap.base)
	if _has(ex, "belt"):
		var bl := tones("#3b2414")
		R(tx, ty + th - 4, tw, 2, bl.base)
		R(cx - 1, ty + th - 4, 2, 2, K.gold)
		for i in 3:
			R(tx + 2 + i * 2, ty + th - 6, 1, 2, METAL.hi)
	if _has(ex, "pens"):
		R(cx - 3, ty + 4, 1, 3, K.redHi)
		R(cx - 2, ty + 3, 1, 4, K.tealHi)
	if _has(ex, "medal"):
		R(cx + 2, ty + 1, 1, 3, K.redHi)
		rdisc2(cx + 3, ty + 5, 2, GOLDT)
	if _has(ex, "towel"):
		R(tx + 1, ty - 1, 3, th - 1, K.l3)
		R(tx + 3, ty - 1, 1, th - 1, K.l1)

	# neckwear
	var nk: Dictionary = L.get("neck", {type = "none"})
	var nt := String(nk.get("type", "none"))
	if nt == "kerchief":
		var n := tones(nk.color)
		R(cx - 4, ty, 8, 2, n.base)
		R(cx - 2, ty + 2, 4, 1, n.base)
		P(cx - 1, ty + 3, n.lo)
		P(cx, ty + 3, n.lo)
		R(cx - 4, ty, 8, 1, n.hi)
	if nt == "scarf":
		var n := tones(nk.color)
		var n2 := tones(_or(nk.get("color2", ""), nk.color))
		R(tx + 1, ty, tw - 2, 2, n.base)
		R(tx + 1, ty, tw - 2, 1, n.hi)
		R(cx + 2, ty + 2, 3, 5, n2.base)
		R(cx + 2, ty + 6, 3, 1, n.base)
	if nt == "bowtie":
		var n := tones(nk.color)
		R(cx - 3, ty, 2, 3, n.base)
		R(cx + 1, ty, 2, 3, n.base)
		R(cx - 1, ty + 1, 2, 1, n.lo)
		P(cx - 3, ty, n.hi)
	if nt == "chain":
		for i in range(-3, 4):
			P(cx + i, ty + 2 + (1 if absi(i) < 2 else 0), K.goldHi if i % 2 else K.gold)

	# arms + hands (tool hand: right unless flipped)
	var sleeve := skin if tt == "tank" or tt == "wrap" else top
	var ay := ty + 1
	var aw: int = b.arm
	var ah := th - 3
	var tool_right := not flip
	var hand := Vector2i(-999, -999)
	for side in [-1, 1]:
		var ax: int = tx - aw + 1 if side < 0 else tx + tw - 1
		var holds: bool = ((side > 0) == tool_right) and tool != "none"
		# "fist" (the VS pose): the free arm swings out past the head and up to a clenched fist.
		if bool(L.get("fist", false)) and (side > 0) != tool_right:
			var ox: int = ax + side * 6
			R(mini(ax, ox), ay, absi(ox - ax) + aw, aw, sleeve.base)
			R(mini(ax, ox), ay + aw - 1, absi(ox - ax) + aw, 1, sleeve.lo)
			R(ox, ay - 10, aw, 10 + aw, sleeve.base)
			R(ox + (aw - 1 if side > 0 else 0), ay - 10, 1, 10 + aw, sleeve.lo)
			S(ox - 1, ay - 15, aw + 2, 5, skin.base, 1)
			R(ox - 1, ay - 11, aw + 2, 1, skin.lo)
			R(ox, ay - 13, aw, 1, skin.lo)
			continue
		if holds and raise:
			R(ax, ay - 6, aw, ah, sleeve.base)
			R(ax + (aw - 1 if side > 0 else 0), ay - 6, 1, ah, sleeve.lo)
			R(ax, ay - 8, aw, 2, skin.base)
			hand = Vector2i(ax + floori(aw / 2.0), ay - 8)
		else:
			R(ax, ay, aw, ah, sleeve.base)
			R(ax if side < 0 else ax + aw - 1, ay, 1, ah, sleeve.lo)
			if _has(ex, "guards"):
				R(ax, ay + ah - 4, aw, 3, METAL.base)
				R(ax, ay + ah - 4, aw, 1, METAL.hi)
			var mitt: bool = _has(ex, "mitt") and side < 0
			R(ax, ay + ah, aw, 2, K.red if mitt else skin.base)
			R(ax, ay + ah + 1, aw, 1, K.redLo if mitt else skin.lo)
			if holds:
				hand = Vector2i(ax + floori(aw / 2.0), ay + ah + 1)
	if _has(ex, "pads"):
		var pc := tones(L.get("pad_color", "#c98a3d"))
		for px in [tx - b.arm, tx + tw - 4]:
			S(px, ty - 1, b.arm + 4, 4, pc.lo, 1)
			R(px + 1, ty - 1, b.arm + 2, 1, pc.hi)

	# head
	R(hx - 1, hy + 8, 2, 5, skin.lo)
	R(hx + hw - 1, hy + 8, 2, 5, skin.lo)
	if _has(ex, "hoops"):
		for ox in [hx - 2, hx + hw + 1]:
			P(ox, hy + 13, K.gold)
			P(ox, hy + 15, K.gold)
			P(ox + (-1 if ox < cx else 1), hy + 14, K.goldHi)
	S(hx, hy, hw, hh, skin.lo, cut)
	S(hx, hy, hw - 1, hh - 2, skin.base, cut)
	S(hx + 3, hy + 3, 5, 3, skin.hi, 1)

	# face
	var ey := hy + _round(hh * 0.5)
	var exL := hx + _round(hw * 0.27)
	var exR := hx + hw - _round(hw * 0.27) - 2
	var facial := tones(_or(F.get("facial", ""), hair_d.get("color", "#3b2414")))
	var below := hh - (ey - hy)
	if F.beard == "full":
		S(hx + 1, ey + 3, hw - 2, below - 1, facial.lo, 4)
		S(hx + 1, ey + 3, hw - 3, below - 3, facial.base, 4)
		R(cx - 3, ey + 5, 6, 2, skin.lo)
	if F.beard == "chinstrap":
		R(hx + 1, ey + 2, 2, below - 4, facial.base)
		R(hx + hw - 4, ey + 2, 2, below - 4, facial.base)
		S(hx + 2, hy + hh - 4, hw - 5, 2, facial.base, 1)
	if F.beard == "goatee":
		R(cx - 2, ey + 7, 4, 3, facial.base)
		P(cx - 2, ey + 9, facial.lo)
	if F.beard == "stubble":
		for y in range(ey + 5, hy + hh - 3, 2):
			for x in range(hx + 3 + (y % 2), hx + hw - 4, 2):
				P(x, y, skin.lo)
	if F.get("freckles", false):
		for d in [[-2, 3], [0, 4], [1, 3]]:
			P(exL + d[0], ey + d[1], skin.lo)
			P(exR + 1 - d[0], ey + d[1], skin.lo)
	for e in [[0, exL], [1, exR]]:
		var i: int = e[0]
		var x0: int = e[1]
		if F.glasses == "patch" and i == 0:
			R(x0 - 1, ey - 1, 4, 4, INKC)
			R(hx, ey - 2, hw - 1, 1, INKC)
			continue
		if F.eyes == "sleepy":
			R(x0, ey + 1, 3, 1, INKC)
			R(x0, ey + 2, 3, 1, skin.lo)
			if F.get("lashes", false):
				P(x0 + 3 if i else x0 - 1, ey, INKC)
		elif F.eyes == "wink" and i == 1:
			P(x0, ey + 1, INKC)
			P(x0 + 1, ey, INKC)
			P(x0 + 2, ey + 1, INKC)
		elif F.eyes == "glow":
			R(x0, ey, 2, 3, K.redHi)
			P(x0, ey, K.litHi)
		elif F.eyes == "wide":
			R(x0 - 1, ey - 1, 4, 4, K.text)
			R(x0, ey, 2, 2, INKC)
		else:
			R(x0, ey, 2, 3, INKC)
			P(x0, ey, K.text)
			if F.get("lashes", false):
				P(x0 + 2 if i else x0 - 1, ey - 1, INKC)
	if F.glasses == "round":
		for x0 in [exL, exR]:
			R(x0 - 2, ey - 2, 6, 1, INKC)
			R(x0 - 2, ey + 3, 6, 1, INKC)
			R(x0 - 2, ey - 1, 1, 4, INKC)
			R(x0 + 3, ey - 1, 1, 4, INKC)
	if F.glasses == "shades":
		R(exL - 2, ey - 1, 6, 4, INKC)
		R(exR - 1, ey - 1, 6, 4, INKC)
		R(exL + 4, ey - 1, exR - exL - 5, 1, INKC)
		P(exL - 1, ey, "#5c5f66")
		P(exR, ey, "#5c5f66")
	var bw := 2 if float(F.brow) > 6 else 1
	if F.glasses != "shades":
		for e in [[0, exL], [1, exR]]:
			var i: int = e[0]
			var x0: int = e[1]
			if F.glasses == "patch" and i == 0:
				continue
			var inner := x0 + 2 if i == 0 else x0 - 1
			var outer := x0 - 1 if i == 0 else x0 + 2
			var by := ey - 3 - _round(float(F.get("raise", 0.0)) * (1 if i == 1 else 0))
			R(mini(inner, outer), by, 4, bw, hair.base)
			if float(F.angry) > 0.3:
				P(inner, by + bw, hair.base)
				P(outer, by - 1, hair.base)
	if F.blush != false:
		R(exL - 2, ey + 4, 3, 1, BLUSH)
		R(exR + 1, ey + 4, 3, 1, BLUSH)
	if F.nose == "big":
		R(cx - 1, ey + 3, 3, 2, skin.lo)
	else:
		P(cx, ey + 3, skin.lo)
	if F.get("mole", false):
		P(exR + 3, ey + 6, INKC)
	if F.get("scar", false):
		for q in 4:
			P(exL + 1 + (1 if q > 1 else 0), ey - 3 + q, "#d8a99a")
	var my := ey + 5 + (1 if F.beard == "full" else 0)
	match String(F.mouth):
		"grin":
			R(cx - 3, my, 6, 2, MOUTH)
			R(cx - 2, my, 4, 1, K.text)
		"smirk":
			R(cx - 1, my, 3, 1, INKC)
			P(cx + 2, my - 1, INKC)
		"frown":
			R(cx - 2, my, 4, 1, INKC)
			P(cx - 3, my + 1, INKC)
			P(cx + 2, my + 1, INKC)
		"snarl":
			R(cx - 3, my, 6, 2, MOUTH)
			P(cx - 2, my, K.text)
			P(cx + 1, my, K.text)
		"o":
			R(cx - 1, my, 2, 2, MOUTH)
		"flat":
			R(cx - 2, my, 4, 1, INKC)
		_:
			R(cx - 2, my + 1, 4, 1, INKC)
			P(cx - 3, my, INKC)
			P(cx + 2, my, INKC)
	match String(F.mustache):
		"handlebar":
			R(cx - 4, my - 1, 8, 1, facial.base)
			P(cx - 5, my - 2, facial.base)
			P(cx + 4, my - 2, facial.base)
			P(cx - 6, my - 3, facial.base)
			P(cx + 5, my - 3, facial.base)
		"pencil":
			R(cx - 2, my - 1, 4, 1, facial.base)
		"chevron":
			R(cx - 3, my - 2, 6, 2, facial.base)
		"walrus":
			R(cx - 4, my - 2, 8, 2, facial.base)
			R(cx - 4, my, 2, 1, facial.base)
			R(cx + 2, my, 2, 1, facial.base)

	# hair on top
	var hair_cap := func(h: int) -> void:
		S(hx - 1, hy - 1, hw + 2, h, hair.lo, cut)
		S(hx - 1, hy - 1, hw + 1, h - 1, hair.base, cut)
		R(hx + 3, hy - 1, hw - 8, 1, hair.hi)
	match hs:
		"spiky":
			hair_cap.call(6)
			for i in 5:
				var sx := hx + 1 + i * 4
				R(sx, hy - 3, 3, 2, hair.base)
				P(sx + 1, hy - 4, hair.base)
				P(sx, hy - 3, hair.hi)
		"topknot":
			hair_cap.call(5)
			rdisc2(cx, hy - 4, 4, hair)
		"slick":
			hair_cap.call(6)
			R(hx + 4, hy + 1, 8, 1, hair.hi)
		"long", "bob":
			hair_cap.call(7)
			R(hx - 1, hy + 5, 3, 8, hair.base)
			R(hx + hw - 2, hy + 5, 3, 8, hair.lo)
		"bangs":
			hair_cap.call(8)
			for x in range(hx + 2, hx + hw - 2, 3):
				P(x, hy + 7, hair.lo)
		"buzz":
			S(hx, hy, hw - 1, 4, hair.lo, cut)
			for x in range(hx + 2, hx + hw - 3, 2):
				P(x, hy + 1, hair.base)
		"curly", "afro":
			hair_cap.call(6)
			for i in 6:
				rdisc2(hx + 2 + i * 4, hy, 2, hair)
		"mohawk":
			R(hx + 2, hy + 2, hw - 5, 2, skin.lo)
			S(cx - 2, hy - 5, 5, 8, hair.lo, 1)
			R(cx - 2, hy - 5, 4, 7, hair.base)
			P(cx - 1, hy - 5, hair.hi)
		"bald":
			R(hx + 5, hy + 1, 5, 1, skin.hi)
		"ponytail", "bun", "short":
			hair_cap.call(5)

	# hat
	match String(H.type):
		"toque":
			var ph := 7 + _round(float(H.h) * 12)
			for d in [[-6, 6], [6, 6], [0, 7]]:
				ellipse(cx + d[0], hy - ph + 6, d[1], ph / 2.0 + 1, hc.lo)
			for d in [[-6, 6], [6, 6], [0, 7]]:
				ellipse(cx + d[0] - 1, hy - ph + 5, d[1] - 1, ph / 2.0, hc.base)
			ellipse(cx - 5, hy - ph + 2, 3, 2, hc.hi)
			S(hx, hy - 1, hw, 5, hb.lo, 1)
			S(hx, hy - 1, hw - 1, 4, hb.base, 1)
			R(hx + 1, hy - 1, hw - 3, 1, hb.hi)
			if H.get("knot", false):
				R(hx + hw - 1, hy, 3, 2, hb.base)
				P(hx + hw + 1, hy + 2, hb.lo)
		"headband":
			R(hx - 1, hy + 3, hw + 2, 3, hc.base)
			R(hx - 1, hy + 3, hw + 2, 1, hc.hi)
			for q in 6:
				R(hx - 2 - q, hy + 4 + _round(q * 0.6), 2, 2, hc.lo)
		"bandana":
			S(hx - 1, hy - 2, hw + 2, 8, hc.lo, 4)
			S(hx - 1, hy - 2, hw + 1, 7, hc.base, 4)
			R(hx + 4, hy - 2, hw - 9, 1, hc.hi)
			for i in 4:
				P(hx + 3 + i * 5, hy + 1 + (i % 2), hb.base)
			R(hx + hw, hy + 3, 3, 2, hc.base)
			R(hx + hw + 1, hy + 5, 2, 3, hc.lo)
		"paper":
			for j in 7:
				R(hx + 1 + floori(j / 2.0), hy - 6 + j, hw - 2 - 2 * floori(j / 2.0) - (2 if j < 2 else 0), 1, hc.hi if j == 0 else hc.base)
			R(hx, hy, hw, 2, hb.base)
			R(hx, hy + 1, hw, 1, hb.lo)
		"hairnet":
			S(hx - 1, hy - 2, hw + 2, 7, hc.lo, cut)
			for y in range(hy - 1, hy + 4, 2):
				for x in range(hx + posmod(y, 2), hx + hw, 2):
					P(x, y, hc.base)
		"cap":
			S(hx - 1, hy - 3, hw + 1, 7, hc.lo, 4)
			S(hx - 1, hy - 3, hw, 6, hc.base, 4)
			R(hx + 3, hy - 3, hw - 8, 1, hc.hi)
			var bx := hx - 6 if flip else hx + hw - 4
			R(bx, hy + 2, 10, 2, hb.base)
			R(bx, hy + 3, 10, 1, hb.lo)
			P(cx, hy - 3, hb.base)
		"beret":
			ellipse(cx - 2, hy, hw / 2.0 + 3, 4, hc.lo)
			ellipse(cx - 3, hy - 1, hw / 2.0 + 2, 3, hc.base)
			R(cx - 1, hy - 5, 2, 2, hc.lo)
			R(cx - 6, hy - 3, 6, 1, hc.hi)
		"sombrero":
			ellipse(cx, hy + 1, hw / 2.0 + 9, 3, hc.lo)
			ellipse(cx, hy, hw / 2.0 + 8, 2, hc.base)
			S(cx - 6, hy - 9, 12, 10, hc.lo, 4)
			S(cx - 6, hy - 9, 11, 9, hc.base, 4)
			R(cx - 6, hy - 2, 12, 2, hb.base)
			R(cx - 3, hy - 9, 5, 1, hc.hi)
		"cowboy":
			var cbw := hw / 2.0 + 8
			R(cx - cbw, hy, cbw * 2, 2, hc.lo)
			R(cx - cbw, hy, cbw * 2, 1, hc.base)
			R(cx - cbw - 1, hy - 2, 3, 2, hc.base)
			R(cx + cbw - 2, hy - 2, 3, 2, hc.base)
			S(cx - 6, hy - 6, 12, 7, hc.lo, 2)
			S(cx - 6, hy - 6, 11, 6, hc.base, 2)
			R(cx - 1, hy - 6, 2, 2, hc.lo)
			R(cx - 6, hy - 2, 12, 1, hb.base)
		"beanie":
			S(hx - 1, hy - 5, hw + 2, 9, hc.lo, 6)
			S(hx - 1, hy - 5, hw + 1, 8, hc.base, 6)
			for x in range(hx + 1, hx + hw, 2):
				R(x, hy - 3, 1, 5, hc.lo)
			R(hx - 1, hy + 1, hw + 2, 3, hb.base)
			R(hx - 1, hy + 1, hw + 2, 1, hb.hi)
	if _has(ex, "crown"):
		for i in 3:
			R(cx - 4 + i * 3, hy - 5 - (1 if i == 1 else 0), 2, 3, K.gold)
		R(cx - 4, hy - 3, 9, 1, K.goldLo)

	if hand.x != -999:
		_tool(tool, hand.x, hand.y, 1 if tool_right else -1, float(L.get("scale_tool", 1.0)), _has(ex, "fire_tool"))

	if _has(ex, "steam"):
		for d in [[-8, -4], [9, -6], [-11, -9]]:
			var sx: float = (hx if d[0] < 0 else hx + hw) + d[0] / 3.0
			ellipse(sx, hy + d[1], 2, 2, K.l1)
			P(sx - 1, hy + d[1] - 1, K.l3)


static func _sat(c: Color) -> float:
	var mx := maxf(c.r, maxf(c.g, c.b))
	var mn := minf(c.r, minf(c.g, c.b))
	var l := (mx + mn) / 2.0
	if mx == mn:
		return 0.0
	var d := mx - mn
	return d / (2.0 - mx - mn) if l > 0.5 else d / (mx + mn)


static func _light(c: Color) -> float:
	return (maxf(c.r, maxf(c.g, c.b)) + minf(c.r, minf(c.g, c.b))) / 2.0


static func _rage_flames(cx: int, fy: int, b: Dictionary, hy: int) -> void:
	var tongue := func(x0: float, h: int, w: float, lean: float) -> void:
		for layer in [[K.redLo, 0, 1.0], [K.red, 1, 0.92], [K.lit, 2, 0.7], [K.litHi, 3, 0.38]]:
			var hh := _round(h * float(layer[2]))
			for j in hh:
				var t := float(j) / h
				var half := maxf(0.0, w * sqrt(1.0 - t) * ((0.8 + t) if t < 0.15 else 1.0) - float(layer[1]))
				if half < 0.5:
					continue
				var xc := x0 + lean * t * t * h * 0.5 + sin(t * 5.0 + x0) * 0.8
				R(_round(xc - half), fy - 1 - j, maxi(1, _round(half * 2.0)), 1, layer[0])
	var span: float = b.tw / 2.0 + b.arm + 3
	var tall := fy - hy
	for f in [[-span, 0.55, 5, -1.0], [-span * 0.55, 0.8, 6, -0.6], [0.0, 0.95, 7, 0.3], [span * 0.55, 0.75, 6, 0.6], [span, 0.5, 5, 1.0]]:
		tongue.call(cx + f[0], _round(tall * f[1]), float(f[2]), float(f[3]))
	for e in [[-span - 3, 0.7], [span + 2, 0.62], [-4.0, 1.05], [span * 0.4, 0.98]]:
		P(_round(cx + e[0]), _round(fy - tall * e[1]), K.litHi)


static func _tool(tool: String, hx: int, hy: int, dir: int, k: float, fire: bool) -> void:
	var up := func(length: int, c: Dictionary) -> Vector2i:
		for i in length:
			P(hx + dir * floori(i / 4.0), hy - i, c.hi if i % 4 == 0 else c.base)
		return Vector2i(hx + dir * floori((length - 1) / 4.0), hy - length)
	match tool:
		"spoon", "ladle":
			var p: Vector2i = up.call(8, METAL)
			ellipse(p.x + dir, p.y - 2, 3 if tool == "ladle" else 2, 3, METAL.lo)
			ellipse(p.x + dir - 0.5, p.y - 2.5, 2 if tool == "ladle" else 1.5, 2, METAL.hi)
		"spatula":
			var p: Vector2i = up.call(6, WOODC)
			S(p.x - 1, p.y - 6, 4, 6, METAL.base, 1)
			R(p.x - 1, p.y - 6, 4, 1, METAL.hi)
		"whisk":
			var p: Vector2i = up.call(5, METAL)
			ellipse(p.x, p.y - 4, 3, 5, METAL.lo)
			for j in 8:
				P(p.x - 2, p.y - 1 - j, METAL.hi)
				P(p.x + 2, p.y - 1 - j, METAL.base)
				P(p.x, p.y - 1 - j, METAL.hi)
		"fork":
			var p: Vector2i = up.call(7, METAL)
			R(p.x - 2, p.y - 1, 5, 1, METAL.base)
			for dx in [-2, 0, 2]:
				R(p.x + dx, p.y - 5, 1, 4, METAL.hi)
		"tongs":
			for i in 10:
				P(hx - 1 + dir * floori(i / 5.0), hy - i, METAL.base)
				P(hx + 1 + dir * floori(i / 3.0), hy - i, METAL.hi)
		"skewers":
			for dx in [-2, 1]:
				for i in 12:
					P(hx + dx, hy - i, WOODC.hi)
				for s in [[3, K.red], [6, K.sage], [9, K.litLo]]:
					R(hx + dx - 1, hy - s[0] - 1, 3, 2, s[1])
		"knife":
			R(hx, hy - 2, 2, 3, IRONC.base)
			S(hx - (1 if dir < 0 else 0), hy - 9, 3, 7, METAL.base, 1)
			R(hx, hy - 9, 1, 7, METAL.hi)
		"cleaver":
			var bw := _round(8 * k)
			var bh := _round(6 * k)
			var bx := hx - 1 if dir > 0 else hx - bw + 2
			R(hx, hy - 4, 2, 5, IRONC.base)
			S(bx, hy - 4 - bh, bw, bh, METAL.base, 1)
			R(bx, hy - 4 - bh, bw, 1, METAL.hi)
			R(bx, hy - 5, bw, 1, METAL.lo)
			if fire:
				for i in range(0, bw, 2):
					P(bx + i, hy - 5 - bh - 1, K.lit)
					P(bx + i + 1, hy - 5 - bh - 2, K.redHi)
		"wok", "pan":
			var wx := hx + 1 if dir > 0 else hx - 13
			R(hx - 2 if dir > 0 else hx, hy - 1, 4, 2, IRONC.lo)
			ellipse(wx + 6, hy, 7, 3 if tool == "wok" else 2, IRONC.lo)
			ellipse(wx + 6, hy - 1, 6, 2, IRONC.base)
			R(wx + 2, hy - 2, 5, 1, IRONC.hi)
			if tool == "wok":
				for s in [[3, K.sage], [6, K.red], [8, K.litLo]]:
					P(wx + s[0], hy - 2, s[1])
		"sauce":
			var bx := hx - 1 if dir > 0 else hx - 2
			S(bx, hy - 8, 4, 9, K.red, 1)
			R(bx, hy - 8, 4, 1, K.redHi)
			R(bx + 3, hy - 7, 1, 7, K.redLo)
			R(bx + 1, hy - 11, 2, 3, K.l2)
			R(bx, hy - 5, 4, 2, K.l3)
		"dough":
			rdisc2(hx, hy - 4, 5, {base = K.l3, hi = K.text, lo = K.l1})
		"peel":
			var p: Vector2i = up.call(10, WOODC)
			S(p.x - 3, p.y - 7, 7, 7, WOODC.base, 2)
			R(p.x - 2, p.y - 7, 5, 1, WOODC.hi)
		"rollingpin":
			R(hx - 5, hy - 2, 11, 3, WOODC.base)
			R(hx - 5, hy - 2, 11, 1, WOODC.hi)
			R(hx - 7, hy - 1, 2, 1, WOODC.lo)
			R(hx + 6, hy - 1, 2, 1, WOODC.lo)
		"piping":
			var px := hx - 1 if dir > 0 else hx - 4
			for j in 9:
				R(px + floori(j / 3.0), hy - 9 + j, maxi(1, 5 - floori(j / 2.0)), 1, K.l1 if j < 2 else K.l3)
			P(px + 2, hy + 1, K.m2)


## The part of the texture to show: "full" = the whole drawn chibi (its used rect), "bust" = from
## the top down to mid-torso.
static func frame(L: Dictionary, framing := "full") -> Rect2:
	var img := texture(L).get_image()
	var used := img.get_used_rect()
	if framing != "bust":
		return Rect2(used)
	var b: Dictionary = BODY.get(L.get("body", "normal"), BODY.normal)
	var bottom: int = FEET.y - b.leg - floori(b.th * 0.35)
	var half := maxi(FEET.x - used.position.x, used.end.x - FEET.x)
	return Rect2(FEET.x - half, used.position.y, half * 2, bottom - used.position.y)
