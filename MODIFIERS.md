# MODIFIERS — List & Rules of Chef's Flow Modifiers

A reference document for every **modifier** in FINALE. The source of truth for the numbers is `godot/data/modifiers/*.tres`
(editable in the Inspector); the effects are coded per `id` in `godot/scripts/core/duel.gd`.
Apis plays the **Combo Stack** (GDD §4): one Counter scored Base × Mult. Rivals still cook short dishes on two small
Stations with the old Perfect Order rules, so a few modifiers work differently per side (marked below).
In-game text is in English.

---

## 1. What a modifier is

- A **power-up per duel**. Modifiers and Chef's Flow reset every new duel (the Kitchen is created anew each duel).
- Two ways to get one:
  - **Chef's Flow** (in a duel): Apis gets **+1 Flow per dish** in a Serve (a 3-dish Serve gives +3), but at most
    **one** pick per Serve. A rival gets +1 Flow per Perfect Order Serve.
  - **Level-up** (calendar run, GDD §5.5): pick 1 of 3; it becomes a **run modifier**, active from turn 1 of every
    later duel. Flow modifiers stack on top.
- What is permanent without a pick is the Kitchen Tool (GDD §6.4).
- There is no RNG in a modifier's effect. RNG exists only in the **offers** (streams `offers` / `offers_enemy` per
  duel, `levelup_N` per run), so they can be reproduced from a seed.

### Flow thresholds

| Side | Flow per modifier | Where to change |
|---|---|---|
| Player (Apis) | **1 → 2 → 3**, then stays at 3 | `Duel.PLAYER_FLOW`, `Main` Inspector → Balance |
| Rival (default) | **3 → 4 → 5**, then stays at 5 | `EnemyDef.flow_thresholds` (`data/enemies/*.tres`); Marco 2/4/5, Élodie and Bruno 2/3/4 |

---

## 2. Modifier list (11)

Card text uses `X` in place of a number. The number `X` = `amount` × the number of stacks.

### Common (8)

| Modifier | id | In-game text | Amount | Stack | Build tag |
|---|---|---|---|---|---|
| **Hot Pan** | `hot_pan` | Every Serve deals +X Pressure. | 3 | Yes | — |
| **Steady Hands** | `steady_hands` | +X Composure each time you place an ingredient. | 1 | Yes | — |
| **Encore** | `encore` | Every Serve: Mult ×1.25. Stacks multiply. | 0.25 | Yes | — |
| **Extra Burner** | `extra_burner` | After a Serve with a dish, +X Heat next turn. | 1 | No | — |
| **Prep Cook** | `prep_cook` | Draw +X card at the start of each turn. | 1 | No | — |
| **Crowd Favorite** | `crowd_favorite` | +X Hype on every Serve. | 10 | Yes | — |
| **Spice Whisperer** | `spice_whisperer` | Placing a SPICE ingredient gives the rival Spicy X. | 1 | Yes | `SPICE` |
| **Second Wind** | `second_wind` | After you win this duel, restore X Confidence. | 8 | Yes | — (run only: never offered to rivals) |

### Rare (3)

| Modifier | id | In-game text | Amount | Stack | Build tag |
|---|---|---|---|---|---|
| **Free Move** | `free_move` | Move a top card up to X times per turn. | 2 | No | — (never offered to Apis: no move on the Counter) |
| **Mise Master** | `mise_master` | Mise en Place also helps when your hand has only 1 ingredient. | 1 | No | — |
| **Plating Pro** | `plating_pro` | Filler cards (in no dish) give xX Quality. | 2 | No | — |

Icons: Hot Pan `heat`, Steady Hands `composure`, Encore `check`, Extra Burner `heat`, Prep Cook `draw`,
Crowd Favorite `hype`, Spice Whisperer `spicy`, Second Wind `confidence`, Free Move `arrow`, Mise Master `inspired`, Plating Pro `crown`.

---

## 3. How each modifier works

| Modifier | Apis (Combo Stack) | Rival (Stations) | Code |
|---|---|---|---|
| **Hot Pan** | Flat `3 × stack` Pressure after each Serve, outside Base × Mult (small next to a 100+ Serve) | Same | `Duel.serve_bonus` |
| **Steady Hands** | +`1 × stack` Composure per ingredient placed (Techniques do not count) | Same | `play_card` |
| **Encore** | Serve Mult × `1.25 ^ stacks` | Perfect Order multiplier `1.5 + 0.25 × stack` | `combo_score`, `Duel.perfect_mult` |
| **Extra Burner** | A Serve with at least one dish → +1 Heat next turn (one use per trigger) | After a Perfect Serve | `_do_combo_serve`, `_start_turn` |
| **Prep Cook** | Draw +1 above the hand size each turn | Same | `_start_turn` |
| **Crowd Favorite** | +`10 × stack` Hype per Serve, on top of each dish's Hype | Same | serve |
| **Spice Whisperer** | Placing a `SPICE` ingredient gives the rival Spicy `1 × stack` | Same | `play_card` |
| **Second Wind** | When the duel is won, `RunState.finish_duel` adds `8 × stack` Confidence to the run (capped at max) | Never offered | `Duel.win_heal` |
| **Free Move** | Not offered | The move-top-card allowance becomes 2 (the AI does not move cards) | `Duel._move_left` |
| **Mise Master** | Mise en Place (bad-luck protection) also triggers with ≤ 1 placeable ingredient in hand, max 1× per turn | Same | `Duel._mise_en_place` |
| **Plating Pro** | Filler cards on the Counter (in no dish) add their Quality ×2 to Base | Garnish Quality ×2 | `combo_score`, `Duel.dish_quality` |

---

## 4. Offers (pick 1 of 3)

**Chef's Flow** offers are made in `Duel._make_offer(side)`:

1. **Composition**: 2 Common slots + a 3rd slot (Rare 25%, Common 75%).
2. **Rarity pity**: after 3 consecutive offers without a Rare (`RARE_PITY`), the 3rd slot is guaranteed to be Rare.
3. **No duplicates** within one offer; **already-owned non-stackables** (run modifiers included) are not offered again.
4. **Never offered to Apis**: Free Move (Combo Stack), and anything in the duel's `player_no_offer`. The calendar puts
   **Second Wind** there on free days, where Confidence is full for every duel anyway (`Season.duel_opts`); in the
   Championship it is offered.
5. **Run only**: Second Wind is never offered to a rival.
6. **Build match**: a build = an ingredient tag with ≥ 3 cards in the deck. A tagged modifier (only Spice Whisperer,
   tag `SPICE`) only appears if the deck uses that tag; if one matches, it takes the first Common slot.
7. **Thin pool**: fewer than 3 candidates → filled from whatever remains. Empty → no offer, Flow still resets.

**Level-up** offers (`Season.level_up_offer`) draw 3 at random from the same pool with the same filters: no
non-stackable you own, no Free Move, no tagged modifier your deck does not use (`Season.deck_build_tags`).
Second Wind stays in: run modifiers carry into the Championship, where it heals after every won round.

UI flow for the player: the `FlowPick` overlay appears ±1.2 seconds after the Serve (after the dish reveal). While it
is open all actions are rejected with "Pick a modifier first." and HUD input is locked.

---

## 5. Rival & modifiers

- The rival picks automatically: `RivalAI.pick_modifier` takes the highest `RivalAI.modifier_value` for its profile.
  Apis's smart test bot uses the same function.

| Modifier | Value |
|---|---|
| Hot Pan | `amount × w_attack` |
| Steady Hands | `amount × 2.5 × w_defend × 2` |
| Encore | `amount × 10 × w_attack` |
| Extra Burner | 2.0 |
| Prep Cook | 2.5 |
| Crowd Favorite | 0.3 (1.5 for the player) |
| Spice Whisperer | `amount × 2 × w_debuff` |
| Free Move | 0.1 (1.0 for the player) |
| Second Wind | 0 for a rival; for Apis `8 × (0.2 + 0.6 × missing Confidence share)` |
| Mise Master | 1.5 |
| Plating Pro | `1.5 + hand size × 0.1` |

- Regular rivals at level 3+ start a duel with one random untagged modifier (`Season.rival`, `rival_modifier_level`).
- When the rival takes a modifier, the Turn Director shows a banner (e.g. **"TONY GOT / HOT PAN!"**) and the icon
  enters the rival's modifier row in the HUD.

---

## 6. HUD display

- The `PlayerFlow` / `EnemyFlow` rows in `scenes/ui/duel_ui.tscn`: FLOW pips under the Hype bar, then a modifier
  chip with an icon, stack count and tooltip (`ModifierDef.describe(stacks)`).
- The modifier-pick overlay (`FlowPick`) and the level-up screen in town: 3 choices, text from `ModifierDef.describe()`.

---

## 7. Adding or changing a modifier

**Changing numbers** (no code): open `godot/data/modifiers/<id>.tres` in the Inspector and change `amount`, `rarity`,
`stackable`, `icon`, `text` or `tag`.

**Adding a new modifier:**
1. Create a new `.tres` in `godot/data/modifiers/` with the `ModifierDef` script (copy an existing one). The `id` must be unique.
   `GameDB` loads every file in that folder and sorts them by `id`, so the offer order stays deterministic.
2. Code its effect in `duel.gd` with `mods(side, "<id>")`. For Apis, change **one** term of `combo_score`
   (Base, Mult, Link, Chain, Overcook, matching) so the live score preview stays readable (COMBO_STACK §2).
3. Add the AI value in `RivalAI.modifier_value`. Without it the modifier is worth 0 and nobody picks it.
4. If it only helps one build, set `tag` to the ingredient tag (for example `SPICE`).
5. Add a test in `godot/tests/sim.gd`, then measure with `tests/run_sim.gd` (whole runs) and `tests/combo_balance.gd`.

Note: `ModifierDef.describe()` replaces `X` in `text` with `amount × stack`. For Plating Pro, "xX" means "×2".

---

## 8. Balance notes

- A careful player gets about one Flow modifier per duel, plus one run modifier per level-up (2–3 by the Championship, `run_sim.gd`: level ~3.8).
- Known issues (audit 10 Dec): **Hot Pan** is a flat +3 next to Serves of 100+, so it is the weakest pick; **Encore**
  multiplies per stack, and as a run modifier it stacks with Flow Encores, so watch for snowballing in `run_sim.gd`.
- The rule-benders of COMBO_STACK §2 (Bread Basket, Mirror Plate, Fusion, Leftovers, Slow Cooker, Bigger Pan) are not built yet.
