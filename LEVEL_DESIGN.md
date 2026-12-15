# Level Design — Market Street Run (Tony → "Iron" Bruno)

> Written 26 Nov 2026 from the *level-design-progression* session discussion. This document defines the **run layer** on top
> of the finished duel: the Course Path, the rival ladder, rewards, healing, the economy and the boss.
> It refines [GDD.md §5–6](GDD.md) (run progression, content) and [GRAND_DESIGN.md §3](GRAND_DESIGN.md) (rival AI).
> Status marks: ✅ in the code · ⏳ not done yet.
>
> **3 Dec 2026:** the run structure moved to a hub + calendar + Arena + Championship ([GDD.md §5](GDD.md)). The Course Path spine (§2) and its non-fight steps (§6) are superseded; the rival ladder (§3), "Learn their kitchen" (§4.2), the healing budget (§5, now inside the Championship) and the balancing tools (§7) still apply.

## 0. Decisions (26 Nov)

| # | Topic | Decision |
|---|---|---|
| 1 | Course Path | A **hand-authored spine with choices per step**, not a fully random generator. Small content (5 rivals) is easier to balance and every judge sees every rival. |
| 2 | Run length | **5 fights** (Tony, Rosa, Marco, Élodie, Bruno) + 4 non-fight steps ≈ 25–30 min. |
| 3 | Rival order | Tony first (fixed). Step 2 = pick Rosa **or** Marco; the other one is **mandatory** at step 4. |
| 4 | Élodie | **Mandatory** Elite at step 6. She is the story rival. |
| 5 | Healing | **No automatic heal after a win.** Confidence only comes back from heal recipes, the **Second Wind** modifier, the Practice Kitchen, a Kitchen Tool and events. |
| 6 | Tony Rematch | **Cut** for now. Those slots are events/shops. |
| 7 | Rewards | **"Learn their kitchen"**: one of the 3 card slots after a duel always comes from the beaten rival's kitchen pool. |

---

## 1. Design idea: each rival teaches one thing, the boss tests all of it

| # | Rival | Lesson | Punishes |
|---|---|---|---|
| 1 | **Tony** | Stations, Serve, Perfect Order, the first weakness hit (Omelette) | Nothing, tutorial |
| 2/4 | **Rosa** | Statuses (Flustered / Rattled / Spicy), Composure, Fresh Salad as a cleanse | Pure offense with no defense |
| 2/4 | **Marco** | **Reading telegraphs**: he holds a stack for 2 turns, then makes a big Serve | Ignoring the rival's mood and card count |
| 6 | **Élodie** (Elite) | Adapting: punishes long stacks, studies your weakness hits, knows your Reputation | One combo / one kind of dish for everything |
| 9 | **"Iron" Bruno** (Boss) | Everything at once, plus a plan B when his weakness switches in phase 2 | A deck with no second kind of dish |

---

## 2. Course Path (the spine) — superseded by the calendar run (GDD §5, 3 Dec)

> **In the code:** `CourseDef` / `CourseStepDef` (`data/courses/market_street.tres`), `Course` (pure, `scripts/core/course.gd`),
> the `RunDirector` node in `main.tscn` (course, Rest fraction, run seed in the Inspector) and the `CoursePath` screen in
> `duel_ui.tscn` (`course_path_view.gd`). Main's `use_course` (on by default) plays the run; off = the old single duel.
> Duels pay Tips and a **card reward** (§4.2), the Élodie win can drop a Recipe Book, the Practice Kitchen has **Rest** only, Shop and Event show "Coming soon".
> Marco, Élodie and Bruno have data, simple decks and their gimmicks (§3); no 3D models yet (placeholder capsule).
> Option syntax per step: `duel:<id>`, `elite:<id>`, `boss:<id>`, `duel:leftover`, `shop`, `event`, `practice`.
> Tests: `tests/sim.gd` "Course", `tests/course_drive.gd` (window).

```
 1  DUEL Tony                              fixed, tutorial
 2  DUEL Rosa      | DUEL Marco            pick one
 3  SHOP | EVENT | PRACTICE KITCHEN
 4  DUEL (whichever of Rosa/Marco is left) fixed
 5  EVENT | SHOP | PRACTICE KITCHEN
 6  ELITE Élodie                           fixed
 7  SHOP | EVENT
 8  PRACTICE KITCHEN                       fixed
 9  BOSS "Iron" Bruno  → VS screen
```

- Each step shows its options as **encounter cards** (type icon + reward hint). A step with one option still shows the card (a single click to continue) so the rhythm stays the same.
- **Duel encounter cards** show the rival's Specialty, and their Weakness if it is already in the Almanac (GDD §4.11). The step-2 choice is a real build decision.
- **The step-3 Shop matters:** the first chance to buy a book that opens a new weakness (Grill Master's Notes → GRILL for Marco).
- Non-fight options at steps 3/5/7 are drawn from the `offers` stream (seeded), with rules:
  - the 3 non-fight steps together contain **at least 1 Shop**;
  - no type twice in a row (Shop → Shop);
  - Events are not repeated within a run (3 events total).
- **Progress strip** above: 9 nodes, done = checkmark, current = bright frame, boss at the end. The announcer's "ROUND N" = the Nth fight.

**Data:** a `CourseDef` resource (`data/courses/market_street.tres`): an array of steps, each step = a list of fixed options or a "draw N non-fight" rule. Tunable in the Inspector. A `RunDirector` node in `main.tscn` owns the `RunState` and walks the course.

---

## 3. Rival ladder

| | Tony | Rosa | Marco | Élodie (Elite) | Bruno (Boss) |
|---|---|---|---|---|---|
| Confidence | 54 ✅ (§7.6) | 48 ✅ | 50 ✅ | 56 ✅ | 135 ✅ (2 phases, §7.6) |
| Pressure scale (§7.2) | ×0.55 | ×0.6 | ×0.6 | ×0.85, Composure ×0.35 (§7.3) | ×1.0 (§7.6) |
| Heat / hand | 2 / 4 | 3 / 4 | 3 / 5 | 3 / **4** | **2** / 4 → **3** / 4 in phase 2 |
| Books | Basics | Basics + Grill | Basics + Grill + Bakery | Basics + Bakery | Grill + Comfort |
| AI profile | greedy | trickster | showman | patient | boss |
| Flow thresholds | 3/4/5 | 3/4/5 | 2/4/5 | 2/3/4 | 2/3/4 |
| Specialty | COMFORT | HANDHELD | HANDHELD | SWEETS + your Reputation | GRILL + your Reputation |
| Weakness | BREAKFAST | COMFORT | GRILL | HANDHELD (studied after 2 hits) | SWEETS → COMFORT (phase 2) |
| Kitchen pool (§4.2) | Noodles, Soy Sauce, Rice | Tortilla, Chili, Onion | Flour, Tomato Sauce, Cheese | Butter, Egg, Sugar, Flour | — |
| Tips | 20 | 30 | 30 | 50 | — |

Marco / Élodie / Bruno: first tuning pass on 26 Nov with `tests/balance.gd` (§7). Bruno starts slow (Heat 2) and escalates in phase 2.
Run tuning (26 Nov, §7.2): every rival hits and blocks softer (`pressure_scale`) and has less Confidence than its one-off duel tuning, because 5 fights share one Confidence bar.

### 3.1 Marco — "Showtime" ✅ (26 Nov)
> In the code: `EnemyDef.showtime_held` (1 = a stack kept into his next turn) and `showtime_bonus` (6). `Duel.showtime_ready()`,
> the face-down stack gets a gold border and a *SHOWTIME!* label, the AI counts the bonus when it previews a Serve.
- `showman` profile: holds a stack for a big dish (Pizza, Steak, Burger).
- **Gimmick:** a Station he has **held for ≥ 2 of his turns** gets **+6 Pressure** (flat, `@export`) when Served, and the stack **glows** on his table from the moment it qualifies. The Confident mood shows a turn earlier.
- The glow is the "ready glow" from GDD §12's open question: Marco is the test of whether telegraphing works without Intent.
- Counter: have Composure ready on the glow turn, or race him so he Serves early.

### 3.2 Élodie — Elite ✅ (26 Nov)
> In the code: `EnemyDef.crowded_station` (5) against the old Stations and `crowded_counter` (7) against the Combo Stack Counter, `crowded_rattled` (1), checked at the start of her turn; toast + Smug emote.
- `patient` profile: Perfect Order, defends when her Confidence < 40%.
- **Gimmick:** if a player Station holds ≥ 5 cards at the start of her turn, the player is Rattled 1 (reads the public card count).
- Weakness HANDHELD is **studied** after 2 hits (`STUDIED` chip). Your Reputation counts as an extra Specialty (`KNOWN`).
- Directly counters Burger and other long combos, and decks with one kind of dish.

### 3.3 "Iron" Bruno — Boss ✅ (26 Nov, no cutscene yet)
> In the code: `EnemyDef.flare_every` (2), `phase2_heat` (1), `phase2_focus` (1); `Duel.flare_in()` drives the *Flare in N* label on
> his HUD, *SERIOUS* in phase 2. The phase change is a toast (*"IRON" BRUNO GETS SERIOUS! Now weak to Comfort.*) + shake + Angry emote,
> not a cutscene yet. His Stations are **not** cleared at the phase change.
- **Phase 1 (150 → 75):** "Grill flare" every 2 turns makes the player **Burnt** (next Serve −50%). A **countdown icon** on his HUD shows the turns until the next flare. Play around it: Serve before the flare, or serve something small to eat the Burnt.
- **Phase transition (≤ 50%):** short cutscene + announcer line *"THE IRON CHEF GETS SERIOUS!"*. Weakness switches SWEETS → COMFORT (announced). Optional, decide in balancing: his Stations are cleared as a fair reset.
- **Phase 2 (75 → 0):** Heat +1, and **Focus +1 every turn**. An escalation clock: the player must finish, the duel cannot drag.
- VS screen before the duel (FX F4 already has one), boss music.

---

## 4. Rewards

### 4.1 Per encounter
| Source | Reward |
|---|---|
| Duel | Pick 1 of 3 cards (one slot = kitchen pool, §4.2) + Tips |
| Elite (Élodie) | Pick 1 of 3 cards + **Kitchen Tool** (pick 1 of 2) + 50 Tips + 33% chance of a Recipe Book |
| Shop | Cards, Kitchen Tools, Recipe Books, card removal |
| Event | See §6 |
| Boss | Win the run |

Every pick can be skipped.

### 4.2 "Learn their kitchen" ✅ (26 Nov)

> **In the code:** `EnemyDef.kitchen_pool` (Inspector), `Rewards` (pure, `scripts/core/rewards.gd`), tuning on the `RunDirector`
> node (`reward_cards` 3, `kitchen_chance` 1.0, `build_weight` 2.0, `elite_book_chance` 0.33). The general pool is every card
> except the starter basics; cards a mastered recipe uses are twice as likely. The reward screen shows real cards, the kitchen
> card last with a gold *"From Tony's kitchen"* ribbon, plus **Skip**. Offered cards are discovered in the Almanac.
> Pools: Tony Noodles / Soy Sauce / Rice · Rosa Tortilla / Chili / Onion · Marco Flour / Tomato Sauce / Cheese · Élodie Butter / Egg / Sugar / Flour
> (Flour and Sugar only once the Baker's Notebook is owned). The Elite's Kitchen Tool pick (1 of 2 you do not own, or Skip) is built; only Family Recipe exists so far (§7.5). Tests: `tests/sim.gd` "Rewards", `tests/course_drive.gd`.

After a duel, **one of the 3 card slots always comes from the beaten rival's kitchen pool** (`EnemyDef.kitchen_pool`), marked with a ribbon *"From Tony's kitchen"* and the rival's small portrait. The other two slots come from the general pool (weighted to the build, like modifier offers).

Why: each rival's ingredients help against a later rival (GDD §4.11):

```
Tony  → Noodles, Soy Sauce, Rice → Comfort dishes  → Rosa, and Bruno in phase 2
Rosa  → Tortilla, Chili, Onion   → Handheld, Grill → Élodie, Marco
Marco → Tomato Sauce, Cheese     → Comfort dishes  → Bruno in phase 2
```

The player feels "Apis grows by learning from every opponent" without a tutorial line.

**The card is the key, the book is the lock.** An ingredient only helps if a mastered recipe uses it:

| Ingredient | Recipe that uses it | Book |
|---|---|---|
| Soy Sauce, Rice | Fried Rice | Basics ✅ (usable at once) |
| Noodles | Ramen | Comfort Food |
| Tortilla | Tacos | Grill Master |
| Pasta, Tomato Sauce | Spaghetti / Mac & Cheese / Pizza | Comfort Food / Baker's Notebook |
| Milk, Flour, Sugar, Fruit | Pancakes, Cookies, Cake, Smoothie… | Baker's Notebook (only on offer once owned) |
| Butter, Egg | Omelette | Basics ✅ |

This gives the Shop's books a clear reason. If playtests show it is too strong, make the slot appear 50% of the time (`@export`).

### 4.3 Expected player power before Bruno
- Deck: 10 → 15–16 cards (+4–5 rewards, maybe 1 removal)
- Books: 2 (Basics + 1 bought, or + 1 from Élodie)
- Kitchen Tools: 1–2
- Practice Kitchen: 1–2 Upgrades / Mastered Recipes, or heals

---

## 5. Confidence (healing) budget

Confidence (100) carries across the whole run (`RunState`). **There is no automatic heal after a win.** Sources:

| Source | Amount | Notes |
|---|---|---|
| Heal recipes | Warm Soup Restore 5, Ramen Restore 4 (+Quality, ×1.5 Perfect) | In-duel healing carries into the run. Both are in Comfort Food. |
| **Second Wind** (modifier, Common) ✅ 28 Nov | *"After you win this duel, restore X Confidence."* X = 8, stackable | Read once when the duel is won, then added to `RunState`. Gives Chef's Flow a run-level payoff. |
| **Family Recipe** (new Kitchen Tool) ✅ 29 Nov | *"Recipes that restore Confidence restore X more."* X = 3, flat, after Perfect/Signature multipliers | The permanent heal option |
| Practice Kitchen | Rest = restore 30% | Fixed at step 8, optional at 3/5 |
| Events | Small (5–10) | §6 |

**Target for an average player:**

| Point | Confidence |
|---|---|
| Start | 100 |
| After Tony | ~85 |
| After Rosa + Marco | ~50–60 (+30 if a Practice Kitchen Rest is taken) |
| After Élodie | ~40–55 |
| Practice Kitchen step 8 | +30 |
| **At Bruno** | **~60–70** |

Risk: today the simple bot loses 62 Confidence to Tony alone. Without an automatic heal, Tony/Rosa need lower damage, which `run_balance.gd` (§7) must check.

---

## 6. Non-fight steps — superseded by the calendar run (GDD §5, 3 Dec)

### 6.1 Shop (Tips)
| Item | Price |
|---|---|
| Card (3 on offer, 1 rare-ish) | 15–30 |
| Recipe Book (1–2 on offer, not owned) | 75–100 |
| Kitchen Tool (1 on offer) | 60–80 |
| Card removal (once per Shop) | 25 |

Expected Tips: ~50 at the step-3 Shop, ~80–110 at step 5/7. **One book is affordable mid-run**, two only by skipping everything else.

### 6.2 Practice Kitchen
Pick one (GDD §5.4): **Rest** (restore 30%), **Upgrade** a card, or **Master a Recipe** (raises its base effect).

### 6.3 Events (3) ⏳ — first thing to cut
Portrait + short text + 2–3 choices:
- **Mysterious merchant:** pay 20 Tips for a random ingredient from an unmet rival's kitchen pool, or leave.
- **Food critic:** "Cook me something." Lose 8 Confidence for a Kitchen Tool, or give a card from your deck for 30 Tips.
- **Overwhelmed vendor:** help (restore 10 Confidence, the "good meal" option) or take their leftover card (+1 card).

---

## 7. Balancing & tests

- `tests/balance.gd` (exists): per-duel numbers for Marco, Élodie, Bruno once they are built. Targets: Marco ≈ Rosa difficulty, Élodie harder, Bruno 8–10 turns with a phase change around turn 4–5.
- **`tests/run_balance.gd`** ✅ (26 Nov, headless): plays whole Market Street runs with the game's rules (Course, RunState,
  Rewards, Rest). Smart bot rests below 75% Confidence and takes the reward its recipes use most; simple bot picks at random.
  Levers without touching data: `-- hp= conf= rest= win_heal= dmg=`, or `-- grid`. Targets:
  - smart bot wins the run **70–80%**;
  - simple bot reaches Bruno **~50%** and wins **15–25%**;
  - average Confidence at Bruno ≈ 60–70.
- Every rival stays beatable without its weakness (GDD §4.11).

**Tuning pass with gimmicks** (26 Nov, `tests/balance.gd`, 300 duels). Tony and Rosa use the starter deck + Basics; the later
fights use a rough later-run deck (`MID_RUN` for Marco: starter + Noodles, Chicken, Beef, Cheese, Basics + Grill; `LATE_RUN` for
Élodie and Bruno: + Tortilla, Flambé, Garlic and Comfort Food). Full Confidence, so a real run (arriving hurt) is harder.

| Rival | Smart bot wins | Turns | Simple bot wins |
|---|---|---|---|
| Tony | 96% | 4.7 | 73% |
| Rosa | 86% | 4.7 | 48% |
| Marco | 39% (mid deck) · 74% (starter deck) | 4.2 | 9% |
| Élodie | 86% | 8.0 | 0% |
| Bruno | 45% | 7.1 | 0% |

- Marco does better against the `MID_RUN` deck than against the starter deck: the extra cards dilute the bot's hands, so
  `MID_RUN` is a poor stand-in for a real reward deck. `run_balance.gd` (real rewards) should replace these fixed decks.
- The simple bot (random cards) never beats Élodie or Bruno. Fine for the Elite and the Boss if real players learn the gimmicks,
  but check it in the first playtest.

### 7.1 First full-run results (26 Nov) — the run was far too hard (before §7.2)

`run_balance.gd`, current data, 300 runs per bot. Shop, Events, Kitchen Tools, Second Wind and Practice Upgrades are not built,
so the bots have less power than a real player will have. Even so, the gap is large:

| Bot | Wins the run | Reaches Bruno | Where runs end |
|---|---|---|---|
| Smart | **0%** | 1% | Rosa 41% of her fights, Marco 76%, Élodie 95% |
| Simple | **0%** | 0% | Tony 25%, Rosa 91%, Marco 98% |

Confidence lost per fight **on a win** (smart bot): Tony −36, Rosa −36, Marco −53, Élodie −33. The §5 budget was −20 / −25 / −25 / −30.
The duel tuning (GRAND_DESIGN §8.2) aimed for single duels ("smart bot beats Tony with ~66 left"), which is about twice what
5 fights on one Confidence bar can afford. Rest helps little: it is offered at step 3/5 only some of the time, and step 8 comes after Élodie.

**Lever grid** (150 runs per bot each, smart bot shown; the simple bot stays at 0–3% run wins in every row):

| Levers | Smart wins | Reaches Bruno | Confidence at Bruno |
|---|---|---|---|
| none | 0% | 1% | 46 |
| Apis 150 Confidence + rivals ×0.8 Confidence | 22% | 37% | 106 |
| rival Pressure ×0.6 (`dmg`) | 21% | 33% | 70 |
| ×0.6 Pressure + ×0.85 Confidence | 39% | 52% | 76 |
| ×0.6 Pressure + ×0.75 Confidence | 57% | 71% | 80 |
| ×0.5 Pressure + ×0.75 Confidence | 65% | 73% | 87 |
| ×0.6 Pressure + ×0.75 Confidence + 8 heal per win | 64% | 70% | 92 |
| ×0.7 Pressure + ×0.7 Confidence + Apis 130 | 65% | 71% | 110 |

- Lowering only rival damage makes duels drag (10.7 turns at ×0.5), so total damage taken falls slower than expected. Shorter
  duels (lower rival Confidence) are needed too.
- Rosa still costs ~33 at ×0.5 Pressure: her Spicy is not scaled by `rival_pressure`.
- The simple bot (random cards, random serves) is probably too weak a stand-in for a new human; its 15–25% target may not be
  reachable or meaningful. Treat the smart bot as the main signal until a playtest.
- New knob: `rival_pressure` (Duel option, `@export` on `Main` → Balance, default 1.0 = no change).

**Decision (26 Nov):** softer rivals first (§7.2). Healing (Second Wind, Family Recipe) comes later, on top.

### 7.2 Run tuning: softer rivals ✅ (26 Nov)

New per-rival knob `EnemyDef.pressure_scale` (Inspector → Run group). It scales everything the rival puts out: their
Pressure, the Spicy they put on Apis, **and the Composure they gain**. Scaling Composure too was needed. With only Pressure
scaled, Élodie (patient, Composure-heavy) blocked ~60% of Apis's Pressure and duels ran 20–30 turns. The global
`rival_pressure` knob on `Main` multiplies on top (default 1.0). `run_balance.gd` can override one rival without touching
data: `-- tony=0.6/44` (scale / Confidence).

| | Tony | Rosa | Marco | Élodie | Bruno |
|---|---|---|---|---|---|
| Confidence (was) | 46 (51) | 48 (54) | 50 (60) | 60 (80) | 120 (150) |
| `pressure_scale` | 0.55 | 0.6 | 0.6 | 0.55 | 0.65 |

`run_balance.gd`, 300 runs per bot:

| Bot | Wins the run | Reaches Bruno | Confidence at Bruno |
|---|---|---|---|
| Smart | **77%** (target 70–80) ✅ | 89% | 86 (target 60–70: high, the bot rests 1.8× per run) |
| Simple | 1% (target 15–25) ❌ | 6% | 54 |

| Rival | Smart: lost on a win · turns · runs ended here | Simple: lost on a win · turns · runs ended here |
|---|---|---|
| Tony | −8 · 3.9 · 0% | −18 · 6.3 · 0% |
| Rosa | −19 · 4.5 · 0% | −33 · 5.6 · 25% |
| Marco | −26 · 4.3 · 3% | −47 · 4.9 · 28% |
| Élodie | −17 · 13.7 · 8% | −31 · 8.2 · 88% |
| Bruno | −38 · 10.1 · 14% | −52 · 8.1 · 89% |

- The smart bot is on target, and the run gets harder fight by fight: the Elite and the Boss are where runs end.
- **Élodie was long (13.7 turns for the smart bot)**, fixed in §7.3.
- The simple bot dies at Élodie almost every time, as it did in the one-off duels (§7). It plays random cards into her
  crowded-Station Rattle and never adapts. Still treated as a weak stand-in; check a real new player at the first playtest
  before tuning for it.
- The one-off duel checks in `sim.gd` (`_balance`) now test what a duel *costs*, not whether a simple player loses it.
  Tony is the tutorial: a simple player wins ≥ 90% and pays 10–30 Confidence; Rosa costs more than Tony.
- Confidence at Bruno is above target. Room to raise Bruno, or to add Shop/Events (which spend nothing yet), without
  breaking the run.

### 7.3 Shorter Élodie ✅ (28 Nov)

A probe of 40 Élodie duels (smart bot, mid-run deck, 75 Confidence) found **Composure** was the wall. She gained ~80 Composure
a duel from her own dishes and Deep Breath, even at ×0.55. That blocked 62 of Apis's 135 Pressure. The FRENCH Specialty
penalty was not the cause: it hardly fired. Her AI weights barely mattered (`w_defend` 0.9 → 0.4: 13.6 → 11.5 turns), because
the Composure comes from her recipes, not from defend choices.

New knob `EnemyDef.composure_scale` (Run group): the Composure a rival gains × this, on top of `pressure_scale`. Apis's own
Composure is never scaled. Élodie now **hits harder and walls less**: Confidence 56 (was 60), `pressure_scale` 0.85 (was 0.55),
`composure_scale` 0.35.

| `run_balance.gd`, 300 runs | Before | After |
|---|---|---|
| Smart: Élodie turns | 13.7 | **8.3** |
| Smart: lost on a win at Élodie | −17 | −23 |
| Smart: runs ended at Élodie | 8% | 9% |
| Smart: wins the run | 77% | **74%** ✅ |
| Simple: Élodie turns / runs ended there | 8.2 / 88% | 5.1 / 85% |

She is still the patient Elite (she holds for Perfect Order, defends when low), just no longer a 14-turn grind.

### 7.4 Second Wind ✅ (28 Nov)

A Chef's Flow Common: *"After you win this duel, restore X Confidence."* X = 8, stackable. `Duel.win_heal()` is read
by `RunState.finish_duel` on a win (capped at max), and the result screen says "Second Wind: +8 Confidence." It is
`run_only`, so rivals are never offered it. Apis's bot values it by how hurt Apis is: `8 × (0.2 + 0.6 × missing share)`,
which beats Hot Pan (3) below ~60% Confidence.

`run_balance.gd`, 300 runs (it now prints how often Second Wind paid out):

| | Smart bot | Simple bot |
|---|---|---|
| Second Wind paid out | 18% of fights, **+8.4 Confidence per run** | 2% of fights, +0.5 per run |
| Wins the run | 74% (78% when the bot almost never picked it) | 1% |
| Confidence at Bruno | 85 | 50 |

- It is a real trade-off: picking it gives up an in-duel modifier, so the run win rate does not rise. That fits "heal comes
  from choices, not for free" (§0).
- Too small to be the main healing source on its own. Practice Kitchen Rest still gives the most (1.8 rests × 30%).
  Family Recipe (Kitchen Tool) is next.

### 7.5 Family Recipe + Kitchen Tools ✅ (29 Nov)

The first Kitchen Tool, and the plumbing every later one uses:
- `ToolDef` resource, one `.tres` per tool in `data/tools/` (`GameDB.tool()` / `GameDB.tools()`).
- `RunState.tools` → `Duel.tools` through `duel_opts` (a copy). Only Apis holds tools: `Duel.has_tool(id, side)`.
- **Family Recipe:** *"Recipes that restore Confidence restore X more."* X = 3. The amount is added flat to each Restore
  effect of a Served recipe, after Quality and the Perfect/Signature multipliers (Warm Soup 5 → 8). The duel log says
  "Family Recipe: +3 Confidence."
- **Elite reward:** after the card pick, *"Pick a Kitchen Tool"*: up to `RunDirector.elite_tools` (2) tools you do not
  own, or Skip (`Rewards.tool_offer`). With one tool built, the pick shows Family Recipe alone. Owned tools are listed
  on the Course Path info line.

`run_balance.gd` (both bots now take a tool at Élodie): smart bot wins the run 73% (74% before, which is noise),
Confidence at Bruno 85. **Family Recipe barely moves the run**, because the heal recipes (Warm Soup, Ramen) are in
Comfort Food and the bots rarely own it by Bruno (1.3 books). It pays off for a player who builds toward Comfort Food.
It is only worth more as a pick once there are other tools to choose against it (Grandma's Pan, Lucky Apron…).

### 7.6 Ingredient-heavy starter deck ✅ (4 Dec)

Playtest: after the first turns the hand was only Quick Chop / Deep Breath, because 5 of the 10 starter cards were
Techniques and the ingredients were sitting on Stations. The starter is now **8 ingredients + 2 Techniques**
(GDD §6.1): you attack with dishes, Techniques are extras. Dishes are far more Pressure per Heat than Quick Chop, so
the run got easier, mostly for the smart bot. Raising every rival's Confidence or Pressure hit the simple bot much
harder than the smart one, so only the ends moved:
- **Tony** 46 → 54 Confidence: the smart bot finished him in 3.3 turns (sim.gd wants ≥ 3.5).
- **Bruno** 120 → 135 Confidence, `pressure_scale` 0.65 → 1.0: the final is where a smart run should still end.

`run_balance.gd`, 300 runs per bot:

| Bot | Wins the run (old deck → new) | Reaches Bruno | Confidence at Bruno |
|---|---|---|---|
| Smart | 73% → **79%** (target 70–80) ✅ | 88% → 99% | 86 → 97 |
| Simple | 1% → 1% | 9% → **43%** (target ~50) | 50 → 59 |

The simple bot now gets through the early rivals (Rosa ends 7% of its runs, was 24%; Marco 8%, was 29%) and dies at
Élodie (49%) and Bruno (98%). Bruno's cliff is steep: ×0.9 Pressure gives the smart bot 82–85%, ×0.8 gives 95%.

---

## 8. Story beats

- **Intro:** Apis registers for *The Grand Plate* (2–3 lines).
- **Before each duel:** 1 rival line, including the weakness hint. **After:** 1 line pointing at the next rival (Tony: *"Rosa's truck is two blocks down... she'll eat you alive."*).
- **Élodie:** the recurring rival. The only one who says she is "studying" Apis. She sets up Gourmet Avenue (stretch).
- **Bruno:** VS screen, boss music, the phase-2 line, an ending that teases the next district.

---

## 9. Build order (week 2)

1. `CourseDef` + `RunDirector` node in `main.tscn` + Course Path UI (graybox) + progress strip
2. Reward screen (incl. kitchen pool slot) + Tips → Practice Kitchen → Shop
3. **Marco** (showman + Showtime glow) → **Élodie** → **Bruno** (phases): data, gimmicks, `balance.gd`
4. Second Wind modifier ✅ + Kitchen Tools (Family Recipe ✅ + the Elite pick; 4 more to come) → `run_balance.gd`
5. Events (3)

**If the schedule slips, cut in this order:** events → Élodie's "studied" rule → Bruno's phase-2 Station clear → Shop Kitchen Tools → Marco's glow (keep the +6).

## 10. Open questions
- [ ] Bruno's Stations cleared at the phase change: fair reset or anticlimax? Decide in playtest.
- [ ] Is "Learn their kitchen" too strong as a guaranteed slot? Fall back to 50% if so.
- [ ] Do Tony/Rosa need lower damage, or is Second Wind + Practice Kitchen enough healing? `run_balance.gd` decides.
- [ ] Cream is in Élodie's kitchen pool but is not built yet (GDD §6.2).
