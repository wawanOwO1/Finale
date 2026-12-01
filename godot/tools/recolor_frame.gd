extends SceneTree
## Makes a tag-colored card frame from the purple Technique frame: every purple/violet pixel
## (name-banner trim, side tab) takes the tag color, keeping its relative light/dark shading.
## Everything else (cream rim, dark body, teal art window) stays pixel-identical, so the
## layout and compose_card.gd keep working.
##
## godot --headless --path godot --script res://tools/recolor_frame.gd -- <in.png> <out.png> <#rrggbb>

## Brightness of the frame's base purple (#735f9d); shades are scaled relative to it.
const BASE_V := 0.62


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 3:
		push_error("usage: -- <in.png> <out.png> <#rrggbb>")
		quit(1)
		return
	var img := Image.load_from_file(args[0])
	if img == null:
		push_error("cannot load %s" % args[0])
		quit(1)
		return
	img.convert(Image.FORMAT_RGBA8)
	var tag := Color(args[2])
	var n := 0
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if _is_purple(c):
				var v := clampf(tag.v * c.v / BASE_V, 0.0, 1.0)
				img.set_pixel(x, y, Color.from_hsv(tag.h, tag.s, v, c.a))
				n += 1
	var err := img.save_png(args[1])
	print("saved %s (%d pixels recolored) err=%d" % [args[1], n, err])
	quit(0 if err == OK else 1)


## Purple, violet and the tab's pink highlight (hue 216-353 degrees), not the dark outline.
func _is_purple(c: Color) -> bool:
	return c.a > 0.5 and c.s > 0.2 and c.v > 0.25 and c.h > 0.6 and c.h < 0.98
