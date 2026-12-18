# JUICE_PLAN.md — FINALE juice pass (17 Dec 2026)

Status: **everything built 17 Dec** (§6). Later the same day the title and town backdrops of §4 became the duel's
tablecloth and screens got a wipe: GDD §7 "One backdrop", "Changing screens". Owner doc for this pass; when a phase ships, its rules move into
`GDD.md` §4.5/§8 and `FX_MASTERPLAN.md`, and its row in §6 is ticked.

Request (playtest, 17 Dec): the victory / lose song must fade when the player clicks Continue; every card
should visibly rise while it is counted, then an energy ball forms and **each card attacks on its own** with its
share of the damage; the main menu gets a plain background with light ornaments; missing animations get added.

Rule for the whole pass: **presentation only.** No change to damage, cards, saves or balance.

---

## 1. What was checked

Measured on a real 7-card Serve (Sandwich + Toast + Omelette) and read from the code, 17 Dec.

| # | Finding | Where |
|---|---|---|
| 1 | Continue never changes the music. `menu` only starts in `_season_loop()` / `_gauntlet_loop()`, after results, card pick, level-up and (Gauntlet) the shops. The victory song is 20 s, the lose song 10 s; when it ends on its own, those screens are silent | `main.gd` `_on_result_button` → `_after_*_duel` |
| 2 | Music changes are not crossfades: the new song only fades in after the old one is gone | `audio.gd` `play_music` |
| 3 | A quick second change can leave a half-faded song playing, because the running fade is killed and that player is reused or forgotten | same |
| 4 | Cards do rise, but 16 px of 164 (10 %) for about a quarter of a second. Nothing stays changed after a card is counted | `duel_ui.gd` `_combo_countup` |
| 5 | The Serve takes **5.05 s to the damage**, then the result banner dims the table for another **1.9 s**. Adding two more steps on top would pass 8 s | probe |
| 6 | All the damage lands in one frame, while the banner covers it. "BAM!!" is drawn on top of the dish names | probe frames |
| 7 | Confidence bars jump to the new value. No drain, no trail | `_refresh`, `hp_bar.gd` |
| 8 | The score says 498, the banner says 486: the +12 weakness bonus is included without being shown | probe |
| 9 | The title draws the whole street behind the menu. The approved title page (`art/canvas/title.html`, 9 Dec) is a plain dark background: the game drifted from it | `town.tscn` `TitleStreet` |
| 10 | Buttons only swap color: no press, no lift. Town screens only fade in. Results show Tips and XP already finished | `ui.gd` `px_button`, `town_view.gd` |

---

## 2. Phase 1 — Music

- `Audio.play_music(key, fade := FADE)`: a true crossfade. Every fade starts from the player's current volume, and any
  player that is not the new one always ends stopped (findings 2, 3).
- Continue on the result box calls `play_music("menu", 0.8)` at once, win or lose, Season and Gauntlet.
  The victory / lose song fades out while the menu song comes in, so no screen is silent.
- New export `result_fade := 0.8`.

**Test:** `audio_check`: after Continue the old player is silent and stopped within 1 s; three changes in 0.1 s leave one song.

---

## 3. Phase 2 — The Serve

### 3.1 Sequence

| Beat | What the player sees | Now | Target |
|---|---|---|---|
| **Count** | Each card rises **36 px**, grows to 1.12 and **stays up**, lit, with its `+Quality`. Its note rings | 2.1 s | 1.1 s |
| **Dishes, Links, Chain** | All cards of that dish hop together and its bracket flashes; Mult goes up | 2.2 s | 1.4 s |
| **Total** | The total slams in on the chord | 0.5 s | 0.35 s |
| **Charge** | Light runs from every raised card into an **energy ball** over the Counter. It grows with the damage; the table dims a little | — | 0.5 s |
| **Attack** | Cards strike **one at a time**, left to right: card lunges, the ball fires a bolt with that ingredient's icon, it hits the rival, `-N` pops, the bar drops by N, the next hit note is higher. The ball shrinks each time | — | 7 × 0.16 s |
| **Last hit** | The strongest feedback: hitstop, shake, total number. Cards fly to the discard pile | 0.45 s | 0.5 s |
| | **To the last hit (7 cards)** | **5.05 s** | **about 5.0 s** |
| | Small Serve (3 cards, 1 dish) | about 2.7 s | about 2.5 s |

- The result banner no longer covers the table: dish names and the formula show as a short note over the rival's tray after
  the last hit, and the dimming goes away. That saves the 1.9 s after the hit.
- Holding the mouse or Space still runs everything at ×3.

### 3.2 Splitting the damage

A card's share = (its Quality + its part of each dish base it belongs to) ÷ total Base. Shares are rounded so they
always **add up exactly** to the real hit. Worked example, Base 36 × 13.5 = 486:

| Bread | Beef | Tomato | Bread | Butter | Egg | Onion | Weakness | Total |
|---|---|---|---|---|---|---|---|---|
| 54 | 68 | 54 | 95 | 99 | 58 | 58 | +12 | **498** |

The two cards that Link two dishes hit hardest, so the animation also teaches why Links are good.

- Weakness (and any flat Serve bonus) is its own last green bolt, which fixes finding 8.
- The rival's Composure absorbs the first hits: those show blue numbers and drain the shield first.
- Less damage than cards: cards with 0 stay down and do not attack.
- The last needed hit empties the bar; remaining bolts still land as overkill, then the KO plays.

### 3.3 Special cases

- **Signature Dish:** no split. The ball charges, then the existing cutscene plays and lands one giant hit.
- **Burnt:** grey ball, weak bolts.
- **Rival Serves:** one bolt from their tray to Apis. Not split: their turn must stay short.
- **FX Quality Low / Reduce Flashing:** same beats, half the particles, no flashes.

### 3.4 How it is built

- `Duel.hit_shares(side, score) -> Array[int]`: pure, testable, does not change the duel.
- New scene node `ServeFx` in `duel_ui.tscn` (`scripts/ui/fx/serve_fx.gd`): the ball and 10 pooled bolts. All times,
  sizes and lift are `@export`.
- `duel.serve()` still runs **once**, after the last bolt. Until then the bar shows a *preview* value, so the rules,
  saves and tests are untouched. `FxDirector` must not fire its big-hit cue a second time at that moment.
- Ball and bolts are drawn in code on the 3 px grid: no AI art, no new download. They are prewarmed like other FX.

**Test:** shares sum to `hit` for 500 random Counters (headless); `ui_drive`: the bar drops in steps and ends on the
real value; `combo_sim` results unchanged; Web build stays at 60 fps during a 9-card Serve.

---

## 4. Phase 3 — Main menu

- Remove `TitleStreet`. Background: one flat dark plum-brown.
- Ornaments, all within about 6 % brightness of the background so they never compete with the buttons:
  - a sparse pattern of small kitchen icons (whisk, spoon, pan, egg, chili) that drifts slowly,
  - the pattern fades out in a clear column behind the logo and buttons,
  - thin gold corner brackets, like a menu card, and a few slow steam wisps along the bottom.
- Logo: gold letters on the plum ribbon, as in the approved `title.html`.
- **One** gold button: Continue when a run is saved, else Gauntlet. The others use the tan button, so the eye knows
  where to go. Now every button is equally loud.
- Intro: ribbon unrolls, letters drop one by one, buttons rise in order (0.7 s, any click skips it).
- `art/canvas/title.html` is updated first as the look reference, then the Godot nodes in `town.tscn`.

**Test:** screenshots at 1920×1080, 1366×768, 1024×640 and 3440×1440; brightness check on the canvas page.

---

## 5. Phase 4 — Missing animations

In order of how often the player sees them. Each is small; work stops wherever time runs out.

| # | What | Animation |
|---|---|---|
| A | **Confidence bars** | Smooth drain with a pale trail that catches up; small shake on loss; green sweep on heal |
| B | **Every button** | Lifts 3 px on hover, squashes on press. Hooked up once for all buttons (like the click sound in `Audio`), so no screen is missed |
| C | **Results** | Title drops in, Tips count up, XP bar fills, LEVEL UP pops |
| D | **Town screens** | Cards and buttons rise in one after another instead of a plain fade |
| E | **Heat, Hype, Composure** | Pips pop when spent or gained; Hype fills smoothly; shield bumps |
| F | **Buying in shops** | Card flies to the Deck counter; Tips count down; "can't afford" shakes |
| G | **Menu Board** | A ticket that becomes ready swings and shines; served tickets get stamped |
| H | **Ante and Bracket** | Beaten table gets a stamp, the marker moves to the next one |
| I | **Chef's Flow pick** | The chosen card flies to its slot, the others drop away |

---

## 6. Order and cut line

Entries close **18 Dec 23:59 PT = 19 Dec 14:59 WIB**.

| Step | Work | Risk | Done |
|---|---|---|---|
| 0 | Deploy the current build once as a safety net (user) | none | |
| 1 | Phase 1 Music | low | ✅ |
| 2 | Phase 2 Serve, with 4A (bars) because the attack needs it | **highest**: touches the core moment | ✅ 5.1 s measured for 7 cards |
| 3 | Phase 3 Main menu | low | ✅ without the steam wisps; the pattern and corners are now the shared tablecloth |
| 4 | 4B, 4C, 4D; from 4E the Heat pips and shield, from 4F the Tips chip | low | ✅ |
| 5 | 4E to 4I: the rest (`juice_drive` checks them) | low | ✅ |
| 6 | New Web export, playtest, deploy | — | |

Each step is merged to `main` on its own after `run_tests.ps1 -Quick`, so it can ship without the next ones.
`serve_countup = false` on DuelUI still skips the whole Serve sequence if something goes wrong late.

Not in this pass: balance, new cards, Endless Ante, boss music.

## 7. Decided

Attack style (user, 17 Dec): **energy bolts with the ingredient's icon** (cards stay readable and it is light on the Web),
not **the cards themselves flying at the rival** (more literal, but large sprites cross the rival's tray and Menu Board).

## 8. Playtest additions (19 Dec, built)

- **Tip focus:** a Coach tip darkens the screen around it (soft hole over the ringed piece) and muffles the music
  (low-pass 650 Hz, -7 dB); it holds 1.5 s between tips, Skip tips ends it. `Focus` exports on Coach, constants in `audio.gd`.
- **On Fire warning:** red pulse on the screen edges (`%EdgeWarning`) and the unused "Timer running out warning" SFX once.
- **Last Heat:** the last flame blinks while Heat is 1, and the cooking bell at pitch 1.6 dings once as Heat drops to 1.
  Sounds, levels and blink speed: `Warnings` exports on DuelUI. Details in GDD §4.4 and §7.
