# GAUNTLET — second mode on the title screen

*Written 15 Dec 2026. Picked over Endless after the HTML prototypes (`prototypes/gauntlet.html`,
`prototypes/endless.html`). The rules summary lives in GDD §5.11; this doc keeps the plan, the reasoning
and the tuning notes.*

## 1. Why

The Season (GDD §5) is 60–120 minutes. That is too long for a jam judge and for one evening of
playtesting. The Season stays as it is. The Gauntlet is a short run (about 25 minutes, 9 duels) with a
clear finish line, built almost entirely from Season parts: the Combo Stack duel, GruntGen, the street
and its shops, VS, results, level-ups and the card picker.

## 2. The loop

```
Title → GAUNTLET → pick a starting kitchen (GDD §5.12)
  Ante 1: Small table (Tony, the tutorial) → Big table → Head Chef Rosa
  Ante 2: Small table → Big table → Head Chef Élodie
  Ante 3: Small table → Big table → Head Chef "Iron" Bruno   → CHAMPION
  every table: full Confidence. One loss ends the run.
  after a win: results → card pick (Big, Head Chef) → level-up (Head Chef) → the street (shops) → Ante screen
  skip (Small or Big): take the table's Tag, no Tips, no shop → Ante screen
```

Planned next (§7): **Endless Ante** after the Champion screen ("Keep cooking": Ante 4+ for a record).
Later, only if there is time: more starting kitchens, unlocked by wins.

## 3. Rules

- **Tables.** Small = a rolled grunt at level 2a − 1, Big = a grunt at level 2a (a = the Ante). Ante 1's
  Small table is Tony with the tutorial opening, and it cannot be skipped. The Head Chef is a named rival
  (Rosa, Élodie, Bruno) with its own HP and hit multiplier per Ante.
- **Fight goes straight to 3 · 2 · 1.** No recipe book and no VS panel; only the Head Chef has the 2 s VS intro.
- **Confidence is full at every table.** A loss ends the run (Champion or Run over).
- **Rewards.** Tips per table (Small 40, Big 70, Head Chef 140). Big and Head Chef add a card pick (the
  Head Chef's has one Uncommon or better). A Head Chef win is a level-up: +max Confidence and one run
  modifier (GDD §5.5). There is no XP.
- **Skip Tags.** Small and Big tables can be skipped for the Tag shown on their poster:
  - **Tip Jar:** +60 Tips now.
  - **Thick Apron:** +10 max Confidence.
  - **Big Tipper:** double Tips on the next win.
  - **Clean Slate:** the next card removal is free.
  - **Secret Pantry:** pick 1 of 3 cards now, one of them Uncommon or better.
- **Boss Rules.** Each Head Chef duel has one rule, rolled per run (3 of 6, never twice) and shown on
  the Ante screen from the start of the Ante:
  - **Small Burner:** Overcook cap −4.
  - **Short Staffed:** draw 1 card less.
  - **Hot Kitchen:** held food heats +1 more per turn.
  - **Strict Inspector:** a burnt Counter costs double.
  - **Rowdy Kitchen:** the Head Chef telegraphs Knock / Splash / Heckle much more often.
  - **Heavy Hands:** Knock takes 1 more card, Splash adds 2 more Overcook.

  All six are Duel options, so the duel code does not change.
- **Shops** are the street: Market, Bookshop (no Rival Notes) and Practice Kitchen, with a fresh stock
  after each win. Uncommon cards are in the Market from the start, Rare from level 2.
- **No mid-run save** in v1: a run is short. The Season save is never touched.
- **Records** in `user://gauntlet.save`: runs, champions, furthest table.

## 4. Code

| Piece | What |
|---|---|
| `scripts/core/gauntlet.gd` | `Gauntlet extends Season`. `day` is the table number (1–9), so the Season's seeded streams, Market stock and once-a-day removal work per table. Overrides `forced_fight`, `rival`, `begin_fight`, `_settle`, `card_offer`, `reward_tips`, `fight_number`, `vs_caption`, `loss_ends_run`, `adjust_opts`, `notes_for_sale`, `removal_cost`. New: `ante_tables`, `skip`, `pantry_offer`, `ante_rule` |
| `scripts/gauntlet_director.gd` | `GauntletDirector` node in `main.tscn`: the Gauntlet's `@export` tuning, records file. Shared tuning (shop prices, level stats, grunt scaling) comes from the sibling SeasonDirector |
| `main.gd` | `title()` returns `"continue" / "new" / "gauntlet"`. `_gauntlet_loop`, `_after_gauntlet_duel`, `_gauntlet_street` |
| `town_view.gd`, `town.tscn` | Title button **Gauntlet** (first) with the record under it; `%Ante` screen (three table panels, Fight / Skip); HUD chips; Bookshop without notes; results without XP |
| `coach.gd` | Tips `gauntlet` (Ante screen) and `gauntlet_shop` (the street after a win) |

Small hooks added to Season for this (no change in the Season's behaviour): `adjust_opts`,
`loss_ends_run`, `vs_caption`.

## 5. Tuning (GauntletDirector Inspector)

| Export | Default | Notes |
|---|---|---|
| `tutorial_hp` | 2.5 | Tony, like the Season's Day 1 |
| `small_hp` / `big_hp` | 2.0 / 3.0 | × grunt base Confidence, then the level scaling |
| `small_pressure` / `big_pressure` | 0.75 / 0.95 | |
| `head_hp` | 3, 6, 4.5 | per Ante (Rosa, Élodie, Bruno) |
| `head_pressure` | 0.9, 1.4, 1.0 | per Ante |
| `small_tips` / `big_tips` / `head_tips` | 40 / 70 / 140 | |
| `tag_tips` / `tag_confidence` | 60 / 10 | |
| `level_confidence` | 15 | per Head Chef win |
| `rarity_levels` | 1, 1, 2, 3 | Market unlocks |

Set with `gauntlet_sim` (§6). Target: the careful bot is Champion in about 55–70% of runs, the new
player reaches Ante 2, and most losses are at Head Chefs.

**15 Dec, 60 runs per row, with the new menu (GDD §6.3).** With the old menu the same rows gave 80 / 70 / 33 / 0 %.

| Bot | Champion | Where runs end | Turns per table |
|---|---|---|---|
| smart, never skips | 65 % | Rosa 2, Ante 2 Big 1, Élodie 9, Bruno 9 | 6.5 |
| smart, skips Small tables from Ante 2 | 57 % | Rosa 2, Ante 2 Big 1, Élodie 10, Bruno 13 | 7.3 |
| mixed | 23 % | Ante 1 Big 9, Rosa 9, Ante 2 Big 3, Élodie 9, Bruno 16 | 8.0 |
| simple (random cards) | 2 % | Ante 1 Big 20, Rosa 13, Ante 2 21, Ante 3 5 | 10.1 |

- The careful player is inside the target. Watch the mixed bot: if playtests feel too hard, lower the
  Head Chef HP first (a judge plays one run blind). The first guess
  (`small_hp` 3.5, `big_hp` 5, Head Chefs 7 / 7 / 4.5) gave 15 %: with a starter deck and no levels,
  Season-strength tables end almost every run in Ante 1.
- Skipping is a trade, not a free win: it costs a shop visit and the table's Tips, and the careful bot
  wins 8 points less when it skips. The Tags have to feel worth that in playtests.
- The random-card bot almost never wins; a human learns, and the Coach tips run in Tony's duel as in the Season.

Since 16 Dec a run starts from one of three kitchens; Champion rates per kitchen are in GDD §5.12 (`gauntlet_sim -- kitchen=grill`). The tables above were measured with the old single deck.

## 6. Tests

| Test | Group | What |
|---|---|---|
| `gauntlet_check.gd` | Headless, `-Quick` | Tables per Ante and their levels, Tony unskippable, Tags, Boss Rules in the duel opts, full Confidence per table, Tips doubling, level-up on a Head Chef, loss ends the run, Champion after Ante 3, records |
| `gauntlet_sim.gd` | Measurement | Bots play whole runs (the `run_sim` bots); prints champion rate, where runs end, turns per table |
| `debug_drive.gd` | Window | The debug tool below: jump to Ante 2 Big, both odds buttons, Win this duel, jump to Ante 3's Head Chef |

**Debug tool (dev only).** `godot/debug/gauntlet_debug.tscn` wraps the real `main.tscn` and adds a panel; open
it in the editor and press F6 (Run Current Scene). The DEBUG button (bottom left) or F1 opens the panel:

- **Jump there**: pick an Ante and a table; every earlier table counts as won, with the smart bot's card picks,
  level-ups and shopping, then the Ante screen shows the picked table. Forward only.
- **Win / Lose this duel**: ends the duel on screen, so the results, picks and level-up play as usual.
- **+100 Tips**.
- **Odds: this table** / **Odds: rest of run**: the smart bot plays a copy of your run as it is now (30 times
  by default, `odds_runs` in the Inspector) and logs the win rate, or the Champion rate and where runs end.
  The real run is not touched.

It is kept out of the game on purpose: nothing in `scripts/` or `scenes/` refers to it, it writes no records,
and the Web preset's `exclude_filter` drops `debug/*` (and `tests/*`) from the export (RELEASE.md §1–2).

## 7. Next: Endless Ante

After the Champion screen: **Retire** (run ends) or **Keep cooking**: Ante 4, 5, … with grunts at
higher levels, the Head Chefs again (cycling, with new Boss Rules) and a growing HP ramp. The record
is the furthest Ante. Build after the Gauntlet is played and polished.
