extends SceneTree
## Makes the card-back template from a 62x86 card frame: same rim and silhouette, no side tab,
## and the whole inside turned into one teal "art window" (with a 1-pixel dark border) so
## compose_card.gd can bake a back design into it.
##
## godot --headless --path godot --script res://tools/make_back_template.gd -- <frame.png> <out.png>

const WINDOW := Color("#2f6774")
const INK := Color("#100401")
## Rows where the side tab (and its shadow on the rim) sits, the first column right of the
## inside, and a plain rim row to copy over them.
const TAB_ROWS := Vector2i(5, 80)
const TAB_X := 55
const PLAIN_ROW := 60
## The inside of the rim (inclusive), card pixels.
const INSIDE := Rect2i(4, 4, 51, 77)


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2:
		push_error("usage: -- <frame.png> <out.png>")
		quit(1)
		return
	var img := Image.load_from_file(args[0])
	img.convert(Image.FORMAT_RGBA8)
	# Side tab off: the right rim becomes one plain rim column all the way down.
	for y in range(TAB_ROWS.x, TAB_ROWS.y + 1):
		for x in range(TAB_X, img.get_width()):
			img.set_pixel(x, y, img.get_pixel(x, PLAIN_ROW))
	# Inside: dark 1-pixel border, teal window; the rim's rounded inner corners stay.
	var x0 := INSIDE.position.x
	var y0 := INSIDE.position.y
	var x1 := INSIDE.end.x - 1
	var y1 := INSIDE.end.y - 1
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			if y == y0 and (x == x0 or x == x1):
				continue
			var edge := x == x0 or x == x1 or y == y0 or y == y1
			img.set_pixel(x, y, INK if edge else WINDOW)
	var err := img.save_png(args[1])
	print("saved %s err=%d" % [args[1], err])
	quit(0 if err == OK else 1)
