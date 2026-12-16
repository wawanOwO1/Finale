extends Node
## Gauntlet debug tool (GAUNTLET.md §6): the real game (Main) plus a panel to jump to any table, end
## the duel on screen, and measure the odds from where you stand. Dev only: the debug/ folder is left
## out of the Web export (export_presets.cfg exclude_filter), and nothing in the game refers to it.
##
## Run: open debug/gauntlet_debug.tscn in the editor and press F6 (Run Current Scene), or
##   godot --path godot res://debug/gauntlet_debug.tscn
## The panel starts closed: the DEBUG button (bottom left) or F1 opens and closes it. Records are not written while debugging.

const Bots := preload("res://tests/balance_runner.gd")
## Main's duel tuning that run_sim also copies into every simulated duel.
const MAIN_OPTS: PackedStringArray = ["player_flow", "weakness_bonus", "specialty_penalty", "weakness_hype",
		"stumped_heat", "rival_pressure", "overcook_cap", "hold_overcook", "burn_penalty", "knock_cards",
		"splash_overcook", "intent_chance", "intent_greedy_chance", "intent_greedy_at"]
const MAX_TURNS := 60

## Runs per odds measurement.
@export_range(5, 200) var odds_runs := 30

@onready var main: Node = $Main
@onready var town: TownView = $Main/Town


func _ready() -> void:
	(main.get_node("GauntletDirector") as GauntletDirector).persist = false
	%Ante.add_item("Ante 1", 1)
	%Ante.add_item("Ante 2", 2)
	%Ante.add_item("Ante 3", 3)
	for i in Gauntlet.BLINDS.size():
		%Table.add_item(Gauntlet.BLIND_NAMES[Gauntlet.BLINDS[i]], i)
	%Toggle.pressed.connect(_toggle)
	%Jump.pressed.connect(_jump)
	%Win.pressed.connect(_end_duel.bind(true))
	%Lose.pressed.connect(_end_duel.bind(false))
	%Tips.pressed.connect(_add_tips)
	%OddsTable.pressed.connect(_odds.bind(false))
	%OddsRun.pressed.connect(_odds.bind(true))
	_log("Gauntlet debug. Jump forward, or start the Gauntlet from the title. F1 closes this panel.")


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key and key.pressed and not key.echo and key.keycode == KEY_F1:
		_toggle()


## The panel starts closed (it would cover the game); the DEBUG button or F1 opens it.
func _toggle() -> void:
	%Panel.visible = not %Panel.visible


func _process(_delta: float) -> void:
	var g := main.season as Gauntlet
	var in_duel: bool = main.duel != null and not town.visible and main.duel.phase == "player"
	%Win.disabled = not in_duel
	%Lose.disabled = not in_duel
	%Jump.disabled = not (_between_tables() or town.is_open("Title") or town.is_open("Kitchens"))
	%State.text = "No Gauntlet running" if g == null else "Ante %d · %s · Lv %d · Tips %d · Deck %d · %s" % [
			g.ante, Gauntlet.BLIND_NAMES[g.blind()], g.level, g.run.tips, g.run.deck.size(), g.status]


func _between_tables() -> bool:
	return main.season is Gauntlet and (town.is_open("Ante") or town.is_open("Street"))


func _add_tips() -> void:
	if main.season is Gauntlet:
		(main.season as Gauntlet).run.add_tips(100)
		_refresh()


# ================================================================ jump

## Play every table before the picked one as a win (bot card picks, level-ups and shopping), then
## show the Ante screen at the picked table. Forward only: for an earlier table start a new run.
func _jump() -> void:
	var to_ante: int = %Ante.get_selected_id()
	var to_table: int = %Table.get_selected_id()
	if town.is_open("Title"):
		town.press("gauntlet")
		await get_tree().create_timer(0.3).timeout
	if town.is_open("Kitchens"):
		town.press(RunState.START_KITCHEN)
		await get_tree().create_timer(0.3).timeout
	if not _between_tables():
		_log("Jump works between tables (Ante screen or the street).")
		return
	var g := main.season as Gauntlet
	if to_ante * 3 + to_table < g.ante * 3 + g.table:
		_log("That table is behind you: go back to the title and start a new Gauntlet.")
		return
	var rng := SeededRng.stream(g.run_seed, "debug_jump")
	var played := 0
	while g.status == "playing" and g.ante * 3 + g.table < to_ante * 3 + to_table:
		_take_level_ups(g)
		var f := g.current_table()
		g.begin_fight(f)
		var res := g._settle(true)
		played += 1
		for p in int(res.card_picks):
			_pick(g, g.card_offer(g.enemy_def(f), res.blind, p))
		_take_level_ups(g)
		_shop(g, rng)
	_log("Jumped: %d tables counted as won. Now Ante %d, %s." % [played, g.ante, Gauntlet.BLIND_NAMES[g.blind()]])
	_refresh()


## Redraw the Ante screen for the run as it is now (Main is waiting on the Ante screen or the street).
func _refresh() -> void:
	if not _between_tables():
		return
	if town.is_open("Ante"):
		town.press("back")
		await get_tree().create_timer(0.3).timeout
	town.press("arena")


func _take_level_ups(g: Gauntlet) -> void:
	while g.pending_level_ups > 0:
		var offer := g.level_up_offer()
		g.take_level_up(offer[0].id if not offer.is_empty() else "")


## Card pick: the card most of your recipes use (none = skip), like the run_sim smart bot.
func _pick(g: Gauntlet, offer: Array[Dictionary]) -> void:
	var best := -1
	var best_uses := 0
	for i in offer.size():
		var uses := Almanac.uses_of(offer[i].card, g.run.recipes()).size()
		if uses > best_uses:
			best_uses = uses
			best = i
	if best >= 0:
		g.run.add_card(offer[best].card)


## A short smart shop: a second book when affordable, then up to two cards that feed your recipes.
func _shop(g: Gauntlet, _rng: SeededRng) -> void:
	if g.run.books.size() < 2:
		for o in g.books_for_sale():
			if g.run.tips >= o.price:
				g.buy_book(o.book.id)
				break
	var stock := g.market_stock()
	var bought := 0
	for i in stock.size():
		if bought < 2 and not stock[i].sold and not Almanac.uses_of(stock[i].card, g.run.recipes()).is_empty() and g.buy_card(i):
			bought += 1


# ================================================================ duel

func _end_duel(win: bool) -> void:
	if main.duel == null or main.duel.phase != "player":
		return
	main.duel._lose_confidence("enemy" if win else "player", 9999, "pressure")
	main.duel.changed.emit()
	_log("Duel ended: %s." % ("won" if win else "lost"))


# ================================================================ odds

## The smart bot plays the current table (or the rest of the run) `odds_runs` times from a copy of
## your run as it is now. Nothing in the real run changes.
func _odds(rest: bool) -> void:
	var g := main.season as Gauntlet
	if g == null or g.status != "playing":
		_log("Start a Gauntlet first.")
		return
	%OddsTable.disabled = true
	%OddsRun.disabled = true
	var wins := 0
	var turns := 0
	var conf := 0.0
	var outs := {}
	for i in odds_runs:
		var c := _clone(g, 7000 + i)
		if rest:
			var out := _play_out(c, i)
			if out == "":
				wins += 1
			else:
				outs[out] = int(outs.get(out, 0)) + 1
		else:
			c.begin_fight(c.current_table())
			var d := _bot_duel(c, c.current_table(), i)
			turns += d.turn
			if d.phase == "won":
				wins += 1
				conf += float(d.player.confidence) / c.run.max_confidence
		if i % 5 == 4:
			await get_tree().process_frame
	if rest:
		var spots := PackedStringArray()
		for k in outs:
			spots.append("%s ×%d" % [k, outs[k]])
		_log("Rest of the run (%d bot runs from here): Champion %d%%. Out at: %s" % [odds_runs,
				roundi(100.0 * wins / odds_runs), ", ".join(spots) if not spots.is_empty() else "-"])
	else:
		_log("This table (%d bot duels): won %d%%, %.1f turns, %d%% Confidence left after a win" % [odds_runs,
				roundi(100.0 * wins / odds_runs), float(turns) / odds_runs, roundi(100.0 * conf / maxi(1, wins))])
	%OddsTable.disabled = false
	%OddsRun.disabled = false


## A copy of the run (deck, Tips, books, level, modifiers, Tags) at the same table, on its own seed.
func _clone(g: Gauntlet, seed_: int) -> Gauntlet:
	var gd: GauntletDirector = main.get_node("GauntletDirector")
	var c := gd.start(RunState.from_dict(g.run.to_dict()))
	gd.gauntlet = g
	c.run.pay_rival_tips = false
	c.run.loss_ends_run = false
	c.run_seed = g.run_seed
	for k in ["ante", "table", "day", "level", "skipped", "wins"]:
		c.set(k, g.get(k))
	c.run_mods = g.run_mods.duplicate()
	c.tags = g.tags.duplicate()
	c.table_states = g.table_states.duplicate()
	c.met = g.met.duplicate()
	c.set_meta("seed", seed_)
	return c


## Play the clone to the end with the smart bot. Returns "" for a Champion, else where it lost.
func _play_out(c: Gauntlet, i: int) -> String:
	var rng := SeededRng.new(9000 + i)
	while c.status == "playing":
		_take_level_ups(c)
		var f := c.current_table()
		var where := "A%d %s" % [c.ante, Gauntlet.BLIND_NAMES[c.blind()]]
		c.begin_fight(f)
		var d := _bot_duel(c, f, i * 10 + c.day)
		var res := c.settle(d)
		if not res.won:
			return where
		for p in int(res.card_picks):
			_pick(c, c.card_offer(d.enemy_def, res.blind, p))
		_take_level_ups(c)
		if not res.final:
			_shop(c, rng)
	return ""


## One duel at `f` (already begun with begin_fight) played by the smart bot, set up like Main._start_duel.
func _bot_duel(c: Gauntlet, f: Dictionary, salt: int) -> Duel:
	var r := c.rival(f)
	var opts := {combo = true, rival_hp_mult = 1.0, seed = hash("%d_debug_%d" % [int(c.get_meta("seed", 0)), salt])}
	for k in MAIN_OPTS:
		opts[k] = main.get(k)
	opts.merge(c.duel_opts(r), true)
	c.adjust_opts(opts)
	var d := c.run.new_duel(r.enemy, opts)
	var t := 0
	while not d.over() and t < MAX_TURNS:
		t += 1
		Bots._smart_turn(d)
		if d.over():
			break
		d.end_turn()
		d.run_enemy_turn()
	return d


func _log(text: String) -> void:
	%Log.text = text + "\n" + %Log.text
	print("[gauntlet_debug] " + text)
