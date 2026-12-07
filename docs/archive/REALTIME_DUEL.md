# Grand Design v2 — Realtime Table Showdown

> **Archived 8 Dec 2026.** The realtime duel was prototyped and dropped; the game uses the Combo Stack (GDD §4, [COMBO_STACK.md](../../COMBO_STACK.md)). Kept for history only.

> Written 29 Nov 2026 after several playtests of the turn-based Station Stack duel. This document **replaces the duel
> mechanics** in [GDD.md §4](../../GDD.md) and [GRAND_DESIGN.md §1–5](../../GRAND_DESIGN.md). Theme, premise, characters, the
> Course Path ([LEVEL_DESIGN.md](../../LEVEL_DESIGN.md)) and the visual direction ([ART_DIRECTION.md](../../ART_DIRECTION.md)) stay.
> Status marks: ✅ in the code · 🧪 in the HTML prototype · ⏳ not done yet · ✂️ cut.
>
> **v2.1 (29 Nov):** the first v2 draft was a Clash-Royale-style arena (dishes walking down lanes, towers). Playtest
> verdict: walking food icons look odd and it stopped feeling like FINALE. v2.1 keeps only Clash's *logic* (regenerating
> Hype, endless 8-card cycle, live counter-play, positive trades) and puts it back on **FINALE's cooking table**:
> two chefs, facing Stations, plates that stay put and **out-taste** each other. The arena draft lives in git history
> (commit `20c7dd9`).
>
> HTML prototypes (core gameplay only, open in a browser, no build step): `docs/archive/prototype_realtime/duel.html`
> (the duel) and `docs/archive/prototype_realtime/deckbuilder.html` (building the 8-card deck). Card data is shared in
> `docs/archive/prototype_realtime/cards.js` and is the source of truth for numbers until the Godot port.
> Run `node docs/archive/prototype_realtime/serve.mjs` (or the `realtime-proto` launch config) and open http://localhost:5190/.

## 0. Decisions

| # | Topic | Decision |
|---|---|---|
| 1 | Genre | **Realtime card duel on a cooking table.** Nothing walks: dishes are cooked on Stations and stay plated. No towers, no cannons. |
| 2 | Core loop | **Build a deck → realtime duel → beat the rival with the deck you built.** |
| 3 | Concept | **Table Showdown** (dishes stay and fight the plate across). *Kitchen Rush* was prototyped for comparison (§13) and **rejected** on 30 Nov. |
| 4 | Stations | **3 per chef** (30 Nov playtest: 3 felt better than 2), facing each other. `RULES.stations`; 2 is a toolbar switch. |
| 5 | Deck & hand | **8 cards**, hand of **4 + Next**. A played card goes to the back of the queue: an **endless cycle** until someone falls. |
| 6 | Card types | **Signature Dish** (legendary), **Dish** (the plates that fight), **Cooking Ingredient** (instant: sabotage, buff, disrupt). |
| 7 | Resource | **Hype** regenerates like elixir: 0–10, starts at 5, +1 every 2.8 s. Every card has its own Hype cost. |
| 8 | Flavor triangle | **Spicy › Rich › Fresh › Spicy.** ×1.5 damage to the flavor you beat, ×0.75 to the one that beats you. |
| 9 | Recipes | ✂️ **Cut** (30 Nov playtest: confusing). Code stays behind `RULES.recipes = false`. Out-tasted is cut too (nobody noticed it). |
| 10 | Win | **Confidence KO**, or **timer**: 3:00, last 60 s is Rush Hour (Hype ×2); at 0:00 the higher Confidence % wins; a tie goes to Sudden Taste overtime. |
| 11 | AI | Simple heuristic now, polished once the core feels right (§9). |

---

## 1. Pillars

1. **Read the table, answer the plate.** Everything the rival does is visible: what is cooking, on which Station, what
   flavor. You answer with the right plate across from it, or an Ingredient at the right moment.
2. **Cooking is the vulnerable moment.** A dish under the cloche cannot fight back yet. That is when Ice, Over-Salt and
   Flambé hit hardest, and when you rush a Sugar Rush or a recipe Ingredient into your own pan.
3. **Trade up.** Answering a 5-Hype dish with a 2-Hype Ingredient is how you win, exactly like elixir trades.
4. **It still looks like FINALE.** Stations, pans, plates, steam, aroma, chef reactions, the anime cut-in. No units, no map.

## 2. What stays, changes, goes

| Stays | Changes | Goes ✂️ |
|---|---|---|
| Apis and the 5 rivals, their cuisines, Specialty/Weakness | Confidence is the only "tower": one bar per chef | Turns, Turn Director, Composure, Heat |
| Stations (now facing, realtime) | Dishes get **Freshness** (HP) that cools over time | Station Stack ordering, Order Ticket |
| Confidence, Spicy / Burnt / Flustered style statuses | Recipes shrink to one Ingredient that upgrades a cooking Dish | Recipe Books (may return as card unlocks) |
| Course Path, Almanac, Chef's Flow (adjusted later) | Rival gimmicks become realtime rules | Lanes, walking units, towers (from the v2.0 draft) |

## 3. The table

```
   RIVAL  Confidence ▮▮▮▮▮▮▮▮▮▯          Rival portrait          ⏱ 2:41
          ┌──────────────┐   ┌──────────────┐
          │  Station 1   │   │  Station 2   │     ← rival plates
          └──────┬───────┘   └──────┬───────┘
                 │ aroma            │ aroma           (each Station faces the one across)
          ┌──────┴───────┐   ┌──────┴───────┐
          │  Station 1   │   │  Station 2   │     ← your plates
          └──────────────┘   └──────────────┘
   APIS   Confidence ▮▮▮▮▮▮▮▮▮▮      Hype ▮▮▮▮▮▯▯▯▯▯   Hand [ ][ ][ ][ ]  Next [ ]
```

- **Confidence**: 3000 for both chefs (Bruno 4000). 0 = KO. (Raised with 3 Stations so a duel lasts ~1.5–2.5 min.)
- **Station**: holds one plate. A Dish card can only go on one of **your empty** Stations.
- **Facing**: Station *n* faces the rival's Station *n*. With 2 Stations the "adjacent" Station is simply the other one.

## 4. A dish's life

| Phase | What happens |
|---|---|
| **Cooking** (cook time, 1.5–7 s) | Pan with a cloche, a ring timer and steam. The dish does not attack. The cloche halves aroma damage (×0.5), but **Ingredients hit it in full**. Recipe Ingredients can be added now. |
| **Plated** | The dish's **Plated skill** fires once (Signatures: anime cut-in). Then it attacks every `hit` seconds for its `flavor` damage, by its **style** (§5). |
| **Cooling** | A plated dish loses Freshness every second (1.5% of max/s; Platters 3%, Hearty 0.75%), so no plate lasts forever and the cycle keeps moving. |
| **Cleared** | Freshness 0: the plate is cleared, the Station is free. Some dishes have a *Last Bite* effect. (Out-tasted ✂️ cut on 30 Nov.) |

Freshness also drops from aroma attacks and Ingredients. **Warm Broth** refills it.

## 5. Counter system

### 5.1 Styles (how a dish attacks)

| Style | Icon | Attack | Beats | Loses to |
|---|---|---|---|---|
| **Front** | 🎯 | Hits the plate across. Empty Station across → hits Confidence. | the plate across (with flavor edge) | a better flavor across |
| **Spread** | 💥 | Full damage to its target (plate across, else Confidence) + 50% to every other rival plate. | Platters, many cheap plates | one big tank across |
| **Bold** | 🔥 | Ignores plates and hits **Confidence** directly. Low Freshness. | an opponent who only defends plates | **Comfort** (Guard), Ingredients |
| **Comfort** | 🛡 | Front attack, low damage, huge Freshness. **Guard:** while plated, takes every Bold hit aimed at its chef. | Bold dishes | Spread, tank killers, Salt |
| **Platter** | 🥟 | One card fills **every empty Station you have** with small plates. Cooks fast, cools fast. | single big hitters (spreads the damage) | Spread |

### 5.2 Flavor triangle

**🌶 Spicy › 🧈 Rich › 🌿 Fresh › 🌶 Spicy.** Dish vs dish only (not vs Confidence): ×1.5 to the flavor you beat,
×0.75 to the one that beats you. Chili Flakes can turn your own dish Spicy to flip a bad matchup.

### 5.3 Damage modifiers (multiply)

| Modifier | Value |
|---|---|
| Flavor edge / disadvantage | ×1.5 / ×0.75 (vs dishes) |
| Target is still cooking (cloche) | ×0.5 (aroma only, not Ingredients) |
| Your dish is the rival's **Weakness** cuisine | ×1.25 (vs that rival's plates and Confidence) |
| Salted | ×0.65 output |
| Spiced (Chili Flakes) | ×1.2 output |

### 5.4 Signature Dish rules

- Max 1 per deck. Long cook (5–7 s), strong stats, a unique Ability and Plated skill, an anime cut-in when plated.
- **Chef's Pride:** the first sabotage Ingredient that targets it is shrugged off (🛡 shown on the cloche). Harder to
  counter, but still answerable with a second Ingredient or a good flavor across.

## 6. Card list v1 (prototype numbers; tune in HTML)

Format: Hype · flavor · style · Freshness · damage / hit s · cook s.

### 6.1 Signature Dishes (6)

| Card | Owner | Stats | Ability · Plated skill |
|---|---|---|---|
| 🍳 Family Omurice | Apis | 6 · Rich · Comfort · 1500 · 55/1.5 · 6 | *Home Cooking:* your other plates cool 50% slower. *Golden Blanket:* all your plates +250 Freshness and are cleansed. |
| 🍜 Dragon Ramen | Tony | 6 · Spicy · Spread · 1000 · 70/1.6 · 6 | Spread hits the others for 100% (not 50%). *Dragon Breath:* 150 to every rival plate. |
| 🌯 Volcano Burrito | Rosa | 5 · Spicy · Front · 950 · 110/1.8 · 5 | *Last Bite:* erupts for 250 to the plate across (Confidence if empty). *Salsa:* Burns the plate across. |
| 🍕 Showtime Pizza | Marco | 6 · Rich · Front · 1100 · 85/1.6 · 6 | *Encore:* +25% damage while you have another plate. *Slice Party:* fills your empty Stations with Pizza Slices. |
| 🍰 Mille-Feuille Knight | Élodie | 6 · Fresh · Comfort · 1300 · 60/1.4 · 6 | *Layers:* takes at most 90 per hit. *Chill Glaze:* freezes rival cooking dishes for 2 s. |
| 🥩 Iron Tomahawk | Bruno | 7 · Rich · Bold · 1400 · 140/2.2 · 7 | *Iron Will:* cannot be frozen or salted. *Searing Slam:* 200 to the plate across. |

### 6.2 Dishes (13)

| Card | Stats | Ability · Plated skill · Recipe |
|---|---|---|
| 🥟 Dim Sum Basket | 2 · Fresh · Platter · 220 each · 30/1.0 · 1.5 | Fills every empty Station of yours. |
| 🍚 Plain Rice | 2 · Rich · Front · 450 · 40/1.5 · 2.5 | **Recipe +🥚 Egg → 🍛 Fried Rice** (Spread · 700 · 55/1.4). |
| 🥙 Tortilla Wrap | 2 · Fresh · Front · 400 · 45/1.4 · 2 | **Recipe +🌶 Chili Flakes → 🌮 Spicy Taco** (Bold · Spicy · 450 · 70/1.6). |
| 🧆 Jalapeño Popper | 2 · Spicy · Front · 300 · 50/1.2 · 1.5 | *Pop!* 80 to the plate across when plated. |
| 🥗 Garden Salad | 2 · Fresh · Comfort · 650 · 25/1.5 · 1.5 | Cheap Guard. *Crisp:* immune to Burn. |
| 🍝 Fresh Noodles | 3 · Fresh · Front · 600 · 55/1.5 · 3 | **Recipe +🥣 Warm Broth → 🍲 Noodle Soup** (Comfort · Rich · 1200 · 45/1.6). |
| 🍗 Hot Wings | 3 · Spicy · Bold · 380 · 60/1.5 · 2.5 | Fast pressure; cools fast (2.5%/s). |
| 🍮 Crème Brûlée | 3 · Rich · Front · 500 · 55/1.5 · 2.5 | *Caramel Shell:* the first hit it takes is blocked. |
| 🍣 Sushi Platter | 4 · Fresh · Front · 600 · 130/2.0 · 3 | *Clean Cut:* ×2 damage to plates above 800 Freshness (tank killer). |
| 🎃 Pumpkin Soup | 4 · Rich · Comfort · 1250 · 35/1.6 · 3.5 | Guard. *Hearty:* cools at half speed. |
| 🥘 Baked Ziti | 4 · Rich · Spread · 700 · 50/1.6 · 4 | *Crispy Edges:* +30% damage to plates that are still cooking. |
| 🍲 Hot Pot | 5 · Spicy · Spread · 850 · 60/1.8 · 4.5 | *Simmer:* its spread also Burns. |
| 🍖 BBQ Ribs | 5 · Rich · Bold · 800 · 95/2.0 · 5 | *Smoky:* the first Ice on it is ignored. |

Recipe results (🍛 Fried Rice, 🌮 Spicy Taco, 🍲 Noodle Soup) are not deck cards; they only exist through upgrades.
The upgrade keeps the cooking progress and adds +0.5 s.

### 6.3 Cooking Ingredients (8)

| Card | Hype | Target | Effect |
|---|---|---|---|
| 🥚 Egg | 1 | your dish | +120 Freshness. **Recipe:** Plain Rice → Fried Rice. |
| 🧂 Over-Salt | 1 | rival dish | Salted (×0.65 output) for 10 s; for the plate's whole life if it is still cooking. |
| 🧊 Ice Cubes | 2 | rival dish | Frozen 3 s: no attack, no cooking progress, no cooling. |
| 🌶 Chili Flakes | 2 | your dish | Turns it Spicy, Spiced (×1.2) for 12 s. **Recipe:** Tortilla → Spicy Taco. |
| 🍬 Sugar Rush | 2 | your dish | Cooking: −2.5 s. Plated: attacks 50% faster for 6 s. |
| 🥣 Warm Broth | 2 | your dish | +300 Freshness, +100 to your other plates. **Recipe:** Fresh Noodles → Noodle Soup. |
| 🧄 Garlic Cloud | 3 | rival table | All rival dishes attack and cook 40% slower for 6 s. |
| 🔥 Flambé | 4 | rival Station | 320 to that plate. Empty Station: 100 to Confidence (chip damage). |

### 6.4 Starter deck (Apis)

Dim Sum Basket, Plain Rice, Egg, Hot Wings, Pumpkin Soup, Sushi Platter, Over-Salt, Family Omurice (avg 3.0).
Run start also owns Jalapeño Popper and Warm Broth.

## 7. Statuses

| Status | Effect | Source |
|---|---|---|
| 🧊 Frozen | No attack, no cooking, no cooling | Ice Cubes, Chill Glaze |
| 🧂 Salted | Output ×0.65 | Over-Salt |
| 🌶 Spiced | Output ×1.2, flavor becomes Spicy | Chili Flakes |
| 🔥 Burn | 30 Freshness/s for 3 s | Salsa, Hot Pot |
| ⚡ Rushed | Attacks 50% faster | Sugar Rush |
| 🧄 Garlic | Attacks and cooking 40% slower | Garlic Cloud |
| 🛡 Pride / Shell | Blocks the next sabotage / hit | Signatures / Crème Brûlée |

## 8. Rivals

| Rival | Cuisine · Weak | Deck idea | AI profile | Gimmick |
|---|---|---|---|---|
| 🍜 Tony | Asian · French | cheap Fresh plates, Dim Sum, Dragon Ramen | greedy, slow | Tutorial: Hype regen ×0.85, slow reactions. |
| 🌯 Rosa | Mexican · Asian | Spicy pressure, Hot Wings, Ingredients | trickster | Every 20 s her next Ingredient costs 1 less. |
| 🍕 Marco | Italian · American | Rich plates, Sugar Rush, Showtime Pizza | showman | Showtime: saves to 9 Hype, then plays two dishes back to back (spotlight warns 2 s ahead). |
| 🍰 Élodie (Elite) | French · Mexican | Comfort walls, Ice, Mille-Feuille | patient | Her plates +15% Freshness. After 2 Weakness-cuisine hits, the Weakness is Studied (off). |
| 🥩 Bruno (Boss) | American · Italian → French | Bold Rich hitters, Flambé, Tomahawk | boss | 2800 Confidence. Phase 2 at ≤50%: Hype ×1.4, Weakness → French. Grill Flare: 150 to a random plate of yours every 30 s. |

Cuisine stays as a run-level layer: your dishes of the rival's **Weakness** deal ×1.25. Apis cards are mostly HOME
(neutral), so rewards and shop picks of other cuisines are what let you exploit a Weakness.

## 9. AI (simple now, polish later)

Ticks every `reaction` seconds (Tony 1.2 s … Bruno 0.5 s), with a `mistake` chance to skip a tick. Priorities:
1. **Sabotage** a cooking or plated player dish that costs ≥ the Ingredient + 2 (Flambé, Ice, Salt): the positive trade.
2. **Answer** a player plate whose Station across is empty: place the dish with the best flavor edge it can afford.
3. **Recipe / buff** its own cooking dish if it holds the matching Ingredient.
4. **Push** when Hype ≥ `push`: place its strongest dish (Bold first when the player has no Guard).
5. Otherwise hold Hype (never sit at 10).

## 10. Feel (juice) checklist

- Cloche ring timer, sizzling steam while cooking; "DING" pop when plated.
- Aroma beams (wavy, colored by flavor) from plate to target, floating damage numbers, bigger numbers on a flavor edge.
- Confidence bars shake when hit; chef portrait reacts (smug when ahead, sweating under 30%).
- Signature cut-in banner (0.8 s, the game does not pause).
- Rush Hour: border pulses, ticket bell; last 10 s countdown.

## 11. Prototype → Godot

### 11.1 HTML prototype 🧪 (`docs/archive/prototype_realtime/`)

- `cards.js`: `KC.RULES`, `KC.FLAVORS`, `KC.STYLES`, `KC.CARDS`, `KC.RECIPES`, `KC.RIVALS`, `validateDeck`.
- `engine.js`: the pure duel logic + AI (`KCEngine.createDuel`), no DOM; this is what the Godot `table_duel.gd` ports.
- `sim.mjs`: headless AI-vs-AI smoke test, `node docs/archive/prototype_realtime/sim.mjs [runs] [stations] [showdown|rush]`.
- `rush.html` + `rush.js`: the Kitchen Rush variant (§13).
- `duel.html`: the table duel. Drag a card onto a Station (or click card → click Station). Keys: 1–4 pick a card,
  Q/E (Q/W/E with 3 Stations) play it on that Station. URL: `#deck=a,b,…&rival=tony&stations=2`. `?sim` runs AI vs AI.
- `deckbuilder.html`: pick 8 cards (max 1 Signature), coverage checks, curve, card details, Play → duel.

### 11.2 Godot port ⏳ (after the prototype feels right)

- `scripts/core/table_duel.gd` (pure logic, fixed 60 Hz step, signals: `dish_cooking`, `dish_plated`, `aroma_hit`,
  `plate_cleared`, `confidence_changed`, `hype_changed`, `hand_changed`, `duel_over`), `dish_state.gd`, `card_db.gd`
  (ported from `cards.js`).
- Scene nodes: `TableDuel` system node in `main.tscn`; Station nodes (already in the 3D kitchen) get a plate anchor,
  cloche and ring timer; HUD pieces (`%Hand`, `%HypeBar`, `%DuelTimer`, `%ConfidenceBars`) in `duel_ui.tscn`.
- Reuse: Confidence UI, chef reaction rigs, rival data, cuisines, Almanac (rewritten for the new cards).

## 12. Risks / cut list

| Risk | Plan |
|---|---|
| Two Stations feel too thin | `RULES.stations = 3` is one switch; test it in the prototype first. |
| Recipe upgrades confuse | Highlight valid pans while an Ingredient is selected; cut if playtests still miss it. |
| Stalemates (both sides only defend) | Cooling + Bold + Flambé chip damage + Rush Hour; tune cooling first. |
| Table Showdown not fun | Switch to Kitchen Rush: same cards, a plate Serves once instead of staying. |

## 13. Kitchen Rush variant (comparison prototype, 30 Nov) ✂️ rejected

> Verdict after playtest: Table Showdown stays; Kitchen Rush "does not feel right". Its readability ideas moved into
> Showdown (§14). `rush.html` stays reachable from the deck builder as an old test.

**Playtest of Table Showdown (30 Nov):** the idea of keeping Stations filled was clear, but **readability was too low**.
The player could not see what the rival was cooking, its flavor, or what it would do, so placing cards became a blind
pick. Recipes confused, Out-tasted went unnoticed. 3 Stations felt better than 2. Generic emoji icons are not enough
to read food at a glance.

Kitchen Rush is built to compare, with **readability as the first rule**. Files: `rush.html` and `rush.js` (shares
`cards.js` and the deck; `sim.mjs … rush` runs it headless). Deck builder: **Kitchen Rush ▶** / **Table Showdown ▶**.

### 13.1 Rules

1. **3 Stations.** Put a Dish on one of yours: it cooks (timer), then **serves once** straight across its lane and leaves.
2. Lane empty across → the serve hits **Confidence** (2000 each; the rival's Weakness cuisine ×1.25).
3. Rival **still cooking** across → the serve **knocks their pan (×2)** and can **SPOIL** it before it serves. The race to
   the pass is the core counter: a cheap quick dish that finishes first beats an expensive slow one.
4. A ready **Guard** shields its lane and soaks serves until it breaks or expires. **Bold** ignores the lane entirely.
   **Spread** serves all 3 lanes with lower Taste. **Platter** fills every empty Station with quick Dumplings.
5. Flavor triangle (×1.5 / ×0.75) applies dish vs dish. Signatures have Chef's Pride (first spoil/sabotage blocked).
6. No recipes, no Out-tasted. Same Hype, timer, Rush Hour and Sudden Taste as §0.

### 13.2 Readability features

- Each dish tile: **flavor band** (color + word), **role tag** (QUICK / HEAVY / BOLD / GUARD / SPREAD), name, big
  **Taste** number, countdown ring with seconds, Freshness bar, status pills (Frozen 2.1 s, Pride, Shell).
- **Forecast pills in the Pass** for every cooking dish, both sides: "⏱2.4s 220 to YOU" (red), "SPOILS Plain Rice"
  (yellow), "into Pumpkin Soup guard", "BLOCKED by … (Shell)". Arrows show the lane it will hit.
- **Placement preview**: while a card is selected, every valid Station shows what would happen if you cooked it there,
  including "⚠ Hot Wings serves first and SPOILS it". Ingredients show their exact effect on that target.
- Confidence bars flash the **incoming** damage already on the table.
- Hand cards show flavor · role · Taste · cook time. A "How to play" card opens before the first duel; Space pauses.
- Empty Stations say whether a serve is coming at that lane.

### 13.3 Rush numbers

Kept in `rush.js` (`KR.NUM`), on top of the shared identities in `cards.js`. Quick 1.5–2.5 s / Taste 90–120;
Heavy 3–6 s / 200–420; Bold 3–7 s / 170–520; Guard 450–1600 HP for 15–25 s; Spread 85–150 per lane. Spoil ×2.
Cooking Freshness is low (120–480) so quick serves can actually spoil big dishes.

## 14. Showdown readability polish (v2.2, 30 Nov) 🧪

Goal: **no blind picks.** Every decision should be readable from the screen before you make it.

**Rules made simpler:** 3 Stations; one core rule: *a plate attacks the plate across; an empty lane lets it hit
Confidence*. Recipes and Out-tasted cut. Egg is now a plain +200 Freshness.

**What the screen now tells you:**
- **Plate tiles:** flavor band with the word (🌶 SPICY …), attack-style tag (FRONT / SPREAD / BOLD / COMFORT / PLATTER,
  color coded), name, big attack number + "every X s", ♥ Freshness with bar, "READY IN 2.1s" while cooking,
  status pills in words (🧊 Frozen 2.8s, 🧂 Salted, 🛡 Pride …), WEAKNESS ×1.25 tag on your dishes that exploit it.
- **The Pass = lane scoreboard** (one verdict per lane, live): `✔ YOU WIN · theirs gone in 4.2 s ×1.5 🌿›🌶`,
  `✖ YOU LOSE · yours gone in 3 s`, `OPEN → you hit Marco 37/s`, `⚠ OPEN → Marco hits YOU 37/s` (pulsing).
  Bold dishes get their own line: `🔥 Their Hot Wings → YOU: 40/s` or `→ stopped by Pumpkin Soup (Guard)`.
- **Placement preview:** pick a card and every valid Station says what would happen there: ready time, the matchup
  verdict with the flavor edge, open-lane damage, "🛡 blocks Hot Wings", "⚠ takes ~90 while cooking / DIES while cooking".
  Ingredients show their exact result on that target ("attack 60 → 39 for 10 s", "320 → DESTROYS it",
  "blocked by Chef's Pride").
- **Confidence bars** show live pressure: "under fire −40/s (+25/s cooking)".
- **Hand cards:** flavor · style band and ⚔ attack/hit, ♥ Freshness, ⏱ cook time. Right panel: flavor triangle + style
  legend, or the hovered card/plate in full. Left panel: plain-language log ("Rosa: cooks Hot Wings (Station 2)").
- **How to play** card before the first duel (6 short rules), Space pauses, speed ×0.5 for learning.

Engine side (`engine.js`): `laneReport(st)`, `previewPlace(side, card, st)`, `confPressure(side)`, `readyIn(dish)`:
pure reads used by the HUD. They port as-is to `table_duel.gd` so the Godot HUD can show the same forecasts.

Still open: real food art (emoji are placeholders; Godot gets proper dish illustrations / 3D plates), AI polish, balance.
