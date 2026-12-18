# GDD — *FINALE* (working title) · Jam Version

> **This is the source of truth for the game as it is in the code** — update it in the same commit as any rules change. The duel is the Combo Stack (§4, design notes in [COMBO_STACK.md](COMBO_STACK.md)); the run is the calendar season (§5). Superseded designs are in [docs/archive/](docs/archive/); the last two-Station build is tagged `v0.9-two-stations` in git.

> OpenGame Game Jam #1 · Track: **05 Strategy** (deck-builder) + sponsors **fal**, **ElevenLabs** · Solo
> Upload deadline: **18 Dec 2026, 23:59 PT** (≈ 19 Dec 14:59 WIB) · First upload target: **14 Dec**
> In-game language: **full English** · Tech: **Godot 4.7** (Compatibility renderer, Web export) in `godot/`

> Companion docs: [GRAND_DESIGN.md](GRAND_DESIGN.md) (turn sequence, rival AI, RNG, Chef's Flow, Almanac), [ART_DIRECTION.md](ART_DIRECTION.md) (visuals), [MODIFIERS.md](MODIFIERS.md), [LEVEL_DESIGN.md](LEVEL_DESIGN.md) (rival ladder, economy), [FX_MASTERPLAN.md](FX_MASTERPLAN.md). Status marks: ✅ in the code · ⏳ not done yet · ✂️ cut.

> **Origin (important for the jam rules):** this design is derived from the older *Cooking Show Deckbuilder* GDD (v0.1, 1 Nov 2026), which contained only documents, references and a paper prototype. There was no code or assets. The jam rules allow reusing **ideas and mechanics**. All code, 3D assets, images and audio are **made from 18 Nov 2026 onward** and logged in git from the first commit as proof of development history. Reference images are used only as guidance for structure and feel, never copied.

---

## 1. Overview

An **over-the-top cooking-anime** roguelike deckbuilder. You are a young chef with one week to get ready for the city's cooking Championship: fight daily duels in the arena, spend your Tips in town, then survive Championship day. Stack ingredients on one long **Counter**, chain recipes into combos, and make your opponent lose **Confidence** until they give up.

**Design pillars**
1. **Recipes are combos, and greed pays.** Ingredients go on the **Counter** in order; every run of cards that matches a recipe becomes a dish, and dishes that touch multiply each other (**Base × Mult**). Hold longer for a bigger Serve, but the food can burn and the rival can knock it over.
2. **Two layers of deckbuilding.** Deck = the ingredients and techniques you own. **Recipe Book** = what you can cook from them. Both are built during a run.
3. **The opponent plays by the same rules.** The rival has their own deck, hand, Heat and 2 Stations. Their cards are face-down, and nothing is rigged (see §4.9).
4. **Over the top, anime style.** Dramatic reactions, cut-ins, auras, an awestruck crowd. Every recipe Serve must *feel* like a moment.
5. **Small but finished.** One character, one polished district, one week on the calendar ending in a Championship (§5).

**Tone:** culinary shounen anime. Arrogant rivals, fired-up monologues, exaggerated reactions. Friendly for all ages.

## 2. Setting

- **City:** *Saporé City*, a fictional food city with an international feel.
- **Tournament:** *The Grand Plate*. The jam version contains the first district, **Market Street**: a week of daily arena duels, then a Championship that ends with *"Iron" Bruno* (§5).
- **Protagonist:** **Apis Tetrarch** ("Apis", placeholder name), a young chef with no reputation from a small family kitchen who wants to become the city's number one chef.
- **Storytelling:** ⏳ a short intro (story panels with a text banner, skippable) that leads straight into the tutorial duel with Tony, a day card for each new day, a VS screen before each Head Chef, and a short ending that teases the next district. All names, lines and art are our own.

## 3. Core loop

```
Title → [Gauntlet | Continue | New Season]     (Gauntlet: §5.11)               ⏳
  → Intro → Day 1: tutorial duel vs Tony → results (Tips, XP, level up)        ⏳
  → Day 2–7: Hub (Market · Bookshop · Practice Kitchen · Arena)                 ⏳
       Arena: pick Easy / Even / Hard → duel → results → next day
  → Day 8: Championship — 3 qualifiers → Élodie → "Iron" Bruno, no shop between ⏳
  → Win: ending + run summary · Lose in the Championship: run over → New Run    ⏳
```

Full rules in §5. There is no meta-progression across runs in the jam version (see §11): a run can be saved and continued, but a lost run starts from zero.

**Status (3 Dec):** the code still runs the older **Course Path** graybox ([LEVEL_DESIGN.md §2](LEVEL_DESIGN.md)): Tony → Rosa/Marco → … → Bruno, with Tips and card rewards ("Learn their kitchen") from duels, an Elite book/tool drop and Practice Kitchen Rest. It will be replaced by the hub + calendar of §5; the pieces that carry over are `RunState`, Tips, card rewards, Kitchen Tools and the rival gimmicks. Turning off `Use Course` on the `Main` node goes back to a single duel (`Enemy Id`, `Dev Deck`, `Start Hype`).

## 4. Duel mechanics: Combo Stack (rewritten 7 Dec 2026)

> **Grand Design v3** ([COMBO_STACK.md](COMBO_STACK.md)). Apis cooks on **one long Counter** and scores **Base × Mult**; the rival keeps short dishes on its two small stations. For the player, the old 2-Station / Order Ticket / Perfect · Cooked · Garnish · Improvised rules are gone. UI target: mockup layout D in `art/ui_redesign/finale_ui_v2.html`.

### 4.1 Stats
| Stat | Function |
|---|---|
| **Confidence** (HP) | The chef's morale. 0 = gives up. Apis starts at **100** (`Duel.PLAYER_CONFIDENCE`), +10 max per level. Full at the start of every free-day duel; carried (with a small recovery) between Championship rounds (§5.4). |
| **Composure** (Block) | Absorbs Pressure. Reset at the start of its owner's turn. |
| **Heat** (Energy) | **3** per turn. Cost of cards and Serve. |
| **Pressure** (Damage) | Reduces the opponent's Composure first, then Confidence. |
| **Overcook** (Apis only) | Greed meter of the Counter, cap **12** (§4.4). |

**Rival Confidence** is rescaled to the new damage range, like Balatro's blind targets: sized so a duel lasts **6–9 player turns** at every stage of a run (tuned 7 Dec with `tests/combo_balance.gd`): roughly **Easy 125 · Even 250 → 365 · Hard 360 → 450 · Élodie 500 · Bruno 600** (Easy and Even retuned 12 Dec with `tests/run_sim.gd`, §5.10). In the code: the rival's base Confidence × the SeasonDirector's `easy_hp` 2.5 · `even_hp` 5 · `hard_hp` 6 (the Championship elite `elite_hp` 9, the boss `boss_hp` 4.5, since its base is already ~2.5× a grunt's), then × (1 + 0.15 per level above 1); the Day 1 tutorial uses Easy (Tony 135) and deals Apis `tutorial_opening` (Bread + Butter = Toast) first, so the first Serve already shows ×2. A single dev duel uses `rival_hp_mult` 4.5 on `Main`.

**Rival hits** scale the same way: the rival's `pressure_scale` × the SeasonDirector's `easy_pressure` **0.7**, `even_pressure` **1.3**, `hard_pressure` **1.7** and `elite_pressure` **2.3** for Élodie (the boss ×1; `rival_pressure_per_level` 0). Championship qualifiers have their own `qualifier_hp` 4 / `qualifier_pressure` 0.9 (§5.4). Single-fight win rates (`tests/combo_balance.gd`, 12 Dec, fixed decks per stage), smart / simple bot: tutorial Tony 100 / 100 % (5.0 / 9.8 turns; the `hint` bot that follows the recipe hints 3.6 turns, 3.4 Serves, 14 Dec) · Easy 100 / 94 % · Even 67–78 / 17–31 % · Hard 39–78 / 0–45 % · Élodie 53 / 18 % · Bruno 58 / 5 %. These per-fight numbers are separate from the whole-run numbers in §5.10 (`tests/run_sim.gd`).

### 4.2 Player turn
Fixed order: **YOUR TURN** banner → player turn (no timer) → **RIVAL'S TURN** banner → rival drafting (animated) → loop until someone gives up. Timing and architecture details are in [GRAND_DESIGN.md §1](GRAND_DESIGN.md).

1. Composure → 0, Heat → 3, draw **5** cards. If the Counter holds cards it gains **+2 Overcook** (food sitting on the heat).
2. Play cards (by **dragging**):
   - **Ingredient** → drag onto the **Counter**. It goes on the **right end** (order matters). +1 Overcook.
   - **Technique** → drag up and out of the hand. Immediate effect (Pressure, Composure, draw).
3. **Serve** (the bell, **1 Heat**, once per turn): the whole Counter is scored (§4.5), the damage lands, the Counter is empty again and Overcook → 0.
4. Optional, free, once per turn: **Clear** the Counter (discard it all, Overcook → 0). There is no move action any more.
5. End Turn (`E`): the hand is discarded. **The Counter stays** into the next turn, unless it is **On Fire** (§4.4).

> The core decision: Serve now, or add one more card for a bigger multiplier while Overcook rises and the rival threatens to knock the stack over (§4.9).

### 4.3 The Counter and dishes
- One Counter for Apis, at most **12** cards (`Duel.COUNTER_SIZE`, a layout limit; Overcook is the real one). Cards lie left to right, the newest fully visible.
- After every card the Counter is scanned for **dishes**: every **contiguous run of cards that matches a known recipe in its exact order** (`RecipeMatch.find_dishes`). Each recipe step asks for a tag (`VEGGIE`, shown as "any Veggie") or a **key ingredient** (`card:beef`); the source of truth is `godot/data/recipes/*.tres`.
- Two dishes may **share one card** (the last card of one is the first of the next): a **Link**. More overlap is not allowed. When several splits are possible, the one with the most damage counts.
- Cards in no dish are **filler**: they only add their Quality to Base. A wrong-order card is just filler, never an error.
- Two dishes that touch (Linked or neighbours) and share a non-HOME kind (§4.11) form a **Chain** pair.

| Tag | Example ingredients |
|---|---|
| `PROTEIN` | Egg, Chicken, Beef, Fish |
| `CARB` | Rice, Bread, Pasta, Noodles, Tortilla, Flour |
| `VEGGIE` | Tomato, Onion, Mushroom |
| `FAT` | Butter |
| `DAIRY` | Cheese, Milk |
| `SPICE` | Chili, Garlic |
| `SAUCE` | Stock, Tomato Sauce, Soy Sauce |
| `SWEET` | Sugar, Fruit |

### 4.4 Overcook, burning and Clear
- **+1** per card placed, **+2** at the start of Apis's turn while the Counter holds cards. Cap **12** (`overcook_cap` on `Main`).
- At or over the cap the Counter is **On Fire**. You may keep playing this turn, but **End Turn while On Fire burns it**: the Counter goes to the discard pile, no damage, and Apis loses **5 Confidence** (`burn_penalty`). **Warnings** (19 Dec playtest): while On Fire the screen edges pulse red (`%EdgeWarning`, `edge_warning.gdshader`) and the "Timer running out warning" alarm plays once as it catches fire; with **1 Heat** left on your turn that flame blinks and a high bell dings once as Heat drops to 1 (`Warnings` exports on DuelUI).
- Serve and Clear reset Overcook to 0. In practice a Counter tops out at about **8 cards** (`tests/combo_sim.gd`).

### 4.5 Scoring (on Serve)
```
Base = Σ Quality of every card on the Counter   (Plating Pro: filler ×2)
     + Σ dish base (the recipe's Pressure value)
Mult = 1 + Σ dish Mult (recipe steps − 1: 2-card +1 … 5-card +4) + 1 per Link
     × 1.5 per Chain pair (none while Heckled)
     × 2 Signature Dish · × 0.5 Burnt · × 1.25 per Encore
Damage = round(Base × Mult) → Focus / Flustered / Rattled → ± kind (§4.11) → Composure, then Confidence
```
- The **live score** (Base × Mult = damage) sits in the centre of the pass and updates as cards land; dragging a card over the Counter previews what it would add.
- **Recipe hints** (14 Dec, playtest: a new player served ×1 piles of 7 damage and the tutorial took ~10 turns): the hand cards get gold **step numbers 1, 2, 3** in the order that cooks the most dishes this turn (`Duel.combo_plan`: every order of up to 4 ingredients that fits the Heat and Overcook, scored like a Serve; `recipe_hints` on DuelUI). **Only in the first duel of a run** (16 Dec playtest: the numbers play the game for you; after the tutorial the player reads the Menu Board and finds the combos; `DuelUI.teach_order`, set by Main). The line under the score names the recipe the Counter is half-way through and its next step ("Omelette 2/3, next: any Veggie", `RecipeMatch.building`). Measured: following the numbers beats tutorial Tony in 3.6 turns instead of 9.8.
- **Menu Board** (15 Dec, `%MenuBoard`, `scripts/ui/hud/menu_board.gd`): order tickets hang from the rail over the rival's tray for the whole duel, so nobody has to remember recipes. A ticket shows one recipe as ingredient pictures in cooking order: green tick = on the Counter, full colour = in hand (the very card that fits), faded = missing. A tag-coloured frame means "any card of this tag". A ticket that can be finished this turn (cards and Heat, with the Serve kept back) turns bright with a gold frame (`RecipeMatch.progress`). At most 5 tickets: with more recipes, the ones closest to done. Pointing at a ticket lists its steps and numbers its cards in the hand. A ticket that becomes ready swings on its clip with a light over it; a dish you Serve stamps its ticket SERVED for 1.5 s (`swing_time`, `stamp_time`).
- Each dish's **other effects** (Composure, statuses, draw, heal) fire **once per dish**, in Counter order, before the damage. The recipe's Pressure number is the dish base, not a separate hit.
- A Counter with no dish still deals its Quality (Base × 1).
- **The Serve on screen** (17 Dec playtest: more juice, every card should count): **count → charge → attack**. Each card springs up and stays raised while it adds its Quality, its dish hops, Links and Chains multiply, the total slams. Light then runs from the cards into an **energy ball** over the rival's tray (bigger = more damage), and **every card strikes on its own**: it lunges, the ball fires a bolt with its ingredient at the rival, its damage pops and the Confidence bar drops by it. Example above the line: 54 · 68 · 54 · 95 · 99 · 58 · 58 and a green +12 weakness bolt = 498; the Link cards hit hardest, which shows why Links are good. The split (`Duel.hit_shares`: Quality + a part of each dish base, rounded to add up exactly) is **only for show**: `duel.serve()` still lands one hit, with the last bolt. A Signature skips the split and keeps its cutscene. About 5 s for 7 cards, ×3 while the mouse or Space is held. Times and sizes: "Serve count-up" / "Serve attack" on DuelUI and `%ServeFx` (`scripts/ui/fx/serve_fx.gd`).
- **Count-up sound:** every step of the Serve tally (card, dish, Link, Chain) rings the next note of a major scale, so a longer combo climbs higher; the slam lands on a chord (§8, `countup_top_note` on DuelUI).
- Worked example (COMBO_STACK §1.3): Bread · Beef · Tomato · Bread · Butter · Egg · Onion = Sandwich + Toast + Omelette with 2 Links and a Breakfast Chain (Toast + Omelette) → 36 × (9 × 1.5) = **486**.

### 4.6 Hype & Signature Dish — the anime moment
- **Hype Meter** (audience): every dish served adds its recipe's Hype (Omelette 25, Sandwich 30, Burger 40, …), plus some cards. When full (100) the **Signature Dish** card appears in hand, once per duel, **Apis only**.
- Playing it arms the next Serve with **Mult ×2**, then the **cinematic cut-in** (chef close-up, aura, speed lines, a big SFX word, rival and crowd reactions). This is the "money shot" for GIFs, the trailer and the judges.

### 4.7 Chef's Flow & Modifiers ✅
- **+1 Flow per dish** in a Serve (a 3-dish Serve gives +3), but **at most one modifier pick per Serve**. The player's threshold is **1 → 2 → 3** (then stays at 3); when reached, pick **1 of 3 modifiers**. The rival still earns Flow from Perfect Serves.
- Per duel: Flow and modifiers reset at the start of the next duel, and they stack. The rival also gets modifiers (higher thresholds for early rivals). Offer rules: [GRAND_DESIGN.md §5](GRAND_DESIGN.md), [MODIFIERS.md](MODIFIERS.md).
- What changed for Apis's Combo Stack (each modifier touches one term of the formula, so the preview stays readable):

| Modifier | For Apis now |
|---|---|
| Encore | Mult ×1.25 per stack (rivals: Perfect multiplier +0.25 as before) |
| Plating Pro | Filler cards give ×2 Quality |
| Free Move | Not offered to Apis (there is no move action) |
| Second Wind | Only offered in Championship duels (`player_no_offer` on free days, where Confidence is full anyway); still a level-up option, since run modifiers carry into the Championship |
| Hot Pan, Steady Hands, Extra Burner, Prep Cook, Crowd Favorite, Spice Whisperer, Mise Master | Unchanged |

- ⏳ The new rule-benders from COMBO_STACK §2 (Bread Basket, Mirror Plate, Fusion, Leftovers, Slow Cooker, Bigger Pan, …).

| Meter | Rises from | Reward | Nature |
|---|---|---|---|
| Hype | Every dish served | Signature Dish | One-shot burst |
| Chef's Flow | Every dish served | Modifier | Permanent within the duel, stacks |
| Overcook | Cards placed, turns held | (a risk, not a reward) | Burns the Counter at 12 |

### 4.8 Statuses (all have tooltips)
| Status | Effect |
|---|---|
| **Spicy** | Lose X Confidence at the start of the turn, then X−1. |
| **Flustered** | Pressure dealt −25%. |
| **Rattled** | Pressure received +50%. |
| **Burnt** | Next Serve has −50% effect. |
| **Focus** | +X Pressure on all attacks (permanent within the duel). |
| **Inspired** | Draw +1 next turn. |

### 4.9 Opponent: rival drafting ✅
Replaces the Intent system (the old §4.6). Always **1 vs 1**, and the rival plays by the same rules as the player.

- The rival has a **deck, Recipe Book, hand, Heat and 2 small Stations** (max 6 cards each). It cooks **short dishes** with the old rules: one recipe per Station, Perfect Order ×1.5, Cooked ×1, Improvised = 2 × cards. No Base × Mult, no Overcook: only Apis builds long combos. `RivalAI` picks one action per step: place an ingredient, play a Technique, Serve, or End Turn. AI profiles: `greedy` (Tony), `trickster` (Rosa), `showman` (Marco), `patient` (Élodie), `boss` (Bruno).
- **Disruption intents (Combo Stack).** At the end of each of its turns a drafting rival may **telegraph one disruption for its next turn**, shown in a bubble over its portrait so Apis can Serve first:

| Intent | On the rival's next turn |
|---|---|
| **Knock** | Removes the top **2** cards of your Counter (to your discard) |
| **Splash** | **+3 Overcook** on your Counter |
| **Heckle** | Your next Serve gets **no Chain** bonus |

  Chance per turn **25 %**, **60 %** while your Counter holds **6+** cards (it reacts to greed). Knock and Splash on an empty Counter miss ("Knock missed"). Tunables: `intent_chance`, `intent_greedy_chance`, `intent_greedy_at`, `knock_cards`, `splash_overcook` on `Main`.
- **Implementation:** `Main.combo_stack` (on) passes `combo = true` to `Duel`; off brings back the old two stations (tests use that too). Élodie's "crowded" gimmick has its own Counter limit, `EnemyDef.crowded_counter` (7 cards held into her turn; Overcook caps a Counter at about 8).
- **Information:** the player sees card backs (the count) in the rival's hand and Stations, their Heat, damage, buffs/debuffs, and the dish served (name + PERFECT/COOKED) at Serve time. The contents of the rival's cards are hidden. The replacement for Intent is **mood** (Confident, Wary, Smug, Angry emotes).
- **Fairness promise:** the rival uses the same deck, shuffle and pity rules; does not see the player's hand or Station contents; its draws are not rigged.
- **RNG:** duel outputs are deterministic (damage, Quality, effects). Only inputs are random: shuffle, draw, offers. There is an anti-clump shuffle and **Mise en Place** (a guarantee that the hand has at least one ingredient, shown as "✨ Mise en place!"). Separate RNG streams per purpose so AI decisions never shift the player's draws ([GRAND_DESIGN.md §4](GRAND_DESIGN.md)).
- Hold click / Space during the rival's turn = ×3 speed.

### 4.10 Almanac ✅
A knowledge book in the HUD (book button or `Tab`, pauses the game). Tabs: Ingredients, Techniques, Recipes, Rivals, Keywords. Entries unlock when discovered (deck, reward/shop, or a rival serves it) and are saved across runs in `user://almanac.save`. This is **knowledge, not power**, so it does not break the no-meta-progression decision. The Recipes tab has a **combination finder**.

### 4.11 Kinds of dish, rival weaknesses & Reputation ✅
*Decided 24 Nov 2026 as country cuisines; changed on 15 Dec to kinds of meal, so a casual player anywhere reads them at once and no dish is tied to a country.* The code still calls the field `cuisine`. Tests: `tests/sim.gd`, `tests/ui_drive.gd`.

**Kinds.** Every recipe has exactly one `cuisine`. A Counter with no dish has none.

| Kind | Dishes | Specialty of |
|---|---|---|
| `HOME` (shown as "Side dish") | Fresh Salad. **Neutral:** never a weakness, specialty, Chain or reputation | — |
| `BREAKFAST` | Toast, Omelette, Pancakes, French Toast | — |
| `HANDHELD` | Sandwich, Burger, Tacos, Pizza | Rosa, Marco |
| `COMFORT` | Fried Rice, Warm Soup, Mac & Cheese, Spaghetti, Ramen | Tony |
| `GRILL` | Steak, Skewers, Hot Wings | Bruno |
| `SWEETS` | Cookies, Cake, Smoothie | Élodie |

**Rival traits.** Each rival has a **Specialty** and a **Weakness** (a kind they cannot cook). Every kind is the weakness of exactly one named rival (Bruno brings a second one in phase 2):

| Rival | Specialty | Weakness |
|---|---|---|
| Tony | Comfort | Breakfast |
| Rosa | Handheld | Comfort |
| Marco | Handheld | Grill |
| Élodie | Sweets | Handheld |
| Bruno | Grill | Sweets → Comfort in phase 2 |

**When the player Serves a recipe** (each dish found on the Counter counts on its own: two weakness dishes add +6 twice; Stumped and the Hype bonus still trigger once per Serve):

| Case | Effect | Feedback |
|---|---|---|
| **Weakness hit** | **+6 Pressure** (flat, added after all multipliers). The rival is **Stumped**: −1 Heat on their next turn (does not stack). Hype **+10**. | Ticket chip `WEAK!` · popup *"THEY'VE NEVER TASTED THIS!"* · rival emote Shocked |
| **Specialty** | **−6 Pressure** (flat, after multipliers, min 0). Other effects (Composure, statuses, draw) still apply. | Ticket chip `HOME` · popup *"SEEN IT BEFORE."* · rival emote Smug |
| Neutral / `HOME` / Improvised | No change | — |

- The modifiers are **flat on purpose**: Perfect ×1.5 and Signature ×2 already multiply, and a third multiplier would end duels in one Serve. The flat values are `@export` tunables.
- The rival's own Serves are not affected. The player's counter-pressure comes from **Reputation** (below).
- The weakness is a bonus, never a requirement. Every rival must stay beatable without it (`tests/balance.gd`).

**Discovery (Almanac).** A rival's **Specialty is always public** (it is who they are: the taco truck queen cooks food you hold). The **Weakness starts as `???`**. It is hinted in the rival's pre-duel line (Rosa: *"If you can't eat it standing up, I don't cook it."*) and **revealed** the first time the player hits it. After that it shows in the Almanac Rivals tab, on the rival's HUD badge, on that rival's Arena card and on the VS screen, so later runs can plan around it. This is knowledge, not power (it fits the no-meta-progression rule).

**Adaptive rivals.**
- **Élodie** *(Elite, `patient`)*: after the player hits her weakness **twice**, she has "studied it" and the weakness turns off for the rest of the duel (`STUDIED` chip).
- **"Iron" Bruno** *(Boss)*: in phase 2 his weakness **switches** from `SWEETS` to `COMFORT`, with an announcer callout. The player needs a plan B.

**Reputation (the counter that points at the player).**
- `RunState` counts the player's Cooked/Perfect Serves per kind over the whole run (`HOME` is not counted).
- **Your Reputation** = the kind with the most Serves, if it has **≥ 4** and is strictly ahead of the rest. Otherwise you have no Reputation yet. It is shown on the run HUD/progress strip (*"Known for: COMFORT"*).
- **Elites and the Boss come prepared:** your Reputation counts as an **extra Specialty** for them (−6 Pressure, `KNOWN` chip, pre-duel line *"So you're the noodle kid. I've practiced."*). Regular duels do not use it, so early specialization still pays off.
- If your Reputation is that rival's Weakness, they **cancel out** (neutral): they prepared, but still can't really cook it.
- Result: going all-in on one kind is strong early, but a second book or a mixed deck matters for the Elite and the Boss.

**UI summary.** Kind icon on recipe cards, the Recipe Book and the Order Ticket. The ticket's predicted recipe shows `WEAK!` / `HOME` / `KNOWN` *before* you Serve, so the choice is always informed. Rival HUD badge: Specialty + Weakness icons. VS screen shows both.

**Implementation.** `RecipeDef.cuisine` (enum) · `EnemyDef.specialty`, `weakness`, `weakness_phase2`, `studies_weakness_after` · the flat ±Pressure applies in `Duel`'s Serve resolution, which emits `cuisine_reaction(side, kind)` for the UI · `RunState` keeps the per-cuisine tally and passes Reputation into the duel · `Almanac` stores weakness discovery per rival · tunables (`weakness_bonus`, `specialty_penalty`, `reputation_threshold`, `stumped_heat`) are `@export` on the duel system node in `main.tscn`.

## 5. Run progression ✅ graybox (3 Dec)
*Decided 3 Dec 2026, graybox in the code the same day:* `Season` (`scripts/core/season.gd`, pure rules + save), the `SeasonDirector` node in `main.tscn` (every number below is an `@export` there), the hub / Arena / Market / Bookshop / Practice Kitchen / level-up screens on the Course Path view (`Main.calendar`, on by default; off = the old Course Path). Tests: `tests/season_check.gd`, `tests/season_drive.gd`; whole-run balance: `tests/run_sim.gd` (§5.10). **Not built yet:** intro panels, the VS screen tabs, Upgrade / Master a Recipe, Signature-rarity cards and more Kitchen Tools (only Family Recipe exists). Replaces the old Course Path (a StS-style list of encounter cards). The run is now a **hub-and-arena campaign on a calendar**: a town hub you return to between fights, an arena where you pick who to fight, and a fixed **Championship day** that ends in the boss. Structure first; panels, art and cutscene polish come last.

> **Second mode (15 Dec 2026): the Gauntlet** (§5.11), a 25-minute run of 9 tables on the same duel, shops and screens. It is the first button on the title screen. The Season below stays as it is.

> **Supersedes the Course Path spine in [LEVEL_DESIGN.md §2](LEVEL_DESIGN.md).** Still valid from LEVEL_DESIGN.md: the rival ladder and gimmicks (§3), "Learn their kitchen" (§4.2), the healing budget (§5, now applied inside the Championship) and the balancing tools (§7). The duel itself is being reworked into a realtime card battler ([REALTIME_DUEL.md](REALTIME_DUEL.md)); this section is written to work with either duel.

**Design goals**
1. **Winning matters every day.** Wins pay Tips and XP; losses cost Tips. Tips buy the cards, books and tools you need for the Championship, so a sloppy week shows up as a weak deck on boss day.
2. **The deck must feel ready for the boss.** The boss is announced on Day 1. The six free days are about building *toward him*, and the payoff is the moment a build lands against him.
3. **Getting stronger must be visible.** Levels, bought cards and run modifiers make later duels feel easier and Serves bigger. If the player does not feel stronger by Day 7, the loop has failed.

### 5.1 Run structure & calendar
```
Title → [Continue | New Run]
New Run → Intro (story panels, skippable) → Day 1: tutorial duel vs Tony
  → Day 2 … Day 7: free days  — Hub ⇄ Shop / Bookshop / Practice Kitchen,
                                 Arena duel = the day ends
  → Day 8: CHAMPIONSHIP — forced; 5 rounds back to back, no shop in between
       Rounds 1–3: Championship qualifiers (scaled regulars)
       Round 4:    Élodie (Elite, semi-final)
       Round 5:    "Iron" Bruno (Boss, final)
  → Win: ending + run summary · Lose any round: run over → New Run from zero
```
- **One Arena duel = one day.** Shopping, the Bookshop and the Practice Kitchen do not use up the day. That caps grinding at 6 free duels per run.
- A **day card** ("Day 3", plus a short flavour line of our own) plays when a new day starts. On **Day 7** the hub warns: *"Tomorrow is the Championship. Last chance to shop."*
- The calendar length (`free_days`, default 6) is an `@export` on the run node, so the run can be shortened if playtests run long (§12).
- Losing a regular duel is **not** the end of the run (§5.3). Only a Championship loss ends it. There are no checkpoints: a new run starts with a new Apis, the deck of the kitchen you pick (§5.12) and 0 Tips.

### 5.2 Hub
Between duels there is no town to walk through (17 Dec, user's choice: the street and the painted rooms no longer matched the duel). Every screen is a set of panels over the **same drifting tablecloth as the duel** (§7), in its own color, and the hub is a menu: one big gold button for the next fight (with the face you will meet) and a tile each for Market, Bookshop, Practice and Almanac, plus the Championship in the Season. A tile's picture has the color of the cloth you land on; a NEW tag marks fresh Rival Notes or Almanac entries. `TownView` (`scenes/ui/town/town.tscn`) holds every screen; Back (round red button) goes one step back. Panels, title banners, paper, tags and buttons are 9-patches from `assets/ui/px/` (`Ui.px_box` / `Ui.px_button`). Level up and the champion end screen get the luxe FX (`LuxeFx`, FX_MASTERPLAN.md §5.5a) for as long as they are open, and the cards to pick from bob gently (`IdleBob`). In the Card picker the hovered card pops up with a gold light pillar behind it (`HoverPillar`). The **title** has the logo in gold on a plum ribbon; only the first button (Continue, else Gauntlet) is gold. Buttons and cards of every screen pop in one after another, Results count up the Tips and fill the XP bar, and every button in the game pops on hover and squashes on press (`ButtonJuice` in `main.tscn`). Screens: title (Continue / Gauntlet / New Season), day card, hub, duel board (3 posters), Championship lobby, results, level-up, card picker, Market, Bookshop, Practice Kitchen, Championship poster, Championship bracket, end screen.

| Place | What it does |
|---|---|
| **Daily Duel** (Arena) | Straight to today's three rivals (§5.3). On Day 8 the Championship lobby opens instead of the hub. |
| **Market** (Shop) | Cards and Kitchen Tools (§5.6). Stock refreshes each morning. |
| **Bookshop** | Recipe Books (§5.7) and **scouting** (§5.4). |
| **Practice Kitchen** | Spend Tips to remove a card (§5.8; upgrading a card and mastering a recipe are not built and not shown). |
| **Championship poster** | Season only. Shows Bruno's portrait, his Specialty, the day count ("Championship in 4 days") and his Weakness once scouted. |

The hub HUD shows Tips, Level + XP bar, Day, Reputation ("Known for: COMFORT", §4.11), the Championship count and the Deck size.

### 5.3 Arena: free-day duels
- Every free day the Arena offers **3 opponent cards**: **Easy** (rival level = base − 1, minimum 1), **Even** (= base) and **Hard** (= base + 1 or + 2). The **base** is the player level, but never below a day floor: `1 + (day − 2) / day_level_every` (default every 2 days), so a player who stops levelling still meets tougher cooks as the week goes on. Each card shows the 2D portrait, name, level, rank/style/cuisine, Specialty and the reward.
- **Grunts, Swords & Sandals style** (decided 3 Dec): after Tony's tutorial every non-boss rival is **rolled fresh** from a seed (`GruntGen`): a kind of dish (their Specialty), a Weakness, a **fighting style** that borrows a named rival's deck, AI and gimmick (`greedy` = Tony's, `trickster` = Rosa's, `showman` = Marco's), a first name from that cuisine's pool (10 per cuisine, 50 in all) and a look assembled from parts (`ChefLook.grunt`: body, skin, hair, hat, top, apron, tool, extras). Level adds a rank title (Dishwasher → Kitchen Legend), gear (Lv 2–7) and from Lv 4 a nickname from their tool ("Cleaver" Bao). Their card reward pool is the kitchen of their cuisine. A name fought on an earlier day does not come back in that run. The rolled identity is stored in the fight, so a save restores the same rivals. Tony (tutorial), Élodie and Bruno stay hand-made.
- Picking a rival goes **straight to 3 · 2 · 1** (16 Dec playtest: the town's VS panel, the recipe book and the VS intro in a row were too much waiting). The poster already shows Specialty and Weakness (`???` until discovered), the Menu Board shows the recipes, and the Almanac (Tab) keeps the full book. Only a **Head Chef** gets the 2 s VS intro (`Season.has_vs_intro`: Élodie and Bruno here, every Head Chef in the Gauntlet).
- Confidence is **full at the start of every free-day duel**. Daily duels are about Tips and XP, not attrition.

| Result | Easy | Even | Hard |
|---|---|---|---|
| **Win** — Tips | 40 | 70 | 140 |
| **Win** — XP | 20 | 35 | 55 |
| **Win** — card | — | pick 1 of 3 (or skip), one slot from the beaten rival's kitchen ("Learn their kitchen", LEVEL_DESIGN.md §4.2) | **two** such picks; the first holds an Uncommon or rarer card (`hard_reward_rarity`; Rare would only ever be Flambé until more Rare cards exist) |
| **Lose** | **−30% of your Tips** (rounded down), +5 XP, the day still ends | same | **−15% of your Tips**, +5 XP |

All numbers are `@export` on the SeasonDirector (`easy_cards` / `even_cards` / `hard_cards`, `loss_tips_fraction`, `hard_loss_tips_fraction`, …). The loss penalty is a percentage so it always hurts but never drives Tips below 0. **Why Hard pays this much** (run_sim, 12 Dec): cards are what win the Championship, so a tier that loses more often must give more cards when it wins. With one card and a 30 % penalty, always-Hard lost to always-Even (65 % vs 88 % champion); now the careful player's Even, Hard and "Hard after a win" all land at 69–75 %, and Easy is the safe but thin choice (50 %).

### 5.4 Championship (Day 8)
- Forced: on Day 8 the hub only lets you enter. Five rounds in a row with a short "ROUND N" card between them. No Shop, Bookshop or Practice Kitchen until it is over.
- **Confidence carries between rounds**, with a small recovery: **+40% of max Confidence** after each won round (`championship_heal`, raised from 30% on 13 Dec). A consistent deck matters more than one lucky hand. The healing budget of LEVEL_DESIGN.md §5 applies here: on top of the +40%, Confidence comes back only from heal recipes, **Second Wind** and the **Family Recipe** tool.
- Rounds 1–3 are rolled grunts, all three at the Championship's rival level (`qualifier_level_step` 0; they climbed +1 and +2 before 13 Dec), with their own, lighter tuning: `qualifier_hp` **4** and `qualifier_pressure` **0.9** instead of Even's 5 and 1.3. They are the warm-up that lets a shaky deck reach Élodie; the title is still decided by round 4 **Élodie** (Elite) and round 5 **Bruno** (Boss). Elites and the Boss use your Reputation as an extra Specialty (§4.11).
- Each won round gives Tips and XP as usual (they matter for the run summary and score) and a level-up still lets you pick a modifier mid-Championship.
- **Scouting:** the Bookshop sells **"Rival Notes"** for Bruno (and Élodie) from Day 3: 60 Tips reveals the Weakness on the poster and in the Almanac. Defeating a regular whose Specialty is Bruno's Weakness (e.g. an `ITALIAN` cook) also gives a rumour line in the hub ("They say Bruno never learned to cook pasta…"). The point is that the player *knows* the target and can build a counter on purpose.
- Lose any round → run summary (days, wins, level, Tips earned, best Serve, how far in the Championship) → title screen. The save is deleted.

### 5.5 Levels & stats
- **XP curve:** level 2 at 50 XP, then each level needs +25 more (50 / 75 / 100 / 125 …). With mostly Even wins that is a level roughly every 2 days, so a good run reaches **level 4–5** by the Championship.
- **Every level-up**, in this order:
  1. **+10 max Confidence** (automatic; Apis starts at 100).
  2. **Pick 1 of 3 run modifiers.** These come from the same pool as Chef's Flow (§4.7) but are **permanent for the run**: they are active from turn 1 of every duel. Flow modifiers still stack on top during a duel. The offer follows the Flow rules: no Free Move, nothing made for a tag your deck does not use.
- **Milestone stats** (automatic): level 3 → **+1 card drawn per turn** (5 → 6); level 5 → **+1 Heat per turn** (3 → 4). Stats go up, not the deck size; a stronger Apis does more with the same cards. *Realtime duel equivalents ([REALTIME_DUEL.md](REALTIME_DUEL.md)):* level 3 → start with +1 Hype, level 5 → Hype regenerates 10% faster.
- **Rival levels** scale grunts so the Arena keeps up with the player: per level above 1, **+12% Confidence** and **+1 card from the reward pool** in their deck (leaning on their Specialty). From rival level 3 they also start with 1 random Flow modifier. Tunable per profile.

### 5.6 Economy & Shop
- **Currency:** **Tips**. The run starts with **0 Tips**; beating Tony on Day 1 pays **100 Tips** as a starter purse.
- The Market shows **5 cards + 2 Kitchen Tools** each morning (`offers` stream). Prices scale with rarity, and higher rarities unlock by level:

| Rarity | Unlocks at | Price | What it should feel like |
|---|---|---|---|
| Common | Level 1 | 45–60 | Fills a tag hole, small value (Rice, Garlic) |
| Uncommon | Level 2 | 80–100 | A clear upgrade or a key ingredient for a book (Beef, Flambé) |
| Rare | Level 3 | 140–170 | Changes how a turn plays: engine, combo enabler, big swing |
| Signature | Level 4 | 220–260 | A build-defining card, one per run if you save for it |
| Kitchen Tool | Level 1 | 100–200 | A permanent rule change (§6.4) |

- **Rule for expensive cards:** a Rare or Signature card must change *how* you play, not just add numbers. It should be the card the player saved up for and is happy to see in hand.
- A full good week earns ±500 Tips all on Even, up to ±900 all on Hard (100 from Tony + 6 wins). That buys roughly one book, one tool and 2–3 cards, so the player has to choose a direction. A week with 2–3 losses earns about half, which is the intended pressure.
- `CardDef` gets a `rarity` field. Reward and shop offers use the `offers` RNG stream (reproducible from a single run seed).
- *With the realtime duel* (8-card deck), bought cards go into the **collection**, and the player picks the 8 they take into a duel at a deck screen in the hub. Buying still matters because it widens the choices against each rival.

### 5.7 Recipe Books
- Each book holds **4–6 themed recipes**. Buying a book means mastering all of its recipes.
- The player starts with the **Basics Cookbook**. Other books are bought in the Bookshop (**150–220 Tips**; one random book is on sale each day, −25%).

| Book | Build direction | Status |
|---|---|---|
| Basics Cookbook | All-rounder (starter) | ✅ |
| Grill Master's Notes | Big Pressure | ✅ |
| Comfort Food Diary | Sustain/Composure | ✅ |
| The Baker's Notebook | Breads, desserts and drinks; puts Milk, Flour, Sugar and Fruit on offer | ✅ |
| Speed Kitchen Manual | 2-ingredient recipes, Serve every turn | Stretch |

The four baking ingredients (`CardDef.needs_book`) only show up in rewards and the Market once the Baker's Notebook is owned, so they are never dead cards.

### 5.8 Practice Kitchen
A hub building, not a map node. Paid services, as many as you can afford, but each service **once per day**:
- **Upgrade** one card (+1 Quality or a better effect): 60 Tips.
- **Master a Recipe** (raises the recipe's base effect): 80 Tips.
- **Remove** one card from the deck: 50 Tips, +25 for each removal this run.

There is no Rest option: Confidence is already full for every free-day duel.

### 5.9 Save & Continue
- **One run save** in `user://run.save`. On the Web export `user://` lives in the browser's IndexedDB, so it survives closing the tab as long as it is the same browser and site. (To verify in the first Web test, §9.)
- **Saved:** day, Tips, level, XP, max Confidence, deck (with upgrades), Recipe Books, Kitchen Tools, run modifiers, tally per kind / Reputation, today's Arena and shop offers, used daily services, scouted info, RNG stream states, and the Championship round + current Confidence. Save version 2 (15 Dec, new menu): older run saves are dropped.
- **When:** every time the hub opens, and between Championship rounds. Never in the middle of a duel.
- **Anti save-scum:** when a duel starts, the save gets `duel_in_progress = true`. If the game is continued with that flag set, the duel counts as **lost** (Tips penalty on a free day, run over in the Championship).
- Title screen: **Continue** (only if a save exists) and **New Run** (asks for confirmation if it would overwrite a save). A finished or lost run deletes the save. The Almanac keeps its own save across runs (knowledge, not power).

### 5.10 Balance targets
Measured with `tests/run_sim.gd` (headless, ~1 s per run): bots play whole calendar runs with the game's rules and the tuning read from `main.tscn`: Arena pick → Market / Bookshop / Practice Kitchen → duel → card reward → level-up picks → Championship.
- A player who wins most free days (Even/Hard) should become **champion ±70%** of the time.
- A player who loses about half the free days should become champion only **±25%**.
- Win rates on free days: Easy ±90%, Even ±70%, Hard ±45%.
- The gap between those two players is the proof that the week matters. If both win the Championship at similar rates, rewards or the loss penalty are too weak.

**Current measurement (13 Dec, after the Arena pass and the qualifier pass, 100 runs per row).** *smart* = RivalAI plays Apis, shops for its books, removes Quick Chop; *mixed* = each duel smart or a random-card player at random; *simple* = random cards, random buys. Run it again with `rows=gdd`, `rows=arena` or `rows=weak`.

| Bot · Arena pick | Champion | Free-day wins | Free-day win rate | Élodie (reached · won) | Bruno (reached · won) | Turns per run |
|---|---|---|---|---|---|---|
| smart · always Hard | **81 %** | 3.6 / 6 | Hard 61 % | 99 · 86 % | 85 · 95 % | 70 |
| smart · always Even | 80 % | 5.3 / 6 | Even 89 % | 98 · 91 % | 89 · 90 % | 66 |
| smart · Hard after a win | 78 % | 4.3 / 6 | Even 83 % · Hard 68 % | 99 · 89 % | 88 · 89 % | 69 |
| smart · always Easy | 65 % | 6.0 / 6 | Easy 100 % | 100 · 81 % | 81 · 80 % | 60 |
| mixed · always Even | **19 %** | 3.5 / 6 | Even 59 % | 81 · 48 % | 39 · 49 % | 83 |
| mixed · always Easy | 14 % | 5.8 / 6 | Easy 96 % | 85 · 41 % | 35 · 40 % | 74 |
| simple · always Easy | 0 % | 5.1 / 6 | Easy 85 % | 26 · 4 % | 1 · 0 % | 94 |
| simple · random tier | **0 %** | 1.8 / 6 | Easy 79 % · Even 13 % · Hard 3 % | 21 · 0 % | — | 87 |

What it says:
- **The tiers are a real choice** (12 Dec Arena pass): Even, Hard and "Hard after a win" all land at 78–81 %; Hard pays more Tips (≈1 050 vs 900 a run) and more cards per win, Even loses less often. Easy is safe but leaves a thin deck (11.6 cards): 65 %.
- **The qualifiers are now a warm-up** (13 Dec): lighter than an Even Arena fight, all at one level, +40 % heal between rounds. A weak player now reaches Élodie 81–85 % of the time (was 36–38 %) and wins the title 14–19 % (was 6–11 %). The careful player went from ~72 % to ~80 %, above the ~70 % target: accepted, because a jam judge plays one run blind.
- **Élodie and Bruno decide the title.** The mixed bot wins each about half the time, so it tops out near 20 %; making them easier would push the careful player toward 90 %. Making them harder (`elite_hp` 10, `boss_hp` 5) cost the mixed player more than the smart one, so they stay as they are.
- **The week still matters, but less**: always-Hard with 0–2 free-day wins is now 54 % champion (was 36 %), 3–6 wins 91–92 %. Playing well all week no longer makes the Championship a formality, but a bad week is easier to recover from.
- **Random play still cannot win** (simple bot 0 %): it reaches Élodie a quarter of the time and cannot beat her. A human learns; the Coach tips (§7) are there to make that happen in the first duels.
- **Run length:** about 12 duels and 60–90 player turns. A first playtest has to put minutes on that.
- History: 11 Dec (first measurement) always-Even 88 %, always-Hard 65 %, Easy 57 %, mixed 27 %: Even was the one right answer. 12 Dec (Arena pass, qualifiers still Even fights) smart 69–75 %, mixed 6–11 %.

### 5.11 Gauntlet (second mode) ✅ built 15 Dec
*Plan, reasoning and tuning notes: [GAUNTLET.md](GAUNTLET.md). Picked over an Endless score attack after the HTML prototypes in `prototypes/`.* Code: `Gauntlet extends Season` (`scripts/core/gauntlet.gd`), the `GauntletDirector` node in `main.tscn` (tuning and records), the `%Ante` screen in `town.tscn`. Tests: `tests/gauntlet_check.gd`, `tests/gauntlet_drive.gd`; balance: `tests/gauntlet_sim.gd`. Dev-only debug tool (jump to a table, force a win, bot odds from the current run): `debug/gauntlet_debug.tscn`, not exported (GAUNTLET.md §6).

```
Title → GAUNTLET → Ante 1: Small (Tony) → Big → Head Chef Rosa
                   Ante 2: Small → Big → Head Chef Élodie
                   Ante 3: Small → Big → Head Chef "Iron" Bruno → CHAMPION
  win:  results → card pick (Big, Head Chef) → level-up (Head Chef) → the hub (shops) → Ante screen
  skip: Small or Big table, take its Tag → Ante screen        loss: Run over → title
```

- **Tables.** Small = a grunt at level 2a − 1, Big = level 2a (a = the Ante); Ante 1's Small table is Tony with the tutorial opening and cannot be skipped. Head Chefs are named rivals with their own HP and hit multipliers per Ante. The Ante screen shows all three tables, their rewards and Tags, and the Head Chef's Boss Rule from the start of the Ante.
- **Full Confidence at every table; one loss ends the run.** No mid-run save (a run is short); the Season save is never touched.
- **Rewards.** Tips 40 / 70 / 140. Big and Head Chef add a card pick (the Head Chef's holds an Uncommon or better). A Head Chef win is a level-up: +15 max Confidence and one run modifier (§5.5); no XP.
- **Skip Tags** (Small and Big): Windfall (+60 Tips), Thick Apron (+10 max Confidence), Big Tipper (double Tips on the next win), Clean Slate (next removal free), Secret Pantry (pick 1 of 3 cards, one Uncommon or better). A skipped table pays no Tips and opens no shop.
- **Boss Rules** (3 of 6 per run): Small Burner (Overcook cap −4), Short Staffed (draw 1 less), Hot Kitchen (held food +1 Overcook per turn), Strict Inspector (a burn costs double), Rowdy Kitchen (many more Knock / Splash / Heckle), Heavy Hands (Knock +1 card, Splash +2 Overcook). All are Duel options.
- **Shops** = the hub: Market (Uncommon from the start, Rare from level 2, fresh stock per table), Bookshop without Rival Notes, Practice Kitchen (one removal per table). **Next table** goes back to the Ante screen.
- **Records** (`user://gauntlet.save`): runs, champions, furthest table; shown under the title button.

**Balance (15 Dec, new menu, `gauntlet_sim`, 60 runs per row):** careful bot (smart, never skips) Champion **65 %**; skipping Ante 2+ Small tables 57 %; mixed bot 23 %; random-card bot 2 %, reaches Ante 2 about a third of the time. Head Chefs are where most careful runs end.

**Next:** Endless Ante after the Champion screen (Keep cooking: Ante 4+ for a record), GAUNTLET.md §7. Later, only if there is time: more starting kitchens (§5.12), unlocked by wins.

### 5.12 Starting kitchens ✅ built 16 Dec

Playtest (two players): every run opened with the same Bread, Toast and Omelette combos. The bots agreed: one fixed deck
made Toast, Omelette and Fresh Salad 97 % of the dishes in the first three duels. A new run (Season or Gauntlet) now starts by
**picking a kitchen** (`town.kitchens`, `StarterKitchenDef` in `data/kitchens/`): its 10 cards, its Recipe Books, its first hand.

| Kitchen | Deck (10) | Books | Cooks from the first duel |
|---|---|---|---|
| **The Diner** (Easy) | Bread ×2, Egg ×2, Butter, Tomato, Onion, Rice, Soy Sauce, Deep Breath | Basics | Toast, Omelette, Fresh Salad, Fried Rice, Sandwich |
| **The Grill** (Even) | Beef, Chicken, Chili, Garlic, Butter, Tomato, Onion, Tortilla, Bread, Deep Breath | Basics, Grill | Skewers, Tacos, Steak, Hot Wings, Toast, Fresh Salad |
| **The Bakery** (Hard, +40 max Confidence) | Bread ×2, Egg ×2, Milk ×2, Butter, Sugar, Flour, Fruit | Basics, Bakery | French Toast, Smoothie, Cookies, Pancakes, Cake, Toast |

- **Singles over pairs.** A deck of mostly different ingredients cooks 5–6 dishes; pairs cook 3–4 and one of them takes over.
- The basics your kitchen lacks (Egg, Bread, …) are offered in the Market and card rewards (`Rewards.general_pool`).
- Gauntlet Champion rate, 80 runs (*hint* = follows the number hints, *smart* = RivalAI): Diner 65 % / 56 %, Grill 78 % / 48 %,
  Bakery 49 % / 26 %. Season, smart bot, Even duels, 40 runs: 48 % / 55 % / 20 %. Most cooked dish in the first duel: Toast 47 %,
  Skewers 30 %, French Toast 43 %. Bots measure variety and difficulty, not fun.
- **Tried and dropped:** +Mult the first time a dish is served in a duel (no change in what gets cooked: a duel is 2–4 Serves and the
  hand decides), a recipe with its cards before every fight (the deck bloats to 35 cards, 2 of 40 runs won), a card pick on the
  Small table (little variety, fewer wins), stronger Sweets recipes (Élodie cooks them too).

## 6. Jam-version content

### 6.1 Starting decks (10 cards each) ✅
One per starting kitchen, listed in §5.12: 9 or 10 ingredients and at most one Technique, because you attack by **cooking**.
The old single starter deck (`data/decks/starter.tres`: Egg, Bread, Tomato, Butter ×2 each, Quick Chop, Deep Breath) is only used
by the single-duel and Course Path modes and the rule tests.

### 6.2 Reward pool (target ±33 cards total; **29 exist, 7 missing**)
| Card | Type | Cost | Effect | Status |
|---|---|---|---|---|
| Chicken | `PROTEIN` | 1 | Q2 | ✅ |
| Beef | `PROTEIN` | 1 | Q2, steak key ingredient | ✅ |
| Fish | `PROTEIN` | 1 | Q2, +3 Composure | ✅ |
| Rice | `CARB` | 0 | Q1, draw 1 | ✅ |
| Pasta | `CARB` | 1 | Q2 | ✅ |
| Onion | `VEGGIE` | 0 | Q1, opponent Flustered 1 | ✅ |
| Mushroom | `VEGGIE` | 1 | Q2 | ✅ |
| Chili | `SPICE` | 0 | Q1, opponent Spicy 2 | ✅ |
| Garlic | `SPICE` | 0 | Q1, +2 Composure | ✅ |
| Cheese | `DAIRY` | 1 | Q2 | ✅ |
| Cream | `DAIRY` | 1 | Q1, +1 Quality to other ingredients on the Station | ⏳ |
| Stock | `SAUCE` | 0 | Q1 | ✅ |
| Tomato Sauce | `SAUCE` | 1 | Q2 | ✅ |
| Olive Oil | `FAT` | 0 | Q1, +1 Heat next turn | ⏳ |
| Sauté | Technique | 1 | +1 Quality to all ingredients on the Station | ⏳ |
| Flambé | Technique | 2 | 12 Pressure, Hype +10 | ✅ |
| Mise en Place | Technique | 0 | Draw 2 | ✅ |
| Taste Test | Technique | 1 | Look at the top 3 cards, take 1 Ingredient | ⏳ |
| Stare Down | Technique | 1 | Opponent Rattled 2 | ✅ |
| Plating Art | Technique | 1 | Next Serve has Hype ×2 | ⏳ |
| Second Helping | Technique | 2 | Return 1 ingredient from the last Serve to hand | ⏳ |
| Clean Station | Technique | 0 | Discard 1 ingredient from the Station, draw 1 | ⏳ |
| Crowd Pleaser | Technique | 1 | Hype +20 | ✅ |
| Soy Sauce | `SAUCE` | 0 | Q1, Fried Rice key ingredient (§4.11) | ✅ |
| Noodles | `CARB` | 1 | Q2, Ramen key ingredient (§4.11) | ✅ |
| Tortilla | `CARB` | 0 | Q1, Tacos key ingredient | ✅ |
| Milk | `DAIRY` | 0 | Q1, baking (needs the Baker's Notebook) | ✅ |
| Flour | `CARB` | 0 | Q1, baking | ✅ |
| Sugar | `SWEET` | 0 | Q1, baking | ✅ |
| Fruit | `SWEET` | 1 | Q2, baking | ✅ |

(Egg, Bread, Tomato, Butter, Quick Chop and Deep Breath from the starter deck are also ✅.)

### 6.3 Recipes ✅ (20, all in `godot/data/recipes`)
Everyday dishes people know all over the world, in the order you would really make them.

| Recipe | Book | Kind (§4.11) | Steps (tag = any card of it, *italic* = that ingredient) | Base effect |
|---|---|---|---|---|
| **Omelette** | Basics | `BREAKFAST` | *Butter* → *Egg* → `VEGGIE` | 10 Pressure, 5 Composure |
| **Toast** | Basics | `BREAKFAST` | *Bread* → *Butter* | 6 Pressure, draw 1 |
| **Fresh Salad** | Basics | `HOME` | `VEGGIE` → `VEGGIE` | 8 Composure, remove 1 debuff |
| **Sandwich** | Basics | `HANDHELD` | *Bread* → `PROTEIN` → `VEGGIE` → *Bread* | 12 Pressure, 6 Composure |
| **Fried Rice** | Basics | `COMFORT` | *Egg* → *Rice* → *Soy Sauce* | 8 Pressure, draw 1 |
| **Steak** | Grill Master | `GRILL` | *Butter* → *Beef* → `SPICE` | 20 Pressure |
| **Skewers** | Grill Master | `GRILL` | `PROTEIN` → `SPICE` | 8 Pressure, Focus 1 |
| **Hot Wings** | Grill Master | `GRILL` | *Chicken* → `SPICE` → `SPICE` | 6 Pressure, Spicy 6 |
| **Burger** | Grill Master | `HANDHELD` | *Bread* → *Beef* → *Cheese* → `VEGGIE` → *Bread* | 22 Pressure, 6 Composure |
| **Tacos** | Grill Master | `HANDHELD` | *Tortilla* → `PROTEIN` → `VEGGIE` → `SPICE` | 10 Pressure, Spicy 2 |
| **Warm Soup** | Comfort Food | `COMFORT` | `VEGGIE` → `PROTEIN` → `SAUCE` | Restore 5 Confidence, 8 Composure |
| **Mac & Cheese** | Comfort Food | `COMFORT` | *Pasta* → *Butter* → *Cheese* | 8 Pressure, 8 Composure |
| **Spaghetti** | Comfort Food | `COMFORT` | *Pasta* → *Tomato Sauce* → *Cheese* | 12 Pressure, 5 Composure |
| **Ramen** | Comfort Food | `COMFORT` | *Noodles* → `SAUCE` → *Egg* | Restore 4 Confidence, 6 Pressure, 6 Composure |
| **Pancakes** | Baker's Notebook | `BREAKFAST` | *Flour* → *Milk* → *Egg* | 10 Pressure, restore 3 |
| **French Toast** | Baker's Notebook | `BREAKFAST` | *Egg* → *Milk* → *Bread* | 10 Pressure, 6 Composure |
| **Pizza** | Baker's Notebook | `HANDHELD` | *Flour* → *Tomato Sauce* → *Cheese* | 14 Pressure, 4 Composure |
| **Cookies** | Baker's Notebook | `SWEETS` | *Butter* → *Sugar* → *Flour* | 8 Pressure, draw 1 |
| **Cake** | Baker's Notebook | `SWEETS` | *Butter* → *Sugar* → *Egg* → *Flour* | 16 Pressure, restore 4 |
| **Smoothie** | Baker's Notebook | `SWEETS` | *Fruit* → *Milk* | 5 Pressure, restore 4 |

*For Apis the Pressure number is the dish base in Base × Mult (§4.5); for rivals it is still base + Station Quality, × the Perfect multiplier (×1.5).*

### 6.4 Kitchen Tools (±8) ⏳
Bought in the Market (§5.6) and kept for the run (unlike the Flow modifiers, which are per duel). They need to be matched to the Station Stack.
Built so far: `ToolDef` (`data/tools/*.tres`), `RunState.tools` → `Duel.tools` (Apis only), the Elite pick (1 of 2 or Skip, `RunDirector.elite_tools`; under §5 this pick moves to the Market).
- **Family Recipe** ✅: recipes that restore Confidence restore 3 more (LEVEL_DESIGN.md §5).
- **Grandma's Pan**: the first recipe Served each duel gets +5 Pressure.
- **Sharp Santoku**: Techniques that deal Pressure get +2.
- **Bigger Plate**: a Station holds 7 cards (up from 6).
- **Lucky Apron**: start each duel with 25 Hype.
- **Spice Rack**: each `SPICE` played gives +1 Composure.
- **Butter Dish**: `FAT` ingredients get +1 Quality.
- **Cast-Iron Lid**: a Station held into the next turn gives +3 Composure.
- **Food Critic's Pen**: Signature Dish +50%.

### 6.5 Opponents (Market Street)
Confidence scales to a player at 100 (phase G, 23 Nov). ✅ values were tuned with `tests/balance.gd`.

| Opponent | Type | Confidence | AI profile | Specialty | Weakness | Gimmick | Status |
|---|---|---|---|---|---|---|---|
| **Tony**, street noodle cook | Tutorial (Day 1) + regular | **54**, Pressure ×0.55 (run tuning, LEVEL_DESIGN §7.2, §7.6) | `greedy`, Heat 2, hand 4 | `COMFORT` | `BREAKFAST` | Serves as soon as a recipe is available. Tutorial opponent. | ✅ data + 3D model + animations |
| **Rosa**, taco truck queen | Regular | **48**, Pressure ×0.6 | `trickster`, Heat 3, hand 4 | `HANDHELD` | `COMFORT` | Onion/Stare Down deck, often applies Flustered/Rattled. | ✅ data, ⏳ 3D model |
| **Marco**, pizza showman | Regular | **50**, Pressure ×0.6 | `showman` | `HANDHELD` | `GRILL` | **Showtime:** a Station held ≥ 2 turns glows and gets +6 Pressure on Serve; the Confident mood shows a turn earlier. Teaches reading telegraphs. | ✅ data + gimmick, ⏳ 3D model |
| **Élodie**, rival pâtissière | Elite (Championship round 4) | **56**, Pressure ×0.85, Composure ×0.35 (LEVEL_DESIGN §7.3) | `patient` | `SWEETS` + your Reputation | `HANDHELD` (*studied* after 2 hits) | If your Counter holds ≥ 7 cards at the start of her turn, you are Rattled 1 (reads the card *count*, which is public). | ✅ data + gimmick, ⏳ 3D model |
| **"Iron" Bruno**, butcher-turned-grill master | Boss (Championship final) | **135**, 2 phases, Pressure ×1.0 (§7.6) | `boss` | `GRILL` + your Reputation | `SWEETS` → `COMFORT` in phase 2 | Phase 1: Burnt every 2 turns (countdown icon). Phase 2 (≤50%): Heat +1 and Focus +1 each turn. | ✅ data + gimmick, ⏳ 3D model |

Regulars appear in the Arena at any rival level (§5.5) and fill Championship rounds 1–3. Specialty/Weakness rules are in §4.11. Full rival ladder (Heat, hand, books, Flow thresholds, kitchen pools, Tips): [LEVEL_DESIGN.md §3](LEVEL_DESIGN.md). Rival decks should lean on their Specialty so their dishes match who they are.

Balancing results (300 duels, starter deck): Tony loses ±80% of the time to a simple player (98% to the smart bot), Rosa 38% / 87%, duels last ±4.7–7.5 turns, the rival takes ±4.2–4.8 actions per turn. Details: [GRAND_DESIGN.md §8.2](GRAND_DESIGN.md). Marco, Élodie and Bruno need re-tuning for the 100-Confidence scale.

### 6.6 Events (3) ⏳ *stretch*
Optional: some mornings the hub opens with an event instead of the day card. Short text choices with a portrait. Examples: a mysterious ingredient merchant, a food critic asking for a taste, helping an overwhelmed vendor.

## 7. Visuals & presentation
The full visual direction, 24-color palette, pixel pipeline, HUD, emotes, announcer and asset list are in [ART_DIRECTION.md](ART_DIRECTION.md). In short:

- **Warm pixel diorama:** the low-poly 3D world is rendered at 640×360 (SubViewport, nearest) then scaled ×3. The pixel filter is **always on** (no player toggle). "Market Street" palette: wood, cream, red/orange accents.
- **One pixel font everywhere:** the approved 5 px caps font from `art/canvas/` is the game's only font (`assets/fonts/pixel5.fnt`), drawn at whole-number scales; text over art gets a hard pixel drop shadow instead of an outline.
- **Fixed, high-angle diorama camera.** Two cooking tables facing each other, the rival on the right, the audience as silhouette blocks.
- **The table is the stage.** The HUD feels physical (wooden boards, paper, ribbons), with diamond badges for portraits and a segmented gauge for Hype.
- **Faces that talk.** The rival reacts through emotes (Smug, Shocked, Angry, Sad, Confident, Wary).
- **Every moment has a stamp.** Announcer: 3·2·1 → ROUND N → FIGHT! → FINISHED → **YOU WINS!** / **LOSER**.

**UX principles:** every choice is a card (encounter, reward, tool, recipe book); state reads at a glance (done = checkmark, current = bright with a frame, locked = dark + padlock); reveals are moments (overlay, animation, sound); keyword tooltips everywhere.

| Screen | Status |
|---|---|
| Duel (HUD v2, Card v2, Recipe Book v2, Station Stack, Almanac) | ✅ |
| Title (Continue / Gauntlet / New Season) | ✅ |
| Intro panels + day card | ⏳ text banner over story panels; black card "Day N" + flavour line |
| Hub | ✅ a menu: next fight, Market, Bookshop, Practice, Almanac, Championship; Tips / Level / Day HUD |
| Menu (Esc or the ≡ button) | ✅ Music and Sound volume, Main menu (`scenes/ui/pause_menu.tscn`) |
| Arena board | ⏳ 3 opponent cards (Easy / Even / Hard) with level, Specialty, reward |
| VS intro | ✅ Head Chefs only, 2 s: both chefs split diagonally, names + level (`%VsIntro`) |
| Results | ⏳ "Apis beats Tony", Tips, XP bar, LEVEL UP → modifier pick |
| Market / Bookshop / Practice Kitchen | ⏳ cards on a counter with price tags; locked rarities show a padlock + level |
| Card reward / Recipe Book reveal | ⏳ dark overlay, card reveal, "Click anywhere to continue" |
| Pick a card / Kitchen Tool | ⏳ 3 choices, thick frames, keyword tooltips |
| Tutorial | ✅ **Coach** tips (`scenes/ui/coach.tscn`, node `Coach` in main.tscn, texts in `coach.gd`): each shows once, the first time its feature matters, and is remembered across runs in `user://coach.save`. **Duel** (taught vs Tony on Day 1, the duel stays playable, a gold ring marks the HUD piece): the Menu Board → drag onto the Counter → the score (Base × Mult) → Serve → End Turn, then Overcook, the rival intent, Techniques, On Fire and the Signature Dish when they first come up. **Between duels** (modal, dims the screen): the hub, the duel board (what Easy / Even / Hard pay), Market, Bookshop, Practice Kitchen, level-up, card reward, the first free-day loss, Championship day. While a tip is up the screen darkens around it (a soft hole over the ringed piece, `%CoachFocus`, `focus_dim.gdshader`) and the music is muffled (low-pass + -7 dB on the Music bus, `Audio.set_music_focus`); the mood holds 1.5 s after Got it so the next tip keeps it, and Skip tips drops it at once (19 Dec playtest; `Focus` exports on Coach). Every tip has Got it and Skip tips; the title screen's **Tips: On/Off** button turns them off, or back on from the start |
| Deck & recipe viewer | ⏳ read-only (the Almanac already covers part of it) |

**Small motions (17 Dec, JUICE_PLAN §5):** a bought or picked card flies to the Deck counter, a removed one drops away; Tips count up or down; a bought tool or book gets a SOLD stamp and slides off; a price you cannot pay shakes its button. On the Ante screen and the bracket a beaten table is stamped WON, then a gold arrow hops to the next one (`StepMarker`, `Stamp` in `scripts/ui/fx/`). Hype fills smoothly. The picked Chef's Flow card flies to its chip beside Apis while the others fall. None of it blocks input or changes the rules.

**One backdrop (17 Dec, user's choice from three previews, then for every screen):** behind all panels there is only a checkered tablecloth with faint kitchen icons, drifting slowly up and to the right (`tile_backdrop.gdshader`; speed and cell size are shader parameters). Each screen has its own `base` color, the light squares and icons are shades of it: teal in the duel, brick on the title and the hub, wine for fights between duels (board, Ante, bracket, poster), orange Market, blue Bookshop, purple Practice and kitchen pick, gold for a win, grey for a loss (`TownView.cloth` in the Inspector). In the duel the draw and discard piles sit on their own panel so the teal card back stays readable.

**Changing screens (17 Dec):** going somewhere and opening something move differently.
- **Another screen** (menu, shop, hub, duel): `ScreenWipe` (node `Wipe` in `main.tscn`). The next screen's tablecloth is laid over the old one square by square, corner to corner, the screens swap under it, and the squares shrink away: 0.2 s + 0.28 s. It is the same shader as the backdrop and follows the same drift, so the squares become the new backdrop. Back runs it the other way. Clicks wait only until the swap. The first frame of the game opens the same way.
- **A window over the screen** (Almanac, menu, result box, tips): `Pop` grows it from 85 % with a small bounce while the screen dims, 0.2 s, and shrinks it away in 0.12 s.

**Menu (17 Dec):** the ≡ button (bottom left; top right in a duel) or Esc opens Music and Sound volume in steps of 10 % (saved in `user://settings.cfg`) and **Main menu**. Main menu says what leaving costs (a Season is saved, a duel in progress counts as a loss, a Gauntlet is lost) and asks once more. The game does not stop underneath: on your turn nothing moves anyway, and the rival's turn plays on.

### 7.1 Assets (fal track)
- **3D:** the Market Street stage, the MC, 5 chefs, and ±13 dish models that appear on Serve. Characters: GLBs with a Mixamo rig. ✅ **Apis** and **Tony** (idle, chop, busy, victory, lose animations). ⏳ Rosa, Marco, Élodie, Bruno, the stage, the dishes. Made through image-to-3D on **fal** from concept art, then cleaned up, or modeled as simple low-poly if the result falls short.
- **2D:** card illustrations, modifier icons and dialogue portraits from **fal** / Nano Banana, with a fixed style reference for consistency. **Being replaced** by lineless pixel art drawn in code on canvas pages (`art/canvas/`). Every scene is approved there (all approved 9 Dec 2026); all of them are in the game (9 Dec 2026): the pixel font and the street, the town screens, the duel HUD, every duel moment from `duel_start.html` / `duel_moments.html` (VS, countdown, FIGHT!, YOUR TURN, Recipe Book, Serve, cut-in, Chef's Flow pick, YOU WINS! / LOSER), the Almanac (`almanac.html`), the chibi portraits (`ChibiArt`) and the Burst card art. Big pixel words are `PixelText` nodes; the Almanac draws its shapes with `PxDraw`. The prompt sheets are already in the repo. White SVG icons for tags and statuses ✅.
- **Minimum animations per chef:** idle, chop, busy, victory, lose. If rigging is too expensive, use procedural animation.
- **Required moments:** Signature Dish cut-in (3D close-up render + 2D speed-line overlay), the opponent's reaction when Confidence hits zero, the VS screen (a special version before Bruno).

## 8. Audio (ElevenLabs track)
- ✅ `Audio` autoload: looping music and basic SFX are already wired in.
- ✅ **Music:** `Main_Menu_03` on the title and every screen between duels, `Battle_02_Theme` in normal duels, a short jingle on win / lose. Boss and grand final duels have no theme yet.
- ✅ **Sound design: pitch randomization + layering.** A frequent sound is never one file played the same way twice. It is an `SfxEvent` (`data/sfx/*.tres`) of layers (transient, body, tail), each with a pool of takes; every play rolls a shared random pitch plus a per-layer one, a small level jitter, and never repeats the last take.
  - **Card drop:** paper slap + wooden tock + low body, on every card (rival 5 dB quieter).
  - **Combo Stack ladder:** each ingredient on the Counter rings a glockenspiel + marimba note one step up the **major scale** (1st card do, 2nd re, 3rd mi … 8th do an octave up). The note is never randomized; the stack's size picks the step, so it starts over after a Serve, Clear or Burn.
  - **Chop:** one knife chop, half the time a quick second one a beat later. Techniques sizzle.
  - **Hit:** crack + punch body + low kick, a sub boom from a quarter of max Confidence up; bigger hits are louder and lower, and the music ducks for 0.3 s so the hit punches through.
- ⏳ **Short voice lines** for each chef (taunt, hit by a big Serve, giving up), the MC (Signature Dish shout), and the cooking-show announcer ("SERVE!", "INCREDIBLE!").
- **SFX still to make:** plates, crowd cheers, cut-in whoosh. Music: a boss theme.
- All audio is generated during development and stored as files in the build. **No API keys in the game.**

## 9. Technical architecture (Godot 4.7)

```
godot/
  project.godot, export_presets.cfg (Web preset → build/web/index.html)
  data/        Resource .tres, 1 file per item: cards, recipes, enemies, books, decks, modifiers
  scripts/
    data/      Resource classes: CardDef, RecipeDef, EffectDef, EnemyDef, AiProfile, BookDef, DeckDef, ModifierDef, StatusDefs
    core/      pure logic, no nodes: Duel, Kitchen, RecipeMatch, RivalAI, SeededRng, Almanac, CardInstance
    stage/     chef, stage (3D stage)
    ui/        duel_ui, card_view, hud, turn_director, announcer, emote_bubble, almanac_view, keywords
    audio/     Audio autoload
  scenes/      main.tscn (system nodes), stage/, ui/duel_ui.tscn (HUD, unique-name nodes)
  tests/       sim.gd, balance.gd, audio_check.gd, glb_check.gd, ui_drive.gd, chef_drive.gd, hit_probe.gd
```

- **Data-driven:** adding content = adding a `.tres` file, not writing new logic.
- **Logic separated from visuals:** `scripts/core/` uses no nodes. Visuals listen to `Duel` signals (`card_played(side, …)`, `dish_served(side, …)`, `flow_offer`, etc.), so duels can be simulated headless (`tests/sim.gd`, `tests/balance.gd`).
- **Systems are nodes in scenes,** not spawned from code. Tunable values use `@export` so they show in the Inspector.
- **One run save** in `user://run.save` (⏳, §5.9). The Almanac already has its own save.
- **Run layer (⏳):** `RunState` (pure logic in `scripts/core/`: calendar, Tips, XP/level, deck, offers, save/load) plus a `Run` system node in `main.tscn` with the `@export` tunables (`free_days`, rewards, loss penalty, XP curve, `championship_heal`, prices). Hub, Arena, VS and results screens are scenes under `scenes/ui/`.

**Jam requirements checklist** (hands-on procedure: [RELEASE.md](RELEASE.md))
- [ ] Static Web build, `index.html` at the root (tested in Chromium 16 Dec, RELEASE.md §5)
- [ ] First frame < 10 seconds, initial download < 50 MB, 45+ fps at 1080p
- [ ] Responsive at 1920×1080, 1366×768, 2560×1440, 3440×1440, 1024×640 (`tests/hit_probe.gd` already exists)
- [ ] No login, ads, tracking or API keys in the build
- [x] `og.ready()` signal via the OpenGame SDK (`OpenGameHost`, RELEASE.md §2)
- [x] 8 OpenGame achievements (19 Dec): First Plate (win a duel), Signature Dish, Chef's Kiss (2 dishes in one Serve),
  Combo Stack (300 damage in one Serve), In the Flow (a Chef's Flow modifier), Collector (10 recipes in the Almanac),
  The Grand Plate (win the Championship), Gauntlet Champion (clear the Gauntlet). Declared in
  `tools/opengame_sdk/opengame.json`, unlocked by `OpenGameHost` (RELEASE.md §2)
- [ ] Credits and a check of the fal & ElevenLabs terms
- [ ] Fully playable with a mouse
- [x] Git from day one (proof of development history)

## 10. Schedule

| Week | Dates | Focus | Milestone | Status |
|---|---|---|---|---|
| 1 | 22–28 Nov | Core combat, Station Stack, rival AI, RNG, Flow, Almanac, basic audio, HUD, 2 chefs | **A full duel is playable** | ✅ reached early (23 Nov) |
| 2 | 29 Nov–5 Dec | RunState + calendar, Hub, Arena (Easy/Even/Hard), VS + results screens, levels, Shop + Bookshop + Practice Kitchen, Kitchen Tools, Championship, save/Continue, Marco/Élodie/Bruno, the remaining cards, cuisines + rival weaknesses + Reputation (§4.11) | **One full graybox run** | ⏳ |
| 3 | 6–12 Dec | Assets (stage, chefs, dishes, cards), final UI, cut-in, VS screen, ElevenLabs voices, run balancing | **Market Street vertical slice** | ⏳ |
| 4 | 13–18 Dec | Tutorial, juice, test 5 window sizes, Web export, **first upload 14 Dec**, fixes from review. Final no later than 17 Dec | **Submit** | ⏳ |

**If the schedule slips, cut in this order:** events → Reputation (keep weaknesses) → Marco → Kitchen Tools 8 → 5 → rigged animation (replace with procedural) → Bruno phase 2.

## 11. Changes from earlier versions

| Feature | Decision | Reason |
|---|---|---|
| Vite + TypeScript + Three.js | **Replaced: Godot 4.7** (22 Nov) | The 3D pixel pipeline, animation and audio are easier. The old version stays in `src/` as reference |
| 5-slot Plate | **Replaced: Station Stack** | Ordered recipes, two dishes can be prepared at once, reads like solitaire |
| 3 Stations | **Replaced: 2 Stations** (23 Nov) | More room on screen and duels are easier to read |
| 2 Stations + Order Ticket (Apis) | **Replaced: Combo Stack** (7 Dec): one Counter, Base × Mult, Overcook, rival disruption intents | Greed and long combos (the Balatro feeling) instead of one small dish at a time. Backup: git tag `v0.9-two-stations` |
| Opponent Intent | **Replaced: rival drafting** | The opponent plays by the same rules, which is fairer and livelier |
| Course Path (StS-style encounter cards) | **Replaced: hub + calendar + Arena + Championship** (3 Dec) | Inspired by classic hub-and-arena RPGs: winning every day matters, shopping is a real choice, and the boss is a known target to build toward |
| Rest site | **Changed:** Practice Kitchen is a paid hub service, no Rest | Confidence is full for every free-day duel |
| "No recipe hints" | **Changed:** the Menu Board shows the recipes; number hints only in the first duel. Before: the Order Ticket may give hints | New players need to know the right order |
| 3 districts (Gourmet Avenue, Grand Arena) | **Stretch:** Gourmet Avenue + Madame Céleste if run 1 is finished in week 3 | 4-week scope |
| Meta-progression (Chef Rank, Kitchen Prep, Challenges) | ✂️ **Cut** | Judges play 1–2 runs. Exception: Almanac discovery (knowledge, not power). A run can be saved and continued (§5.9), but a lost run starts from zero |
| Secret Seasoning (consumable) | ✂️ **Cut** | An extra system with little value for a jam |
| Resolution/fullscreen settings | **Replaced:** volume only (the menu, §7) | The game runs in a browser |
| Windows build / itch.io | **Replaced:** web-only OpenGame | Jam rules |
| "No voice acting" | **Changed:** short voice lines via ElevenLabs | Sponsor track |

## 12. Open questions
- [x] ~~Title~~ → **Finale** (working title).
- [x] ~~MC name~~ → **Apis Tetrarch** (Apis), placeholder.
- [x] ~~Pixel filter~~ → **used**, on by default.
- [x] ~~Number of Stations~~ → **2**.
- [x] ~~Do builds need a counter?~~ → **Cuisines, rival weaknesses & Reputation** (§4.11, 24 Nov).
- [ ] **Judges as a per-duel modifier** (e.g. a judge who likes spice: `SPICE` recipes +30%)? Stretch candidate. If added, build it on the §4.11 kinds (e.g. "today's crowd craves `SWEETS`").
- [ ] **Weakness/Specialty values (±6 flat)**: check in `tests/balance.gd` that every rival stays beatable without its weakness and that a weakness hit feels big but doesn't end the duel.
- [ ] **Is telegraphing enough without Intent?** Mood + the card count on the rival's stations must be enough for defensive decisions. Check in the first playtest; if not, add a "ready glow" on rival stations that can be Served.
- [ ] **Élodie's and Bruno's Confidence scale** for a 100-Confidence player: tune with `tests/balance.gd` when they are built.
- [ ] **Run length:** 1 tutorial + 6 free days + 5 Championship rounds ≈ 12 duels, maybe 40–50 minutes. Too long for judges? Measure in the first full playtest; `free_days` can drop to 4.
- [ ] **Permanent run modifiers** (one per level-up) on top of Flow modifiers: check they don't snowball. Option: a separate, milder pool for level-ups.
- [ ] **Weak players**: after the 13 Dec qualifier pass (§5.4, §5.10) the mixed bot wins the title 14–19 % (target ~25 %) and the careful player ~80 % (target ~70 %). The bots cannot tell how a learning human does: the first playtest decides whether Élodie needs to come down, and whether the Coach tips (§7) carry a new player past round 4.
- [ ] **Card rarities:** assign `rarity` to every card in §6.2 and make sure Rare/Signature cards change how a turn plays.
