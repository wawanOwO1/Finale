# ENDLESS — implementation spec

*Archived 15 Dec 2026: the Gauntlet was picked instead ([GAUNTLET.md](../../GAUNTLET.md)); endless play comes back as the Gauntlet's Endless Ante.*

*Written 14 Dec 2026. Status: **planned, not built.** When it is built, the rules summary moves into
GDD §5 (as a new §5.11) and this doc keeps the reasoning and tuning notes, like COMBO_STACK.md.*

Visual walkthrough: `art/canvas/progression_modes.html` (screens 7–11; open with `node art/canvas/serve.mjs`).

## 1. Why

The Season (GDD §5) is a full run: Tony, 6 free days and a 5-round Championship, about 12 duels and
60–120 minutes. That is too long for a jam judge, and too long for one evening of playtesting.
The Season stays as it is (locked). Endless is a **second mode on the title screen**:

- **Short or long, the player decides.** A run ends when the deck can no longer hold. It can last
  5 minutes or 50, and every run ends with a score and a record to beat.
- **Easy to playtest.** Play 10 minutes and stop. The long-run balance is measured by a sim (§8).
- **Almost all parts already exist:** the Combo Stack duel, GruntGen, rival scaling, level-ups,
  the card picker, VS, results and end screens, and the named rivals.

## 2. The loop

```
Title → ENDLESS
  Round 1: Tony (tutorial opening, Coach tips as in the Season)
  Round N: a rolled grunt; the rival level rises every 2 rounds
           every 5th round: RUSH BOSS (a named rival)
  after a win:   XP (level-ups as in the Season) → pick ONE: New card · Rest · Remove a card
                 after a Rush Boss win, also: pick 1 of 2 Recipe Books (free)
  after a loss:  SERVICE OVER → summary + records → title
```

No hub, no Tips, no shop. One duel, one choice, the next duel.

## 3. Rules

### 3.1 Rounds and rivals
- **Round 1** is Tony with the tutorial opening (`Season.tutorial_opening`), so a judge who opens
  Endless first still gets the onboarding. The Coach shows its tips exactly as in the Season.
- **Rounds 2+** are grunts from `GruntGen`. Rival level = `1 + (round − 2) / level_every`
  (default every 2 rounds), capped at `max_rival_level` (default 8). A first name does not come back
  within one run.
- **Rush Boss** on every `boss_every`-th round (default 5). The bosses cycle through
  `boss_cycle` = `rosa, marco, elodie, bruno`. Each full loop adds `boss_loop_levels` (default +2) to
  their level. Bosses use the elite or boss HP and hit multipliers from SeasonDirector.
- **Rival strength ramps per round**, not per tier: HP × `hp_base + hp_per_round × (round − 1)` and
  hits × `pressure_base + pressure_per_round × (round − 1)`. Start values come from the Championship
  qualifiers (`qualifier_hp` 4.0, `qualifier_pressure` 0.9), because they are tuned for carried
  Confidence. The final values are set with `endless_sim` (§8).
- From `rival_modifier_level` (3) on, grunts start with one random Flow modifier, as in the Season.

### 3.2 Apis
- Starts like a Season run: starter deck, Basics Cookbook, 100 Confidence, level 1.
- **Confidence carries over** between rounds, as in the Championship. The only heals are Rest (§3.3),
  heal recipes, Second Wind and the Family Recipe tool. This is what ends a run.
- **XP and levels** work as in the Season (GDD §5.5): `win_xp` per win (default 35, the Even value),
  +10 max Confidence per level, pick 1 of 3 run modifiers, and the draw (Lv 3) and Heat (Lv 5)
  milestones. A level-up does **not** heal, only raises the max.

### 3.3 After a win: pick one

| Option | Effect | Reuses |
|---|---|---|
| **New card** | Pick 1 of 3 (or skip): one from the beaten rival's kitchen | `Season.card_offer`, `town.pick_card` |
| **Rest** | +`rest_heal` (40%) of max Confidence | `RunState.heal` |
| **Remove a card** | Remove one card from the deck, free (min. deck size 8) | `RunState.remove_card`, the Practice Kitchen deck list |

After a **Rush Boss win** the player first picks 1 of 2 Recipe Books (free; skip allowed), then the
normal pick. If every book is already owned, they get a card pick with `hard_reward_rarity` instead.

*Why one pick instead of a shop:* there are no Tips, so there is no economy to tune. Every pick trades
getting stronger (card, remove) against staying alive (rest), and that choice is the whole strategy.

### 3.4 Score and records
- **Run score** = the sum of `hit` from every player `combo_scored` (each Serve), plus
  `round_bonus × round` for each round cleared (default 50). Big Serves are rewarded, not only wins.
- **Records** (best round, best score, best single Serve, total runs) are kept in their own file
  `user://endless.save`, apart from the run save and the Almanac.
- **No mid-run save in v1:** a run is short, and closing the tab ends it. (Stretch: the same
  `duel_in_progress` rule as the Season, GDD §5.9.)

## 4. Screens

| Screen | Source | Change |
|---|---|---|
| Title | `town.title()` | Third button **Endless**, with "Best: round N" under it. `title()` returns `"continue" / "new" / "endless"` instead of a bool |
| Round card | `town.day_card()` | Reused: "ROUND 7", the note "Rush Boss in 3 rounds" / "RUSH BOSS!" and Confidence `64/150` |
| VS | `town.vs()` | Reused. Caption "ROUND 7 · SCORE 18,420" |
| Duel | `duel_ui.tscn` | New unique node `%RunScore` (top strip, Endless only): run score, pops +hit on each Serve |
| Results | `town.results()` | Reused (no Tips lines when the result has none) |
| Level up | `town.level_up()` | Reused as is |
| **Pick one** | new `%EndlessPick` in `town.tscn` | 3 big option panels in the px frame, HoverPillar on hover (canvas screen 9) |
| Card picker | `town.pick_card()` | Reused for New card and the Recipe Book pick |
| Service over | `town.end_screen()` | Reused with Endless lines: round, score, best Serve, beaten by, "New record!" |

## 5. Code plan

Follow the Godot conventions in CLAUDE.md (system node in `main.tscn`, `@export` tuning, pure rules
in `scripts/core/`).

1. **`scripts/core/endless.gd` — `class_name Endless extends Season`.** Subclassing keeps every
   screen that reads `town.season` (VS, results, level up) and every rule Season already has
   (`rival()`, `duel_opts()`, `add_xp`, `level_up_offer`, `card_offer`) working. `day` is the round
   number, so the seeded streams (`arena_%d`, `reward_%d`, …) stay unique per round. Overrides and
   additions:
   - `phase()` → `"tutorial"` in round 1, otherwise `"endless"`. `forced_fight()` → this round's
     fight (Tony, a grunt, or the Rush Boss).
   - `rival()` → calls `super` with tier `"even"`, then applies the per-round HP/hit ramp (§3.1).
   - `begin_fight()` → **does not** refill Confidence (Season refills outside the Championship).
   - `_settle()` → win: score bonus, XP, `round += 1`, `res.pick = true`, `res.books = is_boss_round`.
     Loss: `status = "over"`. No Tips, no Tips loss.
   - New: `score`, `best_serve`, `add_serve(hit)`, `rest()`, `is_boss_round(r)`, `rounds_to_boss()`.
2. **`scripts/endless_director.gd` — `EndlessDirector` node in `main.tscn`.** Holds the `@export`
   tuning (§3), copies it into an `Endless` (as SeasonDirector does in `_tuned`), and reads and writes
   `user://endless.save` (records only). Shared tuning (XP curve, level stats, elite/boss multipliers)
   is read from the sibling SeasonDirector, so it is not duplicated.
3. **`main.gd`.** `_begin_calendar()` branches on the title choice. A new `_endless_loop()` follows the
   pattern of `_season_loop()`: level-ups → round card → VS → `_fight()`. A new
   `_after_endless_duel()` follows `_after_calendar_duel()`: results → (books) → pick one → loop.
   `_on_result_button()` routes by `season is Endless`. The duel's `combo_scored` (side `"player"`)
   feeds `season.add_serve(sc.hit)` and `%RunScore`.
4. **`town_view.gd` / `town.tscn`.** Title button, `endless_pick() -> String` (`"card" / "rest" /
   "remove"`), round-card note and Endless end-screen lines.
5. **`duel_ui.tscn` / `duel_ui.gd`.** `%RunScore` label, hidden unless `run_score_visible`.

Nothing in the Season path changes except `title()` returning a String.

## 6. Tuning (all `@export` on EndlessDirector)

| Export | Default | Notes |
|---|---|---|
| `level_every` | 2 | rounds per rival level |
| `max_rival_level` | 8 | GruntGen gear stops at Lv 7 |
| `boss_every` | 5 | |
| `boss_cycle` | rosa, marco, elodie, bruno | |
| `boss_loop_levels` | 2 | added each full loop |
| `hp_base` / `hp_per_round` | 4.0 / 0.15 | start guess, set by `endless_sim` |
| `pressure_base` / `pressure_per_round` | 0.9 / 0.03 | start guess, set by `endless_sim` |
| `win_xp` | 35 | |
| `rest_heal` | 0.4 | share of max Confidence |
| `min_deck` | 8 | Remove is greyed out below this |
| `round_bonus` | 50 | score per round cleared |
| `save_path` | `user://endless.save` | records |

## 7. Balance targets

Measured with `endless_sim` (§8), with the same bots as `run_sim`:

| Bot | Median round reached | Notes |
|---|---|---|
| simple (a new player) | 4–6 | They meet the first Rush Boss and usually fall there or just after |
| mixed (an uneven player) | 6–9 | |
| smart (a careful player) | 9–13 | 10% of runs reach round 15+ |

A median run should take **20–35 minutes**. If a run of the smart bot never ends (round 30+), the
ramp is too soft.

## 8. Tests

| Test | Group | What |
|---|---|---|
| `endless_check.gd` | Headless | Rules: rival level per round, boss rounds and the cycle, Confidence carries, Rest heals and is capped at max, Remove respects `min_deck`, score adds the Serve hits, records are written and read back, a loss ends the run |
| `endless_sim.gd` | Measurement | Bots play whole Endless runs (reusing the `run_sim` bots and the tuning from `main.tscn`); prints round reached, score and duration per bot. `-- e.hp_per_round=0.2` overrides EndlessDirector values |
| `season_drive.gd` | Window | Updated for `title()` returning a String; one smoke pass that enters Endless, wins round 1 and reaches the pick screen |

Add them to `tools/run_tests.ps1` (`endless_check` in `-Quick`) and the README test table.

## 9. Order of work (fits about 2 evenings)

1. **Evening 1 — playable.** `Endless` + `EndlessDirector` + `endless_check`; title button;
   `_endless_loop` with VS → duel → results → **Rest only** (no pick screen yet) → next round.
   This is already testable.
2. **Evening 2 — complete.** Pick-one screen (card / rest / remove), Rush Boss books, `%RunScore`,
   records and end screen, `endless_sim`, then tune §6 to §7. Update GDD §5.11 + README, merge.

## 10. Open questions

1. Round 1 Tony every run, or skip him once the player has beaten him (records file says so)?
2. Is the Modifier pick (canvas screen 9) needed on top of level-ups? v1 leaves it out: level-ups
   already give one modifier about every 2 rounds.
3. Should Endless also be reachable after a Season win ("keep going")? Stretch.
4. Where Endless leads on the title: as the first button for the jam build, so judges start there?
