extends SceneTree
## Headless FX check (FX_MASTERPLAN.md §10): cue budgets per tier, Duel signal → cue mapping,
## HitStop as the only owner of Engine.time_scale, Shake and the FxScreen overlay.
## Run:  godot --headless --path godot --script res://tests/fx_check.gd

## Max per tier: [hitstop s, trauma, flash alpha, zoom punch].
const BUDGET := [[0.0, 0.15, 0.0, 0.0], [0.07, 0.35, 0.2, 0.02], [0.13, 0.6, 0.4, 0.05], [0.3, 1.0, 0.8, 0.08]]
## FX_MASTERPLAN.md §2.1: particles alive at once.
const PARTICLE_BUDGET := 150

var failures := 0


func _initialize() -> void:
	_budgets()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	# One duel straight away, not the Course Path.
	main.use_course = false
	# The full stage: chefs on, so the Signature close-up and chef clips can be checked.
	main.focus_mode = false
	var keeper: AlmanacKeeper = main.get_node("AlmanacKeeper")
	keeper.save_path = OS.get_user_data_dir().path_join("almanac_fx_check.save")
	root.add_child(main)
	await process_frame
	var fx: FxDirector = main.fx
	_check("FinishCutscene is wired", fx.finish != null and fx.finish == main.finish_cutscene and main.ui.fx == fx)
	_check("SignatureCutscene is wired", fx.cutscene != null and fx.cutscene == main.signature_cutscene)
	for slot in ["place", "serve", "serve_big", "serve_burnt", "big_hit", "signature", "win", "lose"]:
		_check("FxDirector.%s is set" % slot, fx.get(slot) is FxCue)
	_check("TurnDirector goes through HitStop", main.director.hit_stop == fx.hit_stop)
	_check("shake drives the stage camera and the HUD", fx.shake.camera == main.stage.camera and fx.shake.hud == main.ui)
	for i in 4:
		await process_frame
	_check("overlay hidden after prewarm", not fx.screen.visible)

	var duel := Duel.new(GameDB.deck("dev"), GameDB.enemy("tony"), GameDB.book_recipes(GameDB.ALL_BOOKS), {seed = 7})
	fx.bind(duel)
	# TurnDirector resets fast_forward every frame (nobody holds Space here); the test sets it by hand.
	main.director.set_process(false)
	await _hitstop(fx)
	await _sound(fx)
	await _mapping(fx, duel)
	await _shake(fx)
	await _hud(fx, main)
	await _impact(fx)
	await _real_serve(fx, duel)
	await _cutscene(fx, main, duel)
	await _finish(fx, main, duel)
	await _vs(main)
	await _quality(fx, main)
	_end()


func _budgets() -> void:
	for f in DirAccess.get_files_at("res://data/fx"):
		if not f.ends_with(".tres"):
			continue
		var c: FxCue = load("res://data/fx/" + f)
		var b: Array = BUDGET[c.tier]
		_check("%s (T%d) inside its budget" % [f, c.tier],
				c.hitstop <= b[0] + 0.0001 and c.trauma <= b[1] + 0.0001 and c.flash <= b[2] + 0.0001
				and c.zoom_punch <= b[3] + 0.0001)
		_check("%s: only T3 may drain color for long" % f, c.tier == 3 or c.desat_hold <= 0.5)
		_check("%s: impact frames are T3 only" % f, c.impact_frames == 0 or c.tier == 3)
		_check("%s: speed lines from T2 up, chroma <= %d px" % [f, [0, 0, 6, 10][c.tier]],
				(c.lines == "none" or c.tier >= 2) and c.chroma <= [0, 0, 6, 10][c.tier])
		_check("%s: T0 stays quiet (no word, crowd or crack)" % f, c.tier > 0 or (c.word == "" and c.crowd == 0.0 and not c.crack))


func _hitstop(fx: FxDirector) -> void:
	var hs := fx.hit_stop
	hs.fast_forward = 1.0
	fx.play(fx.serve_big)
	_check("hitstop slows the game", is_equal_approx(Engine.time_scale, hs.slow_scale))
	_check("flash starts", fx.flash_value() > 0.0 and fx.screen.visible)
	hs.fast_forward = 3.0
	await process_frame
	_check("fast-forward multiplies through a hitstop", is_equal_approx(Engine.time_scale, 3.0 * hs.slow_scale))
	await _real_wait(0.25)
	_check("hitstop ends on real time", is_equal_approx(Engine.time_scale, 3.0))
	hs.fast_forward = 1.0
	await process_frame
	_check("back to normal speed", Engine.time_scale == 1.0)
	_check("flash faded and overlay hidden", fx.flash_value() == 0.0 and not fx.screen.visible)
	# Overlapping requests do not stack.
	hs.request(0.1)
	hs.request(0.1)
	await _real_wait(0.16)
	_check("two hitstops in one frame last as one", not hs.active())


## A cue's sound (FxCue.sfx) plays at the end of the frame, once per key however many cues fire.
func _sound(fx: FxDirector) -> void:
	var audio: Node = root.get_node("Audio")
	var count := func(key: String) -> int:
		var n := 0
		for v: AudioStreamPlayer in audio._voices:
			if v.playing and v.stream == audio.SFX[key]:
				n += 1
		return n
	var before: int = count.call("perfect_serve")
	fx.play(fx.serve_big)
	fx.play(fx.serve_big)
	_check("cue sound waits for the end of the frame", count.call("perfect_serve") == before)
	await process_frame
	_check("two serve_big cues in a frame sound once", count.call("perfect_serve") == before + 1)
	_check("a silent cue plays nothing", fx.place.sfx == "")
	await _real_wait(0.4)


func _mapping(fx: FxDirector, duel: Duel) -> void:
	# Plain cue mapping; the Signature cutscene has its own test (_cutscene).
	fx.cutscene.enabled = false
	fx.finish.enabled = false
	var expect := func(what: String, cue: FxCue) -> void:
		_check(what, fx.last_cue == cue)
		fx.last_cue = null
		fx.hit_stop.clear()
	duel.dish_served.emit("player", null, 5, 0, 3)
	expect.call("small Serve -> serve", fx.serve)
	duel.dish_served.emit("enemy", null, fx.big_pressure, 0, 3)
	expect.call("Serve >= big_pressure -> serve_big", fx.serve_big)
	duel.dish_revealed.emit("player", null, true, false, false)
	expect.call("Perfect -> serve_big", fx.serve_big)
	duel.dish_revealed.emit("player", null, false, false, true)
	expect.call("Burnt -> serve_burnt", fx.serve_burnt)
	duel.dish_served.emit("player", null, 0, 0, 3)
	expect.call("Serve that is fully blocked -> nothing", null)
	duel.confidence_lost.emit("player", ceili(duel.player.max_confidence * fx.big_hit_ratio), "pressure")
	expect.call("big Confidence loss -> big_hit", fx.big_hit)
	duel.confidence_lost.emit("player", 99, "spicy")
	expect.call("Spicy tick -> nothing", null)
	duel.signature_served.emit("player", "Omelette")
	expect.call("Signature -> signature", fx.signature)
	duel.duel_ended.emit("player")
	expect.call("win -> win", fx.win)
	duel.duel_ended.emit("enemy")
	expect.call("lose -> lose", fx.lose)
	_check("lose drains color", fx.desat_value() > 0.5 and fx.screen.visible)
	# Strongest value wins: a small flash right after a big one does not cut it short.
	fx.play(fx.signature)
	var peak := fx.flash_value()
	fx.play(fx.serve_big)
	_check("weaker flash does not replace a stronger one", fx.flash_value() >= peak * 0.8)
	fx.reduce_flashing = true
	await _real_wait(0.4)
	fx.play(fx.signature)
	_check("Reduce Flashing lowers the flash", fx.flash_value() <= fx.signature.flash * fx.reduce_flash_scale + 0.001)
	fx.reduce_flashing = false
	fx.hit_stop.clear()
	fx.cutscene.enabled = true
	fx.finish.enabled = true


func _shake(fx: FxDirector) -> void:
	var s := fx.shake
	s.trauma = 0.0
	s.add(0.8)
	s.add(0.3)
	_check("weaker trauma does not lower a stronger one", is_equal_approx(s.trauma, 0.8))
	var moved := false
	var on_grid := true
	for i in 8:
		await process_frame
		moved = moved or s.camera.h_offset != 0.0 or s.camera.v_offset != 0.0
		on_grid = on_grid and is_zero_approx(fmod(absf(s.hud.offset.x), s.hud_grid)) and is_zero_approx(fmod(absf(s.hud.offset.y), s.hud_grid))
	_check("camera shakes", moved)
	_check("HUD offset stays on the 3 px grid", on_grid)
	await _real_wait(0.8)
	await process_frame
	_check("shake settles back to zero", s.trauma == 0.0 and s.camera.h_offset == 0.0 and s.hud.offset == Vector2.ZERO)


## F1: particles, words, crack, punch zoom, crowd, slam numbers.
func _hud(fx: FxDirector, main: Node) -> void:
	var hud := fx.hud
	_check("FxHud has two of every burst", ["Crumbs", "Steam", "Sparks", "Smoke", "Shards"].all(
			func(k: String) -> bool: return hud.get_node_or_null(k + "1") is CPUParticles2D and hud.get_node_or_null(k + "2") is CPUParticles2D))
	_check("FxHud ignores the mouse", hud.mouse_filter == Control.MOUSE_FILTER_IGNORE)
	# pixelfx sprites: two nodes per kind, a real sheet, every frame inside it, hidden until played.
	var kinds := ["HitSpark", "CritHit", "CollectBurst", "Poof", "Smite", "FireworkBurst"]
	_check("FxHud has two pixelfx sprites per kind", kinds.all(func(k: String) -> bool:
			return hud.get_node_or_null("Pfx%s1" % k) is PixelFxSprite and hud.get_node_or_null("Pfx%s2" % k) is PixelFxSprite))
	var sheets_ok := true
	for k in kinds:
		var s := hud.get_node("Pfx%s1" % k) as PixelFxSprite
		var cols := s.sheet.get_width() / s.frame_size.x
		var rows := ceili(float(s.frame_count) / cols)
		sheets_ok = sheets_ok and s.sprite_frames != null and s.sprite_frames.get_frame_count(PixelFxSprite.ANIM) == s.frame_count \
				and rows * s.frame_size.y <= s.sheet.get_height()
	_check("pixelfx sheets hold all their frames", sheets_ok)
	var cue_kinds := [fx.serve.pixel_fx, fx.serve_big.pixel_fx, fx.big_hit.pixel_fx, fx.serve_burnt.pixel_fx, fx.signature.pixel_fx, fx.win.pixel_fx]
	_check("cues point at real pixelfx kinds: %s" % [cue_kinds], cue_kinds == ["hit_spark", "collect_burst", "crit_hit", "poof", "smite", "firework_burst"])
	var pfx := hud.pixel("hit_spark", Vector2(900, 500))
	_check("pixelfx plays on its pivot and hides when done", pfx != null and pfx.visible and pfx.is_playing()
			and pfx.position == Vector2(900, 500) and is_equal_approx(pfx.offset.x, -pfx.pivot.x))
	_check("same pixelfx twice in one frame fires once", hud.pixel("hit_spark", Vector2(900, 500)) == null)
	_check("unknown pixelfx kind is ignored", hud.pixel("nope", Vector2.ZERO) == null and hud.pixel("none", Vector2.ZERO) == null)
	await _real_wait(pfx.duration() + 1.0)
	_check("pixelfx hid itself after its last frame", not pfx.visible)
	await _real_wait(5.0)
	_check("every pixelfx sprite is gone a few seconds after the last cue", hud.live_pixel_fx() == 0)
	await _real_wait(1.3)
	var at := Vector2(800, 500)
	var p := hud.burst("sparks", at)
	_check("burst fires at the spot", p != null and p.emitting and p.position == at)
	_check("same kind twice in one frame fires once", hud.burst("sparks", at) == null)
	await process_frame
	# Worst case: every cue that can land in one frame, both sides.
	for cue in [fx.serve_big, fx.big_hit, fx.signature, fx.win]:
		fx.play(cue, at, Color.WHITE, "enemy")
	await process_frame
	for cue in [fx.serve_burnt, fx.place, fx.lose]:
		fx.play(cue, at + Vector2(300, 0), Color.WHITE, "player")
	_check("particles stay inside the budget: %d <= %d" % [hud.live_particles(), PARTICLE_BUDGET],
			hud.live_particles() <= PARTICLE_BUDGET)
	fx.hit_stop.clear()
	await _real_wait(1.5)
	# Words: only the strongest cue of a frame gets one.
	await process_frame
	fx.play(fx.serve, at)
	fx.play(fx.serve_big, at)
	fx.play(fx.serve, at)
	var shown := []
	for i in 2:
		var l: Label = hud.get_node("Word%d" % (i + 1))
		if l.visible:
			shown.append(l.text)
	_check("one word per frame, the strongest: %s" % [shown], shown == [fx.serve_big.word])
	await process_frame
	fx.play(fx.serve, at)
	fx.play(fx.signature, at)
	var any := false
	for i in 2:
		var l: Label = hud.get_node("Word%d" % (i + 1))
		any = any or (l.visible and l.text == fx.serve.word)
	_check("a stronger cue without a word hides the weaker word", not any)
	# Crack on the hit side's bar, then it fades.
	fx.play(fx.big_hit, at, Color.WHITE, "enemy")
	_check("big hit cracks the rival bar", main.ui.hp_bar("enemy").crack == 1.0 and main.ui.hp_bar("player").crack == 0.0)
	# Punch zoom narrows the FOV and springs back.
	var cam: Camera3D = main.stage.camera
	fx.hit_stop.clear()
	await _real_wait(fx.shake.punch_time + 0.1)
	await process_frame
	var fov := cam.fov
	fx.play(fx.signature, at)
	await process_frame
	_check("punch zoom narrows the stage FOV", cam.fov < fov - 0.5)
	fx.hit_stop.clear()
	await _real_wait(fx.shake.punch_time + 0.1)
	await process_frame
	await process_frame
	_check("FOV springs back", is_equal_approx(cam.fov, fov))
	await _real_wait(fx.crack_time + 0.3)
	_check("crack fades out", main.ui.hp_bar("enemy").crack == 0.0)
	# Crowd jumps.
	var stage: Stage = main.stage
	_check("crowd is one MultiMesh", stage.get_node("Crowd") is MultiMeshInstance3D and stage.crowd_count() == stage.crowd_rows * stage.crowd_per_row)
	stage.cheer(1.0)
	await _real_wait(0.25)
	var up := 0
	for i in stage.crowd_count():
		if stage.crowd_lift(i) > stage.cheer_height * 0.3:
			up += 1
	_check("crowd jumps together: %d / %d" % [up, stage.crowd_count()], up > stage.crowd_count() * 0.8)


## F2: impact frames (ink / cream, 2nd one inverted), speed lines, chromatic split.
func _impact(fx: FxDirector) -> void:
	await _real_wait(1.5)
	await process_frame
	var mat: ShaderMaterial = fx.screen.material
	fx.play(fx.signature, Vector2(600, 500))
	_check("signature starts an impact frame", fx.impact_on() and mat.get_shader_parameter("impact") == true)
	_check("its first frame is not inverted", not fx.impact_inverted())
	var seen_invert := false
	var frames := 0
	while fx.impact_on() and frames < 60:
		await process_frame
		frames += 1
		seen_invert = seen_invert or fx.impact_inverted()
	_check("the 2nd frame is inverted", seen_invert)
	_check("impact ends after %d frames (>= %d)" % [frames, fx.signature.impact_frames],
			not fx.impact_on() and frames >= fx.signature.impact_frames)
	await process_frame
	_check("shader impact off again", mat.get_shader_parameter("impact") == false)
	_check("speed lines up", fx.lines_value() > 0.0 and fx.ui.fx_lines().visible)
	_check("lines focus on the hit", (fx.ui.fx_lines().material as ShaderMaterial).get_shader_parameter("center") != Vector2(0.5, 0.5))
	_check("chromatic split on", float(mat.get_shader_parameter("chroma")) > 0.0)
	fx.hit_stop.clear()
	await _real_wait(fx.signature.lines_time + 0.1)
	await process_frame
	_check("speed lines gone and hidden", fx.lines_value() == 0.0 and not fx.ui.fx_lines().visible)
	# Reduce Flashing: no strobe, a short desaturate instead.
	await _real_wait(0.5)
	fx.reduce_flashing = true
	fx.play(fx.win, Vector2(600, 500))
	_check("Reduce Flashing: no impact frame", not fx.impact_on())
	_check("Reduce Flashing: desaturate instead", fx.desat_value() >= fx.impact_soft_desat - 0.01)
	fx.reduce_flashing = false
	fx.hit_stop.clear()
	await _real_wait(1.0)


## A real Serve through the Duel API reaches FxDirector; a placed card throws crumbs.
func _real_serve(fx: FxDirector, duel: Duel) -> void:
	await _real_wait(0.7)
	fx.last_cue = null
	for c in duel.hand.duplicate():
		if c.def.is_ingredient():
			duel.play(c.uid)
			break
	_check("placing an ingredient plays place", fx.last_cue == fx.place)
	for c in duel.hand.duplicate():
		if c.def.is_ingredient():
			duel.play(c.uid)
	duel.serve()
	_check("a real Serve plays a cue", fx.last_cue != null and fx.last_cue != fx.place)
	fx.hit_stop.clear()
	# A big Pressure loss slams a number instead of floating it (DuelUI listens to this duel now).
	fx.ui.bind(duel)
	var floaters: Control = fx.ui.get_node("%Floaters")
	var before := floaters.get_child_count()
	duel.confidence_lost.emit("enemy", fx.ui.slam_number_at + 5, "pressure")
	var big := false
	for i in range(before, floaters.get_child_count()):
		var l := floaters.get_child(i) as Label
		big = big or (l != null and l.text == "-%d" % (fx.ui.slam_number_at + 5))
	_check("big hit slams its number", big)
	fx.hit_stop.clear()


## F3: the Signature cutscene freezes the world, holds every cue until its impact beat, cuts to the
## close-up camera and back, can be skipped, and always leaves the duel playable.
func _cutscene(fx: FxDirector, main: Node, duel: Duel) -> void:
	var cut: SignatureCutscene = fx.cutscene
	var ui: DuelUI = main.ui
	var stage: Stage = main.stage
	await _real_wait(1.5)
	fx.hit_stop.clear()
	cut._long_done = false
	duel.signature_served.emit("player", "Omelette")
	duel.dish_served.emit("player", null, 40, 0, 4)
	duel.confidence_lost.emit("enemy", 40, "pressure")
	_check("cutscene starts, long version first", cut.playing and cut.version == "long")
	_check("cues wait for the impact: %d held" % fx.pending(), fx.hold and fx.pending() >= 3)
	_check("input locked", ui._busy)
	_check("world frozen in the same frame", is_equal_approx(Engine.time_scale, cut.hold_scale))
	await _real_wait(0.45)
	_check("close-up camera on", stage.cut_camera.current)
	_check("HUD faded out, letterbox in", ui.hud_root().modulate.a < 0.2 and ui.letterbox().visible)
	await _real_wait(cut.beat_time("_beat_impact") - 0.5 + 0.1)
	_check("impact: duel camera back", stage.camera.current and not stage.cut_camera.current)
	_check("impact: held cues played", not fx.hold and fx.pending() == 0 and fx.last_cue != null)
	_check("impact: world runs again", fx.hit_stop.cutscene_factor == 1.0)
	await _real_wait(cut.beat_time("_beat_close") - cut.beat_time("_beat_impact") + 0.4)
	_check("cutscene over, HUD back, bars gone", not cut.playing and ui.hud_root().modulate.a > 0.99 and not ui.letterbox().visible)
	_check("input unlocked", not ui._busy)
	fx.hit_stop.clear()
	# Second Signature: short version; Space skips straight to the impact.
	duel.signature_served.emit("player", "Omelette")
	_check("second time: short version", cut.version == "short")
	var key := InputEventKey.new()
	key.keycode = KEY_SPACE
	key.pressed = true
	cut._input(key)
	_check("skip jumps to the impact", cut._impacted and not fx.hold and stage.camera.current and cut.playing)
	await _real_wait(1.2)
	_check("skipped cutscene finishes", not cut.playing)
	# A new duel in the middle of the close-up puts everything back at once.
	cut._long_done = false
	fx.hit_stop.clear()
	duel.signature_served.emit("player", "Omelette")
	await _real_wait(0.4)
	fx.bind(Duel.new(GameDB.deck("dev"), GameDB.enemy("tony"), GameDB.book_recipes(GameDB.ALL_BOOKS), {seed = 3}))
	_check("abort: stopped, camera, HUD and time restored", not cut.playing and stage.camera.current
			and ui.hud_root().modulate.a == 1.0 and fx.hit_stop.cutscene_factor == 1.0 and not ui.letterbox().visible)
	fx.hit_stop.clear()


## F4: the finish cutscene (win: slow-mo onto the rival; lose: onto Apis, crowd still), and how it
## waits for a Signature that ended the duel.
func _finish(fx: FxDirector, main: Node, duel: Duel) -> void:
	var fin: FinishCutscene = fx.finish
	var stage: Stage = main.stage
	var ui: DuelUI = main.ui
	await _real_wait(0.5)
	fx.hit_stop.clear()
	duel.duel_ended.emit("player")
	_check("win: finish cutscene starts", fin.playing and fin.version == "win" and fx.finish_pending())
	await _real_wait(0.1)
	_check("win: slow-mo", is_equal_approx(fx.hit_stop.cutscene_factor, fin.win_slowmo))
	_check("win: camera glides from the duel view", stage.cut_camera.current and ui.letterbox().visible)
	await _real_wait(fin.beat_time("_beat_back") + 0.4)
	_check("win: over, duel camera, normal speed, HUD back", not fin.playing and stage.camera.current
			and fx.hit_stop.cutscene_factor == 1.0 and ui.hud_root().modulate.a > 0.99 and not fx.finish_pending())
	fx.hit_stop.clear()
	duel.duel_ended.emit("enemy")
	_check("lose: finish cutscene, crowd still", fin.playing and fin.version == "lose" and stage.crowd_still)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	fin._input(click)
	_check("click skips the finish", not fin.playing and fx.hit_stop.cutscene_factor == 1.0 and stage.camera.current)
	await _real_wait(0.5)
	# A Signature that ends the duel: the finish waits for the Signature's impact.
	fx.cutscene._long_done = true  # short version
	fx.hit_stop.clear()
	duel.signature_served.emit("player", "Omelette")
	duel.duel_ended.emit("player")
	_check("KO by Signature: finish queued, not started", fx.finish_pending() and not fin.playing)
	await _real_wait(fx.cutscene.beat_time("_beat_impact") + 0.1)
	_check("finish starts on the Signature's impact", fin.playing and fx.cutscene.playing)
	await _real_wait(fx.cutscene.beat_time("_beat_close") - fx.cutscene.beat_time("_beat_impact") + 0.2)
	_check("Signature closing keeps the finish's letterbox", not fx.cutscene.playing and fin.playing and ui.letterbox().visible)
	await _real_wait(fin.beat_time("_beat_back"))
	_check("both over, everything back", not fin.playing and not ui.letterbox().visible
			and ui.hud_root().modulate.a > 0.99 and fx.hit_stop.cutscene_factor == 1.0)
	fx.hit_stop.clear()
	duel.duel_ended.emit("enemy")
	fx.bind(Duel.new(GameDB.deck("dev"), GameDB.enemy("tony"), GameDB.book_recipes(GameDB.ALL_BOOKS), {seed = 5}))
	_check("new duel aborts the finish", not fin.playing and fx.hit_stop.cutscene_factor == 1.0)
	stage.crowd_still = false
	fx.hit_stop.clear()


## F4: the VS screen plays, shows the portraits, ends by itself, and a click skips it.
func _vs(main: Node) -> void:
	var vs: VsIntro = main.ui.vs_intro()
	_check("VS draws chefs with the 2D rig", vs.get_node("Clip/LeftPic") is ChefPortrait
			and vs.get_node("Clip/RightPic") is ChefPortrait)
	var t0 := Time.get_ticks_msec()
	var tony := GameDB.enemy("tony")
	vs.play(tony)
	await _real_wait(0.1)
	_check("VS shows, rival name and portrait", vs.visible and vs.get_node("RightName").text == tony.name.to_upper()
			and vs.get_node("Clip/RightPic").visible)
	await vs.done
	var ms := Time.get_ticks_msec() - t0
	_check("VS ends by itself in %d ms (1.5-2.5 s)" % ms, not vs.visible and ms > 1500 and ms < 2500)
	var grunt := GruntGen.roll(1234, 5)
	vs.next_look = GruntGen.look(grunt, 5)
	vs.play(GruntGen.enemy(grunt, 5))
	await _real_wait(0.1)
	_check("a rolled grunt shows their 2D look and name", vs.get_node("Clip/RightPic").visible
			and ["skin", "hair", "hat", "top", "apron", "tool"].all(func(k: String) -> bool:
				# The VS pose changes brows and arms, so only the parts that tell who it is are compared.
				return (vs.get_node("Clip/RightPic") as ChefPortrait).look[k] == GruntGen.look(grunt, 5)[k])
			and vs.get_node("RightName").text == String(grunt.name).to_upper() and vs.next_look.is_empty())
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	t0 = Time.get_ticks_msec()
	vs._gui_input(click)
	await vs.done
	_check("click skips the VS screen", not vs.visible and Time.get_ticks_msec() - t0 < 600)


## F5: FX Quality Low (half particles, no chroma, short Signature), the F3 overlay, auto switch.
func _quality(fx: FxDirector, main: Node) -> void:
	fx.quality_low = true
	_check("Low: half the particles", is_equal_approx(fx.hud.amount_scale, 0.5))
	_check("Low: Signature always short", fx.cutscene.force_short)
	await _real_wait(0.4)
	fx.play(fx.big_hit, Vector2(500, 500), Color.WHITE, "enemy")
	_check("Low: no chromatic split", float((fx.screen.material as ShaderMaterial).get_shader_parameter("chroma")) == 0.0)
	fx.hit_stop.clear()
	fx.quality_low = false
	_check("High again: full particles, long Signature allowed", fx.hud.amount_scale == 1.0 and not fx.cutscene.force_short)
	var dbg: FxDebug = main.ui.fx_debug()
	_check("F3 overlay is wired and reports", dbg.fx == fx and dbg.report().contains("FPS") and dbg.report().contains("particles"))
	_check("auto quality waits for the web build", fx.auto_quality_web_only and not OS.has_feature("web") and not fx.quality_low)


func _real_wait(seconds: float) -> void:
	await create_timer(seconds, true, false, true).timeout


func _check(what: String, ok: bool) -> void:
	if not ok:
		failures += 1
	print(("  ok   " if ok else "  FAIL ") + what)


func _end() -> void:
	Engine.time_scale = 1.0
	print("fx_check: %s" % ("PASS" if failures == 0 else "%d FAILED" % failures))
	quit(1 if failures else 0)
