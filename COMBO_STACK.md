# FINALE — Combo Stack (Grand Design v3)

> Status: **implemented and tuned, 7 Dec 2026** (Combo Stack + layout D are in the game). [GDD.md §4](GDD.md) is the rules summary; this doc keeps the design reasoning, sim results and open questions.
> Replaced the 2-station model of the old GDD §4.2–§4.4 and the station parts of [UI_REDESIGN.md](UI_REDESIGN.md) §4–§4.6. Turn order, Heat, hand, Confidence, Composure, Hype and Chef's Flow stay as in the GDD unless this doc says otherwise.
> Numbers marked *(guess)* were first guesses; the shipped numbers live in the `.tres` data and `Main` Inspector, measured by `tests/combo_balance.gd`.

---

## 0. The pitch

**One long Counter. Stack as far as you dare. Serve for Base × Mult.**

The feeling we want is greed: the satisfying, slightly reckless pleasure of a combo that keeps growing (the Balatro feeling), but with cooking. The player keeps adding ingredients to a single Counter across turns. Recipes found inside the stack become **dishes**. Dishes that touch, share a card, or come from the same cuisine multiply each other. One big Serve can end a duel. Holding too long burns the food, and the rival tries to knock the stack over.

User decisions (6 Dec):
1. Scoring uses a **multiplier** (Base × Mult).
2. The stack **persists across turns**.
3. Greed has a price from **both** an Overcook meter and rival disruption.
4. The rival plays **short** dishes; only the player builds long combos.
5. Layout stays **top-down**. No timer. Turn order stays as today.

---

## 1. Rules

### 1.1 The Counter
- Each side has **one Counter** (replaces the 2 Stations). No hard card limit; the practical limit is Overcook (§1.4).
- Ingredients are added to the **right end** only. Order matters, as today.
- The stack stays on the Counter when the turn ends.
- **Serve** (1 Heat, once per turn) scores the whole Counter, deals the damage, and clears it.
- **Clear** (free, once per turn) discards the whole Counter. The move-top-card action is gone (only one Counter).

### 1.2 Dishes inside the stack
- After every card placed, the Counter is scanned for **dishes**: every **contiguous run of cards that matches a known recipe in its exact order** (today's Perfect Order rule, `RecipeMatch.in_order`, applied to a window instead of the whole station).
- Dishes may **overlap by one card**: the last card of one dish can be the first card of the next. This shared card is a **Link**.
- Cards that are in no dish are **filler**: they still add their Quality to Base.
- The old Cooked (wrong order), Garnish and Improvised results, and the Pure-cards combo break, are **removed**. A wrong-order card is just filler.

### 1.3 Scoring (on Serve)
```
Base = Σ Quality of every card on the Counter
     + Σ base value of every dish (today's recipe Pressure number)
Mult = 1
     + Σ dish Mult (new per-recipe field)
     + 1 per Link
     × 1.5 per Chain pair (two adjacent dishes of the same kind, GDD §4.11)
     × modifier and Signature multipliers
Damage = round(Base × Mult)   → goes through Composure, then Confidence, as today
```
- Recipe side effects (Composure, Spicy, draw, heal) fire **once per dish**, in stack order, before the damage.
- **Dish Mult** *(guess)*: 2-card recipes +1, 3-card +2, 4-card +3, 5-card +4.
- **HOME** is neutral: it never breaks a chain and never forms one by itself. A *Fusion* modifier can widen the chain rule (§2).

**Worked example** (all ingredients exist today):

| Stack | Bread · Beef · Tomato · Bread · Butter · Egg · Onion |
|---|---|
| Dishes | **Sandwich** (cards 1–4) · **Toast** (4–5, Bread → Butter) · **Omelette** (5–7, Butter → Egg → VEGGIE) |
| Links | Bread (card 4), Butter (card 5) = 2 Links |
| Base | Quality 8 + dish bases 12 + 6 + 10 = **36** |
| Mult | 1 + (3 + 1 + 2) + 2 Links = 9. Chain: Toast and Omelette are both Breakfast, × 1.5 → **×13.5** |
| Damage | 36 × 13.5 = **486** |

The same Sandwich served alone: Base 5 + 12 = 17, Mult 1 + 3 = 4, damage **68**. Seven cards hit about **7× harder** than four. That superlinear curve is the whole point: every extra card is tempting.

### 1.4 Overcook (greed meter, player only)
- The Counter has an **Overcook** meter, cap **12** *(guess)*.
- +1 per card placed. +2 at the start of each of your turns while the Counter is not empty (food sitting on the heat).
- At or over the cap the Counter is **On Fire**. You may keep stacking this turn, but if it is still On Fire when you End Turn, it **burns**: the Counter is cleared, no damage, and you lose 5 Confidence *(guess)*.
- Serve and Clear reset Overcook to 0.
- In the worked example: 7 cards over 3 turns = 7 + 2 + 2 = 11. One card short of the cap, so the player has to decide.

### 1.5 Rival disruption
The rival keeps its short dishes (2–4 cards, Serve often, today's damage scale against your Confidence 100). It also gets **disruption intents**, **telegraphed one turn ahead** in its bubble so you can Serve before they land:

| Intent | Effect |
|---|---|
| **Knock** | Removes the top 1–2 cards of your Counter |
| **Splash** | +3 Overcook on your Counter |
| **Heckle** | Your next Serve gets no Chain bonus |

- The rival **reacts to greed**: the longer your Counter (≥ 6 cards *(guess)*), the more likely its next intent is a disruption.
- Answers the player can draft: a *Lid* technique (blocks the next disruption), Composure-based tools, modifiers that raise the Overcook cap.

### 1.6 Health and pacing
- Your Confidence stays at **100**; the rival's short dishes keep today's damage numbers.
- **Rival HP is rescaled** to the new damage range, like Balatro's blind targets. First guess was Easy 300 · Even 500 · Hard 800 · Championship 1 000 → 2 000; the sim (§1.8) says that is too high without modifiers. Guess v2 was Easy 250 · Even 400 · Hard 600 · Championship 800 → 1 500. **Tuned v3 (7 Dec, `tests/combo_balance.gd`)**: tier multipliers Easy 3.5 · Even 4.5 · Hard 6 on the rival's base Confidence, elite 9, boss 4.5, +15 % per rival level → about Easy 180 · Even 225 → 330 · Hard 360 → 450 · Élodie 500 · Bruno 600. Target duel length: **6–8 player turns**, **2–3 Serves**.
- Fast pace without a timer: most ingredients cost 0–1 Heat, Heat stays 3, hand stays 5. Animations get quicker as a combo resolves, and hold-click fast-forwards (as today).

### 1.7 Meters that stay
- **Hype**: + each dish's Hype on Serve. **Signature Dish** = the next Serve gets Mult ×2 plus the cut-in.
- **Chef's Flow**: +1 per Perfect dish served (a 3-dish Serve gives +3). At most **one** modifier pick per Serve.

### 1.8 Sim results (7 Dec, `tests/combo_sim.gd`)
*Measured with the menu of 7 Dec, when the worked example was 324 (no Chain). The 15 Dec menu (GDD §6.3) makes Chains more common.*

Pure-logic prototype of §1.2–§1.4 on the real card and recipe data. It checks the worked example (324, and 68 for the Sandwich alone) and the overlap and Chain rules, then plays 2 000 solo runs of 12 turns per row. The player places the card with the best preview (plus a small bonus for keeping a recipe open at the end of the Counter) and Serves once the Counter reaches *N* cards, or earlier if holding would set it On Fire. **No modifiers, no rival disruption**, so these are upper-middle numbers for a careful player.

| Serve at | Starter deck, basics book: dmg/turn | dmg/Serve | dishes/Serve | Mid-run deck (20 cards), all books: dmg/turn | dmg/Serve |
|---|---|---|---|---|---|
| 2 cards | 5 | 5 | 0.4 | 6 | 6 |
| 4 cards | 23 | 28 | 0.9 | 17 | 18 |
| 6 cards | 36 | 72 | 1.7 | 19 | 39 |
| 7 cards | 55 | 111 | 2.1 | 28 | 56 |
| 8 cards | 64 | 128 | 2.3 | 35 | 71 |
| 10 cards | 64 | 127 | 2.2 | 41 | 84 |

What it tells us:
1. **The greed curve works.** Serving at 8 cards deals about 12× more per turn than serving at 2. Waiting always pays, up to the Overcook ceiling.
2. **Overcook 12 caps a Counter at about 8 cards** (4 + 2 hold + 4 = 10 Overcook, the next hold burns). "Serve at 10" behaves like "Serve at 8". That is the intended ceiling; *Bigger Pan* and *Slow Cooker* are what push past it.
3. **The worked example (324) is a best case.** A typical 7–8 card Serve is 110–130 with a focused deck, and 3 linked dishes in one Serve is rare without help.
4. **A bigger, more varied deck is weaker**, not stronger (35 vs 64 per turn): more recipes but fewer exact in-order runs. Card rewards should lean toward the player's recipes, and matching modifiers (*Bread Basket*, *Mirror Plate*, *Fusion*) and deck thinning become the real build engine. This is good for "weird builds", but the reward screen must support it.
5. **HP**: at about 50–60 per turn, a 6–8 turn duel means roughly 250–450 HP early. Hence the v2 numbers in §1.6. Hard and Championship assume 2–4 modifiers; re-check once modifiers and rival disruption are in the sim.

---

## 2. Weird builds (modifiers as jokers)

Modifiers and Kitchen Tools become the rule-benders that make each run different. Existing modifiers get rewritten for Base × Mult; new ones are added. First list:

| Name | Effect | Build it pushes |
|---|---|---|
| **Hot Pan** (rewrite) | Every PROTEIN +3 Base | Meat-heavy stacks |
| **Encore** (rewrite) | The first dish in the stack scores twice | Strong openers |
| **Bread Basket** | Bread matches any CARB step | Sandwich ↔ Toast ↔ Burger loops |
| **Spice Rack** | Every SPICE ×1.1 Mult | Long spicy tails |
| **Mirror Plate** | Recipes also count in reverse order | Palindrome stacks |
| **Fusion** | Chain also counts between kinds that share a tag | Mixed combos |
| **Leftovers** | After a Serve, the last card stays on the Counter | Chain the next combo |
| **Slow Cooker** | No Overcook from holding between turns | Very long, slow builds |
| **Bigger Pan** | Overcook cap +4 | Greed |
| **Plating Pro** (rewrite) | Filler cards give ×2 Quality | Messy stacks still pay |

Rules for new modifiers: each one changes **one** term of the formula (Base, Mult, Link, Chain, Overcook, matching), so the score preview stays readable.

---

## 3. Screen (top-down, to mockup as layout D)

- **Same frame as layout A**: rival on top, the pass in the middle, you at the bottom, panels left, piles and End Turn right.
- **Your Counter** spans the full middle width (x 376–1544). Cards overlap more as the stack grows (the newest card is fully visible, older ones show their name strip, as in GDD §4.3).
- **Dish brackets**: a gold bracket over each dish's cards with the dish name. Link cards get a small chain icon where two brackets meet. Chain pairs get a ×1.5 tag between their brackets.
- **Overcook meter** on the Counter's right end, next to Serve: segmented bar, turns orange near the cap and burns red when On Fire (flames on the Counter edge).
- **Centre slot = live score.** It finally gets its job: `Base × Mult = Damage` preview, updating as you place cards. Hovering a hand card previews what it would add (green +N, red ×N). This preview is what makes experimenting fun.
- **Rival Counter** stays small (short dishes). Its intent bubble shows the disruption icon (fist = Knock, droplet = Splash, megaphone = Heckle).

### 3.1 Serve animation (the payoff)
1. Bell press. The Counter lifts slightly.
2. Cards light up left to right; each pops its **+Quality** into Base (blue number in the centre slot).
3. Each dish bracket flashes and adds **+Mult** (red). Links ding. Chain tags slam **×1.5**.
4. Modifiers that trigger wiggle in the player panel with their own pop.
5. `Base × Mult` slams into the damage number, which flies to the rival's bar. Screen shake scales with the number.
6. Each step speeds up the longer the combo is (the 10th card resolves faster than the 1st). Hold-click = ×3.

---

## 4. Impact on the code and docs

| Area | Change |
|---|---|
| `RecipeMatch` | New `find_dishes(known, stack)` → windows `{recipe, from, to}` with one-card overlap; `links`, `chains`. Old `ticket()` / garnish logic retires |
| `RecipeDef` | New `@export var mult := 0` |
| `Duel` | One Counter per side; `score(side)` returns `{base, mult, damage, dishes, links, chains}` (used by Serve **and** the live preview); Overcook; burn; disruption intents; Flow per dish |
| `RivalAI` | Short dishes as today + disruption intents weighted by your Counter length |
| Modifiers | Rewrites + new list (§2); MODIFIERS.md updated |
| Balance | `sim.gd` cases for the worked example, overlap, burn, each intent. `run_balance.gd` sets rival HP so duels last 6–8 turns |
| UI | Mockup layout D first (this doc §3), then the UI_REDESIGN phases are rewritten around it |
| GDD | §4.2–§4.5 rewritten once this doc is approved |

## 5. Order of work
1. **This doc**: user review.
2. ~~**Mockup layout D** (Counter, brackets, live score, Overcook, the Serve count-up) **and** a scoring prototype (pure logic, no UI).~~ Done 7 Dec: mockup toggle **D · combo counter** in `art/ui_redesign/finale_ui_v2.html` (10 steps, incl. Knock and Burn branches), prototype in `tests/combo_sim.gd` (§1.8).
3. Tune the numbers marked *(guess)* from the sim.
4. ~~Rewrite GDD §4 and implement in Godot.~~ Done 7 Dec: GDD §4 rewritten; `Duel` combo mode (opt `combo`, on by default through `Main.combo_stack`), `RecipeMatch.find_dishes`, Overcook/burn, rival intents, HP v2 (`SeasonDirector` easy/even/hard_hp, `Main.rival_hp_mult`), bot Apis in `RivalAI`, a functional Counter HUD in `duel_ui.tscn` (Counter, ComboScore, OvercookBox, CounterBell, CounterClear, RivalIntentBubble). Tests: `tests/sim.gd` "Combo Stack", `tests/ui_drive.gd`. Still to do: the full layout-D visual pass and the Serve count-up animation (UI_REDESIGN §10), tuning (§6.7).
   - First bot numbers (starter deck, 60 duels, smart bot): Tony ×5 100 % wins in 9.5 turns; Rosa ×8 75 % / 12 turns; Marco ×8 22 %; Élodie ×11 47 % / 18 turns; Bruno ×11 0 %. The starter deck alone is too weak for ×8–11; the bot is also simple. Re-check with run decks before changing HP.
   - **Tuning pass (7 Dec)**: `tests/combo_balance.gd` plays the calendar's fights with the game's rival scaling, Apis at the fight's level (Confidence, hand, Heat, one run modifier per level-up) and a deck for each stage (starter; + Grill buys; + Comfort buys). The bot was serving at 5–6 cards (it over-counted next turn's Overcook and served before placing its last useful card); fixed in `RivalAI._combo_serve_score`, it now serves 7–8 cards (avg hit 37 → 58). Result with the v3 HP (smart bot, 60 duels/row): Tony 100 % / 6.2 turns · L1 Easy 100 % / 6.4 · L1 Even 93 % / 7.3 · L2 Hard 95 % / 9.3 · L3 Even 80 % / 6.2 · L4 Hard 98 % / 7.3 · Champ L4 Even 93 % / 6.9 · Élodie 100 % / 7.3 · Bruno 67 % / 8.3. Turns hit the target everywhere; win rates on Hard and Élodie stay high because their damage is low (4–5 a turn), which HP cannot fix (next lever: rival damage). A deck of old-style techniques without duplicate ingredients halves combo damage: buying cards that feed your books matters.
UI_REDESIGN Phase 1 (font, theme, pixel filter) is independent and can start any time.

## 6. Open questions
1. **Overlap**: only one shared card between two dishes, or any overlap? (Draft: one.)
2. **Burn penalty**: lose the Counter only, or also Confidence? (Draft: both, −5.)
3. Should **filler** have a downside (e.g. +1 Overcook extra), or stay harmless?
4. Does the rival ever get a **mini-combo** (2 dishes) late in the Championship, or always single dishes?
5. **Signature Dish**: Mult ×2 on the next Serve (draft), or a free extra Serve?
6. **Rewards** (from §1.8 point 4): bias card offers toward ingredients of known recipes, add a deck-thinning option, or both?
7. ~~**Rival HP v2** (§1.6)~~ Tuned to v3 on 7 Dec (§1.6, §6.7).
