# Level Design — Market Street Run (Tony → "Iron" Bruno)

> Written 26 Nov 2026 from the *level-design-progression* session discussion. This document defines the **run layer** on top
> of the finished duel: the Course Path, the rival ladder, rewards, healing, the economy and the boss.
> It refines [GDD.md §5–6](GDD.md) (run progression, content) and [GRAND_DESIGN.md §3](GRAND_DESIGN.md) (rival AI).
> Status marks: ✅ in the code · ⏳ not done yet.

## 0. Decisions (26 Nov)

| # | Topic | Decision |
|---|---|---|
| 1 | Course Path | A **hand-authored spine with choices per step**, not a fully random generator. Small content (5 rivals) is easier to balance and every judge sees every rival. |
| 2 | Run length | **5 fights** (Tony, Rosa, Marco, Élodie, Bruno) + 4 non-fight steps ≈ 25–30 min. |
| 3 | Rival order | Tony first (fixed). Step 2 = pick Rosa **or** Marco; the other one is **mandatory** at step 4. |
| 4 | Élodie | **Mandatory** Elite at step 6. She is the story rival. |
| 5 | Healing | **No automatic heal after a win.** Confidence only comes back from heal recipes, the **Second Wind** modifier, the Practice Kitchen, a Kitchen Tool and events. |
| 6 | Tony Rematch | **Cut** for now. Those slots are events/shops. |
| 7 | Rewards | **"Learn their kitchen"**: one of the 3 card slots after a duel always comes from the beaten rival's cuisine pool. |

---

## 1. Design idea: each rival teaches one thing, the boss tests all of it

| # | Rival | Lesson | Punishes |
|---|---|---|---|
| 1 | **Tony** | Stations, Serve, Perfect Order, the first weakness hit (Omelette) | Nothing, tutorial |
| 2/4 | **Rosa** | Statuses (Flustered / Rattled / Spicy), Composure, Fresh Salad as a cleanse | Pure offense with no defense |
| 2/4 | **Marco** | **Reading telegraphs**: he holds a stack for 2 turns, then makes a big Serve | Ignoring the rival's mood and card count |
| 6 | **Élodie** (Elite) | Adapting: punishes long stacks, studies your weakness hits, knows your Reputation | One combo / one cuisine for everything |
| 9 | **"Iron" Bruno** (Boss) | Everything at once, plus a plan B when his weakness switches in phase 2 | A deck with no second cuisine |

---

## 2. Course Path (the spine) ✅ graybox (26 Nov)

> **In the code:** `CourseDef` / `CourseStepDef` (`data/courses/market_street.tres`), `Course` (pure, `scripts/core/course.gd`),
> the `RunDirector` node in `main.tscn` (course, Rest fraction, run seed in the Inspector) and the `CoursePath` screen in
> `duel_ui.tscn` (`course_path_view.gd`). Main's `use_course` (on by default) plays the run; off = the old single duel.
> Duels pay Tips and a **card reward** (§4.2), the Élodie win can drop a Recipe Book, the Practice Kitchen has **Rest** only, Shop and Event show "Coming soon".
> Marco, Élodie and Bruno exist as **placeholder data** (stats from §3, simple decks, no gimmicks yet).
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
- **The step-3 Shop matters:** the first chance to buy a book that opens a new weakness (Grill → AMERICAN for Marco).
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
| Confidence | 51 ✅ | 54 ✅ | **~60** | **~75** | **~120** (2 phases, 60 / 60) |
| Heat / hand | 2 / 4 | 3 / 4 | 3 / 5 | 3 / 5 | 3 / 5 → **4** / 5 in phase 2 |
| Books | Basics | Basics + Spice | Basics + Grill (+ Pasta / Tomato Sauce cards) | Basics + Comfort | Grill + Comfort |
| AI profile | greedy | trickster | showman | patient | boss |
| Flow thresholds | 3/4/5 | 3/4/5 | 2/4/5 | 2/3/4 | 2/3/4 |
| Specialty | ASIAN | MEXICAN | ITALIAN | FRENCH + your Reputation | AMERICAN + your Reputation |
| Weakness | FRENCH | ASIAN | AMERICAN | MEXICAN (studied after 2 hits) | ITALIAN → FRENCH (phase 2) |
| Kitchen pool (§4.2) | Noodles, Soy Sauce, Rice | Tortilla, Chili, Onion | Pasta, Tomato Sauce, Mushroom | Butter, Egg, Cream | — |
| Tips | 20 | 30 | 30 | 50 | — |

Marco / Élodie / Bruno numbers are first guesses; tune with `tests/balance.gd` and `tests/run_balance.gd` (§7).
Early rivals may need **less** damage output (§5): Tony and Rosa should cost an average player about 15–20 Confidence.

### 3.1 Marco — "Showtime" ⏳
- `showman` profile: holds a stack for a big dish (Mixed Grill, Classic Steak, Burger).
- **Gimmick:** a Station he has **held for ≥ 2 of his turns** gets **+6 Pressure** (flat, `@export`) when Served, and the stack **glows** on his table from the moment it qualifies. The Confident mood shows a turn earlier.
- The glow is the "ready glow" from GDD §12's open question: Marco is the test of whether telegraphing works without Intent.
- Counter: have Composure ready on the glow turn, or race him so he Serves early.

### 3.2 Élodie — Elite ⏳
- `patient` profile: Perfect Order, defends when her Confidence < 40%.
- **Gimmick:** if a player Station holds ≥ 5 cards at the start of her turn, the player is Rattled 1 (reads the public card count).
- Weakness MEXICAN is **studied** after 2 hits (`STUDIED` chip). Your Reputation counts as an extra Specialty (`KNOWN`).
- Directly counters Burger and other long combos, and one-cuisine decks.

### 3.3 "Iron" Bruno — Boss ⏳
- **Phase 1 (120 → 60):** "Grill flare" every 2 turns makes the player **Burnt** (next Serve −50%). A **countdown icon** on his HUD shows the turns until the next flare. Play around it: Serve before the flare, or serve something small to eat the Burnt.
- **Phase transition (≤ 50%):** short cutscene + announcer line *"THE IRON CHEF GETS SERIOUS!"*. Weakness switches ITALIAN → FRENCH (announced). Optional, decide in balancing: his Stations are cleared as a fair reset.
- **Phase 2 (60 → 0):** Heat +1, and **Focus +1 every turn**. An escalation clock: the player must finish, the duel cannot drag.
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
> Pools: Tony Noodles / Soy Sauce / Rice · Rosa Tortilla / Chili / Onion · Marco Pasta / Tomato Sauce / Mushroom · Élodie Butter / Egg / Cheese
> (Cream once it exists). Kitchen Tools from the Elite are still ⏳. Tests: `tests/sim.gd` "Rewards", `tests/course_drive.gd`.

After a duel, **one of the 3 card slots always comes from the beaten rival's kitchen pool** (`EnemyDef.kitchen_pool`), marked with a ribbon *"From Tony's kitchen"* and the rival's small portrait. The other two slots come from the general pool (weighted to the build, like modifier offers).

Why: the pools chain into the weakness loop (GDD §4.11), so each rival's ingredients are a key to a later rival:

```
Tony   → ASIAN ingredients    → Rosa is weak to ASIAN
Rosa   → MEXICAN ingredients  → Élodie is weak to MEXICAN
Marco  → ITALIAN ingredients  → Bruno phase 1 is weak to ITALIAN
Élodie → FRENCH ingredients   → Bruno phase 2 is weak to FRENCH
```

The player feels "Apis grows by learning from every opponent" without a tutorial line.

**The card is the key, the book is the lock.** An ingredient only helps if a mastered recipe uses it:

| Ingredient | Recipe that uses it | Book |
|---|---|---|
| Soy Sauce, Rice | Fried Rice | Basics ✅ (usable at once) |
| Noodles | Ramen | Comfort Food |
| Tortilla | Tacos / Quesadilla | Spice Route / Comfort Food |
| Pasta, Tomato Sauce | Arrabbiata / Mac & Cheese | Spice Route / Comfort Food |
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
| **Second Wind** (new modifier, Common) ⏳ | *"After you win this duel, restore X Confidence."* X = 8, stackable | Read once when the duel is won, then added to `RunState`. Gives Chef's Flow a run-level payoff. |
| **Family Recipe** (new Kitchen Tool) ⏳ | Heal recipes restore +3 more | The permanent heal option |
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

## 6. Non-fight steps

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
- **`tests/run_balance.gd`** ⏳ (new, headless): simulates full runs (course choices + rewards picked by a bot). Targets:
  - smart bot wins the run **70–80%**;
  - simple bot reaches Bruno **~50%** and wins **15–25%**;
  - average Confidence at Bruno ≈ 60–70.
- Every rival stays beatable without its weakness (GDD §4.11).

**First numbers for the placeholder rivals** (26 Nov, `tests/sim.gd`, smart bot with the *starter* deck, 300 duels, no gimmicks):

| Rival | Wins | Turns | Confidence left on a win |
|---|---|---|---|
| Tony | 96% | 4.7 | 66 |
| Rosa | 86% | 4.7 | 55 |
| Marco (placeholder) | 86% | 4.2 | 42 |
| Élodie (placeholder) | **1%** | 11.2 | 36 |
| Bruno (placeholder) | 19% | 6.2 | 23 |

The starter deck is not what a player brings to Élodie or Bruno, so these are only a floor. Élodie's Comfort + defensive
deck is clearly too sturdy at 75 Confidence; retune both once rewards exist (`run_balance.gd`).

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
4. Second Wind modifier + Kitchen Tools (5 first, incl. Family Recipe) → `run_balance.gd`
5. Events (3)

**If the schedule slips, cut in this order:** events → Élodie's "studied" rule → Bruno's phase-2 Station clear → Shop Kitchen Tools → Marco's glow (keep the +6).

## 10. Open questions
- [ ] Bruno's Stations cleared at the phase change: fair reset or anticlimax? Decide in playtest.
- [ ] Is "Learn their kitchen" too strong as a guaranteed slot? Fall back to 50% if so.
- [ ] Do Tony/Rosa need lower damage, or is Second Wind + Practice Kitchen enough healing? `run_balance.gd` decides.
- [ ] Cream is in Élodie's kitchen pool but is not built yet (GDD §6.2).
