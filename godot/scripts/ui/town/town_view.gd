class_name TownView
extends CanvasLayer
## The screens between duels (GDD §5): panels over the game's tablecloth, which takes each screen's color
## (`cloth`). The hub has one button per place; the Arena lobby, the duel board, the starting kitchens,
## the Market, the Bookshop, the Practice Kitchen, the poster, the Championship bracket, results,
## level-up and the day card each have a node in town.tscn. Main awaits one call per screen
## (`await town.hub()` → "market", …); shop clicks change the Season directly. Screens swap under the
## ScreenWipe.

## One click on a screen (a place id, a button value or an index).
signal picked(value: Variant)

const CARD_VIEW := preload("res://scenes/ui/card_view.tscn")
const CARD_PX := Vector2(124, 184)
const PORTRAIT := preload("res://scenes/ui/chef_portrait.tscn")
const TIER_COLORS := {easy = Color("#73875a"), even = Color("#4c716c"), hard = Color("#a24c43")}
## Canvas palette (art/canvas/lib/pixel.js K): text on dark frames, ink on paper, accents.
const TXT := Color("#f0e2c8")
const TXT_SOFT := Color("#c3a284")
const TXT_DIM := Color("#a8896f")
const TXT_GREY := Color("#8b705b")
const INK := Color("#2f2724")
const INK_SOFT := Color("#54433a")
const RED_INK := Color("#76352f")
const SHADOW := Color("#100d0d")
const K_GOLD := Color("#d9a23e")
const K_GOLD_HI := Color("#f0c56a")
const K_RED_HI := Color("#bf6359")
const K_TEAL_HI := Color("#5f8a84")
const K_PLUM_HI := Color("#8f72a3")
const DAY_LINES := ["The Grand Plate opens", "The stalls light their stoves", "Smoke over the stalls",
		"Halfway to the Championship", "The crowd knows your name", "Rivals sharpen their knives",
		"Tomorrow is the Championship", "Championship Day"]

## Scale of the real cards in the Market (CardView is 124 x 184 = the 62 x 92 canvas card at 2x; 1.5 = the HUD grid).
@export var market_scale := 1.5
## Scale of the cards in the Card picker (card rewards, the removal picker): the canvas draws them at 2x.
@export var picker_scale := 3.0
## A card on the starting kitchen screen (stage px).
@export var kitchen_card_size := Vector2(480, 600)
## Title menu: top of the first button, and the gap between rows (stage px).
@export var title_menu_y := 450.0
@export var title_menu_gap := 30.0
## Buttons and cards of a screen pop in one after another, this many seconds apart (0 = all at once).
@export_range(0.0, 0.2, 0.01) var stagger := 0.04
## Results: seconds the Tips and XP take to count up.
@export_range(0.1, 2.0, 0.05) var count_time := 0.7
## Seconds a new screen ignores clicks.
@export_range(0.0, 0.5, 0.01) var click_guard := 0.1
## The tablecloth's color on each screen (node name; "Won" / "Lost" are the results and the end of a run).
@export var cloth: Dictionary[String, Color] = {
	Title = Color("#5c2c26"), DayCard = Color("#5c2c26"), Hub = Color("#5c2c26"),
	Lobby = Color("#4d2030"), Board = Color("#4d2030"), Poster = Color("#4d2030"),
	Bracket = Color("#4d2030"), Ante = Color("#4d2030"),
	Market = Color("#70461f"), Bookshop = Color("#25395c"),
	Practice = Color("#433059"), Kitchens = Color("#433059"),
	LevelUp = Color("#5e4a1c"), Picker = Color("#3a332e"),
	Won = Color("#6b5220"), Lost = Color("#3b3b40"),
}
## Seconds a bought or picked card takes to fly to the Deck counter.
@export var fly_time := 0.45
## How far a hovered card pops up (stage px; 4 grid px in the canvas motion notes = 12).
@export var hover_lift := 12.0
## Idle bob of the Level up and Card picker cards (grid pixels; 0 = still).
@export var idle_bob := 2.0

## The wipe between screens (main.tscn "Wipe"); null = screens just swap.
var wipe: ScreenWipe
var season: Season
var almanac: Almanac
## The tips (main.tscn node "Coach"); the title screen turns them on or off.
var coach: Coach
var _screens: Array[Control] = []
## The shop button that was refused (not enough Tips): it shakes once the shop is laid out again.
var _refused := ""
## Gauntlet Ante / Championship -> the table shown last, so a newly beaten one gets its stamp.
var _steps_seen := {}
var _open_screen: Control
## Won or lost, for the screens that have two colors.
var _won := true
## The last click was Back: the wipe runs the other way.
var _back := false


func _ready() -> void:
	_screens = [%Title, %DayCard, %Hub, %Lobby, %Board, %Kitchens, %Results, %LevelUp, %Picker, %Market,
			%Bookshop, %Practice, %Poster, %Bracket, %EndScreen, %Ante]
	for b: Button in [%DayContinue, %ResultsContinue, %BracketFight,
			%EndButton, %AnteFight]:
		Ui.px_button(b, "big", 30, 36.0, 0.0)
	for b: Button in [%LevelSkip, %PickerSkip, %TipsButton, %AnteSkip]:
		Ui.px_button(b, "tan", 15, 30.0, 0.0)
	%ContinueButton.pressed.connect(picked.emit.bind("continue"))
	%NewRunButton.pressed.connect(picked.emit.bind("new"))
	%GauntletButton.pressed.connect(picked.emit.bind("gauntlet"))
	%AnteFight.pressed.connect(picked.emit.bind("fight"))
	%AnteSkip.pressed.connect(picked.emit.bind("skip"))
	%TipsButton.pressed.connect(_toggle_tips)
	%DayContinue.pressed.connect(picked.emit.bind("ok"))
	%ResultsContinue.pressed.connect(picked.emit.bind("ok"))
	%LevelSkip.pressed.connect(picked.emit.bind(-1))
	%PickerSkip.pressed.connect(picked.emit.bind(-1))
	%BracketFight.pressed.connect(picked.emit.bind("fight"))
	%EndButton.pressed.connect(picked.emit.bind("ok"))
	%LobbyDuel.pressed.connect(picked.emit.bind("duel"))
	%LobbyChampionship.pressed.connect(picked.emit.bind("championship"))
	_style_door()
	_show_chef(%HostFace, ChefLook.named("tony"), "full", false)
	_show_chef(%VendorFace, ChefLook.make({apron = {type = "full", color = "#57693f"}}), "bust", false)
	for pair in [[%HubFight, "arena"], [%HubMarket, "market"], [%HubBoard, "board"], [%HubPractice, "practice"],
			[%HubBooks, "books"], [%HubAlmanac, "almanac"]]:
		(pair[0] as Button).pressed.connect(picked.emit.bind(pair[1]))
	picked.connect(func(v: Variant) -> void: _back = v is String and v == "back")
	%Toast.hide()


## Click from code (tests): the same as the player pressing that button.
func press(value: Variant) -> void:
	if _open_screen:
		picked.emit(value)


func is_open(screen_name: String) -> bool:
	return _open_screen != null and _open_screen.name == screen_name


func close() -> void:
	visible = false
	_open_screen = null


# ================================================================ screens

## Title (GDD §5.9). `saved` = the Season run on disk (null = none), `gauntlet_note` = the line under the
## Gauntlet button. Returns "gauntlet", "continue" (the saved Season) or "new" (a new Season).
func title(saved: Season, gauntlet_note := "") -> String:
	%GauntletInfo.text = gauntlet_note
	%ContinueButton.visible = saved != null
	_layout_title(saved != null)
	%ContinueInfo.text = "Day %d  ·  Level %d  ·  %d Tips" % [saved.day, saved.level, saved.run.tips] if saved else ""
	_show_tips_state()
	_hud_tips = -1
	_open(%Title, false, false, "", _title_intro)
	return String(await picked)


## The menu column: the saved run first, then the Gauntlet, then a new Season. Only the first button is
## gold, so the eye knows where to go.
func _layout_title(has_save: bool) -> void:
	var rows: Array = [[%GauntletButton, %GauntletInfo], [%NewRunButton, null]]
	if has_save:
		rows.push_front([%ContinueButton, %ContinueInfo])
	%ContinueInfo.visible = has_save
	var y := title_menu_y if has_save else title_menu_y + 50.0
	for i in rows.size():
		var b: Button = rows[i][0]
		Ui.px_button(b, "big" if i == 0 else "tan", 30, 36.0, 0.0)
		b.position.y = y
		y += b.size.y
		if rows[i][1]:
			rows[i][1].position.y = y + 8.0
			y += 44.0
		y += title_menu_gap


## The ribbon drops in, the letters land one by one, then the buttons rise (about 0.8 s; the buttons can
## be clicked from the first frame).
func _title_intro() -> void:
	if _title_tw and _title_tw.is_valid():
		_title_tw.kill()
	_title_tw = create_tween().set_parallel()
	var logo: Control = %Logo
	logo.pivot_offset = logo.size / 2.0
	logo.scale = Vector2(0.0, 1.0)
	_title_tw.tween_property(logo, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var i := 0
	for l: Control in logo.get_children():
		if not l.has_meta("rest_y"):
			l.set_meta("rest_y", l.position.y)
		var y: float = l.get_meta("rest_y")
		l.position.y = y - 150.0
		l.modulate.a = 0.0
		var at := 0.18 + 0.06 * i
		_title_tw.tween_property(l, "modulate:a", 1.0, 0.05).set_delay(at)
		_title_tw.tween_property(l, "position:y", y, 0.3).set_delay(at).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		i += 1
	%Tagline.modulate.a = 0.0
	_title_tw.tween_property(%Tagline, "modulate:a", 1.0, 0.3).set_delay(0.6)


var _title_tw: Tween
## Tips shown in the HUD chips last time (-1 = not yet).
var _hud_tips := -1


## Tips On = the Coach is on; turning them back on shows every tip again from the start.
func _toggle_tips() -> void:
	if coach == null:
		return
	if coach.is_on():
		coach.skip_all()
	else:
		coach.reset()
	_show_tips_state()


func _show_tips_state() -> void:
	%TipsButton.visible = coach != null and coach.enabled
	%TipsButton.text = "Tips: On" if coach != null and coach.is_on() else "Tips: Off"


func day_card(day: int) -> void:
	%DayNumber.text = str(day)
	var left := season.days_to_championship() if season else -1
	%DayNote.text = "" if left < 0 else ("Championship day!" if left == 0 else "Championship in %d day%s" % [left, "" if left == 1 else "s"])
	%DayLine.text = DAY_LINES[clampi(day - 1, 0, DAY_LINES.size() - 1)]
	_open(%DayCard)
	await picked


## The hub: one button per place. Returns "arena", "market", "board", "practice", "books" or "almanac".
func hub() -> String:
	var g := season as Gauntlet
	_fill_fight(g)
	%HubBoard.visible = g == null
	var notes := not season.notes_for_sale().is_empty()
	_fill_tile(%HubMarket, "Market", "card:tomato", "Market", "Buy cards and Kitchen Tools")
	_fill_tile(%HubBooks, "Bookshop", "book", "Bookshop", "New dishes to cook" if g else "New dishes and Rival Notes",
			"NEW" if notes else "")
	_fill_tile(%HubPractice, "Practice", "discard", "Practice", "Remove a weak card")
	_fill_tile(%HubAlmanac, "Title", "inspired", "Almanac", "Everything you have discovered",
			"NEW" if almanac and not almanac.unseen.is_empty() else "")
	_open(%Hub, true)
	return String(await picked)


## The big gold button: the next fight, with the face you will see.
func _fill_fight(g: Gauntlet) -> void:
	var head: Label = %Hub.get_node("Ribbon/RibbonText/Title")
	var sub: Label = %Hub.get_node("Ribbon/RibbonText/Sub")
	var b: Button = %HubFight
	_clear(b)
	_frame_button(b, "frame_gold")
	b.size.y = (660.0 if g else 480.0)
	var col := _column(b, 0.0, 30.0)
	col.add_theme_constant_override("separation", 9)
	var well := StyleBoxFlat.new()
	well.bg_color = cloth.Ante
	var face_box := Ui.panel(well)
	face_box.clip_contents = true
	face_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(face_box)
	if g:
		var f := g.current_table()
		head.text = "Ante %d of %d" % [g.ante, Gauntlet.ANTES]
		sub.text = "Spend your Tips, then take the next table"
		face_box.add_child(_face(season.look(f), "bust"))
		col.add_child(_gap(3))
		col.add_child(_t("Next table", 45, K_GOLD_HI))
		col.add_child(_wrap(_t("%s  ·  %s" % [season.enemy_def(f).name, Gauntlet.BLIND_NAMES[f.blind]], 15, TXT)))
	else:
		var left := season.days_to_championship()
		head.text = "Day %d" % season.day
		sub.text = "Championship in %d day%s" % [left, "" if left == 1 else "s"]
		face_box.add_child(_face(ChefLook.named("apis"), "bust", false))
		col.add_child(_gap(3))
		col.add_child(_t("Daily Duel", 45, K_GOLD_HI))
		col.add_child(_wrap(_t("Pick 1 of 3 rivals. The day ends after the duel.", 15, TXT)))
		_clear(%HubBoard)
		_frame_button(%HubBoard, "frame_red")
		var row := _line("crown", "The Championship: who is waiting?", TXT)
		Ui.fill(row)
		%HubBoard.add_child(row)
		_ignore_mouse(row)
	_ignore_mouse(col)


## One place on the hub: its icon on the color of the cloth you will land on, its name and one line.
func _fill_tile(b: Button, screen: String, icon_name: String, title_text: String, text: String, tag := "") -> void:
	_clear(b)
	_frame_button(b, "frame_wood")
	var col := _column(b, 0.0, 24.0)
	col.add_theme_constant_override("separation", 9)
	var well := StyleBoxFlat.new()
	well.bg_color = (cloth[screen] as Color).lightened(0.08)
	var art := Ui.panel(well, _center(Ui.icon(icon_name, TXT, 4.2)))
	art.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(art)
	col.add_child(_gap(3))
	col.add_child(_t(title_text, 30, TXT))
	col.add_child(_wrap(_t(text, 15, TXT_SOFT)))
	_ignore_mouse(col)
	if tag != "":
		var p := Ui.panel(Ui.px_box("tag_gold", 9, 0), _t(tag, 15, INK, HORIZONTAL_ALIGNMENT_CENTER, false))
		p.position = Vector2(30, 30)
		b.add_child(p)
		_ignore_mouse(p)


## The Grand Plate lobby on Championship day: "duel", "championship" or "back".
func lobby() -> String:
	var champ := season.phase() == "championship"
	%BubbleText.text = "Today is the day, chef. Five rounds, no shopping in between. Ready?" if champ \
			else "Welcome back, Apis! A daily duel to earn your Tips?"
	_fill_choice(%LobbyDuel, "pressure", "Daily Duel", "Pick 1 of 3 rivals. The day ends after the duel.",
			"" if not champ else "Closed on Championship day")
	_fill_choice(%LobbyChampionship, "crown", "Championship", "3 qualifiers, Élodie, then \"Iron\" Bruno.",
			"" if champ else "Opens on Day %d  ·  %d days left" % [season.championship_day(), season.days_to_championship()])
	_open(%Lobby, true, not champ)
	return String(await picked)


## Today's three duels as posters. Returns the picked index, -1 for Back.
func board(offers: Array[Dictionary]) -> int:
	_clear(%BoardPosters)
	for i in offers.size():
		%BoardPosters.add_child(_rival_poster(i, offers[i]))
	_open(%Board, true, true)
	var v: Variant = await picked
	return v if v is int else -1


## Starting kitchens (GDD §5.12) before a new run. Returns the picked kitchen's id, "" = back to the title.
func kitchens(list: Array[StarterKitchenDef]) -> String:
	_clear(%KitchenRow)
	for k in list:
		%KitchenRow.add_child(_kitchen_card(k))
	_open(%Kitchens, false, true, "Title")
	var v := String(await picked)
	return "" if v == "back" else v


## The Gauntlet's Ante (GDD §5.11): its three tables, the current one lit. Returns "fight", "skip" or
## "back" (to the shops).
func ante(g: Gauntlet) -> String:
	(%Ante.get_node("Ribbon/RibbonText/Title") as Label).text = "Ante %d of %d" % [g.ante, Gauntlet.ANTES]
	_clear(%AnteRow)
	var tables := g.ante_tables()
	for i in tables.size():
		var state := g.table_states[i] if i < g.table_states.size() else ("current" if i == g.table else "locked")
		%AnteRow.add_child(_table_node(g, tables[i], state))
	var f := g.current_table()
	%AnteFight.text = "Fight %s" % season.enemy_def(f).name
	%AnteSkip.visible = g.can_skip()
	if g.can_skip():
		%AnteSkip.text = "Skip: %s" % Gauntlet.TAGS[f.tag][0]
	# Fight and Skip side by side, centred as a pair; Fight alone is centred on the screen.
	var gap := 48.0
	var fight_w: float = %AnteFight.size.x
	var skip_w: float = %AnteSkip.size.x if g.can_skip() else -gap
	var x0: float = (%Ante.size.x - fight_w - gap - skip_w) / 2.0
	%AnteFight.position.x = roundf(x0)
	%AnteSkip.position.x = roundf(x0 + fight_w + gap)
	_open(%Ante, true, true, "Shops", _show_steps.bind(%AnteRow, "ante %d %d" % [g.run_seed, g.ante], g.table))
	return String(await picked)


## Results after a duel (Season.settle's dictionary).
func results(won: bool, enemy_name: String, res: Dictionary) -> void:
	%ResultsTitle.text = ("Apis beats %s" if won else "%s wins") % enemy_name
	_show_chef(%ResultsFace, ChefLook.named("apis"), "full", false)
	%ResultsFace.modulate = Color.WHITE if won else Color(0.55, 0.5, 0.5)
	_clear(%ResultsLines)
	if res.get("tips", 0) > 0:
		%ResultsLines.add_child(_line("tips", "+%d Tips" % res.tips, TXT))
	if res.get("lost_tips", 0) > 0:
		%ResultsLines.add_child(_line("tips", "−%d Tips (lost duel)" % res.lost_tips, K_RED_HI))
	if res.get("doubled", false):
		%ResultsLines.add_child(_line("tips", "Big Tipper: Tips doubled", K_GOLD_HI))
	if not season is Gauntlet:
		%ResultsLines.add_child(_xp_bar(res.get("xp", 0)))
	if res.get("level_ups", 0) > 0:
		%ResultsLines.add_child(_line("crown", "LEVEL UP! You are level %d." % season.level, K_GOLD_HI))
	if res.get("healed", 0) > 0:
		%ResultsLines.add_child(_line("confidence", "+%d Confidence before the next round" % res.healed, TXT))
	_won = won
	_open(%Results, false, false, "", _results_intro.bind(res))
	await picked


## The title drops in, then the lines land one by one; Tips count up and the XP bar fills.
func _results_intro(res: Dictionary) -> void:
	var tw := create_tween().set_parallel()
	var audio := get_node_or_null("/root/Audio")
	var head: Control = %ResultsTitle
	head.pivot_offset = head.size / 2.0
	head.scale = Vector2.ONE * 1.5
	tw.tween_property(head, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var i := 0
	for row: Control in %ResultsLines.get_children():
		var wait := 0.25 + 0.22 * i
		row.modulate.a = 0.0
		tw.tween_property(row, "modulate:a", 1.0, 0.12).set_delay(wait)
		if audio:
			tw.tween_callback(audio.play_event.bind("stack_note", {step = i * 2, volume_db = -2.0})).set_delay(wait)
		for bar in row.find_children("*", "ProgressBar", true, false):
			var to: float = bar.value
			bar.step = 0.01
			# A level-up starts over from an empty bar; else it fills from the XP before this duel.
			bar.value = maxf(0.0, to - float(res.get("xp", 0)))
			tw.tween_property(bar, "value", to, count_time).set_delay(wait + 0.1).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		i += 1
	var tips: int = res.get("tips", 0)
	if tips > 0:
		# The Tips line is always the first one.
		var l: Label = %ResultsLines.get_child(0).find_children("*", "Label", true, false)[0]
		l.custom_minimum_size.x = l.get_minimum_size().x
		tw.tween_method(func(v: float) -> void: l.text = "+%d Tips" % roundi(v), 0.0, float(tips), count_time).set_delay(0.25)


## Level-up (GDD §5.5): pick 1 of 3 run modifiers. Returns the index, -1 = skip.
func level_up(level: int, offer: Array[ModifierDef], bonus: String) -> int:
	(%LevelUp.get_node("Ribbon/RibbonText/Title") as Label).text = "Level %d!" % level
	(%LevelUp.get_node("Ribbon/RibbonText/Sub") as Label).text = "+%d max Confidence%s" % [season.level_confidence, bonus]
	_clear(%LevelCards)
	for i in offer.size():
		var card := _modifier_card(i, offer[i])
		_bob(card, card)
		%LevelCards.add_child(card)
	_open(%LevelUp)
	var v: Variant = await picked
	return v if v is int else -1


## Real cards to pick 1 of (card reward, card removal). `offers`: [{card, ribbon}]. -1 = skip.
## The picked card flies to the Deck counter, or with `keep` off (removal) it drops out of sight.
func pick_card(title: String, sub: String, offers: Array[Dictionary], keep := true) -> int:
	(%Picker.get_node("Ribbon/RibbonText/Title") as Label).text = title
	(%Picker.get_node("Ribbon/RibbonText/Sub") as Label).text = sub
	_clear(%PickerCards)
	var s := minf(picker_scale, 1800.0 / maxf(1.0, offers.size()) / (CARD_PX.x + 60.0))
	%PickerCards.add_theme_constant_override("separation", 144 if s >= picker_scale else 24)
	for i in offers.size():
		var b := _card_button(offers[i].card, offers[i].get("ribbon", ""), s, picked.emit.bind(i))
		var holder: Control = b.find_child("Holder", true, false)
		b.mouse_entered.connect(%HoverPillar.show_for.bind(holder))
		b.mouse_exited.connect(%HoverPillar.fade.bind(holder))
		_bob(holder, b)
		%PickerCards.add_child(b)
	_open(%Picker, true)
	var v: Variant = await picked
	if v is int and v >= 0 and v < %PickerCards.get_child_count():
		_fly_card(%PickerCards.get_child(v), offers[v].card, s, keep)
	return v if v is int else -1


## The Market until the player walks out: cards (by level) and Kitchen Tools.
func market() -> void:
	while true:
		_clear(%MarketCards)
		for i in season.market_stock().size():
			var o: Dictionary = season.market_stock()[i]
			almanac.discover_card(o.card.id) if almanac else null
			var label := "SOLD" if o.sold else "%d Tips" % o.price
			var b := _card_button(o.card, label, market_scale, picked.emit.bind("card:%d" % i),
					o.sold or not season.run.can_afford(o.price))
			b.set_meta("value", "card:%d" % i)
			%MarketCards.add_child(b)
		for r in range(1, CardDef.Rarity.size()):
			if not season.rarity_unlocked(r):
				%MarketCards.add_child(_locked_slot("%s\nLevel %d" % [CardDef.Rarity.keys()[r].capitalize(),
						season.rarity_levels[r]]))
				break
		_clear(%MarketTools)
		for t in season.tools_for_sale():
			%MarketTools.add_child(_shop_item(t.name, t.describe(), season.tool_price, "tool:" + t.id, Color("#73875a")))
		if season.tools_for_sale().is_empty():
			%MarketTools.add_child(_locked_slot("Sold out"))
		_open(%Market, true, true)
		var v := String(await picked)
		if v == "back":
			return
		var ok := false
		var sold_out := false
		if v.begins_with("card:"):
			var slot := int(v.substr(5))
			var card: CardDef = season.market_stock()[slot].card
			sold_out = season.market_stock()[slot].sold
			ok = season.buy_card(slot)
			if ok:
				_fly_card(%MarketCards.get_child(slot), card, market_scale)
		else:
			ok = season.buy_tool(v.substr(5))
			if ok:
				_stamp_away(v)
		if not ok:
			_refused = v
		toast("Bought!" if ok else ("Sold out" if sold_out else "Not enough Tips"))


## The Bookshop: Recipe Books (one on sale) and Rival Notes (from Day 3).
func bookshop() -> void:
	while true:
		_clear(%BookList)
		for o in season.books_for_sale():
			var names := PackedStringArray()
			for r in o.book.recipes:
				names.append(r.name)
			%BookList.add_child(_shop_item(o.book.name + ("  ·  ON SALE" if o.sale else ""), " · ".join(names),
					o.price, "book:" + o.book.id, Color("#4f6684"), Vector2(1116, 144), o.sale))
		if season.books_for_sale().is_empty():
			%BookList.add_child(_locked_slot("You own every book."))
		_clear(%NotesList)
		for n: Control in [%Bookshop.get_node("NotesBoard"), %NotesTitle, %NotesList]:
			n.visible = not season is Gauntlet
		if not season is Gauntlet and season.day < season.notes_from_day:
			%NotesList.add_child(_locked_slot("Sold from Day %d" % season.notes_from_day, Vector2(520, 520)))
		for id in [] if season is Gauntlet else [season.boss, season.elite]:
			var e := GameDB.enemy(id)
			if season.scouted.has(id):
				%NotesList.add_child(_note_card(e, true))
			elif season.notes_for_sale().has(id):
				%NotesList.add_child(_note_card(e, false))
		_open(%Bookshop, true, true)
		var v := String(await picked)
		if v == "back":
			return
		if v.begins_with("book:"):
			if season.buy_book(v.substr(5)):
				_stamp_away(v)
				toast("Book mastered!")
			else:
				_refused = v
				toast("Not enough Tips")
		elif v.begins_with("notes:"):
			var id := v.substr(6)
			if season.buy_notes(id):
				var e := GameDB.enemy(id)
				if almanac:
					almanac.reveal_weakness(id, e.weakness)
					if e.weakness_phase2 != RecipeDef.HOME:
						almanac.reveal_weakness(id, e.weakness_phase2)
				toast("%s is weak to %s!" % [e.name, RecipeDef.cuisine_name(e.weakness)])
			else:
				_refused = v
				toast("Not enough Tips")


## Practice Kitchen (GDD §5.8): paid card removal once a day. Upgrade and Master a Recipe are not built.
func practice() -> void:
	while true:
		_clear(%PracticeServices)
		var can := season.can_remove_today() and season.run.can_afford(season.removal_cost())
		var note := "%d Tips" % season.removal_cost() if season.can_remove_today() else "Done for today"
		%PracticeServices.add_child(_service("discard", "Remove a card", "Thin your deck. +25 Tips each time.", note, can, "remove"))
		_open(%Practice, true, true)
		var v := String(await picked)
		if v != "remove":
			return
		var unique: Array[CardDef] = []
		for c in season.run.deck:
			if not unique.has(c):
				unique.append(c)
		var shown: Array[Dictionary] = []
		for c in unique:
			shown.append({card = c, ribbon = "×%d" % season.run.count_card(c)})
		var i := await pick_card("Remove a card", "%d Tips  ·  Skip = keep them all" % season.removal_cost(), shown, false)
		if i >= 0 and season.remove_card(unique[i]):
			toast("Removed %s." % unique[i].name)


## Close-up of the Championship poster (the Notice Board).
func poster() -> void:
	var b := GameDB.enemy(season.boss)
	_clear(%PosterFace)
	var f := _face(ChefLook.named(b.id), "bust")
	Ui.fill(f)
	%PosterFace.add_child(f)
	%PosterName.text = b.name
	%PosterCuisine.text = "Specialty %s   ·   Weakness %s" % [RecipeDef.cuisine_name(b.specialty), _weakness(b)]
	var left := season.days_to_championship()
	%PosterWhen.text = "TODAY" if left <= 0 else ("TOMORROW" if left == 1 else "In %d days" % left)
	_open(%Poster, true, true)
	await picked


## Championship bracket: five rounds, the current one lit. Waits for Fight.
func bracket(rounds: Array[Dictionary], current: int) -> void:
	_clear(%BracketRow)
	var names := ["Round 1", "Round 2", "Round 3", "Semi-final", "FINAL"]
	for i in rounds.size():
		var state := "done" if i + 1 < current else ("current" if i + 1 == current else "locked")
		%BracketRow.add_child(_bracket_node(season.enemy_def(rounds[i]), season.look(rounds[i]), names[i], state,
				i == rounds.size() - 1))
	%BracketFight.text = "Round %d: %s" % [current, season.enemy_def(rounds[current - 1]).name]
	_open(%Bracket, true, false, "", _show_steps.bind(%BracketRow, "bracket %d" % season.run_seed, current - 1))
	await picked


## The end of a run: champion or knocked out.
func end_screen(won: bool, lines: PackedStringArray) -> void:
	%EndTitle.text = "CHAMPION!" if won else "Run over"
	%EndTitle.add_theme_color_override("font_color", Color("#ffe14a") if won else Color.WHITE)
	%EndLines.text = "\n".join(lines)
	_show_chef(%EndFace, ChefLook.named("apis"), "full", false)
	%EndFace.visible = won
	%EndScreen.get_node("Podium").visible = won
	%EndScreen.get_node("LuxeFx").visible = won
	_won = won
	_open(%EndScreen)
	await picked


func toast(text: String) -> void:
	var t: Label = %Toast
	t.text = text
	t.add_theme_stylebox_override("normal", Ui.px_box("paper", 18, 6))
	t.add_theme_color_override("font_color", INK)
	t.show()
	t.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_interval(1.3)
	tw.tween_property(t, "modulate:a", 0.0, 0.3)
	tw.tween_callback(t.hide)


# ================================================================ motion

## A copy of card button `b`'s card flies in an arc to the Deck counter, which hops when it lands. With
## `keep` off it tips over and drops instead. It lives in FlyLayer, so the screen can change meanwhile.
func _fly_card(b: Control, def: CardDef, s: float, keep := true) -> void:
	var from: Vector2 = (b.find_child("Holder", true, false) as Control).global_position
	var px := CARD_PX * s
	var g := Control.new()
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	g.size = px
	g.pivot_offset = px / 2.0
	%FlyLayer.add_child(g)
	g.global_position = from
	var v: CardView = CARD_VIEW.instantiate()
	g.add_child(v)
	v.setup(CardInstance.new(-1, def), true, false)
	v.pivot_offset = Vector2.ZERO
	v.set_base_scale(s)
	_ignore_mouse(v)
	var tw := g.create_tween()
	if not keep:
		tw.tween_property(g, "position:y", from.y - 30.0, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(g, "position:y", from.y + 900.0, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(g, "rotation", 0.5, 0.5)
		tw.parallel().tween_property(g, "modulate", Color(0.3, 0.28, 0.28, 0.0), 0.5)
		tw.tween_callback(g.queue_free)
		return
	tw.tween_property(g, "scale", Vector2.ONE * 1.12, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(k: float) -> void:
		var to := _deck_point() - px / 2.0
		g.global_position = from.lerp(to, k) + Vector2(0, sin(k * PI) * 120.0)
		g.scale = Vector2.ONE * lerpf(1.12, 0.12, k)
		g.rotation = k * 0.5, 0.0, 1.0, fly_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		g.queue_free()
		var audio := get_node_or_null("/root/Audio")
		if audio:
			audio.play_event("card_place")
		var chip: Control = %Hud.get_node_or_null("DeckChip")
		if chip:
			_hop(chip))


## Centre of the Deck chip; the top right corner while a screen without the HUD is open.
func _deck_point() -> Vector2:
	var chip: Control = %Hud.get_node_or_null("DeckChip")
	return chip.get_global_rect().get_center() if chip and chip.size.x > 0.0 else Vector2(1780, 50)


## A bought tool or book: its row lifts off the shelf, gets a SOLD stamp and slides away.
func _stamp_away(value: String) -> void:
	var b := _button_for(value)
	if b == null:
		return
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.set_meta("no_juice", true)
	b.reparent(%FlyLayer)
	var st := Stamp.make("SOLD", K_GOLD_HI, 30)
	b.add_child(st)
	st.slam()
	var tw := b.create_tween()
	tw.tween_interval(0.5)
	tw.tween_property(b, "position:x", b.position.x + 160.0, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(b, "modulate:a", 0.0, 0.25)
	tw.tween_callback(b.queue_free)


func _button_for(value: String) -> Button:
	for b: Button in _open_screen.find_children("*", "Button", true, false):
		if b.get_meta("value", "") == value:
			return b
	return null


## "No": the button you cannot pay for shakes its head.
func _shake(b: Control) -> void:
	await get_tree().process_frame  # the container sorts it first
	if not is_instance_valid(b) or not b.is_inside_tree():
		return
	var x := b.position.x
	var tw := b.create_tween()
	for d: float in [-12.0, 12.0, -9.0, 6.0, 0.0]:
		tw.tween_property(b, "position:x", x + d, 0.05)


func _hop(c: Control) -> void:
	var tw := c.create_tween()
	tw.tween_callback(func() -> void: c.pivot_offset = c.size / 2.0).set_delay(0.02)
	tw.tween_property(c, "scale", Vector2.ONE * 1.2, 0.07).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(c, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Ante and bracket: the arrow stands over table `now`. Tables beaten since the last look get their stamp
## first, then the arrow hops on.
func _show_steps(row: Control, key: String, now: int) -> void:
	var before: int = _steps_seen.get(key, now)
	_steps_seen[key] = now
	var nodes := row.get_children()
	var wait := 0.4  # the wipe is gone by then
	for i in range(before, now):
		var st: Stamp = nodes[i].find_child("Stamp", true, false)
		if st:
			st.slam(wait)
			wait += 0.3
	await get_tree().process_frame  # the row is sorted now
	if now >= nodes.size() or not is_instance_valid(nodes[now]) or not nodes[now].is_visible_in_tree():
		return
	var marker: StepMarker = %StepMarker
	if before < now:
		marker.point(nodes[now], nodes[before], wait, _hop.bind(nodes[now]))
	else:
		marker.point(nodes[now])


## A stamp over the whole of `p` (a container would lay the stamp out itself, so it sits in a plain box).
func _add_stamp(p: Container, words: String, ink: Color, px := 45) -> void:
	var box := Control.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var st := Stamp.make(words, ink, px)
	st.name = "Stamp"
	box.add_child(st)
	p.add_child(box)


# ================================================================ building blocks

## Change to `screen`: the wipe covers the old one, then _show_screen swaps them and runs `shown` (the
## screen's own entrance).
func _open(screen: Control, hud := false, door := false, door_label := "Back", shown := Callable()) -> void:
	var again := _open_screen == screen
	_open_screen = screen
	if again and wipe and wipe.closing():
		return  # still on its way in
	var swap := _show_screen.bind(screen, hud, door, door_label, shown, again)
	if again or wipe == null:
		swap.call()
	else:
		wipe.cross(swap, _cloth_color(screen), _back)
	_back = false


func _cloth_color(screen: Control) -> Color:
	var key := String(screen.name)
	if screen in [%Results, %EndScreen]:
		key = "Won" if _won else "Lost"
	return cloth[key]


func _show_screen(screen: Control, hud: bool, door: bool, door_label: String, shown: Callable, again: bool) -> void:
	visible = true
	(%Cloth.material as ShaderMaterial).set_shader_parameter("base", _cloth_color(screen))
	for s in _screens:
		s.visible = s == screen
	%StepMarker.hide()
	%Hud.visible = hud
	if hud:
		_fill_hud()
	%Door.visible = door
	%DoorLabel.text = door_label
	if _refused != "":
		var no := _button_for(_refused)
		_refused = ""
		if no:
			_shake(no)
	# A shop opens itself again after every purchase: no pop-in then.
	if again:
		return
	if shown.is_valid():
		shown.call()
	# No clicks until the new screen is laid out: on its first frame the cards still sit on top of each
	# other, so a click during a hitch (or a double click) could pick the wrong one.
	screen.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	create_tween().tween_callback(screen.set_mouse_behavior_recursive.bind(Control.MOUSE_BEHAVIOR_INHERITED)).set_delay(click_guard)
	_stagger_in(screen)


## A screen's buttons and cards pop in one after another. Only scale and alpha move, so containers, the
## idle bob and clicks are not disturbed.
func _stagger_in(screen: Control) -> void:
	if stagger <= 0.0:
		return
	var n := 0
	for b: BaseButton in screen.find_children("*", "BaseButton", true, false):
		if not b.is_visible_in_tree() or b.has_meta("no_juice"):
			continue
		var tw := b.create_tween().set_parallel()
		var wait := 0.05 + stagger * mini(n, 12)
		b.modulate.a = 0.0
		tw.tween_property(b, "modulate:a", 1.0, 0.14).set_delay(wait)
		# The size is only known after the containers sorted: pivot and scale start with the delay.
		tw.tween_callback(func() -> void:
			b.pivot_offset = b.size / 2.0
			b.scale = Vector2.ONE * 0.86).set_delay(wait)
		tw.tween_property(b, "scale", Vector2.ONE, 0.24).from(Vector2.ONE * 0.86).set_delay(wait + 0.01) \
				.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		n += 1


func _fill_hud() -> void:
	_clear(%Hud)
	var run := season.run
	var tips := _chip("tips", str(run.tips), "Tips")
	%Hud.add_child(tips)
	if run.tips != _hud_tips and _hud_tips >= 0:
		# Tips earned or spent: the chip hops and the number runs up or down.
		_hop(tips)
		var l: Label = tips.find_children("*", "Label", true, false)[0]
		var was := _hud_tips
		l.text = str(maxi(was, run.tips))
		l.custom_minimum_size.x = l.get_minimum_size().x  # the chips beside it stay put
		l.text = str(was)
		tips.create_tween().tween_method(func(x: float) -> void: l.text = str(roundi(x)), float(was), float(run.tips), 0.4) \
				.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_hud_tips = run.tips
	var g := season as Gauntlet
	var lv := _chip("", "Lv %d" % season.level, "Head Chef = level up" if g else "%d / %d XP" % [season.xp, season.xp_for_next()], K_GOLD_HI)
	%Hud.add_child(lv)
	%Hud.add_child(_chip("confidence", str(run.confidence), "/ %d" % run.max_confidence))
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	%Hud.add_child(gap)
	if g:
		%Hud.add_child(_chip("", "Ante %d / %d" % [g.ante, Gauntlet.ANTES], Gauntlet.BLIND_NAMES[g.blind()]))
	else:
		var left := season.days_to_championship()
		%Hud.add_child(_chip("", "Day %d" % season.day, "Championship!" if left <= 0 else "Championship in %d" % left))
	var rep := run.reputation()
	var deck := _chip("book", str(run.deck.size()), "Deck" + ("  ·  Known for %s" % RecipeDef.cuisine_name(rep) if rep != "" else ""))
	deck.name = "DeckChip"
	%Hud.add_child(deck)


func _chip(icon_name: String, value: String, note: String, value_color := TXT) -> PanelContainer:
	var row := Ui.hbox(0.0)
	row.add_theme_constant_override("separation", 15)
	if icon_name != "":
		row.add_child(Ui.icon(icon_name, TXT, 1.45))
	row.add_child(_t(value, 15, value_color))
	row.add_child(_t(note, 15, TXT_DIM))
	var p := Ui.panel(Ui.px_box("chip", 6, 0), row)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


## The round red door back one step: the canvas door piece, lighter on hover.
func _style_door() -> void:
	var d: Button = %Door
	var normal := StyleBoxTexture.new()
	normal.texture = load(Ui.PX_DIR % "door")
	var hover := StyleBoxTexture.new()
	hover.texture = load(Ui.PX_DIR % "door_hover")
	for st in ["normal", "pressed", "focus"]:
		d.add_theme_stylebox_override(st, normal)
	d.add_theme_stylebox_override("hover", hover)
	d.add_theme_stylebox_override("hover_pressed", hover)
	d.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	d.pressed.connect(picked.emit.bind("back"))


func _fill_choice(b: Button, icon_name: String, title: String, text: String, lock: String) -> void:
	for c in b.get_children():
		c.queue_free()
	_frame_button(b, "frame_stone" if lock != "" else "frame_gold")
	b.disabled = lock != ""
	var col := _column(b, 0.0, 36.0)
	col.add_theme_constant_override("separation", 12)
	col.add_child(_center(Ui.icon("lock" if lock != "" else icon_name, K_GOLD if lock == "" else TXT_DIM, 4.2)))
	col.add_child(_gap(12))
	col.add_child(_t(title, 30, TXT if lock == "" else TXT_GREY))
	col.add_child(_wrap(_t(text, 15, TXT_SOFT if lock == "" else TXT_GREY, HORIZONTAL_ALIGNMENT_CENTER, false)))
	if lock != "":
		col.add_child(_gap(24))
		col.add_child(_wrap(_t(lock, 15, K_GOLD)))


func _rival_poster(i: int, o: Dictionary) -> Button:
	var e := season.enemy_def(o)
	var b := Button.new()
	b.name = "Poster%d" % i
	b.custom_minimum_size = Vector2(420, 600)
	_frame_button(b, "poster", "poster")
	var col := _column(b, 0.0, 15.0)
	col.alignment = BoxContainer.ALIGNMENT_BEGIN
	col.add_theme_constant_override("separation", 6)
	var tier_col: Color = TIER_COLORS.get(o.tier, K_GOLD)
	var band_box := StyleBoxFlat.new()
	band_box.bg_color = tier_col
	band_box.border_color = tier_col.darkened(0.25)
	band_box.border_width_bottom = 3
	band_box.content_margin_top = 9
	band_box.content_margin_bottom = 6
	col.add_child(Ui.panel(band_box, _t(String(o.tier).to_upper(), 15, TXT)))
	var well := StyleBoxFlat.new()
	well.bg_color = Color("#3a302b")
	well.border_color = Color("#100d0d")
	well.border_width_top = 3
	var face_box := Ui.panel(well)
	face_box.custom_minimum_size = Vector2(360, 240)
	face_box.clip_contents = true
	var face := _face(season.look(o), "bust")
	face_box.add_child(face)
	col.add_child(face_box)
	col.add_child(_gap(6))
	col.add_child(_t("%s · Lv %d" % [e.name, o.level], 30, INK, HORIZONTAL_ALIGNMENT_CENTER, false))
	col.add_child(_wrap(_t(e.title, 15, INK_SOFT, HORIZONTAL_ALIGNMENT_CENTER, false)))
	col.add_child(_t("%s · Weak: %s" % [RecipeDef.cuisine_name(e.specialty), _weakness(e)], 15, INK_SOFT,
			HORIZONTAL_ALIGNMENT_CENTER, false))
	var rule := ColorRect.new()
	rule.color = Color("#a8896f")
	rule.custom_minimum_size = Vector2(0, 3)
	col.add_child(_gap(6))
	col.add_child(rule)
	col.add_child(_t("+%d Tips · +%d XP" % [season.reward_tips(o), season.reward_xp(o)], 15, INK, HORIZONTAL_ALIGNMENT_CENTER, false))
	var picks := int(season.card_picks.get(o.tier, 0))
	if picks > 0:
		col.add_child(_t("+ pick a card" if picks == 1 else "+ pick %d cards" % picks, 15, RED_INK,
				HORIZONTAL_ALIGNMENT_CENTER, false))
	b.pressed.connect(picked.emit.bind(i))
	return b


## One starting kitchen: how hard it is, its emblem, the ingredients in its deck and what they cook.
func _kitchen_card(k: StarterKitchenDef) -> Button:
	var b := Button.new()
	b.name = "Kitchen_" + k.id
	b.custom_minimum_size = kitchen_card_size
	_frame_button(b, "frame_tan")
	var col := _column(b, 0.0, 30.0)
	col.alignment = BoxContainer.ALIGNMENT_BEGIN
	col.add_theme_constant_override("separation", 9)
	var band := StyleBoxFlat.new()
	band.bg_color = TIER_COLORS.get(k.tier, K_GOLD)
	band.border_color = band.bg_color.darkened(0.25)
	band.border_width_bottom = 3
	band.content_margin_top = 9
	band.content_margin_bottom = 6
	col.add_child(Ui.panel(band, _t(k.tier.to_upper(), 15, TXT)))
	col.add_child(_gap(3))
	col.add_child(_center(Ui.icon("cuisine:" + k.emblem, TXT, 4.0)))
	col.add_child(_t(k.name, 30, K_GOLD_HI))
	col.add_child(_wrap(_t(k.text, 15, TXT, HORIZONTAL_ALIGNMENT_CENTER, false)))
	col.add_child(_gap(6))
	col.add_child(_t("YOU START WITH", 15, TXT_DIM))
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 9)
	for c in k.deck.cards:
		if c.is_ingredient():
			grid.add_child(Ui.ingredient_icon(c.id, TXT, 2.1))
	col.add_child(_center(grid))
	col.add_child(_gap(6))
	col.add_child(_t("YOU CAN COOK", 15, TXT_DIM))
	var names := PackedStringArray()
	for id in k.dishes:
		names.append(GameDB.recipe(id).name)
	col.add_child(_wrap(_t("  ·  ".join(names), 15, TXT, HORIZONTAL_ALIGNMENT_CENTER, false)))
	_ignore_mouse(col)
	b.pressed.connect(picked.emit.bind(k.id))
	return b


func _modifier_card(i: int, m: ModifierDef) -> Button:
	var b := Button.new()
	b.name = "Mod%d" % i
	b.custom_minimum_size = Vector2(420, 498)
	_frame_button(b, "frame_tan")
	var col := _column(b, 0.0, 30.0)
	col.add_theme_constant_override("separation", 9)
	col.add_child(_t("RARE" if m.is_rare() else "COMMON", 15, K_PLUM_HI if m.is_rare() else TXT_DIM))
	var disc := StyleBoxFlat.new()
	disc.bg_color = Color("#3a2f2a")
	disc.set_corner_radius_all(78)
	disc.anti_aliasing = false
	var icon_box := Ui.panel(disc, _center(Ui.icon(m.icon, TXT, 4.6)))
	icon_box.custom_minimum_size = Vector2(156, 156)
	col.add_child(_center(icon_box))
	col.add_child(_gap(6))
	col.add_child(_wrap(_t(m.name, 30, TXT)))
	col.add_child(_wrap(_t(m.describe(), 15, TXT_DIM, HORIZONTAL_ALIGNMENT_CENTER, false)))
	b.pressed.connect(picked.emit.bind(i))
	return b


## A real card (CardView) as a button with a tag above it (a price, "SOLD", "×2", "From X's kitchen").
## Hover pops the card up one step; the Card picker adds its light pillar (HoverPillar) on top.
func _card_button(def: CardDef, ribbon: String, s: float, on_press: Callable, dim := false) -> Button:
	var px := CARD_PX * s
	var b := Button.new()
	b.custom_minimum_size = px + Vector2(24, 64)
	b.flat = true
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var col := _column(b, 0.0, 0.0)
	col.add_theme_constant_override("separation", 9)
	if ribbon != "":
		var gold := ribbon.begins_with("From")
		var tag := Ui.panel(Ui.px_box("tag_gold" if gold else "tag", 9, 0), _t(ribbon, 15, INK, HORIZONTAL_ALIGNMENT_CENTER, false))
		tag.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		if dim:
			tag.modulate = Color(0.6, 0.6, 0.6)
		col.add_child(tag)
	var holder := Control.new()
	holder.name = "Holder"
	holder.custom_minimum_size = px
	holder.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(holder)
	var v: CardView = CARD_VIEW.instantiate()
	holder.add_child(v)
	v.setup(CardInstance.new(-1, def), true, false)
	v.pivot_offset = Vector2.ZERO
	v.set_base_scale(s)
	if dim:
		holder.modulate = Color(0.45, 0.45, 0.45)
	_ignore_mouse(col)
	b.pressed.connect(on_press)
	b.mouse_entered.connect(func() -> void:
		create_tween().tween_property(holder, "position:y", -hover_lift, 0.12))
	b.mouse_exited.connect(func() -> void:
		create_tween().tween_property(holder, "position:y", 0.0, 0.15))
	return b


func _shop_item(title: String, text: String, price: int, value: String, color: Color, size := Vector2(690, 174),
		gold := false) -> Button:
	var b := Button.new()
	b.custom_minimum_size = size
	_frame_button(b, "frame_gold" if gold else "frame_wood")
	var row := Ui.hbox(0.0)
	row.add_theme_constant_override("separation", 24)
	Ui.fill(row)
	row.offset_left = 30
	row.offset_right = -30
	row.offset_top = 15
	row.offset_bottom = -21
	var spine := ColorRect.new()
	spine.color = color
	spine.custom_minimum_size = Vector2(42, 78)
	spine.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(spine)
	var col := Ui.vbox(0.0)
	col.add_theme_constant_override("separation", 9)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(_t(title, 15, TXT, HORIZONTAL_ALIGNMENT_LEFT))
	col.add_child(_wrap(_t(text, 15, TXT_DIM, HORIZONTAL_ALIGNMENT_LEFT, false)))
	row.add_child(col)
	var afford := season.run.can_afford(price)
	var tag := Ui.panel(Ui.px_box("tag", 9, 0), _t("%d Tips" % price, 15, INK, HORIZONTAL_ALIGNMENT_CENTER, false))
	tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if not afford:
		tag.modulate = Color(0.6, 0.6, 0.6)
	row.add_child(tag)
	b.add_child(row)
	_ignore_mouse(row)
	b.set_meta("value", value)
	b.pressed.connect(picked.emit.bind(value))
	return b


func _note_card(e: EnemyDef, bought: bool) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(250, 420)
	_frame_button(b, "frame_red" if e.boss else "frame_wood")
	b.disabled = bought
	var col := _column(b, 0.0, 24.0)
	col.add_theme_constant_override("separation", 9)
	var face := _face(ChefLook.named(e.id), "bust")
	face.custom_minimum_size = Vector2(200, 190)
	face.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(face)
	col.add_child(_wrap(_t(e.name, 15, TXT)))
	col.add_child(_wrap(_t("Weak to %s" % RecipeDef.cuisine_name(e.weakness) if bought else "Reveals the weakness",
			15, TXT_DIM, HORIZONTAL_ALIGNMENT_CENTER, false)))
	if not bought:
		var tag := Ui.panel(Ui.px_box("tag", 9, 0), _t("%d Tips" % season.notes_price, 15, INK, HORIZONTAL_ALIGNMENT_CENTER, false))
		col.add_child(_center(tag))
	b.set_meta("value", "notes:" + e.id)
	b.pressed.connect(picked.emit.bind("notes:" + e.id))
	return b


func _service(icon_name: String, title: String, text: String, note: String, enabled: bool, value: String) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(480, 630)
	_frame_button(b, "frame_wood")
	b.disabled = not enabled
	var col := _column(b, 0.0, 24.0)
	col.alignment = BoxContainer.ALIGNMENT_BEGIN
	col.add_theme_constant_override("separation", 9)
	var art := StyleBoxFlat.new()
	art.bg_color = cloth.Practice.lightened(0.08)
	art.border_color = Color("#100d0d")
	art.border_width_top = 3
	var art_box := Ui.panel(art, _center(Ui.icon(icon_name, TXT, 5.0)))
	art_box.custom_minimum_size = Vector2(0, 222)
	col.add_child(art_box)
	col.add_child(_gap(15))
	col.add_child(_wrap(_t(title, 30, TXT if enabled else TXT_GREY)))
	col.add_child(_gap(6))
	col.add_child(_wrap(_t(text, 15, TXT_DIM, HORIZONTAL_ALIGNMENT_CENTER, false)))
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(spacer)
	var price := Ui.panel(Ui.px_box("button_tan", 30, 0), _t(note, 15, TXT))
	price.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(price)
	if not enabled:
		b.modulate = Color(0.7, 0.7, 0.7)
	b.pressed.connect(picked.emit.bind(value))
	return b


func _bracket_node(e: EnemyDef, look: Dictionary, round_name: String, state: String, boss: bool) -> PanelContainer:
	var piece := "frame_gold" if state == "current" else ("frame_red" if boss else "frame_stone")
	var p := Ui.panel(Ui.px_box(piece, 3, 6))
	p.custom_minimum_size = Vector2(330, 450) if boss else Vector2(288, 396)
	p.size_flags_vertical = Control.SIZE_SHRINK_END
	var col := Ui.vbox(0.0)
	col.add_theme_constant_override("separation", 6)
	var well := StyleBoxFlat.new()
	well.bg_color = Color("#4a3c33") if state == "current" else (Color("#3a1513") if boss else Color("#2a2422"))
	var face_box := Ui.panel(well)
	face_box.clip_contents = true
	face_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var face := _face(look, "bust")
	face_box.add_child(face)
	if state == "locked":
		face.modulate = Color(0.45, 0.45, 0.45)
	elif state == "done":
		face.modulate = Color(0.6, 0.6, 0.6)
	col.add_child(face_box)
	col.add_child(_wrap(_t(e.name, 15, TXT if state == "current" else TXT_DIM)))
	var label_col := K_GOLD_HI if state == "current" else (K_RED_HI if boss else TXT_GREY)
	col.add_child(_t(round_name, 15, label_col, HORIZONTAL_ALIGNMENT_CENTER, false))
	p.add_child(col)
	if state == "done":
		_add_stamp(p, "WON", K_GOLD_HI)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ignore_mouse(col)
	return p


## One table on the Ante screen: the rival, the reward, and the Tag (Small, Big) or the Boss Rule.
## state: "won", "skipped", "current" or "locked".
func _table_node(g: Gauntlet, f: Dictionary, state: String) -> PanelContainer:
	var boss: bool = f.blind == "boss"
	var piece := "frame_gold" if state == "current" else ("frame_red" if boss else "frame_stone")
	var p := Ui.panel(Ui.px_box(piece, 3, 6))
	p.custom_minimum_size = Vector2(500, 618)
	var col := Ui.vbox(0.0)
	col.add_theme_constant_override("separation", 6)
	col.add_child(_t(String(Gauntlet.BLIND_NAMES[f.blind]).to_upper(), 15, K_RED_HI if boss else (K_GOLD_HI if state == "current" else TXT_DIM)))
	var well := StyleBoxFlat.new()
	well.bg_color = Color("#4a3c33") if state == "current" else (Color("#3a1513") if boss else Color("#2a2422"))
	var face_box := Ui.panel(well)
	face_box.clip_contents = true
	face_box.custom_minimum_size = Vector2(0, 228)
	var face := _face(season.look(f), "bust")
	face_box.add_child(face)
	if state != "current" and state != "locked":
		face.modulate = Color(0.45, 0.45, 0.45)
	col.add_child(face_box)
	var e := season.enemy_def(f)
	col.add_child(_wrap(_t("%s  ·  Lv %d" % [e.name, f.level] if not boss else e.name, 30, TXT)))
	col.add_child(_wrap(_t("%s  ·  Weak: %s" % [RecipeDef.cuisine_name(e.specialty), _weakness(e)], 15, TXT_DIM)))
	var reward := "+%d Tips" % g.reward_tips(f)
	var picks := int(g.table_cards.get(f.blind, 0))
	if picks > 0:
		reward += "  ·  pick a card"
	if boss:
		reward += "  ·  level up"
	col.add_child(_t(reward, 15, TXT_SOFT))
	col.add_child(_gap(6))
	if boss:
		var rule: Array = Gauntlet.RULES[f.rule]
		col.add_child(_t("BOSS RULE: " + String(rule[0]).to_upper(), 15, K_RED_HI))
		col.add_child(_wrap(_t(rule[1], 15, TXT)))
	elif f.kind == "tutorial":
		col.add_child(_t("THE FIRST DUEL", 15, K_GOLD_HI))
		col.add_child(_wrap(_t("Tony shows you the ropes. Cannot be skipped.", 15, TXT_DIM)))
	else:
		var tag: Array = Gauntlet.TAGS[f.tag]
		col.add_child(_t("SKIP TAG: " + String(tag[0]).to_upper(), 15, K_TEAL_HI))
		col.add_child(_wrap(_t(Gauntlet.tag_text(f.tag, g), 15, TXT_DIM)))
	p.add_child(col)
	if state == "won":
		_add_stamp(face_box, "WON", K_GOLD_HI)
	elif state == "skipped":
		_add_stamp(face_box, "SKIPPED", TXT_SOFT, 30)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ignore_mouse(col)
	if state == "locked":
		p.modulate = Color(0.8, 0.8, 0.8)
	return p


func _locked_slot(text: String, size := Vector2(186, 276)) -> PanelContainer:
	var sb := StyleBoxFlat.new()
	sb.draw_center = false
	sb.border_color = Color("#6e5848")
	sb.set_border_width_all(3)
	sb.anti_aliasing = false
	var col := Ui.vbox(0.0)
	col.add_theme_constant_override("separation", 12)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(_center(Ui.icon("lock", K_GOLD, 2.6)))
	col.add_child(_wrap(_t(text, 15, TXT_DIM)))
	var p := Ui.panel(sb, col)
	p.custom_minimum_size = size
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


## A chef drawn by the 2D rig (ChefRig2D through the pixelating ChefPortrait). Rivals face left.
func _face(look: Dictionary, framing := "bust", face_left := true) -> ChefPortrait:
	var p: ChefPortrait = PORTRAIT.instantiate()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_show_chef(p, look, framing, face_left)
	return p


## Put `look` in a ChefPortrait, turned to face left or right whatever way the look was rolled.
func _show_chef(p: ChefPortrait, look: Dictionary, framing: String, face_left: bool) -> void:
	p.show_look(look, framing, bool(look.get("flip", false)) != face_left)


func _weakness(e: EnemyDef) -> String:
	var known := season.scouted.has(e.id) or (almanac != null and almanac.knows_weakness(e.id, e.weakness))
	return RecipeDef.cuisine_name(e.weakness) if known else "???"


func _line(icon_name: String, text: String, color: Color) -> HBoxContainer:
	var row := Ui.hbox(0.0)
	row.add_theme_constant_override("separation", 12)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(Ui.icon(icon_name, color, 1.45))
	row.add_child(_t(text, 15, color, HORIZONTAL_ALIGNMENT_LEFT))
	return row


func _xp_bar(gained: int) -> HBoxContainer:
	var row := Ui.hbox(0.0)
	row.add_theme_constant_override("separation", 30)
	row.add_child(_t("XP", 15, K_TEAL_HI, HORIZONTAL_ALIGNMENT_LEFT))
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(750, 24)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.show_percentage = false
	bar.max_value = season.xp_for_next()
	bar.value = season.xp
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color("#1d1817")
	bg.border_color = Color("#100d0d")
	bg.border_width_top = 3
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("#4c716c")
	fill.border_color = Color("#5f8a84")
	fill.border_width_top = 3
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)
	row.add_child(bar)
	row.add_child(_t("+%d · %d / %d" % [gained, season.xp, season.xp_for_next()], 15, TXT_SOFT, HORIZONTAL_ALIGNMENT_LEFT))
	return row


func _column(b: Button, sep_em: float, pad := 22.0) -> VBoxContainer:
	var col := Ui.vbox(sep_em)
	Ui.fill(col)
	col.offset_left = pad
	col.offset_right = -pad
	col.offset_top = pad
	col.offset_bottom = -pad
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	b.add_child(col)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.child_entered_tree.connect(func(n: Node) -> void:
		if n is Control:
			(n as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE)
	return col


func _center(c: Control) -> Control:
	c.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return c


func _wrap(l: Label) -> Label:
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 10
	return l


func _ignore_mouse(root: Control) -> void:
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for n in root.find_children("*", "Control", true, false):
		(n as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE


func _clear(box: Node) -> void:
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()


## Dark pixel frame (or paper) as a clickable card: `piece` normally, `hover_piece` under the mouse
## (the same piece = a brighter tint), dimmed when disabled.
## Pick cards bob gently while they wait (IdleBob on `target`), and park while `button` is hovered.
func _bob(target: Control, button: Button) -> void:
	var bob := IdleBob.new()
	bob.amplitude = idle_bob
	target.add_child(bob)
	button.mouse_entered.connect(func() -> void: bob.hold = true)
	button.mouse_exited.connect(func() -> void: bob.hold = false)


func _frame_button(b: Button, piece: String, hover_piece := "frame_gold") -> void:
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var sb := Ui.px_box(piece)
	var hover := Ui.px_box(hover_piece)
	if hover_piece == piece:
		hover.modulate_color = Color(1.12, 1.1, 1.06)
	var off := Ui.px_box(piece)
	off.modulate_color = Color(0.7, 0.7, 0.7)
	for st in ["normal", "pressed", "focus"]:
		b.add_theme_stylebox_override(st, sb)
	b.add_theme_stylebox_override("disabled", off)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("hover_pressed", hover)


## Pixel-font label: canvas sizes are 15 (one grid pixel = 3 px), 30 (2) and 45 (3). `shadow` = the hard
## drop shadow one grid pixel down that canvas text has over dark art (off for ink on paper).
func _t(text: String, size := 15, color := TXT, align := HORIZONTAL_ALIGNMENT_CENTER, shadow := true) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = align
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if shadow:
		l.add_theme_color_override("font_shadow_color", SHADOW)
		l.add_theme_constant_override("shadow_offset_x", 0)
		l.add_theme_constant_override("shadow_offset_y", 3 if size < 30 else size / 10)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _gap(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c
