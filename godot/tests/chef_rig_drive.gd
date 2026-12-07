extends SceneTree
## Draws the 2D chef rig (ChefRig2D / ChefPortrait): the named cast, a row of grunts, a grunt from
## Lv 1 to 7, and pixelated portraits. Saves a screenshot per sheet and checks nothing errors.
## Run (needs a window):  godot --path godot --resolution 1600x900 --script res://tests/chef_rig_drive.gd -- <out_dir>

const PORTRAIT := preload("res://scenes/ui/chef_portrait.tscn")
var out_dir := ""


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else OS.get_user_data_dir()
	DirAccess.make_dir_recursive_absolute(out_dir)
	var bg := ColorRect.new()
	bg.color = Color("#e98a3c")
	bg.size = Vector2(1600, 900)
	root.add_child(bg)
	var named := ["apis", "tony", "rosa", "marco", "elodie", "bruno", "bruno_rage"]
	var looks: Array = named.map(func(id: String) -> Dictionary: return ChefLook.named(id))
	await _sheet("rig_named", looks, 1)
	var grunts: Array = []
	for i in 7:
		grunts.append(GruntGen.look(GruntGen.roll(1000 + i * 37, 1 + i), 1 + i))
	await _sheet("rig_grunts", grunts, 1)
	var g := GruntGen.roll(4242, 1)
	var ladder: Array = []
	for l in range(1, 8):
		ladder.append(GruntGen.look(g, l))
	await _sheet("rig_levels", ladder, 1)
	await _sheet("rig_pixel", grunts, 4)
	print("CHEF RIG DRIVE: done")
	quit(0)


func _sheet(name: String, looks: Array, pixel: int) -> void:
	var nodes: Array[Node] = []
	for i in looks.size():
		var p: ChefPortrait = PORTRAIT.instantiate()
		p.pixel_size = pixel
		p.position = Vector2(10 + i * 226, 40)
		p.size = Vector2(220, 380)
		root.add_child(p)
		p.show_look(looks[i], "full")
		nodes.append(p)
		var b: ChefPortrait = PORTRAIT.instantiate()
		b.pixel_size = pixel
		b.position = Vector2(10 + i * 226, 470)
		b.size = Vector2(220, 260)
		root.add_child(b)
		b.show_look(looks[i], "bust", true)
		nodes.append(b)
	for _i in 6:
		await process_frame
	root.get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
	for n in nodes:
		n.queue_free()
	await process_frame
