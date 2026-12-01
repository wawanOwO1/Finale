extends SceneTree
# assemble <out> <root> <spec.txt>   spec lines: file cx cy width   (bg/ files: full frame)
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var root := a[1]
	var canvas := Image.create(1920, 1080, false, Image.FORMAT_RGBA8)
	for line in FileAccess.get_file_as_string(a[2]).split("\n", false):
		var p := line.split(" ", false)
		var im := Image.load_from_file(root + "/" + p[0]); im.convert(Image.FORMAT_RGBA8)
		if p.size() == 1:
			im.resize(1920, 1080, Image.INTERPOLATE_NEAREST)
			canvas.blend_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), Vector2i.ZERO)
			continue
		var w := int(p[3]); var h := maxi(1, int(im.get_height() * w / float(im.get_width())))
		im.resize(w, h, Image.INTERPOLATE_NEAREST)
		canvas.blend_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), Vector2i(int(p[1]) - w / 2, int(p[2]) - h / 2))
	canvas.save_png(a[0])
	quit()
