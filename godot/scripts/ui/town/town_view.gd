class_name TownView
extends CanvasLayer
## The town between duels (GDD §5, art/progression_mockup): every place is its own screen. The
## street is a picture with clickable buildings; the Arena lobby, the duel board, the VS screen,
## the Market, the Bookshop, the Practice Kitchen, the poster, the Championship bracket, results,
## level-up and the day card each have a node in town.tscn. Main awaits one call per screen
## (`await town.street()` → "market", …); shop clicks change the Season directly.

## One click on a screen (a place id, a button value or an index).
signal picked(value: Variant)

const CARD_VIEW := preload("res://scenes/ui/card_view.tscn")
const CARD_PX := Vector2(141, 198)
const FACES := {
	apis = preload("res://assets/portraits/apis.png"),
	tony = preload("res://assets/portraits/tony.png"),
}
const TIER_COLORS := {easy = Pal.GREEN, even = Pal.BLUE, hard = Pal.RED}
const DAY_LINES := ["The Grand Plate opens", "Market Street wakes up", "Smoke over the stalls",
		"Halfway to the Championship", "The crowd knows your name", "Rivals sharpen their knives",
		"Tomorrow is the Championship", "Championship Day"]

## Scale of real cards in the Market, rewards and the removal picker (CardView is 141 x 198 at 1x).
@export var card_scale := 1.35
## Seconds for a screen to fade in.
@export var fade_time := 0.22

var season: Season
var almanac: Almanac
var _screens: Array[Control] = []
var _open_screen: Control
var _vs_tabs := {}


func _ready() -> void:
	_screens = [%Title, %DayCard, %Street, %Lobby, %Board, %Vs, %Results, %LevelUp, %Picker, %Market,
			%Bookshop, %Practice, %Poster, %Bracket, %EndScreen]
	for b: Button in [%ContinueButton, %NewRunButton, %DayContinue, %VsFight, %VsBack, %ResultsContinue,
			%LevelSkip, %PickerSkip, %BracketFight, %EndButton]:
		Ui.style_button(b, Pal.GOLD, Pal.HUD_INK, 1.9, 1.2, 0.4)
	for b: Button in [%NewRunButton, %VsBack, %LevelSkip, %PickerSkip]:
		Ui.style_button(b, Pal.HUD_PANEL, Pal.CREAM, 1.9, 1.2, 0.4)
	%ContinueButton.pressed.connect(picked.emit.bind("continue"))
	%NewRunButton.pressed.connect(picked.emit.bind("new"))
	%DayContinue.pressed.connect(picked.emit.bind("ok"))
	%VsFight.pressed.connect(picked.emit.bind(true))
	%VsBack.pressed.connect(picked.emit.bind(false))
	%ResultsContinue.pressed.connect(picked.emit.bind("ok"))
	%LevelSkip.pressed.connect(picked.emit.bind(-1))
	%PickerSkip.pressed.connect(picked.emit.bind(-1))
	%BracketFight.pressed.connect(picked.emit.bind("fight"))
	%EndButton.pressed.connect(picked.emit.bind("ok"))
	%LobbyDuel.pressed.connect(picked.emit.bind("duel"))
	%LobbyChampionship.pressed.connect(picked.emit.bind("championship"))
	_style_door()
	for hot: Button in [%HotArena, %HotMarket, %HotBoard, %HotPractice, %HotBooks]:
		_style_hotspot(hot)
	for t in ["Recipes", "Cuisine", "Trivia"]:
		var b: Button = get_node("%Tab" + t)
		b.pressed.connect(_show_vs_tab.bind(t))
	%Toast.hide()
	%StreetBadge.hide()


## Click from code (tests): the same as the player pressing that button or building.
func press(value: Variant) -> void:
	if visible:
		picked.emit(value)


func is_open(screen_name: String) -> bool:
	return visible and _open_screen != null and _open_screen.name == screen_name


func close() -> void:
	visible = false
	_open_screen = null


# ================================================================ screens

## Title (GDD §5.9). `saved` = the run on disk (null = none). Returns true to continue it.
func title(saved: Season) -> bool:
	%ContinueButton.visible = saved != null
	%ContinueInfo.text = "Day %d  ·  Level %d  ·  %d Tips" % [saved.day, saved.level, saved.run.tips] if saved else ""
	_open(%Title)
	return await picked == "continue"


func day_card(day: int) -> void:
	%DayTitle.text = "Day %d" % day
	%DayLine.text = DAY_LINES[clampi(day - 1, 0, DAY_LINES.size() - 1)]
	_open(%DayCard)
	await picked


## The street hub: returns "arena", "market", "board", "practice" or "books".
func street() -> String:
	%StreetBadge.visible = not season.notes_for_sale().is_empty()
	_open(%Street, true)
	return String(await picked)


## The Grand Plate lobby: "duel", "championship" or "back".
func lobby() -> String:
	var champ := season.phase() == "championship"
	%BubbleText.text = "Today is the day, chef. Five rounds, no shopping in between. Ready?" if champ \
			else "Welcome back, Apis! A daily duel to earn your Tips?"
	_fill_choice(%LobbyDuel, "pressure", "Daily Duel", "Pick 1 of 3 rivals. The day ends after the duel.",
			"" if not champ else "Closed on Championship day")
	_fill_choice(%LobbyChampionship, "crown", "Championship", "3 qualifiers, Élodie, then \"Iron\" Bruno.",
			"" if champ else "Opens on Day %d  ·  %d days left" % [season.championship_day(), season.days_to_championship()])
	_open(%Lobby, true, not champ, "Street")
	return String(await picked)


## Today's three duels as posters. Returns the picked index, -1 for Back.
func board(offers: Array[Dictionary]) -> int:
	_clear(%BoardPosters)
	for i in offers.size():
		%BoardPosters.add_child(_rival_poster(i, offers[i]))
	_open(%Board, true, true, "Lobby")
	var v: Variant = await picked
	return v if v is int else -1


## VS before a duel: both chefs, tabs Recipes / Cuisine / Trivia. True = fight, false = back.
func vs(fight: Dictionary, can_back: bool) -> bool:
	var e := GameDB.enemy(fight.enemy)
	%VsApis.texture = FACES.apis
	%VsApisLevel.text = "Level %d" % season.level
	_clear(%VsRival)
	var f := _face(e.id, true)
	Ui.fill(f)
	%VsRival.add_child(f)
	%VsRivalName.text = e.name
	%VsRivalSub.text = _fight_label(fight)
	var served := almanac.served_by(e.id) if almanac else PackedStringArray()
	var names := PackedStringArray()
	for id in served:
		var r := GameDB.recipe(id)
		if r:
			names.append(r.name)
	_vs_tabs = {
		Recipes = "[b]Seen serving:[/b]\n" + (" · ".join(names) if not names.is_empty() else "Nothing yet. Watch what they cook."),
		Cuisine = "[b]Specialty:[/b] %s  (your %s dishes hit softer)\n[b]Weakness:[/b] %s" % [
				RecipeDef.cuisine_name(e.specialty), RecipeDef.cuisine_name(e.specialty), _weakness(e)],
		Trivia = "[b]%s[/b]\n%s" % [e.title, e.gimmick if e.gimmick != "" else "A regular at The Grand Plate."],
	}
	_show_vs_tab("Cuisine")
	%VsBack.visible = can_back
	_open(%Vs)
	return await picked == true


## Results after a duel (Season.settle's dictionary).
func results(won: bool, enemy_name: String, res: Dictionary) -> void:
	%ResultsTitle.text = ("Apis beats %s" if won else "%s wins") % enemy_name
	%ResultsFace.texture = FACES.apis
	%ResultsFace.modulate = Color.WHITE if won else Color(0.55, 0.5, 0.5)
	_clear(%ResultsLines)
	if res.get("tips", 0) > 0:
		%ResultsLines.add_child(_line("tips", "+%d Tips" % res.tips, Pal.CREAM))
	if res.get("lost_tips", 0) > 0:
		%ResultsLines.add_child(_line("tips", "−%d Tips (lost duel)" % res.lost_tips, Color("#ff9a8a")))
	%ResultsLines.add_child(_xp_bar(res.get("xp", 0)))
	if res.get("level_ups", 0) > 0:
		%ResultsLines.add_child(_line("crown", "LEVEL UP! You are level %d." % season.level, Pal.GOLD))
	if res.get("healed", 0) > 0:
		%ResultsLines.add_child(_line("confidence", "+%d Confidence before the next round" % res.healed, Pal.CREAM))
	_open(%Results)
	await picked


## Level-up (GDD §5.5): pick 1 of 3 run modifiers. Returns the index, -1 = skip.
func level_up(level: int, offer: Array[ModifierDef], bonus: String) -> int:
	(%LevelUp.get_node("Ribbon/RibbonText/Title") as Label).text = "Level %d!" % level
	(%LevelUp.get_node("Ribbon/RibbonText/Sub") as Label).text = "+%d max Confidence%s" % [season.level_confidence, bonus]
	_clear(%LevelCards)
	for i in offer.size():
		%LevelCards.add_child(_modifier_card(i, offer[i]))
	_open(%LevelUp)
	var v: Variant = await picked
	return v if v is int else -1


## Real cards to pick 1 of (card reward, card removal). `offers`: [{card, ribbon}]. -1 = skip.
func pick_card(title: String, sub: String, offers: Array[Dictionary]) -> int:
	(%Picker.get_node("Ribbon/RibbonText/Title") as Label).text = title
	(%Picker.get_node("Ribbon/RibbonText/Sub") as Label).text = sub
	_clear(%PickerCards)
	var s := minf(card_scale, 1800.0 / maxf(1.0, offers.size()) / (CARD_PX.x + 30.0))
	for i in offers.size():
		%PickerCards.add_child(_card_button(offers[i].card, offers[i].get("ribbon", ""), s, picked.emit.bind(i)))
	_open(%Picker, true)
	var v: Variant = await picked
	return v if v is int else -1


## The Market until the player walks out: cards (by level) and Kitchen Tools.
func market() -> void:
	while true:
		_clear(%MarketCards)
		for i in season.market_stock().size():
			var o: Dictionary = season.market_stock()[i]
			almanac.discover_card(o.card.id) if almanac else null
			var label := "SOLD" if o.sold else "%d Tips" % o.price
			%MarketCards.add_child(_card_button(o.card, label, card_scale * 0.85, picked.emit.bind("card:%d" % i),
					o.sold or not season.run.can_afford(o.price)))
		for r in range(1, CardDef.Rarity.size()):
			if not season.rarity_unlocked(r):
				%MarketCards.add_child(_locked_slot("%s\nLevel %d" % [CardDef.Rarity.keys()[r].capitalize(),
						season.rarity_levels[r]]))
				break
		_clear(%MarketTools)
		for t in season.tools_for_sale():
			%MarketTools.add_child(_shop_item(t.name, t.describe(), season.tool_price, "tool:" + t.id, Pal.GOLD))
		if season.tools_for_sale().is_empty():
			%MarketTools.add_child(_locked_slot("Sold out"))
		_open(%Market, true, true, "Street")
		var v := String(await picked)
		if v == "back":
			return
		var ok := season.buy_card(int(v.substr(5))) if v.begins_with("card:") else season.buy_tool(v.substr(5))
		toast("Bought!" if ok else "Not enough Tips")


## The Bookshop: Recipe Books (one on sale) and Rival Notes (from Day 3).
func bookshop() -> void:
	while true:
		_clear(%BookList)
		for o in season.books_for_sale():
			var names := PackedStringArray()
			for r in o.book.recipes:
				names.append(r.name)
			%BookList.add_child(_shop_item(o.book.name + ("  ·  ON SALE" if o.sale else ""), " · ".join(names),
					o.price, "book:" + o.book.id, Pal.BLUE, Vector2(1040, 120)))
		if season.books_for_sale().is_empty():
			%BookList.add_child(_locked_slot("You own every book."))
		_clear(%NotesList)
		if season.day < season.notes_from_day:
			%NotesList.add_child(_locked_slot("Sold from Day %d" % season.notes_from_day, Vector2(520, 520)))
		for id in [season.boss, season.elite]:
			var e := GameDB.enemy(id)
			if season.scouted.has(id):
				%NotesList.add_child(_note_card(e, true))
			elif season.notes_for_sale().has(id):
				%NotesList.add_child(_note_card(e, false))
		_open(%Bookshop, true, true, "Street")
		var v := String(await picked)
		if v == "back":
			return
		if v.begins_with("book:"):
			toast("Book mastered!" if season.buy_book(v.substr(5)) else "Not enough Tips")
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
				toast("Not enough Tips")


## Practice Kitchen (GDD §5.8): paid card removal once a day. Upgrade / Master come later.
func practice() -> void:
	while true:
		_clear(%PracticeServices)
		var can := season.can_remove_today() and season.run.can_afford(season.removal_cost())
		var note := "%d Tips" % season.removal_cost() if season.can_remove_today() else "Done for today"
		%PracticeServices.add_child(_service("buff", "Remove a card", "Thin your deck. +25 Tips each time.", note, can, "remove"))
		%PracticeServices.add_child(_service("composure", "Upgrade a card", "+1 Quality or a better effect.", "Coming soon", false, ""))
		%PracticeServices.add_child(_service("book", "Master a Recipe", "Raise a recipe's base effect.", "Coming soon", false, ""))
		_open(%Practice, true, true, "Street")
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
		var i := await pick_card("Remove a card", "%d Tips  ·  Skip = keep them all" % season.removal_cost(), shown)
		if i >= 0 and season.remove_card(unique[i]):
			toast("Removed %s." % unique[i].name)


## Close-up of the Championship poster (the Notice Board).
func poster() -> void:
	var b := GameDB.enemy(season.boss)
	_clear(%PosterFace)
	var f := _face(b.id, false)
	Ui.fill(f)
	%PosterFace.add_child(f)
	%PosterName.text = b.name
	%PosterCuisine.text = "Specialty %s   ·   Weakness %s" % [RecipeDef.cuisine_name(b.specialty), _weakness(b)]
	var left := season.days_to_championship()
	%PosterWhen.text = "TODAY" if left <= 0 else ("TOMORROW" if left == 1 else "In %d days" % left)
	_open(%Poster, true, true, "Street")
	await picked


## Championship bracket: five rounds, the current one lit. Waits for Fight.
func bracket(rounds: Array[Dictionary], current: int) -> void:
	_clear(%BracketRow)
	var names := ["Round 1", "Round 2", "Round 3", "Semi-final", "FINAL"]
	for i in rounds.size():
		var e := GameDB.enemy(rounds[i].enemy)
		var state := "done" if i + 1 < current else ("current" if i + 1 == current else "locked")
		%BracketRow.add_child(_bracket_node(e, names[i], state, i == rounds.size() - 1))
	%BracketFight.text = "Round %d: %s" % [current, GameDB.enemy(rounds[current - 1].enemy).name]
	_open(%Bracket, true)
	await picked


## The end of a run: champion or knocked out.
func end_screen(won: bool, lines: PackedStringArray) -> void:
	%EndTitle.text = "CHAMPION!" if won else "Run over"
	%EndTitle.add_theme_color_override("font_color", Color("#ffe14a") if won else Color.WHITE)
	%EndLines.text = "\n".join(lines)
	_open(%EndScreen)
	await picked


func toast(text: String) -> void:
	var t: Label = %Toast
	t.text = text
	t.add_theme_stylebox_override("normal", Ui.pad(Ui.box(Pal.CREAM, Pal.HUD_INK, 0.2, 0.6, 0.25), 1.2, 0.4))
	t.show()
	t.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_interval(1.3)
	tw.tween_property(t, "modulate:a", 0.0, 0.3)
	tw.tween_callback(t.hide)


# ================================================================ building blocks

func _open(screen: Control, hud := false, door := false, door_label := "Street") -> void:
	visible = true
	_open_screen = screen
	for s in _screens:
		s.visible = s == screen
	%Hud.visible = hud
	if hud:
		_fill_hud()
	%Door.visible = door
	%DoorLabel.text = door_label
	screen.modulate.a = 0.0
	create_tween().tween_property(screen, "modulate:a", 1.0, fade_time)


func _fill_hud() -> void:
	_clear(%Hud)
	var run := season.run
	%Hud.add_child(_chip("tips", str(run.tips), "Tips"))
	var lv := _chip("", "Lv %d" % season.level, "%d / %d XP" % [season.xp, season.xp_for_next()], Pal.GOLD)
	%Hud.add_child(lv)
	%Hud.add_child(_chip("confidence", str(run.confidence), "/ %d" % run.max_confidence))
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	%Hud.add_child(gap)
	var left := season.days_to_championship()
	%Hud.add_child(_chip("", "Day %d" % season.day, "Championship!" if left <= 0 else "Championship in %d" % left))
	var rep := run.reputation()
	%Hud.add_child(_chip("book", str(run.deck.size()), "Deck" + ("  ·  Known for %s" % RecipeDef.cuisine_name(rep) if rep != "" else "")))


func _chip(icon_name: String, value: String, note: String, value_color := Pal.CREAM) -> PanelContainer:
	var row := Ui.hbox(0.5)
	if icon_name != "":
		row.add_child(Ui.icon(icon_name, Pal.CREAM, 2.6))
	row.add_child(Ui.label(value, 2.0, value_color))
	var n := Ui.label(note, 1.1, Pal.HUD_MUTED)
	n.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(n)
	var p := Ui.panel(Ui.pad(Ui.box(Pal.HUD_PANEL, Pal.HUD_INK, 0.25, 0.7, 0.3), 0.8, 0.25), row)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


func _style_hotspot(hot: Button) -> void:
	hot.flat = true
	hot.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var empty := StyleBoxEmpty.new()
	var glow := StyleBoxFlat.new()
	glow.bg_color = Color(Pal.GOLD, 0.12)
	glow.border_color = Pal.GOLD
	glow.set_border_width_all(6)
	glow.set_corner_radius_all(16)
	glow.shadow_color = Color(Pal.GOLD, 0.35)
	glow.shadow_size = 24
	for st in ["normal", "pressed", "focus", "disabled"]:
		hot.add_theme_stylebox_override(st, empty)
	hot.add_theme_stylebox_override("hover", glow)
	hot.add_theme_stylebox_override("hover_pressed", glow)
	var place: String = String(hot.name).trim_prefix("Hot").to_lower()
	hot.pressed.connect(picked.emit.bind(place))
	var tag: Label = %Street.get_node(String(hot.name) + "Tag")
	tag.add_theme_stylebox_override("normal", Ui.pad(Ui.box(Pal.CREAM, Pal.HUD_INK, 0.22, 0.6, 0.25), 0.8, 0.25))
	tag.hide()
	hot.mouse_entered.connect(tag.show)
	hot.mouse_exited.connect(tag.hide)


func _style_door() -> void:
	var d: Button = %Door
	var sb := StyleBoxFlat.new()
	sb.bg_color = Pal.RED
	sb.border_color = Pal.HUD_INK
	sb.set_border_width_all(6)
	sb.set_corner_radius_all(59)
	sb.shadow_color = Color(0, 0, 0, 0.55)
	sb.shadow_offset = Vector2(0, 7)
	var hover := sb.duplicate() as StyleBoxFlat
	hover.bg_color = Pal.RED.lightened(0.15)
	for st in ["normal", "pressed", "focus"]:
		d.add_theme_stylebox_override(st, sb)
	d.add_theme_stylebox_override("hover", hover)
	d.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var center := CenterContainer.new()
	Ui.fill(center)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ic := Ui.icon("arrow", Color.WHITE, 3.6)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(ic)
	d.add_child(center)
	d.pressed.connect(picked.emit.bind("back"))


func _fill_choice(b: Button, icon_name: String, title: String, text: String, lock: String) -> void:
	for c in b.get_children():
		c.queue_free()
	_paper_button(b, Pal.GOLD)
	b.disabled = lock != ""
	b.modulate = Color(0.55, 0.55, 0.55) if lock != "" else Color.WHITE
	var col := _column(b, 0.6)
	col.add_child(_center(Ui.icon("lock" if lock != "" else icon_name, Pal.RED if lock == "" else Pal.HUD_INK, 9.0)))
	col.add_child(Ui.label(title, 3.0, Pal.HUD_INK, HORIZONTAL_ALIGNMENT_CENTER))
	col.add_child(_wrap(Ui.label(text, 1.4, Pal.INK_SOFT, HORIZONTAL_ALIGNMENT_CENTER)))
	if lock != "":
		col.add_child(_wrap(Ui.label(lock, 1.4, Pal.HUD_INK, HORIZONTAL_ALIGNMENT_CENTER)))


func _rival_poster(i: int, o: Dictionary) -> Button:
	var e := GameDB.enemy(o.enemy)
	var b := Button.new()
	b.name = "Poster%d" % i
	b.custom_minimum_size = Vector2(430, 620)
	_paper_button(b, TIER_COLORS.get(o.tier, Pal.GOLD))
	b.rotation_degrees = [-1.2, 0.8, -0.6][i % 3]
	var col := _column(b, 0.35, 0.0)
	col.alignment = BoxContainer.ALIGNMENT_BEGIN
	var band := Ui.panel(Ui.box(TIER_COLORS.get(o.tier, Pal.GOLD), Pal.HUD_INK, 0.0, 0.5, 0.0),
			Ui.label(String(o.tier).to_upper(), 2.0, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER))
	band.custom_minimum_size.y = 64
	col.add_child(band)
	var face := _face(e.id, false)
	face.custom_minimum_size = Vector2(370, 250)
	face.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(face)
	col.add_child(Ui.label("%s  ·  Lv %d" % [e.name, o.level], 2.3, Pal.HUD_INK, HORIZONTAL_ALIGNMENT_CENTER))
	col.add_child(Ui.label(e.title, 1.3, Pal.INK_SOFT, HORIZONTAL_ALIGNMENT_CENTER))
	col.add_child(Ui.label("%s  ·  Weak: %s" % [RecipeDef.cuisine_name(e.specialty), _weakness(e)], 1.3, Pal.INK_SOFT,
			HORIZONTAL_ALIGNMENT_CENTER))
	var reward := "+%d Tips  ·  +%d XP" % [season.reward_tips(o), season.reward_xp(o)]
	if o.tier != "easy":
		reward += "\n+ pick a card"
	col.add_child(Ui.label(reward, 1.4, Pal.HUD_INK, HORIZONTAL_ALIGNMENT_CENTER))
	b.pressed.connect(picked.emit.bind(i))
	return b


func _modifier_card(i: int, m: ModifierDef) -> Button:
	var b := Button.new()
	b.name = "Mod%d" % i
	b.custom_minimum_size = Vector2(340, 440)
	_paper_button(b, Pal.PURPLE if m.is_rare() else Pal.GOLD)
	var col := _column(b, 0.5)
	col.add_child(Ui.label("RARE" if m.is_rare() else "COMMON", 1.2, Pal.PURPLE if m.is_rare() else Pal.INK_SOFT,
			HORIZONTAL_ALIGNMENT_CENTER))
	col.add_child(_center(Ui.icon(m.icon, Pal.HUD_INK, 8.0)))
	col.add_child(Ui.label(m.name, 2.3, Pal.HUD_INK, HORIZONTAL_ALIGNMENT_CENTER))
	col.add_child(_wrap(Ui.label(m.describe(), 1.35, Pal.INK_SOFT, HORIZONTAL_ALIGNMENT_CENTER)))
	b.pressed.connect(picked.emit.bind(i))
	return b


## A real card (CardView) as a button with a ribbon above it (a price, "SOLD", "×2").
func _card_button(def: CardDef, ribbon: String, s: float, on_press: Callable, dim := false) -> Button:
	var px := CARD_PX * s
	var b := Button.new()
	b.custom_minimum_size = px + Vector2(24, 64)
	b.flat = true
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var col := _column(b, 0.3, 0.0)
	if ribbon != "":
		var tag := Ui.panel(Ui.pad(Ui.box(Pal.CREAM if not dim else Pal.HUD_MUTED, Pal.HUD_INK, 0.2, 0.5, 0.2), 0.7, 0.15),
				Ui.label(ribbon, 1.4, Pal.HUD_INK, HORIZONTAL_ALIGNMENT_CENTER))
		tag.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		col.add_child(tag)
	var holder := Control.new()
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
	b.mouse_entered.connect(func() -> void: holder.position.y = -12.0)
	b.mouse_exited.connect(func() -> void: holder.position.y = 0.0)
	return b


func _shop_item(title: String, text: String, price: int, value: String, color: Color, size := Vector2(420, 160)) -> Button:
	var b := Button.new()
	b.custom_minimum_size = size
	_paper_button(b, color)
	var row := Ui.hbox(0.8)
	Ui.fill(row)
	row.offset_left = 24
	row.offset_right = -24
	var col := Ui.vbox(0.1)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(Ui.label(title, 1.8, Pal.HUD_INK))
	col.add_child(_wrap(Ui.label(text, 1.2, Pal.INK_SOFT)))
	row.add_child(col)
	var afford := season.run.can_afford(price)
	var tag := Ui.panel(Ui.pad(Ui.box(Pal.GOLD if afford else Pal.HUD_MUTED, Pal.HUD_INK, 0.2, 0.5, 0.2), 0.7, 0.2),
			Ui.label("%d Tips" % price, 1.6, Pal.HUD_INK))
	tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(tag)
	b.add_child(row)
	_ignore_mouse(row)
	b.pressed.connect(picked.emit.bind(value))
	return b


func _note_card(e: EnemyDef, bought: bool) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(250, 420)
	_paper_button(b, Pal.RED if e.boss else Pal.PURPLE)
	b.disabled = bought
	var col := _column(b, 0.4)
	var face := _face(e.id, false)
	face.custom_minimum_size = Vector2(210, 200)
	face.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(face)
	col.add_child(Ui.label(e.name, 1.8, Pal.HUD_INK, HORIZONTAL_ALIGNMENT_CENTER))
	col.add_child(_wrap(Ui.label("Weak to %s" % RecipeDef.cuisine_name(e.weakness) if bought else "Reveals the weakness",
			1.3, Pal.INK_SOFT, HORIZONTAL_ALIGNMENT_CENTER)))
	if not bought:
		col.add_child(Ui.label("%d Tips" % season.notes_price, 1.7, Pal.HUD_INK, HORIZONTAL_ALIGNMENT_CENTER))
	b.pressed.connect(picked.emit.bind("notes:" + e.id))
	return b


func _service(icon_name: String, title: String, text: String, note: String, enabled: bool, value: String) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(440, 440)
	_paper_button(b, Pal.GREEN)
	b.disabled = not enabled
	b.modulate = Color.WHITE if enabled else Color(0.6, 0.6, 0.6)
	var col := _column(b, 0.6)
	col.add_child(_center(Ui.icon(icon_name, Pal.HUD_INK, 7.0)))
	col.add_child(Ui.label(title, 2.4, Pal.HUD_INK, HORIZONTAL_ALIGNMENT_CENTER))
	col.add_child(_wrap(Ui.label(text, 1.4, Pal.INK_SOFT, HORIZONTAL_ALIGNMENT_CENTER)))
	col.add_child(Ui.label(note, 1.6, Pal.HUD_INK, HORIZONTAL_ALIGNMENT_CENTER))
	b.pressed.connect(picked.emit.bind(value))
	return b


func _bracket_node(e: EnemyDef, round_name: String, state: String, boss: bool) -> PanelContainer:
	var bg := Pal.CREAM if state == "current" else (Color("#1f3a20") if state == "done" else Pal.HUD_PANEL)
	var border := Pal.GOLD if state == "current" else Pal.HUD_INK
	var p := Ui.panel(Ui.pad(Ui.box(bg, border, 0.35, 0.9, 0.4), 0.6, 0.6))
	p.custom_minimum_size = Vector2(300, 320) if boss else Vector2(300, 290)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var col := Ui.vbox(0.3)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	var face := _face(e.id, false)
	face.custom_minimum_size = Vector2(150, 150)
	face.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(face)
	var fg := Pal.HUD_INK if state == "current" else Pal.CREAM
	col.add_child(Ui.label(e.name, 1.8, fg, HORIZONTAL_ALIGNMENT_CENTER))
	col.add_child(Ui.label(round_name + ("  ✓" if state == "done" else ""), 1.3, fg, HORIZONTAL_ALIGNMENT_CENTER))
	p.add_child(col)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ignore_mouse(col)
	return p


func _locked_slot(text: String, size := Vector2(220, 300)) -> PanelContainer:
	var sb := Ui.box(Color(1, 1, 1, 0.04), Color(1, 1, 1, 0.35), 0.2, 0.8, 0.0)
	var col := Ui.vbox(0.4)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(_center(Ui.icon("lock", Pal.HUD_MUTED, 3.2)))
	col.add_child(_wrap(Ui.label(text, 1.3, Pal.HUD_MUTED, HORIZONTAL_ALIGNMENT_CENTER)))
	var p := Ui.panel(sb, col)
	p.custom_minimum_size = size
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


## A chef's face: their portrait when we have one, otherwise their cuisine emblem on a plate.
func _face(id: String, big: bool) -> Control:
	if FACES.has(id):
		var t := TextureRect.new()
		t.texture = FACES[id]
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if big:
			t.flip_h = true
		return t
	var e := GameDB.enemy(id)
	var p := Ui.panel(Ui.box(Color(0, 0, 0, 0.3), Color(0, 0, 0, 0), 0.0, 6.0 if big else 0.6, 0.0))
	var em := TextureRect.new()
	em.texture = load("res://assets/pixel/cuisine/%s.png" % String(e.specialty).to_lower())
	em.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	em.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	em.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	p.add_child(em)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ignore_mouse(p)
	return p


func _weakness(e: EnemyDef) -> String:
	var known := season.scouted.has(e.id) or (almanac != null and almanac.knows_weakness(e.id, e.weakness))
	return RecipeDef.cuisine_name(e.weakness) if known else "???"


func _fight_label(fight: Dictionary) -> String:
	match fight.get("kind", ""):
		"tutorial":
			return "Your first duel"
		"championship":
			return ["Qualifier", "Qualifier", "Qualifier", "Semi-final", "FINAL"][clampi(season.champ_round, 1, 5) - 1]
	return "%s  ·  Level %d" % [String(fight.get("tier", "")).to_upper(), fight.get("level", 1)]


func _show_vs_tab(t: String) -> void:
	%VsTabText.text = _vs_tabs.get(t, "")
	for n in ["Recipes", "Cuisine", "Trivia"]:
		var b: Button = get_node("%Tab" + n)
		Ui.style_button(b, Pal.CREAM if n == t else Pal.GOLD, Pal.HUD_INK, 1.5, 0.8, 0.2)


func _line(icon_name: String, text: String, color: Color) -> HBoxContainer:
	var row := Ui.hbox(0.8)
	row.add_child(Ui.icon(icon_name, color, 3.0))
	row.add_child(Ui.label(text, 1.9, color))
	return row


func _xp_bar(gained: int) -> HBoxContainer:
	var row := Ui.hbox(0.8)
	row.add_child(Ui.label("XP", 2.2, Color("#7fd3ff")))
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(900, 44)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.show_percentage = false
	bar.max_value = season.xp_for_next()
	bar.value = season.xp
	bar.add_theme_stylebox_override("background", Ui.box(Pal.HUD_INK, Pal.HUD_INK, 0.2, 0.5, 0.0))
	bar.add_theme_stylebox_override("fill", Ui.box(Color("#3f78b5"), Pal.HUD_INK, 0.2, 0.5, 0.0))
	row.add_child(bar)
	row.add_child(Ui.label("+%d  ·  %d / %d" % [gained, season.xp, season.xp_for_next()], 1.6, Pal.CREAM))
	return row


func _paper_button(b: Button, rim: Color) -> void:
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var sb := Ui.box(Pal.CREAM, Pal.HUD_INK, 0.35, 0.9, 0.5)
	var hover := sb.duplicate() as StyleBoxFlat
	hover.border_color = rim
	hover.bg_color = Color("#fffaf0")
	for st in ["normal", "pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(st, sb)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("hover_pressed", hover)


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
