extends SceneTree
# Usage (after --):
#   crop <src> <out> <x> <y> <w> <h>
#   key <src> <out_base> [split]      magenta -> alpha, trim; split = one file per blob (out_base_1.png ...)
#   sheet <out> <cols> <cell> <png...> contact sheet on a checkerboard

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	match a[0]:
		"crop":
			var im := Image.load_from_file(a[1])
			im.convert(Image.FORMAT_RGBA8)
			im.get_region(Rect2i(int(a[3]), int(a[4]), int(a[5]), int(a[6]))).save_png(a[2])
		"key":
			_key(a[1], a[2], a.size() > 3 and a[3] == "split")
		"sheet":
			_sheet(a[1], int(a[2]), int(a[3]), a.slice(4))
		"bgkey":
			# bgkey <src> <out> [x0,y0,x1,y1 ...] : erase rects (fractions), key magenta, keep full size
			var im := Image.load_from_file(a[1])
			im.convert(Image.FORMAT_RGBA8)
			var W := im.get_width(); var Hh := im.get_height()
			for r in a.slice(3):
				var f := r.split_floats(",")
				im.fill_rect(Rect2i(int(f[0] * W), int(f[1] * Hh), int((f[2] - f[0]) * W), int((f[3] - f[1]) * Hh)), Color(1, 0, 1))
			im.save_png(a[2] + ".tmp.png")
			_key(a[2] + ".tmp.png", a[2], false, false)
			DirAccess.remove_absolute(a[2] + ".tmp.png")
	quit()

func _is_bg(r: float, g: float, b: float) -> float:
	# 1 = pure magenta background, 0 = keep
	var d := Vector3(r - 1.0, g, b - 1.0).length()
	if d < 0.30: return 1.0
	var k := 0.0
	if d < 0.55 and r > 0.55 and b > 0.55 and g < 0.45: k = clampf((0.55 - d) / 0.25, 0.0, 1.0)
	# magenta haze blended over dark pixels (purple fringe): r and b both well above g, r close to b
	var m := minf(r, b) - g
	if m > 0.18 and absf(r - b) < 0.22: k = maxf(k, clampf((m - 0.18) / 0.30, 0.0, 1.0))
	return k

func _key(src: String, out_base: String, split: bool, trim := true) -> void:
	var im := Image.load_from_file(src)
	im.convert(Image.FORMAT_RGBA8)
	var w := im.get_width()
	var h := im.get_height()
	var d := im.get_data()
	var mask := PackedByteArray()
	mask.resize(w * h)
	for i in w * h:
		var r := d[i * 4] / 255.0
		var g := d[i * 4 + 1] / 255.0
		var b := d[i * 4 + 2] / 255.0
		var k := _is_bg(r, g, b)
		if k >= 1.0:
			d[i * 4 + 3] = 0
		else:
			if k > 0.0:
				# despill: pull magenta tint out of edge pixels
				var m := minf(r, b)
				d[i * 4] = int(clampf(r - (m - g) * k, 0, 1) * 255)
				d[i * 4 + 2] = int(clampf(b - (m - g) * k, 0, 1) * 255)
				d[i * 4 + 3] = int((1.0 - k) * 255)
			mask[i] = 1
	im = Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, d)
	var boxes: Array[Rect2i] = []
	if not trim:
		im.save_png(out_base)
		print("%s full %dx%d" % [out_base.get_file(), w, h])
		return
	if split:
		boxes = _blobs(mask, w, h)
	else:
		var u := im.get_used_rect()
		if u.size.x > 0: boxes.append(u)
	var n := 0
	for r in boxes:
		n += 1
		var path := out_base + ("_%d.png" % n if split else ".png")
		im.get_region(r).save_png(path)
		print("%s %dx%d at %d,%d" % [path.get_file(), r.size.x, r.size.y, r.position.x, r.position.y])

func _blobs(mask: PackedByteArray, w: int, h: int) -> Array[Rect2i]:
	var seen := PackedByteArray()
	seen.resize(w * h)
	var out: Array[Rect2i] = []
	for start in w * h:
		if mask[start] == 0 or seen[start] == 1: continue
		var stack := PackedInt32Array([start])
		seen[start] = 1
		var x0 := w; var y0 := h; var x1 := 0; var y1 := 0; var cnt := 0
		while stack.size() > 0:
			var p := stack[stack.size() - 1]
			stack.resize(stack.size() - 1)
			var px := p % w; var py := p / w
			cnt += 1
			x0 = mini(x0, px); y0 = mini(y0, py); x1 = maxi(x1, px); y1 = maxi(y1, py)
			for q in [p - 1, p + 1, p - w, p + w]:
				if q < 0 or q >= w * h: continue
				if abs(q % w - px) > 1: continue
				if mask[q] == 1 and seen[q] == 0:
					seen[q] = 1
					stack.append(q)
		if cnt > 600:
			out.append(Rect2i(x0, y0, x1 - x0 + 1, y1 - y0 + 1))
	# merge boxes that touch (with padding) so glows / small parts stay with their sprite
	var merged := true
	while merged:
		merged = false
		for i in out.size():
			for j in range(i + 1, out.size()):
				if out[i].grow(10).intersects(out[j]):
					out[i] = out[i].merge(out[j])
					out.remove_at(j)
					merged = true
					break
			if merged: break
	out.sort_custom(func(a, b): return a.position.x < b.position.x if absi(a.position.y - b.position.y) < 80 else a.position.y < b.position.y)
	return out

func _sheet(out: String, cols: int, cell: int, files: PackedStringArray) -> void:
	var rows := int(ceil(files.size() / float(cols)))
	var lab := 0
	var sh := Image.create(cols * cell, rows * cell, false, Image.FORMAT_RGBA8)
	for y in sh.get_height():
		for x in sh.get_width():
			var c := ((x / 16) + (y / 16)) % 2 == 0
			sh.set_pixel(x, y, Color(0.30, 0.30, 0.34) if c else Color(0.22, 0.22, 0.26))
	for i in files.size():
		var im := Image.load_from_file(files[i])
		im.convert(Image.FORMAT_RGBA8)
		var s := minf(1.0, (cell - 12) / float(maxi(im.get_width(), im.get_height())))
		im.resize(maxi(1, int(im.get_width() * s)), maxi(1, int(im.get_height() * s)), Image.INTERPOLATE_NEAREST)
		var ox := (i % cols) * cell + (cell - im.get_width()) / 2
		var oy := (i / cols) * cell + (cell - im.get_height()) / 2
		sh.blend_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), Vector2i(ox, oy))
	sh.save_png(out)
