extends SceneTree
## The trailer's own pictures, drawn with the game's parts: the text cards on the tablecloth, the FINALE
## ending (the title's logo) and the captions laid over the gameplay. Music and cutting:
## tools/trailer/make_trailer.sh. Words land on the beat of the battle song (128 BPM).
##   ... --write-movie <out.avi> --script res://tests/trailer/trailer_cards.gd -- cards
##   ... --script res://tests/trailer/trailer_cards.gd -- captions <out_dir>

const BEAT := 60.0 / 128.0
const G := 3.0
const GOLD := {base = Color("#d9a23e"), hi = Color("#f0c56a"), lo = Color("#a06e2b")}
const CREAM := {base = Color("#f0e2c8"), hi = Color("#fff4dc"), lo = Color("#c3a284")}
const RED := {base = Color("#d9675c"), hi = Color("#f09a8c"), lo = Color("#a24c43")}

## mark, cloth color, rows of [text, tone, k, beat it lands on].
const CARDS := [
	["card_duel", "#5c2c26", [["COOKING", "cream", 14, 0.0], ["IS A DUEL", "gold", 14, 1.0]]],
	["card_greedy", "#5c3a12", [["GET", "cream", 14, 0.0], ["GREEDY", "gold", 18, 1.0]]],
	["card_serve", "#4a1c34", [["SERVE YOUR", "cream", 12, 0.0], ["MASTERPIECE", "gold", 12, 1.0]]],
]
## file name -> text.
const CAPTIONS := {
	stack = "STACK INGREDIENTS",
	chain = "CHAIN RECIPES",
	multiply = "MULTIPLY THE DAMAGE",
	burn = "JUST DON'T BURN IT",
	rivals = "BEAT EVERY RIVAL",
	flow = "BEND THE RULES",
	deck = "BUILD YOUR DECK",
	books = "LEARN NEW DISHES",
	kitchens = "PICK YOUR KITCHEN",
	season = "SURVIVE THE SEASON",
	gauntlet = "OR RUN THE GAUNTLET",
}

var layer: CanvasLayer
var cloth: ColorRect
var stage: Control


## Same muted stings as the shots.
const TRAILER_MUTED: PackedStringArray = preload("res://tests/trailer/trailer_shots.gd").TRAILER_MUTED

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	await process_frame
	AudioServer.set_bus_mute(AudioServer.get_bus_index(&"Music"), true)
	AudioServer.set_bus_mute(AudioServer.get_bus_index(&"SFX"), false)
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(&"SFX"), 0.0)
	# Only the edit's song is musical: in-game songs (Music bus) and the stings that are melodies stay out.
	var audio := root.get_node("Audio")
	audio.muted_keys = TRAILER_MUTED
	# The game re-applies the player's volumes when its menus load (pause menu): keep Music muted every frame.
	process_frame.connect(func() -> void: AudioServer.set_bus_mute(AudioServer.get_bus_index(&"Music"), true))
	audio.sound_played.connect(func(k: String) -> void: print("SND %s %.3f" % [k, get_frame() / 60.0]))
	if args.size() > 1 and args[0] == "captions":
		await _captions(args[1])
	else:
		await _movie()
	quit()


func _movie() -> void:
	var town: Node = load("res://scenes/ui/town/town.tscn").instantiate()
	var mat: ShaderMaterial = (town.get_node("%Cloth") as ColorRect).material
	layer = CanvasLayer.new()
	root.add_child(layer)
	cloth = ColorRect.new()
	cloth.material = mat
	cloth.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(cloth)
	stage = Control.new()
	stage.size = Vector2(1920, 1080)
	stage.pivot_offset = stage.size / 2.0
	layer.add_child(stage)
	for c: Array in CARDS:
		await _card(c)
	await _finale(town)
	town.free()


# ================================================================ cards

func _card(c: Array) -> void:
	_clear()
	(cloth.material as ShaderMaterial).set_shader_parameter("base", Color(c[1]))
	_mark(c[0])
	var rows: Array = c[2]
	var total := 0.0
	for r: Array in rows:
		total += (5 * r[2] + 10) * G
	var y := (1080.0 - total) / 2.0
	var t := 0.0
	for r: Array in rows:
		await _wait(r[3] * BEAT - t)
		t = r[3] * BEAT
		var w := _word(r[0], {cream = CREAM, gold = GOLD}[r[1]], r[2])
		w.position = Vector2((1920.0 - w.size.x) / 2.0, y)
		y += (5 * r[2] + 10) * G
		_slam(w)
	await _wait(5.0 * BEAT - t)


# ================================================================ the ending

## Beats: 0-2 the letters fall into the ribbon, 3 the slam (light, confetti, the cast jumps in),
## 6 the tagline, 8 the call to play.
func _finale(town: Node) -> void:
	_clear()
	(cloth.material as ShaderMaterial).set_shader_parameter("base", Color("#5c2c26"))
	var dark := ColorRect.new()
	dark.color = Color("#100d0d")
	dark.size = Vector2(1920, 1080)
	stage.add_child(dark)
	var fx: LuxeFx = load("res://scenes/ui/fx/luxe_fx.tscn").instantiate()
	fx.size = Vector2(1920, 1080)
	fx.center = Vector2(320, 130)
	fx.visible = false
	stage.add_child(fx)
	var cast := Control.new()
	stage.add_child(cast)
	var logo: Control = town.get_node("%Logo")
	logo.get_parent().remove_child(logo)
	logo.owner = null
	stage.add_child(logo)
	logo.pivot_offset = logo.size / 2.0
	logo.position = Vector2(960, 390) - logo.size / 2.0
	logo.scale = Vector2(0.0, 2.0)
	var letters := logo.get_children()
	for l: Control in letters:
		l.modulate.a = 0.0
	await _wait(0.2)
	_sfx("bell")
	await _wait(2.0 * BEAT)
	_mark("finale")
	create_tween().tween_property(logo, "scale", Vector2.ONE * 2.0, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_sfx("vs_slam")
	for i in letters.size():
		_drop(letters[i], (0.4 + 0.4 * i) * BEAT)
	await _wait(3.0 * BEAT)
	_sfx("signature_boom")
	_sfx("perfect_serve")
	dark.visible = false
	fx.visible = true
	_flash()
	_shake(26.0)
	_punch(logo, 2.0, 1.22)
	# The cast: the rivals behind, Apis in front.
	var x := {elodie = 290.0, rosa = 620.0, marco = 1300.0, bruno = 1620.0, apis = 960.0}
	var n := 0
	for id: String in x:
		var look := ChefLook.vs_pose(ChefLook.named(id), x[id] > 960.0)
		look.flip = x[id] > 960.0
		_jump(cast, look, x[id], 11 if id == "apis" else 9, n)
		n += 1
	await _wait(3.0 * BEAT)
	var tag := _word("THE GRAND PLATE", CREAM, 4)
	tag.position = Vector2((1920.0 - tag.size.x) / 2.0, 606)
	_slam(tag, 1.5)
	await _wait(2.0 * BEAT)
	var bar := ColorRect.new()
	bar.color = Color("#100d0d", 0.92)
	bar.size = Vector2(1920, 108)
	bar.position = Vector2(0, 1080)
	stage.add_child(bar)
	var line := ColorRect.new()
	line.color = GOLD.base
	line.size = Vector2(1920, 6)
	bar.add_child(line)
	var play := _word("PLAY IT IN YOUR BROWSER", GOLD, 4, bar)
	play.position = Vector2((1920.0 - play.size.x) / 2.0, 27)
	create_tween().tween_property(bar, "position:y", 972.0, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_sfx("bell")
	await _wait(14.0 * BEAT)
	_mark("end")


func _drop(l: Control, at: float) -> void:
	var y := l.position.y
	l.position.y = y - 110.0
	var tw := create_tween()
	tw.tween_interval(at)
	tw.tween_property(l, "modulate:a", 1.0, 0.04)
	tw.parallel().tween_property(l, "position:y", y, 0.11).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		_shake(9.0)
		root.get_node("Audio").play_event("stack_note", {step = l.get_index() * 2, volume_db = 4.0})
		root.get_node("Audio").play_event("chop", {}))
	tw.tween_property(l, "position:y", y - 9.0, 0.05)
	tw.tween_property(l, "position:y", y, 0.06)


## One chef jumps up from below, then bobs on the beat.
func _jump(box: Control, look: Dictionary, x: float, px: int, n: int) -> void:
	var p: ChefPortrait = load("res://scenes/ui/chef_portrait.tscn").instantiate()
	box.add_child(p)
	p.whole = true
	p.pixel_size = px
	p.show_look(look, "full")
	p.size = Vector2(ChibiArt.SIZE) * px
	var y := 1130.0 - ChibiArt.FEET.y * px
	p.position = Vector2(x - ChibiArt.FEET.x * px, y + 800.0)
	var tw := create_tween()
	tw.tween_interval(0.06 * absi(n - 4))
	tw.tween_property(p, "position:y", y, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await tw.finished
	var bob := create_tween().set_loops(14)
	bob.tween_property(p, "position:y", y - 12.0, BEAT * 0.25)
	bob.tween_property(p, "position:y", y, BEAT * 0.75)


# ================================================================ captions

## One transparent PNG per caption: a dark band with gold lines, 1920 px wide.
func _captions(out: String) -> void:
	DirAccess.make_dir_recursive_absolute(out)
	var vp := SubViewport.new()
	vp.transparent_bg = true
	vp.size = Vector2i(1920, 180)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	for id: String in CAPTIONS:
		var band := ColorRect.new()
		band.color = Color("#1d1716", 0.94)
		band.size = Vector2(1920, 150)
		band.position.y = 15
		vp.add_child(band)
		for y in [0.0, 144.0]:
			var l := ColorRect.new()
			l.color = GOLD.base
			l.size = Vector2(1920, 6)
			l.position.y = y
			band.add_child(l)
		var w := _word(CAPTIONS[id], CREAM, 6, band)
		w.position = Vector2((1920.0 - w.size.x) / 2.0, 24)
		for i in 3:
			await process_frame
		vp.get_texture().get_image().save_png(out.path_join("cap_%s.png" % id))
		band.free()


# ================================================================ helpers

func _word(text: String, tone: Dictionary, k: int, parent: Control = null) -> PixelText:
	var w := PixelText.new()
	w.style = PixelText.Style.SLAM
	w.depth = 4 if k > 8 else 2
	w.text = text
	w.k = k
	w.set_tone(tone)
	(parent if parent else stage).add_child(w)
	w.size = w.custom_minimum_size
	w.pivot_offset = w.size / 2.0
	return w


func _slam(w: Control, from := 2.4) -> void:
	w.scale = Vector2.ONE * from
	w.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(w, "modulate:a", 1.0, 0.03)
	tw.parallel().tween_property(w, "scale", Vector2.ONE * 0.94, 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(w, "scale", Vector2.ONE, 0.1)
	_sfx("vs_slam")
	_shake(16.0)


func _punch(c: Control, rest: float, amount: float) -> void:
	c.scale = Vector2.ONE * rest * amount
	create_tween().tween_property(c, "scale", Vector2.ONE * rest, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _flash() -> void:
	var f := ColorRect.new()
	f.color = Color("#fff4dc")
	f.size = Vector2(1920, 1080)
	stage.add_child(f)
	var tw := create_tween()
	tw.tween_property(f, "modulate:a", 0.0, 0.3)
	tw.tween_callback(f.queue_free)


func _shake(px: float) -> void:
	var tw := create_tween()
	for i in 6:
		var a := px * (1.0 - i / 6.0)
		tw.tween_property(stage, "position", Vector2(roundf(a * (1 if i % 2 else -1) / G) * G, roundf(a * 0.6 * (1 if i % 3 else -1) / G) * G), 0.033)
	tw.tween_property(stage, "position", Vector2.ZERO, 0.03)


func _clear() -> void:
	for c in stage.get_children():
		c.queue_free()


func _sfx(key: String) -> void:
	root.get_node("Audio").sfx(key)


func _mark(what: String) -> void:
	print("MARK %s %.3f music_muted=%s" % [what, get_frame() / 60.0, AudioServer.is_bus_mute(AudioServer.get_bus_index(&"Music"))])


func _wait(t: float) -> void:
	if t > 0.0:
		await create_timer(t).timeout
