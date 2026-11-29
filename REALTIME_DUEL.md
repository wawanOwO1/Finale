# Grand Design v2 — Realtime Kitchen Duel ("Kitchen Clash")

> Written 29 Nov 2026 after several playtests of the turn-based Station Stack duel. This document **replaces the duel
> mechanics** in [GDD.md §4](GDD.md) and [GRAND_DESIGN.md §1–5](GRAND_DESIGN.md). Theme, premise, characters, the
> Course Path ([LEVEL_DESIGN.md](LEVEL_DESIGN.md)) and the visual direction ([ART_DIRECTION.md](ART_DIRECTION.md)) stay.
> Status marks: ✅ in the code · 🧪 in the HTML prototype · ⏳ not done yet · ✂️ cut.
>
> HTML prototypes (core gameplay only, open in a browser, no build step): `prototype/realtime/duel.html`
> (the realtime duel) and `prototype/realtime/deckbuilder.html` (building the 8-card deck). Card data is shared in
> `prototype/realtime/cards.js` and is the source of truth until the Godot port.

## 0. Decisions (29 Nov)

| # | Topic | Decision |
|---|---|---|
| 1 | Genre of the duel | **Realtime card battler** (lane pushing, à la the Clash Royale *genre*), not turn-based. The adrenaline comes from reading and answering the rival live. |
| 2 | Core loop | **Build a deck → realtime duel → beat the rival with the deck you built.** |
| 3 | Deck | **8 cards**, fixed for the duel. The hand is **4 cards + a "Next" preview**. Playing a card sends it to the back of the queue: an **endless cycle** until someone falls. |
| 4 | Card types | **Signature Dish** (legendary), **Dish** (units that fight), **Cooking Ingredient** (spells). |
| 5 | Resource | **Hype** works like a regenerating mana bar: 0–10, starts at 5, +1 every 2.8 s, ×2 in Rush Hour. Every card has its own Hype cost. |
| 6 | Counters | Every card has an **Ability** (passive trait) and/or a **Skill** (triggered effect). Roles counter each other (swarm vs splash, air vs ground-only, tank vs high-DPS, siege vs buildings/taunt). |
| 7 | Ingredients | **Seasoning**: an ingredient hits rivals in its area *and* can season your own dishes in the same area (e.g. Chili Flakes damages rivals, your dishes get burning attacks). |
| 8 | AI | **Simple heuristic AI now**, polished once the core feels right (§11). |
| 9 | What goes | Station Stack, recipes, Recipe Books, Order Ticket, Heat, Composure, turns, the Turn Director. |
| 10 | Prototype first | Test in HTML, then port to Godot. Core gameplay only (no run, no 3D, no audio). |

---

## 1. Pillars (updated)

1. **Your deck is your kitchen.** The 8 cards you bring are the whole plan. Good decks have a win condition, answers to swarm and air, and something cheap to cycle.
2. **Read, answer, punish.** Every dish has a clear answer. Spending 3 Hype to cleanly kill a 5-Hype push is the core "outplay" feeling, and the Hype you saved is your counter-push.
3. **Over the top, anime style (unchanged).** Signature Dishes are the money shots: cut-in banner, slow-mo, crowd roar.
4. **Fair rival (unchanged).** The rival has its own 8-card deck, the same Hype rules, the same cycle. It does not see your hand.
5. **Small but finished (unchanged).**

## 2. What stays, changes, goes

| System | Fate |
|---|---|
| Premise, Saporé City, Apis, Tony / Rosa / Marco / Élodie / Bruno, tone | **Stays** |
| Course Path, Tips, rewards, Practice Kitchen, Elite/Boss ladder | **Stays** (rewards now give cards for the collection, §10) |
| Cuisines + rival Specialty / Weakness | **Stays, simplified**: dishes of the rival's Weakness deal +25% to their buildings, of their Specialty −20% (§9.2) |
| Hype | **Changes**: now the regenerating card resource (was the audience meter) |
| Signature Dish | **Changes**: a card type (legendary unit with a tap skill), max 1 per deck |
| Confidence | **Changes**: the HP of your **Chef** (the main building, §3) |
| Statuses Spicy / Flustered / Rattled | **Change** into realtime statuses (§8) |
| Almanac | **Stays**: tabs become Signatures / Dishes / Ingredients / Rivals / Keywords |
| Kitchen Tools | **Stay**, re-worded for realtime (e.g. *Lucky Apron*: start with 7 Hype) — after the core |
| Chef's Flow modifiers | **On hold.** A pick-3 pause in the middle of a realtime fight kills the tempo. Possible return as a between-duel reward. |
| Station Stack, recipes, Recipe Books, Order Ticket, Heat, Composure, turns, Turn Director, Mise en Place | **Go** |

---

## 3. Arena

The existing diorama (two cooking tables facing each other, Apis left, rival right) becomes a **horizontal two-lane arena**.
The old 2 Stations per side become the 2 **lane buildings**.

```
 x=0                                    the Pass (x 15.5–16.5)                                x=32
 ┌───────────────────────────────────────────╥──────╥───────────────────────────────────────────┐ y=0
 │                                           ║      ║                                           │
 │            [PREP STATION 1]  ─ lane 1 ─ ══ bridge ══ ─ lane 1 ─  [PREP STATION 1]            │ y=3.5
 │                                           ║      ║                                           │
 │  [CHEF                                    ║ the  ║                                   CHEF]   │ y=7
 │   APIS]                                   ║ Pass ║                                  RIVAL]   │
 │                                           ║      ║                                           │
 │            [PREP STATION 2]  ─ lane 2 ─ ══ bridge ══ ─ lane 2 ─  [PREP STATION 2]            │ y=10.5
 │                                           ║      ║                                           │
 └───────────────────────────────────────────╨──────╨───────────────────────────────────────────┘ y=14
   ◄───────── your half: deploy dishes here ─────────►◄──────────── rival half ──────────────►
```

| Building | HP | Attack | Range | Notes |
|---|---|---|---|---|
| **Prep Station** ×2 per side | 1400 | 55 dmg / 0.8 s | 7 tiles | Hits ground + air. Destroying one = **+1 Star** and unlocks deploying in that lane up to 4 tiles past the Pass. |
| **Chef** (= Confidence) | 2400 | 75 dmg / 1.0 s | 7 tiles | **Asleep** until it is hit or one of its Stations falls. Knocking it out = **3 Stars = instant win (KO)**. |

- **The Pass** is the serving gap in the middle. Ground dishes cross only at the two **bridges** (one per lane). Airborne dishes and *Hop* dishes ignore it.
- Ingredients take **35%** damage against buildings (no "spell the tower to death").
- Arena is 32 × 14 tiles. Speeds: slow 0.75 · medium 1.0 · fast 1.4 · very fast 1.8 tiles/s.

## 4. Duel rules

| Rule | Value |
|---|---|
| Duel length | **3:00**. The last **1:00 is Rush Hour**: Hype regen ×2, crowd goes wild, music speeds up. |
| Win | Most **Stars** when time runs out, or KO the Chef (3 Stars) any time. |
| Tie at 3:00 | **Overtime 1:00** (Hype ×2): the first Star wins. Still tied → the side whose weakest building has the lowest HP% loses. |
| Hype | 0–10, start **5**, +1 / 2.8 s (Rush Hour +1 / 1.4 s). Shown as a 10-segment bar; a full bar blinks ("Hype is overflowing!") so wasted Hype is felt. |
| Hand | 4 cards + **Next** preview. Starting order is shuffled once per duel (seeded); after that it is a pure queue (played card → back). Skilled players can count the cycle. |
| Deploy | Drag a card onto the arena. **Dishes**: your half only (plus the open lane after a Station falls). **Ingredients**: anywhere. Dishes have a **1.0 s plating time** (they appear but cannot act). |
| Cancel | Drag the card back onto the hand to cancel. No cost. |

### 4.1 Rival visibility
| Information | Visible? |
|---|---|
| Rival dishes on the field, ingredient casts, HP, statuses | ✅ |
| Rival Hype bar | ✅ (single-player readability; may hide it on Boss later) |
| Rival hand / next card | ❌ (you learn their 8 cards as they play them; the Almanac remembers) |
| Rival mood emote (Confident when it saves to big Hype, Wary when defending) | ✅ |

---

## 5. Card anatomy

Every card: **name · type · Hype cost · cuisine · roles** + its fight data.

| Field | Meaning |
|---|---|
| **Ability** | Always-on trait. *Splash*, *Swarm ×4*, *Airborne*, *Siege* (targets buildings only), *Taunt*, *Hop*, *Spicy Attacks*, ... |
| **Skill** | A triggered effect: on deploy, on death, every Nth attack, at low HP, or (Signature only) a **tap skill** that costs Hype and has a cooldown. |
| **Hit** (ingredients) | Effect on **rival** things in the area. |
| **Season** (ingredients) | Effect on **your own dishes** in the area. Some ingredients only hit, some only season, some do both. |

### 5.1 Signature Dish (legendary)
- **Max 1 per deck.** One per character: Apis has one, and each rival's Signature can be won from them in a run (§10).
- Stronger stats than a Dish of the same cost **plus** a unique Ability **plus** a **tap Skill** (button appears in the HUD while it is on the field; costs 1–3 Hype; cooldown 10–15 s).
- Deploying it = the anime moment: 0.6 s slow-mo, name banner (*"FAMILY OMURICE!"*), crowd roar, rival Shocked emote.
- Harder to counter because the skill can answer the usual counter (e.g. Omurice's taunt shield eats burst; Tony's Slurp pulls a ranged counter into melee).

### 5.2 Dish (units)
The army: swarms, tanks, ranged, flyers, siege, buildings (a Dish that stays put: spawners and turrets, with a lifetime).

### 5.3 Cooking Ingredient (spells)
Instant area effects thrown from the hand: burst damage, stun/freeze, slows, heals, speed buffs, shields. Cheap cycle cards live here.

---

## 6. Counter system

Roles a card can have (shown as icons on the card and in the deck builder):

| Role | Icon | Beats | Loses to |
|---|---|---|---|
| **Swarm** (many small bodies) | 🐝 | Single-target heavy hitters, tanks (DPS adds up) | **Splash**, cheap area ingredients |
| **Splash** | 💥 | Swarm | Tanks, flyers (if ground-only), focused single-target |
| **Tank** | 🛡 | Buildings, chip damage | Swarm, high single-target DPS (*Sushi Samurai*) |
| **Ranged / anti-air** | 🎯 | Flyers, things stuck behind a tank | Swarm, burst ingredients, Hop dashes |
| **Airborne** | 🪽 | Every ground-only dish | Ranged / anti-air, Prep Stations |
| **Siege** (buildings only) | 🏰 | Your Stations, if ignored | Anything, because it never fights back; **buildings & Taunt** pull it |
| **Building** (spawner / turret) | 🏠 | Siege (distracts it), slow pushes | Burst ingredients, siege + support |
| **Support ingredient** | ✨ | Turns a fight it is cast on | Splitting / poor timing |

Hard rules that make counters readable:
1. Ground-only dishes **cannot hit Airborne** dishes.
2. Siege dishes **ignore units**, even Taunt (Taunt pulls everything else).
3. Splash hits every enemy in its radius.
4. Freeze / stun reset an attack wind-up.
5. Spells do 35% to buildings.

---

## 7. Card list v1 (prototype numbers, tune in HTML)

Numbers are first guesses for the prototype. `cards.js` holds the live values.

### 7.1 Signature Dishes (6) — max 1 per deck

| Card | Owner | Cost | Body | Ability | Tap Skill (Hype, cooldown) |
|---|---|---|---|---|---|
| 🍳 **Family Omurice** | Apis | 5 | 1700 HP, 170 dmg/1.3 s, melee, medium, ground | *Home Cooking*: your dishes within 3 tiles regen 20 HP/s | **Golden Blanket** (2, 12 s): 600 shield for 4 s and Taunts enemies within 4 tiles for 3 s |
| 🍜 **Dragon Ramen** | Tony | 4 | 900 HP, 100 dmg/1.1 s, range 4.5, medium, hits air + ground | *Noodle Whip*: each attack chains to 2 more enemies within 2 tiles (60%) | **Slurp** (1, 10 s): pulls the highest-HP enemy dish within 6 tiles next to it and stuns it 1 s |
| 🌯 **Volcano Burrito** | Rosa | 4 | 1300 HP, 130 dmg/1.3 s, melee, fast, ground | *Hot Filling*: on death erupts for 300 dmg in 2.5 tiles + Spicy | **Salsa Splash** (2, 10 s): lobs salsa at the biggest enemy cluster within 5 tiles: 150 dmg, slow 40% 3 s |
| 🍕 **Showtime Pizza** | Marco | 5 | 1200 HP, 90 dmg/1.0 s, range 5, splash 1, medium, air + ground | *Encore*: every 3rd attack throws an extra slice (×2 dmg) | **Pizza Toss** (3, 14 s): spins for 260 dmg in 3 tiles + knockback |
| 🍰 **Mille-Feuille Knight** | Élodie | 5 | 1000 HP + **3 Layers** (250 shield each), 160 dmg/1.1 s, melee, medium, ground | *Layers*: each broken layer gives +15% attack speed | **Glaze** (2, 12 s): freezes enemies within 3 tiles for 1.5 s and restores 1 Layer |
| 🥩 **Iron Tomahawk** | Bruno | 7 | 3400 HP, 260 dmg/1.6 s, melee, slow, ground | *Iron Will*: below 50% HP, +30% speed and damage | **Sear Charge** (2, 15 s): dashes 4 tiles forward, 300 dmg to everything in the path |

### 7.2 Dishes (12)

| Card | Cuisine | Cost | Roles | Body | Ability / Skill |
|---|---|---|---|---|---|
| 🥟 **Dumpling Squad** | ASIAN | 2 | 🐝 | ×4: 90 HP, 45 dmg/1.0 s, melee, fast | *Swarm* |
| 🥚 **Egg Guard** | HOME | 2 | 🛡 | 650 HP, 40 dmg/1.2 s, melee, medium | *Taunt*: non-siege enemies within 3 tiles must target it |
| 🫑 **Jalapeño Popper** | MEXICAN | 3 | 🎯 | 340 HP, 85 dmg/1.1 s, range 5.5, medium, air + ground | *Spicy Attacks*: burn 15/s for 3 s |
| 🍣 **Sushi Samurai** | ASIAN | 3 | ⚔ | 700 HP, 150 dmg/1.3 s, melee, medium | *Clean Cut*: the first hit on each new target deals ×2.5 (tank killer) |
| 🫓 **Dough Spinner** | ITALIAN | 4 | 💥🛡 | 1100 HP, 120 dmg/1.4 s, splash 1.5 around itself, medium | *Spin*: hits everything around it |
| 🍭 **Cotton Candy Wisps** | AMERICAN | 3 | 🪽🐝 | ×3: 120 HP, 50 dmg/1.0 s, range 2, fast, air + ground | *Airborne*, *Swarm* |
| ☁️ **Soufflé Cloud** | FRENCH | 4 | 🪽💥 | 800 HP, 110 dmg/1.6 s, range 3, splash 1.2, medium, air + ground | *Airborne*, *Splash* |
| 🍗 **Roast Turkey** | AMERICAN | 5 | 🏰🛡 | 2600 HP, 140 dmg/1.5 s, melee, slow | *Siege* |
| 🥖 **Baguette Charger** | FRENCH | 4 | 🏰 | 1000 HP, 200 dmg/1.6 s, melee, very fast | *Siege*, *Hop* (jumps the Pass anywhere) |
| 🍝 **Meatball Golem** | ITALIAN | 6 | 🏰🛡 | 2000 HP, 120 dmg/1.5 s, melee, slow | *Siege*. Skill on death: splits into 4 Meatballs (220 HP, 60 dmg, siege, medium) |
| 🍢 **Skewer Grill** | ASIAN | 4 | 🏠 | Building, 900 HP, lifetime 35 s | Spawns 1 Skewer Soldier now and every 4 s (160 HP, 70 dmg, melee, fast) |
| ♨️ **Pressure Cooker** | HOME | 4 | 🏠🎯 | Building turret, 1000 HP, lifetime 30 s, 110 dmg/1.0 s, range 6, ground only | Skill *Overpressure*: bursts for 200 dmg in 2 tiles when it expires or breaks |

### 7.3 Cooking Ingredients (8)

| Card | Cost | Radius | Hit (rivals) | Season (your dishes) |
|---|---|---|---|---|
| 🧂 **Pinch of Salt** | 1 | 1.5 | 70 dmg, slow 35% 2 s | — |
| 🌶 **Chili Flakes** | 2 | 2.5 | 110 dmg, stun 0.5 s | *Spicy Attacks* for 6 s (burn 15/s) |
| 🫒 **Olive Oil** | 2 | 2.5 | Slip: slow 50% 3 s | 200 shield for 5 s |
| 🧄 **Garlic Cloud** | 2 | 3 (lingers 5 s) | Flustered: −40% attack speed while inside | — |
| 🍬 **Sugar Rush** | 2 | 3 | — | +35% move & attack speed for 6 s |
| 🧊 **Ice Cubes** | 3 | 2.5 | 60 dmg, freeze 2.5 s | — |
| 🥣 **Warm Broth** | 3 | 3 | — | Heal 360 over 2 s |
| 🔥 **Flambé** | 4 | 2.5 | 420 dmg, knockback 1 tile | — |

### 7.4 Starter deck (Apis)
🥟 Dumpling Squad · 🥚 Egg Guard · 🫑 Jalapeño Popper · 🍣 Sushi Samurai · 🥖 Baguette Charger · 🌶 Chili Flakes · 🥣 Warm Broth · 🍳 Family Omurice — average cost **3.0**.
Covers: win condition (Baguette), anti-air (Popper), anti-swarm (Chili), tank killer (Samurai), cheap tank (Egg), Signature.

## 8. Statuses (realtime)

| Status | Effect | Sources |
|---|---|---|
| **Spicy** | Burn X HP/s for 3 s (refreshes, does not stack) | Popper, Chili season, Burrito |
| **Slowed** | Move and attack speed −X% | Salt, Olive Oil, Salsa |
| **Frozen / Stunned** | Cannot move or attack; resets wind-up | Ice Cubes, Chili, Glaze, Slurp |
| **Flustered** | Attack speed −40% | Garlic Cloud |
| **Rushed** | +35% move and attack speed | Sugar Rush |
| **Shielded** | Extra HP layer that decays at the end | Olive Oil season, Golden Blanket, Layers |
| **Taunted** | Must attack the taunter | Egg Guard, Golden Blanket |

## 9. Rivals

### 9.1 Decks, AI and gimmicks

| Rival | Deck (8) | AI profile | Gimmick (realtime) |
|---|---|---|---|
| **Tony** (tutorial) | Dumplings, Egg Guard, Samurai, Skewer Grill, Salt, Chili, Roast Turkey, **Dragon Ramen** | `greedy`: plays as soon as it can pay, reacts slowly (1.2 s) | Hype regen ×0.85 |
| **Rosa** | Popper, Cotton Candy, Dumplings, Chili, Garlic, Olive Oil, Baguette, **Volcano Burrito** | `trickster`: loves ingredients on your fights | Ingredients cost −1 for her once every 20 s |
| **Marco** | Dough Spinner, Meatball Golem, Popper, Sugar Rush, Flambé, Egg Guard, Cotton Candy, **Showtime Pizza** | `showman`: saves to 9–10 Hype, then one big push | **Showtime**: a spotlight telegraphs the lane 2 s before the big push (teaches reading telegraphs) |
| **Élodie** (Elite) | Soufflé, Baguette, Pressure Cooker, Samurai, Ice Cubes, Warm Broth, Salt, **Mille-Feuille Knight** | `patient`: defends on her side, then counter-pushes with what survived | Stations +15% HP; after you hit her Weakness twice it is *Studied* (off) |
| **"Iron" Bruno** (Boss) | Roast Turkey, Dough Spinner, Popper, Dumplings, Flambé, Olive Oil, Pressure Cooker, **Iron Tomahawk** | `boss`: pushes both lanes | Chef 3400 HP. **Phase 2** (Chef ≤ 50%): Hype regen ×1.4, his Weakness switches ITALIAN → FRENCH. Every 30 s a telegraphed **Grill Flare** hits one lane |

### 9.2 Cuisine reactions (kept, simplified)
- Your dishes whose cuisine is the rival's **Weakness** deal **+25%** damage to the rival's buildings (`WEAK!` popup the first time).
- Dishes of the rival's **Specialty** deal **−20%** to their buildings (`HOME` popup).
- Ingredients and `HOME` dishes are neutral. Reputation (GDD §4.11) carries over unchanged: Elite/Boss treat your most-played cuisine as an extra Specialty.

## 10. Deck building & run integration

- **Collection**: the cards you own this run. Start: 10 cards (the 8 of the starter deck + Pinch of Salt + Skewer Grill).
- **Deck**: exactly **8** from the collection, **max 1 Signature**, no duplicates. Edited before every duel (Course Path → "Edit Deck") and from the Practice Kitchen.
- **Deck builder screen** shows: average Hype cost, the cycle cost (cheapest 4), role coverage (win condition / anti-air / splash / spell / tank killer) with warnings, and each card's *Strong vs / Weak vs*.
- **Rewards** (replaces "Learn their kitchen" for cards): after a duel pick 1 of 3 cards; one slot is always from the beaten rival's deck. Beating a rival **for the first time in a run** offers their **Signature Dish** as one of the 3.
- **Upgrades** (Practice Kitchen *Upgrade*, Shop): a card gets **+1 level = +10% HP and damage** (max level 3). Shown as stars on the card.
- **Confidence between duels**: the Chef's HP carries over (keeps the healing budget of LEVEL_DESIGN §5). Prep Stations reset every duel. *(Open question §14: test in the prototype run later.)*

## 11. AI (simple now, polish later)

The prototype AI is a ±150-line heuristic, ticking every 0.4 s with a human-like **reaction delay** (profile value):

1. **Defend**: if your dishes are on its half, pick the threatened lane and play the best answer it can pay for, using roles:
   swarm → splash dish or area ingredient · air → anti-air · tank/siege → tank killer, building or swarm · else any fighter.
   Placed between the threat and its Station.
2. **Spell value**: if an ingredient can hit ≥ 3 of your dishes, or ≥ its cost × 120 HP of value, cast it on the cluster.
3. **Push**: when Hype ≥ the profile's push threshold, start a push in the lane where your Station is weaker:
   tank/siege at the back, support behind it.
4. **Signature skill**: tap when ≥ 2 enemies are in range (or the profile's own rule).

Profile knobs (`@export` later): `reaction_delay`, `push_threshold`, `spell_value_min`, `defend_bias`, `mistake_chance`.
Polish later: a counter-memory of your 8 cards, lane splitting, saving answers for your win condition, baiting.

## 12. Intensity (juice) checklist

- Hype bar ticks with a soft click; full bar blinks; Rush Hour flips the bar to gold with a "RUSH HOUR!" announcer.
- Hit-stop (40 ms) on big hits, screen shake on Station destroyed, Star burst + crowd roar.
- Damage numbers for big hits only (≥ 100), not every tick (readability).
- Signature deploy: slow-mo + banner + rival Shocked emote.
- Last 10 s: big countdown numbers, heartbeat SFX.
- Mood emotes from the AI's state (Confident when saving, Wary when defending, Angry at a lost Station).

## 13. Prototype → Godot

### 13.1 HTML prototype (🧪, `prototype/realtime/`)
| File | Content |
|---|---|
| `cards.js` | All cards, rival decks, starter deck, role metadata. Shared by both pages. |
| `deckbuilder.html` | Collection grid + filters, 8 slots, average cost, role coverage, card details, presets, save (localStorage), *Play vs ...* button. |
| `duel.html` | Canvas arena, fixed-step simulation (60 Hz), drag-to-deploy, Hype, cycle, 3:00 + Rush Hour + Overtime, Stars, simple AI, Signature tap skill, debug (pause, speed, show ranges). Deck from the URL hash or localStorage. |

| `serve.mjs` | Optional zero-dependency static server (`node prototype/realtime/serve.mjs` → `http://localhost:5190/`), only for tools that need http. |

Open `deckbuilder.html` directly in a browser, build a deck, press **Play**. The deck travels in the URL (`duel.html#deck=a,b,c...&rival=tony`).
Controls: drag a card onto the arena, or press 1–4 / click a card and then click the arena. `Q` = Signature skill, `P` = pause, `R` = restart, `Esc` = deselect.
The debug row has rival select, speed (½–4×), range circles, AI on/off, "show rival hand" and +5 Hype. The result screen lists plays and damage per card for tuning.

**Prototype status (29 Nov):** 🧪 everything in §3–§9 except Reputation and card levels. A smoke run of 20 headless duels (all 5 rivals, a random-ish bot as the player) finished with no errors and no stuck units; rivals play ±20–38 cards per 3:00 duel. No balance pass yet: tune by playtesting.

### 13.2 Godot port (after the prototype feels right)
- `scripts/core/arena.gd` (pure, no nodes): fixed-tick sim (`step(dt)`), units as data, deterministic from a seed → headless tests like `tests/sim.gd` (AI vs AI hundreds of duels for balance).
- `CardDef` reworked: `type` (signature/dish/ingredient), `cost`, `roles`, `unit: UnitDef`, `spell: SpellDef`, `skill_id`. One `.tres` per card in `data/cards/`.
- Visuals listen to arena signals (`unit_spawned`, `unit_hit`, `unit_died`, `spell_cast`, `building_destroyed`, `star`). 3D units = small food figures on the two tables of the existing stage; the arena maps onto the tables.
- HUD in `duel_ui.tscn`: hand of 4 + Next, Hype bar, timer, Stars, Signature skill button.
- System node `Arena` in `main.tscn` with the tunables (`@export`: duel length, Hype rate, building HP, spell-vs-building multiplier).

## 14. Schedule, cut list, risks

Jam upload target 14 Dec, deadline 18 Dec → **±15 working days**.

| Phase | Content | Estimate |
|---|---|---|
| P0 | HTML prototype duel + deck builder, playtest, tune numbers | 2 days |
| P1 | Godot `arena.gd` + headless tests, cards as data | 3 days |
| P2 | Godot visuals (2D-on-table or simple 3D figures), HUD, drag deploy | 3 days |
| P3 | Deck builder screen + Course Path rewards hooked up | 2 days |
| P4 | AI profiles + rival gimmicks + balance sim | 2 days |
| P5 | Juice, audio, Signature cut-ins, polish | 2–3 days |

**Cut order if late:** Bruno's Grill Flare → card upgrades → Rosa/Élodie gimmicks → Overtime (draw = tiebreak at once) → two of the six Signatures (keep Apis, Tony, Bruno) → Skewer Grill / Meatball Golem.

**Risks & open questions**
- [ ] **Scope.** This is a new core in the last 3 weeks. The HTML prototype must prove the fun in ≤ 2 days, or we fall back to the turn-based duel (still in `main`).
- [ ] **Readability in the pixel diorama.** Many small units at 640×360. Prototype shows units as big icons; the Godot version may need a near top-down camera for the duel.
- [ ] **Jam track** is *Strategy (deck-builder)*: deck building before each duel keeps it a deck-builder; say so in the jam page.
- [ ] **Confidence carry-over** (§10): fun or too punishing in realtime? Test once a run exists.
- [ ] **Input**: mouse drag first; keyboard 1–4 + click as a stretch for speed.
- [ ] **AI feels unfair or dumb.** The reaction delay is the main knob; tune per rival in the prototype.
