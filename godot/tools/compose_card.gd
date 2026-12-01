extends SceneTree
## Builds a full card sprite: a pixel card frame with a big AI illustration baked into its art window.
## The frame's lower text panel stays empty; Godot draws name, cost, type, text and Quality on top.
##
## godot --headless --path godot --script res://tools/compose_card.gd -- <frame.png> <art.png> <out.png>
##
## The art window is found in the frame by its flat teal fill (#2f6f7a-ish). The illustration is
## center-cropped to the window's aspect, downscaled to the window size and pasted onto the teal
## pixels only, so the window's own outline and rounded corners stay.


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 3:
		push_error("usage: -- <frame.png> <art.png> <out.png>")
		quit(1)
		return
	var frame := Image.load_from_file(args[0])
	var art := Image.load_from_file(args[1])
	if frame == null or art == null:
		push_error("cannot load frame or art")
		quit(1)
		return
	frame.convert(Image.FORMAT_RGBA8)
	art.convert(Image.FORMAT_RGBA8)

	var win := _window_rect(frame)
	if win.size.x < 4 or win.size.y < 4:
		push_error("no teal art window found in %s" % args[0])
		quit(1)
		return
	var pic := _cover(art, win.size)
	for y in win.size.y:
		for x in win.size.x:
			var p := win.position + Vector2i(x, y)
			if _is_window(frame.get_pixelv(p)):
				var c := pic.get_pixel(x, y)
				c.a = 1.0
				frame.set_pixelv(p, c)
	var err := frame.save_png(args[2])
	print("saved %s window=%s err=%d" % [args[2], win, err])
	quit(0 if err == OK else 1)


## The frame's teal art-window fill.
func _is_window(c: Color) -> bool:
	return c.a > 0.5 and c.r < 0.25 and c.g > c.r + 0.12 and c.b > c.r + 0.15 and c.g > 0.3


func _window_rect(img: Image) -> Rect2i:
	var lo := Vector2i(img.get_width(), img.get_height())
	var hi := Vector2i(-1, -1)
	for y in img.get_height():
		for x in img.get_width():
			if _is_window(img.get_pixel(x, y)):
				lo = Vector2i(mini(lo.x, x), mini(lo.y, y))
				hi = Vector2i(maxi(hi.x, x), maxi(hi.y, y))
	return Rect2i(lo, hi - lo + Vector2i.ONE) if hi.x >= 0 else Rect2i()


## Center-crops `src` to the aspect of `size`, then shrinks it to exactly `size`.
func _cover(src: Image, size: Vector2i) -> Image:
	var want := float(size.x) / size.y
	var w := src.get_width()
	var h := src.get_height()
	var crop := Rect2i(0, 0, w, h)
	if float(w) / h > want:
		crop.size.x = int(round(h * want))
		crop.position.x = (w - crop.size.x) / 2
	else:
		crop.size.y = int(round(w / want))
		crop.position.y = (h - crop.size.y) / 2
	var out := src.get_region(crop)
	out.resize(size.x, size.y, Image.INTERPOLATE_TRILINEAR)
	return out
