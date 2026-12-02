extends SceneTree
## Turns an AI-generated pixel-art picture (big, white background, blurry grid) into a small
## game icon: background -> transparent, crop to the subject, downscale, hard alpha edge.
##
## godot --headless --path godot --script res://tools/pixelize_icon.gd -- <in.png> <out.png> [size]
## `size` defaults to 64 (the icon is size x size, subject centered with a small margin).

## Pixels this close to white and connected to the image border count as background.
const BG_TOLERANCE := 0.12
## Enclosed leftovers (gaps between leaves, antialias fringe) that the flood fill cannot reach:
## any grayish-white pixel (light, almost no saturation) is background too.
const SPECK_MIN_LIGHT := 0.7
const SPECK_MAX_SAT := 0.08
## The dark outline color; transparent pixels carry it so the downscaled edge has no white halo.
const OUTLINE := Color("#2b1210")
## Empty border around the subject, as a fraction of the cropped square.
const MARGIN := 0.05


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2:
		push_error("usage: -- <in.png> <out.png> [size]")
		quit(1)
		return
	var size := int(args[2]) if args.size() > 2 else 64
	var img := Image.load_from_file(args[0])
	if img == null:
		push_error("cannot load %s" % args[0])
		quit(1)
		return
	img.convert(Image.FORMAT_RGBA8)
	_remove_background(img)
	img = _crop_square(img)
	img.resize(size, size, Image.INTERPOLATE_TRILINEAR)
	_harden_alpha(img)
	var err := img.save_png(args[1])
	print("saved %s (%dx%d) err=%d" % [args[1], size, size, err])
	quit(0 if err == OK else 1)


func _is_bg(c: Color) -> bool:
	return c.r >= 1.0 - BG_TOLERANCE and c.g >= 1.0 - BG_TOLERANCE and c.b >= 1.0 - BG_TOLERANCE


## Flood fill from the border through near-white pixels; they become transparent outline-color.
func _remove_background(img: Image) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var seen := PackedByteArray()
	seen.resize(w * h)
	var stack: Array[Vector2i] = []
	for x in w:
		stack.append(Vector2i(x, 0))
		stack.append(Vector2i(x, h - 1))
	for y in h:
		stack.append(Vector2i(0, y))
		stack.append(Vector2i(w - 1, y))
	while not stack.is_empty():
		var p: Vector2i = stack.pop_back()
		if p.x < 0 or p.y < 0 or p.x >= w or p.y >= h:
			continue
		var i := p.y * w + p.x
		if seen[i] == 1 or not _is_bg(img.get_pixelv(p)):
			continue
		seen[i] = 1
		img.set_pixelv(p, Color(OUTLINE, 0.0))
		stack.append(p + Vector2i.RIGHT)
		stack.append(p + Vector2i.LEFT)
		stack.append(p + Vector2i.DOWN)
		stack.append(p + Vector2i.UP)
	for y in h:
		for x in w:
			var c := img.get_pixel(x, y)
			if c.a > 0.0 and c.s <= SPECK_MAX_SAT and c.v >= SPECK_MIN_LIGHT:
				img.set_pixel(x, y, Color(OUTLINE, 0.0))


## Crops to the opaque pixels and pads to a centered square with MARGIN.
func _crop_square(img: Image) -> Image:
	var box := img.get_used_rect()
	var side := int(ceil(maxf(box.size.x, box.size.y) * (1.0 + MARGIN * 2.0)))
	var out := Image.create(side, side, false, Image.FORMAT_RGBA8)
	out.fill(Color(OUTLINE, 0.0))
	out.blit_rect(img, box, Vector2i((side - box.size.x) / 2, (side - box.size.y) / 2))
	return out


## Pixel art has no soft edges: alpha is either 0 or 1.
func _harden_alpha(img: Image) -> void:
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			c.a = 1.0 if c.a >= 0.5 else 0.0
			img.set_pixel(x, y, c)
