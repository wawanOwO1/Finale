class_name Coach
extends CanvasLayer
## Contextual tips (GDD §7, "Tutorial"): each tip shows once, the first time its feature matters,
## then never again (remembered in `save_path`, across runs). Lives in main.tscn (node "Coach").
##
## Two kinds:
## - Rule tips (the duel): `set_rules` gives a list of {key, show, done, target} Callables. Every frame
##   the first unseen rule whose `show` is true appears, with a ring around its `target` rect. It is
##   learned (never shown again) when its `done` turns true or the player presses Got it; when `show`
##   turns false first it just hides and may come back later. The duel stays playable underneath.
## - Modal tips (the town): `await modal(key)` dims the screen until Got it.
## "Skip tips" turns every tip off for good (the title screen's Tips button turns them back on).

signal closed(key: String)

## Off = no tips at all (window tests switch it off; `coach_drive` turns it back on).
@export var enabled := true
## Off = remember learned tips for this session only.
@export var persist := true
@export var save_path := "user://coach.save"
## Width of the tip box (stage px, 1920x1080).
@export var box_width := 540.0
## Gap between the ring and its target, and between the ring and the tip box.
@export var ring_pad := 10.0
@export var box_gap := 18.0
## Pulse of the ring (seconds per beat).
@export var pulse_time := 0.6
@export_group("Focus")
## While a tip is up the screen darkens around it (a soft hole over its target) and the music is
## muffled (Audio.set_music_focus). Darkness of the screen at full focus (duel tips; town tips keep CoachDim).
@export_range(0.0, 1.0) var focus_alpha := 0.6
## Seconds to fade the focus in or out.
@export var focus_fade := 0.35
## Seconds the focus stays after a tip closes, so Got it → the next tip keeps the mood.
## Skip tips drops it at once.
@export var focus_hold := 1.5
@export_group("")

## Every tip's text. Keywords are highlighted like card text (Keywords.highlight).
const TIPS := {
	# The duel (Day 1 vs Tony teaches all of these).
	menu = ["The menu", "These tickets are dishes you know. Each one is a row of ingredients in a fixed order. A gold frame means you can cook it now; point at a ticket to see its cards in your hand."],
	drag = ["Cook!", "Drag an ingredient card from your hand onto the Counter. Cards go on the right end, so the order you play them is the order on the Counter. In this first duel gold numbers show an order that cooks a dish: play 1, then 2, then 3. After that you decide."],
	score = ["The score", "Every card adds its Quality to Base. Cards that follow a recipe in order make a dish, and each dish raises Mult. Damage = Base × Mult."],
	serve = ["Serve", "Ring the bell (1 Heat) to Serve the whole Counter at the rival. The Counter is empty again after. One Serve per turn."],
	end_turn = ["End your turn", "When you are out of Heat or moves, press End Turn (or E). Your hand is discarded and you draw a new one. Food left on the Counter stays."],
	technique = ["Techniques", "Technique cards do not go on the Counter: drag them up out of your hand and their effect happens at once."],
	overcook = ["Overcook", "Food left on the Counter heats up: +1 Overcook per card, +2 each new turn. At 12 the Counter is On Fire. Serve or Clear to reset it."],
	intent = ["The rival's plan", "This bubble shows what the rival will do on its next turn, like knocking cards off your Counter. Serve first and there is nothing to knock."],
	on_fire = ["On Fire!", "If you end your turn now the Counter burns: the cards are lost and you lose 5 Confidence. Serve it, or Clear it for free."],
	signature = ["Signature Dish!", "The crowd's Hype is full: your Signature Dish card is in your hand. Play it, then Serve for Mult ×2."],
	# The town.
	hub = ["Between duels", "Every day you can shop, then fight one duel. The duel ends the day. On Day 8 the Championship starts: five duels in a row, no shopping in between."],
	board = ["Pick a rival", "Easy is safe but pays no card. Even pays one card pick. Hard pays two picks and the most Tips, and a loss there costs less. Cards are what win the Championship."],
	market = ["The Market", "Buy cards for your deck with Tips. A card only shines when it fits a dish you know; outside a dish it is just filler."],
	books = ["The Bookshop", "A Recipe Book teaches new dishes. After buying one, look for the ingredients it asks for at the Market and in card rewards."],
	practice = ["Practice Kitchen", "Pay to remove a weak card from your deck, once between duels. A thin deck draws its best cards more often."],
	level_up = ["Level up!", "Each level gives more Confidence and one modifier for the rest of the run. Pick the one that fits your deck."],
	card_pick = ["Card reward", "Pick one card to add to your deck, or skip to keep it lean. One card always comes from the rival you beat."],
	loss = ["Lost, but not out", "A loss on a free day costs some Tips and the day ends, but the run goes on. Only a loss in the Championship ends the run."],
	# The Gauntlet (GDD §5.11).
	gauntlet = ["The Gauntlet", "Three Antes, three tables each: Small, Big, then the Head Chef. Your Confidence is full at every table, but one loss ends the run. Skip a Small or Big table to take its Tag instead of the duel. Every Head Chef plays a Boss Rule, shown from the start of the Ante."],
	gauntlet_shop = ["Shop between tables", "Spend your Tips in the Market, the Bookshop and the Practice Kitchen. Press Next table when you are ready."],
	championship = ["Championship day", "Five duels in a row: three qualifiers, then the semi-final and the final. You keep the Confidence you have left (with a small recovery between rounds), so play safe."],
}

var seen := {}
var off := false

var _rules: Array[Dictionary] = []
var _current := ""
var _target: Callable
var _modal := false
var _pulse: Tween
## Focus 0..1 (screen dim + muffled music) and the seconds it still holds after a tip closed.
var _focus := 0.0
var _focus_hold_left := 0.0
var _focus_hole := Rect2()
var _focus_dims := true


func _ready() -> void:
	if OS.get_cmdline_args().has("--script"):
		enabled = false
		persist = false
	_load()
	%CoachBox.add_theme_stylebox_override("panel", Ui.px_box("frame_tip", 18, 12))
	%CoachBox.custom_minimum_size.x = box_width
	%CoachBody.custom_minimum_size.x = box_width - 54.0
	var t: Label = %CoachTitle
	t.add_theme_font_size_override("font_size", 18)
	t.add_theme_color_override("font_color", Color("#f0c56a"))
	Ui.pixel_shadow(t, Color("#100d0d"), 18)
	for k in ["normal_font_size", "bold_font_size"]:
		%CoachBody.add_theme_font_size_override(k, 15)
	%CoachBody.add_theme_color_override("default_color", Color("#f0e2c8"))
	%CoachBody.add_theme_constant_override("line_separation", 6)
	Ui.px_button(%CoachGotIt, "gold", 15)
	Ui.px_button(%CoachSkip, "tan", 15)
	%CoachGotIt.pressed.connect(_got_it)
	%CoachSkip.pressed.connect(skip_all)
	%CoachRing.add_theme_stylebox_override("panel", _ring_style())
	_hide()


func is_on() -> bool:
	return enabled and not off


func learned(key: String) -> bool:
	return seen.has(key)


## The tip on screen ("" = none).
func current() -> String:
	return _current


## Rule tips for the duel. Each rule: {key, show: Callable -> bool, done: Callable -> bool (optional),
## target: Callable -> Control (optional)}. Earlier rules win when several apply.
func set_rules(rules: Array[Dictionary]) -> void:
	_rules = rules
	if not _modal:
		_hide()


func clear_rules() -> void:
	set_rules([])


## A modal tip: dims the screen until Got it. Returns at once when the tip is learned or tips are off.
func modal(key: String) -> void:
	if not is_on() or learned(key) or not TIPS.has(key):
		return
	if _current != "":
		_hide()
	_modal = true
	_show(key, Callable())
	while _current == key:
		await closed


## Forget every learned tip and turn tips back on.
func reset() -> void:
	seen.clear()
	off = false
	_save()


func skip_all() -> void:
	off = true
	_save()
	_focus_hold_left = 0.0
	var k := _current
	_hide()
	if k != "":
		closed.emit(k)


func _process(delta: float) -> void:
	_tips()
	_update_focus(delta)


## Focus follows the tip: in while one is up, held for focus_hold after it closes, then out.
func _update_focus(delta: float) -> void:
	if _current != "":
		_focus_hold_left = focus_hold
		# Town tips are modal and already dim the screen (CoachDim); only the music follows them.
		_focus_dims = not _modal
		if %CoachRing.visible:
			_focus_hole = Rect2(%CoachRing.position, %CoachRing.size)
		else:
			_focus_hole = Rect2()
	elif _focus_hold_left > 0.0:
		_focus_hold_left -= delta
	var want := 1.0 if is_on() and (_current != "" or _focus_hold_left > 0.0) else 0.0
	var was := _focus
	_focus = move_toward(_focus, want, delta / maxf(focus_fade, 0.01))
	if _focus == 0.0 and was == 0.0:
		return
	var eased := smoothstep(0.0, 1.0, _focus)
	var rect: ColorRect = %CoachFocus
	rect.visible = _focus > 0.0 and _focus_dims
	var mat := rect.material as ShaderMaterial
	mat.set_shader_parameter("alpha", eased * focus_alpha)
	mat.set_shader_parameter("size", rect.size)
	mat.set_shader_parameter("hole", Vector4(_focus_hole.position.x, _focus_hole.position.y,
			_focus_hole.size.x, _focus_hole.size.y))
	# By path: window tests run as --script, where the autoload's name is not an identifier.
	var audio := get_node_or_null("/root/Audio")
	if audio:
		audio.set_music_focus(eased)


func _tips() -> void:
	if not is_on():
		if _current != "":
			_hide()
		return
	if _modal:
		return
	if _current != "":
		var rule := _rule(_current)
		if rule.is_empty():
			_hide()
		elif rule.has("done") and rule.done.call():
			_learn(_current)
		elif not rule.show.call():
			_hide()
		else:
			_place()
		return
	for rule in _rules:
		if not learned(rule.key) and rule.show.call():
			_show(rule.key, rule.get("target", Callable()))
			return


func _rule(key: String) -> Dictionary:
	for r in _rules:
		if r.key == key:
			return r
	return {}


func _show(key: String, target: Callable) -> void:
	_current = key
	_target = target
	%CoachTitle.text = String(TIPS[key][0]).to_upper()
	%CoachBody.text = Keywords.highlight(TIPS[key][1], Pal.GOLD)
	%CoachDim.visible = _modal
	%CoachBox.visible = true
	%CoachBox.reset_size()
	_place()
	Pop.open(%CoachBox)
	if _pulse:
		_pulse.kill()
	%CoachRing.modulate.a = 1.0
	_pulse = create_tween().set_loops()
	_pulse.tween_property(%CoachRing, "modulate:a", 0.35, pulse_time)
	_pulse.tween_property(%CoachRing, "modulate:a", 1.0, pulse_time)


func _got_it() -> void:
	if _current != "":
		_learn(_current)


func _learn(key: String) -> void:
	seen[key] = true
	_save()
	_hide()
	closed.emit(key)


func _hide() -> void:
	_current = ""
	_modal = false
	if _pulse:
		_pulse.kill()
		_pulse = null
	%CoachDim.visible = false
	%CoachBox.visible = false
	%CoachRing.visible = false


## Ring around the target; the box above it when the target sits low, below when it sits high.
func _place() -> void:
	var screen := get_viewport().get_visible_rect().size
	var box: Control = %CoachBox
	var size := box.get_combined_minimum_size()
	box.size = size
	var c: Control = _target.call() if _target.is_valid() else null
	if c == null or not c.is_visible_in_tree():
		%CoachRing.visible = false
		box.position = Vector2((screen.x - size.x) * 0.5, screen.y * (0.5 if _modal else 0.14) - (size.y * 0.5 if _modal else 0.0))
		return
	var r := c.get_global_rect().grow(ring_pad)
	%CoachRing.visible = true
	%CoachRing.position = r.position
	%CoachRing.size = r.size
	var y := r.position.y - box_gap - size.y if r.get_center().y > screen.y * 0.5 else r.end.y + box_gap
	var x := r.get_center().x - size.x * 0.5
	box.position = Vector2(clampf(x, 16.0, screen.x - size.x - 16.0), clampf(y, 16.0, screen.y - size.y - 16.0))


func _ring_style() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.draw_center = false
	s.border_color = Color("#f0c56a")
	s.set_border_width_all(6)
	s.set_corner_radius_all(6)
	s.shadow_color = Color(0, 0, 0, 0.5)
	s.shadow_size = 4
	return s


func _load() -> void:
	if not persist:
		return
	var cfg := ConfigFile.new()
	if cfg.load(save_path) != OK:
		return
	off = bool(cfg.get_value("coach", "off", false))
	for k in cfg.get_value("coach", "seen", PackedStringArray()):
		seen[k] = true


func _save() -> void:
	if not persist:
		return
	var cfg := ConfigFile.new()
	cfg.set_value("coach", "off", off)
	cfg.set_value("coach", "seen", PackedStringArray(seen.keys()))
	cfg.save(save_path)
