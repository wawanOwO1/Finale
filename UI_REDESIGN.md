# FINALE — UI Redesign v2 (Grand Design)

> Status: **v1.0, approved for execution, 6 Dec 2026.**
> **Direction change (user, 6 Dec):** the duel moves to the **Combo Stack** model ([COMBO_STACK.md](COMBO_STACK.md)): top-down, one long Counter, Base × Mult scoring. Layouts B (§4.4) and C (§4.6) and the station modes (§4.5) are **superseded** and stay as reference only. **Hold Phases 2–6**; they get rewritten around mockup layout D (COMBO_STACK §3). Phase 1 can start.
> **Implemented (7 Dec): layout D in the game.** `scenes/ui/duel_ui.tscn` now uses the mockup D positions: dark table, rival slab + intent bubble + "Short dishes" tray, the pass band with the `Base × Mult = damage` slot (`%ComboBase`, `%ComboMult`, `%ComboScoreText`), player slab, Counter tray (cards 120×164, `%CounterMarks` draws the dish brackets + Link circles, `scripts/ui/hud/counter_marks.gd`), the vertical 12-segment Overcook meter (`%OvercookBox`, `scripts/ui/hud/overcook_meter.gd`), the bell with its cost badge, piles + END on the right. Serve plays a Balatro-style count-up first (DuelUI exports under "Serve count-up"; hold mouse/Space = ×3).
> Visual reference: [`art/ui_redesign/finale_ui_v2.html`](art/ui_redesign/finale_ui_v2.html) (open in a browser; tabs: Duel, Components, Street, Screen flow, Audit). Hash shortcuts: `#duel-a-s3`, `#duel-b-p-s3`, `#duel-c-s3` (`-b`/`-c` = layout B/C, `-p` = Pure cards, `-sN` = step). `?t=0.75` freezes the step at that point for screenshots.
> Supersedes the HUD/layout parts of [ART_DIRECTION.md](ART_DIRECTION.md) §1–§2 and GDD §7 where they conflict. Gameplay rules (GDD §4) do **not** change.
> Executor: this document is written so that a Sonnet session can implement it phase by phase (§10). Do not start a phase until the user approves the mockup for it.

> **17 Dec:** the Street (§7.2) and all painted backdrops are out of the game: every screen uses the duel's tablecloth in its own color, the hub is a menu (GDD §5.2, §7).

---

## 0. Goals

1. **Tidy above all.** One spacing scale, one safe area, one type scale, one button family. Nothing touches a screen edge.
2. **Readable.** No text below 20 px at 1920×1080. Tooltips and rival notifications are the first things fixed.
3. **One visual language.** Every UI asset is vector, drawn from code (StyleBox, `_draw()`, or SVG written by hand/code). Then one pixel post-filter goes over the whole frame. No more AI-generated pixel PNGs mixed with flat UI.
4. **Head-to-head duel.** Top-down orthographic table: the rival's kitchen on top, yours at the bottom, a divider in the middle. Rival moves are **seen** (a card back flies to a station and flips), not read from text.
5. **No characters on the table** (layout A). The duel uses portraits in diamond badges only. The 3D stage, chef models and the 2D crowd backdrop are not part of the duel screen anymore. Layout B (§4.4) brings the existing **2D chef rig** back in two framed boxes (rival stage, player box); still no 3D stage and no crowd.

References given by the user (structure and feel only, nothing copied):

| Ref | Taken | Not taken |
|---|---|---|
| 1 — portrait mobile card battler with two mirrored grids | Flat top-down board, rival half on top / player half at the bottom, a horizontal ribbon in the middle, portraits in corner badges, energy gems | Its characters, art, frames, portrait orientation, its grid of 9 |
| 2 — medieval 3×3 card duel | Rival hand visible as **card backs** with a count, rival portrait at the top, played cards readable on the board, clean flat table | Its card frames, its grid, its rules |
| 3 — HUD/icon sheet | Shape language: dark slabs with thin bevels, diamond alert badges, round ringed icon buttons, square item tiles, labeled bars | Its icons, its grunge texture, its grey palette |

---

## 1. Audit summary (what is wrong today)

Captured from `tests/ui_drive.gd` and `tests/season_drive.gd` at 1600×900, plus `duel_ui.tscn`, `town.tscn`, `pal.gd`, `ui_theme.tres`. Full table with directions is in the mockup's **Audit** tab.

**Critical**
- C1. **Rival kitchen is invisible.** `RivalKitchen` exists in `duel_ui.tscn` but the player never sees the rival's stations or hand; during the rival turn the only feedback is a `...` bubble and a banner.
- C2. **Composition.** The pass backdrop (crowd, pots, string lights: `assets/ui/pass/bg/*`) uses the top ~40% of the screen for zero gameplay information. The hand overlaps the stations; tooltips overlap the bells.
- C3. **Text too small.** Theme default is 17 px; many labels are 12–14 px (HOME/WEAK chips, "NO RECIPE MATCHED", modifier card text, almanac tags, Clear button). At the 1600×900 window that is 10–12 px real, and illegible after pixelation.
- C4. **Tooltips.** Up to three separate keyword panels stack and collide with "CLANG!", the "Improvised Dish" toast and the "Drag a card to play it" hint. There is no placement rule.
- C5. **Four art languages at once:** generated pixel PNGs (table, bells, frames, street), flat code UI (red header banners, flat buttons), white SVG icons, cartoon 2D chef rigs.
- C6. **No safe area.** The player badge sits ~24 px from the left edge, END ~20 px from the right, the grid/almanac buttons touch the top-right corner, the town top bar is at 20 px. Every screen uses different margins.

**Important**
- I1. Generated HUD pieces read badly at HUD size (bell, heat flame, hp frame, hype segments, order-ticket paper, cutting boards). Draw and Discard piles share one silhouette.
- I2. Station stack: old cards are 12 px name ribbons; Clear is a tiny grey button; the ticket's next step is not obvious.
- I3. Rival HUD cluster: small diamond + small bar + 12 px chips with "?" icons; damage numbers spawn in the crowd, far from the bar they hit.
- I4. Hand: cards are cut by the bottom edge, names hidden by neighbours.
- I5. Town screens: empty "VENDOR" placeholder, cropped lobby portrait, half-empty results panel, a floating Continue button, top-bar chips of different heights and gaps.
- I6. Five button styles with inconsistent states.
- I7. Street: perspective background with a centre vanishing point plus horizontal labels, so the signs look skewed; no hover affordance.

**Polish**
- P1. Flow pick modal text 14 px. P2. Almanac tags ~11 px and an empty detail pane. P3. "TONY'S TURN" banner is tilted, low contrast, and covers the stations.

---

## 2. Design tokens

All numbers are at the **design resolution 1920×1080** (`project.godot` already uses `canvas_items` stretch + `expand`). Put the tokens in **one place**: extend `scripts/ui/pal.gd` (colors) and add `scripts/ui/tokens.gd` (`class_name Tok`, constants only) for spacing/type/sizes. Theme values go into a new `assets/ui_theme_v2.tres`.

### 2.1 Safe area and grid
| Token | Value |
|---|---|
| `SAFE_X` | 64 (left and right) |
| `SAFE_Y` | 48 (top and bottom) |
| Safe rect | x 64…1856, y 48…1032 (1792×984) |
| Gutter | 32 between columns and zones |
| Side columns | 280 wide (left: portraits/panels, right: system/piles/End Turn) |
| Centre column | x 376…1544 (1168 wide) |

Every Control is anchored to a `SafeArea` MarginContainer (or computes from `Tok.SAFE_*`), never to the raw viewport edge. On ultrawide windows (`expand`) the safe rect grows with the viewport; side columns stay pinned to the safe edges and the centre column stays centred.

### 2.2 Spacing scale
`4 · 8 · 12 · 16 · 24 · 32 · 48 · 64`. Panel padding: 20 (tooltip), 24 (modal), 16 (station tray). Gaps between siblings: 12 (cards in hand), 16 (chips, top bar), 32 (zones).

### 2.3 Type scale (one family)
Font: **Pixelify Sans** (Google Fonts, SIL OFL 1.1: bundle the `.ttf` in `assets/fonts/` together with `OFL.txt`). Weights used: 500, 600, 700. `subpixel_positioning = 0`, antialiasing on (the post-filter does the pixel look).

| Token | px | Use |
|---|---|---|
| `T_DISPLAY` | 52 | Turn banner, big announcer words (announcer keeps its own bigger sizes) |
| `T_H1` | 36 | Damage numbers (56 for floaters), screen titles in town |
| `T_H2` | 30 | Portrait names, tooltip title |
| `T_H3` | 24 | Card names (hand), keyword titles, chip numbers, buttons (32 for 88-tall buttons) |
| `T_BODY` | 22 | Tooltip body, notification body, modal body |
| `T_SMALL` | 20 | Labels, card effect line, station card name, Serve label |
| `T_MIN` | 20 | **Hard floor.** Exceptions only on cards where space forces 17–18 (ticket step names, long effect lines). Add a debug check that warns on any Label below 17. |

### 2.4 Colors (extend `Pal`)
Warm charcoal table, cream cards, three accents. Keep the existing `Pal.TAG` type colors.

| Token | Hex | Use |
|---|---|---|
| `TABLE` | `#2a201b` | Duel background |
| `TABLE_LINE` | `#231a16` | Plank lines |
| `PASS` | `#17110e` | Divider band, chip backs |
| `SLAB` | `#2e231d` | Panels |
| `SLAB_2` | `#3a2c24` | Secondary slabs, ghost buttons |
| `SLAB_LINE` | `#5c4231` | Panel rim |
| `RIM_DARK` | `#140e0b` | Outlines, button lips, bar wells |
| `CREAM` | `#f6ead2` | Text on dark, card banners |
| `PAPER` | `#efe0c2` | Order ticket |
| `INK` | `#1a120d` | Text on light |
| `MUTED` | `#c9b8a3` | Secondary text |
| `GOLD` / `GOLD_DARK` | `#f2b632` / `#a8741c` | Primary buttons, highlights, tooltip rim, "next step" |
| `RED` / `RED_DARK` | `#d8342c` / `#8f1f1a` | Danger, rival side, damage to rival, card back |
| `TEAL` / `TEAL_DARK` | `#2f8f8a` / `#1d5c59` | Cost gems, counts, nav buttons |
| `BLUE` | `#3f7fae` | Composure, player side tint |
| `GREEN` | `#4d9a4a` | Player Confidence bar, checks |
| Side tint | player rim `#3d6f8f`, rival rim `#8a3a2f` | Station trays |

### 2.5 Shape and depth
- Corner radius: 12 panels, 10 buttons/cards, 6 small chips/ticket.
- Rim: 3 px (`SLAB_LINE` or side tint). Outline on art: 3 px `RIM_DARK`.
- Elevation: one drop shadow only, offset (0, 6), black 45%, no blur. Buttons get a 6 px "lip" in their dark tone instead of a shadow; pressed = content moves down 5 px.
- Top light edge: 4 px of `rgba(255,230,190,.08)` along the top inside of every slab.

---

## 3. Render pipeline: vector first, pixel filter on top

```
CanvasLayer  0  Table + all duel/town UI (vectors, fonts)        ← filtered
CanvasLayer  5  PixelPost: full-screen ColorRect, screen-reading shader
CanvasLayer 10  Overlay text: tooltips, toasts, modals, announcer ← NOT filtered (optional, see below)
```

- **PixelPost** is a new node in `scenes/main.tscn` (not spawned from code): `CanvasLayer` (layer 5) → `BackBufferCopy` (full screen) → `ColorRect` (full rect, `mouse_filter = IGNORE`) with `assets/shaders/ui_pixelate.gdshader` (new, `canvas_item`): sample `SCREEN_TEXTURE` at a grid of `pixel_size` (snap UV to cell centre), optional `color_levels` posterize, optional `vignette` and mild `barrel` distortion (lens). All `@export`/uniforms visible in the Inspector, default `pixel_size = 2`, `color_levels = 0 (off)`, `barrel = 0.0`, `vignette = 0.25`.
- Factor **2** (960×540 grid) is the default: text at 20 px stays readable. Factor 3 is the "chunky" option for screenshots/trailers. The mockup's Filter buttons (Off/×2/×3) show the difference.
- **Overlay text layer** (layer 10) is above the filter so long text is always crisp. Because it uses the same pixel font, the style still matches. If the user prefers everything filtered, set the overlay layer to 1: no other change is needed.
- The `P` key keeps toggling the filter (today it toggles `stage.pixel_post`).
- The old 3D `stage.tscn` pixel post stays only for cut-ins that still use 3D (if any remain); the duel no longer renders the 3D stage behind the HUD.

How vectors are made:
- **Panels, buttons, chips, bars, tickets:** `StyleBoxFlat` (corner radius, border, shadow) in `ui_theme_v2.tres`, plus small `@tool` Controls with `_draw()` for shapes StyleBox cannot do (diamond badge, segmented bar, bell button). `scripts/ui/hud/*` (`DiamondBadge`, `HpBar`, `SegBar`, `HudPanel`) are the starting point: restyle them with the tokens, do not replace them.
- **Icons and food art:** SVG files written by code/hand in a flat style (3 px dark outline, 2–3 flat fills, one light highlight), stored in `assets/vector/icons/` and `assets/vector/food/`. Import as textures at 2× their display size (`svg/scale = 2`). They replace `assets/pixel/icons/*`, `assets/pixel/card_art/*`, `assets/pixel/dishes/*` and the white `assets/icons/*.svg` (one icon set only).
- **Card back, portrait frames:** drawn in `_draw()` or SVG, no PNG.

---

## 4. Duel screen layout (1920×1080)

Seen straight from above; no perspective anywhere. See the mockup **Duel** tab, step 1 with "Safe area & grid" on.

| Zone | Rect (x, y, w, h) | Contents |
|---|---|---|
| Rival panel | 64, 48, 280, 344 | Diamond portrait 128 (centre 204,132) · name `T_H2` · title `T_SMALL` MUTED · Confidence bar 240×32 · status chips row (72×40 each, gap 12): Composure, statuses, **hand count** |
| Rival hand | 376, 48, 1168, 112 | Card backs 76×104, overlap step 52, slight fan (±0.06 rad), centred at x 960 |
| System + rival piles | 1576, 48, 280, 344 | Almanac + Settings icon buttons 64 (right-aligned) · rival deck/discard back 56×76 with "Deck N / Discard N" `T_SMALL` |
| Rival stations | 376, 176, 1168, 216 | Two station trays 560×216, gap 48 |
| **The pass** (divider) | 64, 416, 1792, 72 | Dark band with 3 px gold lines top/bottom. Turn banner lives here. Centre slot 320×52 **reserved, empty** (user will decide: score, round, timer…). Small side labels "Tony" / "You" |
| Player panel | 64, 512, 280, 520 | Portrait 128 · name · Confidence bar · Heat pips (3 × 40) · Composure chip · Hype (10 segments, 240×22) · Chef's Flow pips · modifiers row |
| Player stations | 376, 512, 1168, 216 | Same trays as the rival, blue rim |
| Hand | 376, 760, 1168, 272 | Cards 176×244, gap 12, top at y 788, centred. 6+ cards start to overlap (step shrinks to fit 1168). Never below y 1032 |
| Piles + End Turn | 1576, 760, 280, 272 | Draw 112×140 and Discard 112×140 slabs (different icons: deck vs bin) with count badges 40 · End Turn 280×88 Danger button at y 944 |

### 4.1 Station tray (560×216)
- Tray slab, padding 16, rim in side tint.
- **Order Ticket** 136×184 at (16,16): red top strip, dish name `T_SMALL` 700, divider, up to 5 step rows (30 px each: 26 px type-colored icon tile + name 17 px), done = green check + muted name, next step = gold outline (player side only). Off-track = "???"; complete = PERFECT / COOKED stamp (rotated −0.25 rad, red, 22 px).
- **Stack** from x 168: older cards as **strips** (44 px visible slice of a 120×164 card: type-colored icon tile + Quality), the newest card fully visible as **station card** 120×164 (name 20 px, art, ★ Quality 28 px, gold frame when it can be dragged). Strip step = `min(44, 176/(n-1))` so 6–7 cards still fit.
- **Serve bell** button Ø68 at (tray right − 56, centre − 14), cost badge (30×28, red, "1") on its top-right, label "Serve" `T_SMALL` below. Disabled look when Heat = 0 or already served this turn.
- **Clear**: becomes an icon button (bin, Ø44) under the ticket's bottom-right, `T_SMALL` tooltip "Clear (uses the move)". No more grey text button.
- Empty station: dashed 120×164 outline with "Drop here" (player) / "Empty" (rival).
- The rival tray is **not rotated**; all text stays upright.

### 4.2 Hand cards (176×244)
Keep the current card v3 structure (`card_view.tscn`) but rebuild the skin with vectors: type-colored rim 6 px, dark body, cream name banner (24 px, 20 px if the name is wide), cost gem Ø44 teal with 28 px number, art window 156×104 in type color with the vector food art, type diamond, ★ Quality 36 px, effect line 20 px (17 px floor for long lines). Technique cards show the effect in gold 24 px instead of Quality. Signature card: gold rim + subtle shimmer.

### 4.3 What leaves the duel screen
`BgStallFrame`, `BgStringLights`, `BgTable` (and the 3D `Stage`'s visible role in the duel), the crowd silhouettes, the floating Venue label at the top, the `Rival` PanelContainer at the top (its contents move into the rival panel), `PixelButton` (replaced by the Settings menu + `P` key). The 3D chefs and stage can stay in the project for the VS/cut-in scenes until those are redone.

### 4.4 Layout B: three columns (candidate, compare with A)
The user's own sketch (video brief, 4 Dec): the rival on the left with our stations under them, our hand as a big flat grid on the right. Same tokens, same components, same safe area as A. Mockup: Duel tab → `Layout: B`.

| Zone | Rect (x, y, w, h) | Contents |
|---|---|---|
| Rival box | 64, 48, 796, 480 | Header row: name `T_H2` + title `T_SMALL` MUTED, status chips right-aligned (Composure, statuses, **hand count**). Confidence bar **748×40 full width** at y 116. Stage 764×340 at (80,172): simple flat backdrop (wall + counter, placeholder until replaced) with the rival's 2D rig standing left of centre |
| Rival pop-up slot | 628, 228, 176, 244 | Inside the stage, right beside the rig. Empty and invisible when idle (no outline) |
| Station panel | 64, 560, 796, 472 | **Info strip** 764×72 at (80,576), four cells split by 2 px rules: **Heat** (3 pips) · **Deck** · **Discard** · **Composure**. Label 18 MUTED, value 26. All "my resources" live here and nowhere else. Then two stations 374×352 at (80,664) and (470,664) |
| Station (B) | 374×352 | Label "Station N" 20 blue, stack area at (16,58) 342 wide, **Serve button inside the station** 342×80 at (16,248): bell icon + "Serve" 30 + Heat cost badge. Disabled (`#4a3c33`) when the station is empty or Heat = 0 |
| Deck panel | 892, 48, 964, 984 | Hand grid + player Confidence bar + side strip, split by a 2 px rule at x 1500 |
| Hand grid | 924, 112, 560, 764 | **3×3 grid** of 176×244 cards, gap 16 (step 192 × 260). Hand stays **5 cards**: fill row-major, the 4 unused cells are **completely empty** (no outline, no hint). Same draw/discard/rotation logic as today; only the arrangement changes from fan to grid |
| Player Confidence | 924, 908, 560, 40 | Bar, value centred. Fallback if space gets tight: number only ("88 / 100") |
| Side strip | 1516, 48, 324, 984 | Pause button Ø64 top-right (only system button in the duel). **Tooltip slot** 324×440 at y 152. Turn label ("Turn 3" / "Tony's turn") 22 MUTED at y 604. End Turn 292×88 at y 628. Player box 292×272 at y 744: 2D rig + name plate "APIS" |

Behaviour that differs from A:
- **Rival has no visible stations and no visible hand.** Every rival draw/place shows as a card that **rises from the bottom edge of the stage** into the pop-up slot (frame-in, clipped by the stage, 0.5 s ease), stays readable, then sinks back. Hand count chip updates. When the rival serves, a **dish card** rises in the slot, then flies across to the player box; damage number on the player's bar, player rig shakes.
- **Hover** lifts the card 12 px with a gold rim, no scaling (the grid must not shift). The tooltip **always** appears in the fixed tooltip slot, never beside the card.
- **Drag** takes the card out of its grid cell (the cell becomes empty) and drops it on a station.
- **Serve** button belongs to its station; the dish flies from the station to the rival rig, damage on the rival bar, rival rig shakes.
- **Turn banner** is a full-width strip 96 high centred at y 540 (layout B has no pass).
- **Rival bubble** comes out of the rival rig inside the rival box (§6.3 rules otherwise unchanged).
- Characters: reuse the existing 2D chef rig (`chef_portrait.tscn` / chef rig scenes), no new character art. Polish later only swaps the rig.

### 4.5 Station modes: Ticket vs Pure cards (candidate, compare)
Applies to both layouts. Mockup: Duel tab → `Station: Ticket | Pure cards`.

**Ticket** = §4.1 as written (Order Ticket beside the stack).

**Pure cards** = the station shows **only the ingredient cards**, nothing else:
- No ticket, no dish name, no progress pips, no right/wrong marks. Cards sit side by side as full 120×164 station cards, step `min(128, (area_w − 120)/(n − 1))` (area 444 in A, 342 in B). Cards in a wrong order look **normal**: the signal is simply that nothing transforms.
- **Free-form recipes** (user decision, option a): a station has no target. Whatever known recipe the stack completes is the dish. The engine already works this way: `RecipeMatch.ticket()` picks the closest known recipe and `RecipeMatch.in_order()` defines Perfect Order, so this mode is a presentation change, not a rules change (except combo break, below).
- **Hand hints stay**: a hand card that continues a known recipe on a station (`RecipeMatch.accepts_next`) gets a green glow (`#5fd068`, blur 30) and a badge Ø32 with the station number (① ②), drawn on the dark strip of the card's art window at (26 + 36·i, 146). Empty stations do not light anything (too noisy).
- **Transform** when the stack completes a recipe in order. Beats follow the user's reference GIF (card reveal with NEW). Fractions are of the first-discovery length (≈ 3.9 s):
  1. **Charge** (0–8 %): a gold light runs around each station card's rim (dash trace, 14 px glow) and a white sheen sweeps across it.
  2. **Lift + merge** (8–18 %): cards rise toward the camera (×1.15) and slide to the stack centre, fading into **one gold card back**.
  3. **Flip with smear** (18–24 %): scale.x 1 → 0 → 1 while growing to ×1.5, with a gold light wedge trailing behind; the face is the **dish card** (120×164, gold frame, dish name, vector dish art, ★ total Quality).
  4. **Sheen + burst** (24–36 %): diagonal sheen over the face, 18 radial rays (rotating slowly), square gold sparks flying out.
  5. **NEW hold** (26–85 %, first discovery only, `Almanac.discover_recipe` returned true): the rest of the screen dims to 45 %, a warm halo stays behind the card, pill **NEW!** above it, and a **recipe panel** 320×196 slides in beside it: "NEW RECIPE", dish name 30, ★ Quality, the ingredient order as icon tiles with arrows, "Saved to the Almanac". Click skips to the settle.
  6. **Settle** (85–100 %): dim and panel fade, the card shrinks back to ×1 into the station and waits; **Serve stays manual**.
  - Known recipe: beats 1, 3 and 4 only, ≈ 0.6 s, no dim, no panel. Never blocks input outside the first-discovery hold. Durations `@export` on the station view.
  - Art direction: same beats as the reference, but **warm gold** and simple vector shapes (rays, rings, square sparks), no purple, no particle soup, so it stays readable under the pixel filter.
- **Toppings / combo break** (user decision): a finished dish still accepts cards. A card that **fits** the dish adds a bonus. **Fit rule (decided):** same cuisine. Ingredient cards carry no cuisine field; cuisine lives on `RecipeDef`. So a topping fits when it satisfies a requirement (`RecipeMatch.fits`) of at least one known recipe whose `cuisine` equals the finished dish's cuisine. HOME dishes accept HOME-recipe ingredients. Bonus: **Quality +1 per fitting topping** (`@export` cap, default +2). Show it as a small gold "+1" on the dish card. A card that does **not** fit breaks it: the dish card shakes red (0.3 s), bursts back into the raw cards plus the new one, and a red pill **"COMBO BREAK!"** pops over the station centre (fades after ~1 s). **Rules change:** today anything after the last step is *Garnish* and never breaks Perfect (`RecipeMatch.in_order`). This needs a GDD update and a balance check before UI work.
- **Rival uses the same pattern**: in layout B the rival's cards pop up one by one beside the rig and transform into the dish card the same way before the serve.

### 4.6 Layout C: top-down with one zoned kitchen (candidate, compare with B)
User idea (6 Dec): the station works like a real kitchen. Cooked ingredients go on the stove, raw ones on the cutting board. Mockup: Duel tab → `Layout: C` (hash `#duel-c-sN`). Steps: overview, hover, drag, **wrong zone** (branch), combo break (branch), serve, modifier pick, rival turn, rival play, notification, rival serve.

User decisions:
- **One kitchen, one dish** per side (replaces the 2 stations).
- **Two zones**: **Stove** = cooked (PROTEIN, FAT, SAUCE). **Board** = raw prep (VEGGIE, CARB, DAIRY, SPICE). TECH cards have no zone.
- **Zones replace order**: Perfect Order is gone. A dish is Perfect when all its ingredients sit in their own zone.
- **Wrong zone is allowed, with a penalty**: the dish still forms but is not Perfect (no Perfect multiplier).
- Stations are always Pure cards in C (no ticket).

Layout (1920×1080; same table, pass, rival panel, player panel and right column as A):

| Zone | Rect (x, y, w, h) | Contents |
|---|---|---|
| Rival kitchen | 376, 176, 1168, 216 | Same as the player kitchen, rival rim `#8a3a2f`. Rival cards are visible, so the zones hint at the rival's next dish |
| Player kitchen | 376, 512, 1168, 216 | Slab, blue rim. Stove zone, Board zone, Serve bell (centre x 1488) with Heat cost badge |
| Stove zone | 392, +12, 456, 192 | Dark steel `#26292c`, three faint burner rings under the card slots. Label column 52 wide: flame disc + vertical "STOVE" 18. Cards from x 448, area 392 wide (3 cards at 128 step) |
| Board zone | 864, +12, 560, 192 | Wood `#b98a5a` with grain lines. Label column: knife disc + vertical "BOARD" 18. Cards from x 920, area 496 wide (4 cards) |
| Dish spot | 796, +26, 120, 164 | Where the finished dish card rests, over the zone split, until Serve |

Behaviour:
- **Zone badge on every ingredient card** (hand and drag): disc Ø34 at the card's (26, 146), flame on dark for Stove, knife on cream for Board. This is how the player learns where things go; the Almanac shows the same badges.
- **Hand hint**: a card that would complete or continue a known recipe with what is already in the kitchen (unordered subset match) gets the green glow from §4.5.
- **Drag**: the card's own zone gets a green glowing rim, the other zone an orange dashed rim (allowed, penalty). Empty zones show a dashed slot "Cook" / "Prep".
- **Dish forms** when the kitchen holds exactly one known recipe's ingredients (any order, any zone split). In the right zones: the full §4.5 transform, cards lifting from both zones into the dish spot. The recipe panel shows ingredient tiles joined by **+** with small zone badges instead of order arrows.
- **Wrong zone**: the card lands normally, gets a red ✕ disc (top-right) and a short red pill "Wrong zone". When the dish forms, it plays a short version (cards slide together, grey burst, dish card with a **grey frame**) and an orange pill **"COOKED · no Perfect"**.
- **Combo break / toppings**: as in §4.5. On a break, every card returns to the zone it was placed in.
- **Rival play**: the card back flies to the right zone of the rival kitchen and flips there.

Rules impact (if C is picked):
- `RecipeMatch.in_order` is replaced by a zone check. Each card gets a zone from its tag (a mapping table in one place, `@export` on a resource), and `Duel` stores a zone per placed card.
- Two stations become one kitchen. This roughly halves parallel dishes, so Heat, hand size and rival pacing need a balance pass (`run_balance.gd`).
- The GDD needs the zone rule written before any UI work. Phase 2 (combo rules) grows to include it.

---

## 5. Components (mockup **Components** tab)

| Component | Size | States / rules |
|---|---|---|
| Portrait badge | diamond, half-diagonal 64 (128) | player blue fill, rival red fill, gold 6 px rim. Inside: the 2D rig portrait (`chef_portrait.tscn`) clipped to the diamond |
| Confidence bar | 240×32 (300×32 in sheets) | well `#120c09`, fill GREEN (player) / RED (rival), value text centred `T_SMALL`-ish 24, 3 px `RIM_DARK` outline, damage = white flash + shake 4 px |
| Hype bar | 10 segments, 240×22, gap 4 | GOLD on, well off. Full → whole bar pulses |
| Heat pips | Ø40 × 3, gap 8 | on: red disc + gold flame; off: well + dark flame |
| Status chip | 72×40 | `PASS` back, 2 px colored rim, icon 22 left, number 24 right. Hover → tooltip |
| Alert diamond | 56 | dark fill, colored rim + glyph (gold "!", blue "i", red "!") for intents/warnings |
| Button Primary / Danger / Ghost / Teal | h 60–88, w ≥ 200 | lip 6 px; hover = 4 px cream outline; pressed = −5 px lip; disabled = `#4a3c33` + muted text. Label 24–32 px 700 |
| Icon button | Ø64–72 | `SLAB` fill, 4 px rim (`SLAB_LINE`, GOLD on hover), icon 32 |
| Keyword tag | h 52 | `PASS` fill, GOLD rim, icon + 22 px text |
| Tooltip | w 380–440 | see §6.2 |
| Rival bubble | 400×104 | CREAM fill, 4 px `RIM_DARK` outline, tail toward the portrait, red icon disc Ø56, title 26, body 22 |
| Modal | w ≥ 720 | slab with GOLD rim, header 52 in RED with title 24–30, body 22, padding 24, primary button bottom-right |
| Card back | 76×104 (rival hand), 120×164 (station flip), 56×76 (pile) | RED_DARK, gold rim + inner rule, diamond emblem with flame |

---

## 6. Interaction and motion

### 6.1 Turn flow on screen (mockup steps 2–8)
1. **Your turn:** banner "YOUR TURN" (blue) fills the pass for 0.8 s, then the hand deals in.
2. **Hover:** card rises 48 px, scales ×1.08, gold outline; tooltip after 0.15 s.
3. **Drag → drop on a station:** the card shrinks into the 120×164 station card; the previous top becomes a strip; ticket step gets its check; Heat pip goes out.
4. **Serve:** bell press (5 px down), station cards collapse into a dish token (Ø92, vector dish art) at the tray centre, token flies to the pass centre, then to the **target's bar**; the damage number (56 px) spawns on that bar; bar flashes; PERFECT / COOKED stamp on the ticket.
5. **Rival turn:** banner "TONY'S TURN" (red) in the pass; your hand slides down into Discard.
6. **Rival plays a card:** one back lifts from the rival hand (rival hand count chip −1), flies to the target station (0.35 s ease-in-out), **flips** (scale.x 1 → 0 → 1, 0.25 s) into the station card. Techniques flip above the pass, show for 0.6 s, then fly to the rival discard.
7. **Rival notifications:** bubble out of the rival portrait (see 6.3).
8. **Rival serve:** same animation as 4, mirrored downward to the player's bar.

Hold-click / Space speeds up rival animations ×3 (keep the existing behaviour). All durations are `@export` on `TurnDirector`/the duel UI.

### 6.1b Chef's Flow modifier pick (mockup step "Chef's Flow → pilih modifier")
Opens ≈ 1.2 s after a Perfect Serve that fills Chef's Flow (`FlowPick`, MODIFIERS.md §4). Beats follow the user's reference video (pick 1 of 3); total intro ≈ 1.8 s:
1. Screen dims to 78 % (0.3 s); a slow-turning gold sunburst (22 rays, low alpha) and a halo appear at (960, 300).
2. One glowing gold card back pops at the centre, then three backs deal out to x 660 / 960 / 1260 (centres), stagger 0.1 s, 0.25 s ease each. Card 240×330, y 360.
3. The glow cools down over 0.7 s; title "CHEF'S FLOW" (22 GOLD) + "Pick 1 modifier" (40 CREAM) fade in above.
4. **Reveal all three at once by a top-down dissolve** (0.35 s, a bright line travels down the card). Deliberately not a flip, so a modifier pick never looks like a recipe reveal.
5. Face: rarity rim (Common cream-grey, Rare TEAL), icon disc Ø96, name 28, text 20 MUTED, rarity pill. **Rare** gets a pulsing teal diamond badge on the top-right corner.
6. Hover: lift 16 px + gold rim; pill "Click to pick" under the hovered card.
7. Pick: the chosen card shrinks and flies to the player's modifier list (A: player panel modifiers row; B: player box), the other two sink 80 px and fade; dim fades out (0.5 s). Input stays locked while the overlay is open (already enforced in code).

### 6.2 Tooltip rules
- **One** panel per hover (replace the 3 stacked panels). Title 30 GOLD, subtitle 18 MUTED ("Ingredient · DAIRY · Cost 1"), body 22 CREAM, then each keyword: 2 px divider, keyword 24 GOLD, text 22. Max 3 keywords; more → last line "+N more in the Almanac (Tab)".
- Width 380–440, padding 20, line height 30.
- Placement: beside the hovered element, gap 16, preferred side right; if it would leave the safe rect, flip left; if neither side fits, place above. Clamp to the safe rect. Never cover the hovered card.
- While a tooltip is visible, hide the "Drag a card to play it" hint and delay new toasts.
- Lives on the overlay text layer (§3).

### 6.3 Notifications (toasts)
- Always spawn **from their source**: rival intent/emote → bubble from the rival portrait (anchor: right edge of the rival panel, y 56…160, x 376…776, so it never covers the rival hand at x ≥ 818); recipe results ("Improvised Dish", "Perfect") → above the station that produced them, inside its tray; system messages → centre of the pass, replacing the reserved slot for 1.5 s.
- 2.5 s on screen, max 2 queued per source, fade 0.15 s.
- The current HOME/WEAK chips become status chips in the rival panel with proper tooltips ("Home cuisine: Asian", "Weak to: ???").

---

## 7. Town screens

### 7.1 Shared screen template
- **Top bar** inside the safe area: chips h 56, gap 16, `SLAB` fill, icon 26 GOLD + text 24. Left group: Confidence, Level/XP, Tips. Right group: Day + Championship countdown, Deck. Same on every town screen.
- **Title block** under the top bar (y 128): screen title 52 + subtitle 22, centred, no red slab banner (or a slim RED ribbon 64 tall if the user wants color).
- **Content** on a 12-column grid inside the safe rect (column 120, gutter 32).
- **Primary action** always bottom-right in the safe area (280×88), **Back/Street** always bottom-left (Teal, 240×72). No floating buttons.
- Speech bubbles use the rival bubble component.

### 7.2 Street (hub), mockup **Street** tab
- Flat front elevation, no vanishing point: sky band, a row of building façades standing on one ground line at y 860, cobbles as a flat band below.
- Buildings left → right: **Market**, **Notice Board**, **The Grand Plate** (Arena, tallest, centre), **Practice**, **Books**. Each sign is a horizontal plaque on the façade (30 px 700).
- Hover: 8 px GOLD outline around the building + an info chip under it on the ground band ("Market · Buy ingredients · stock refreshes daily"). Click = enter.
- Drawn as vectors (`_draw()` per building or SVG per façade) → replaces `assets/ui/town/street.png`. Title screen reuses the same street, dimmed, with the logo.

### 7.3 Other town screens (apply the template)
Market (cards in a row on a counter, price tags 24 px, vendor bubble, locked slot), Bookshop, Practice, Notice Board (poster), Arena lobby (Daily Duel / Championship cards), Duel board (3 rival cards: Easy/Even/Hard header strip), VS (keep the split, crop the chefs inside the safe area), Results (centred column: title, chef, rewards list, XP bar, Continue bottom-right), Level up, Card pick, Bracket, Ending.

---

## 8. Screen flow (mockup **Screen flow** tab)

```
Title ──Start──▶ Day card ──▶ Street (hub) ──Arena──▶ Arena lobby ──Daily──▶ Duel board ──Pick──▶ VS ──Fight──▶ Duel
                    ▲            │  ▲                    │                       ▲  (Back)          │
                    │            ▼  │ (back)             │ Day 8                 └──────────────────┘
                    │   Market · Notice board · Bookshop · Practice                                     ▼
                    │                                    ▼                                          Results
                    │                                 Bracket ──▶ VS → Duel ──▶ Results ──Done──▶ Ending ──New Run──▶ Title
                    │                                    ▲                          │
                    │                                    └──── next round ──────────┘
                    └──── next day ──── Card pick ◀── Level up ◀── Results (Level up only if XP is full)
```
In-duel overlays (not screens): Flow pick, Almanac (pause), Signature cut-in, announcer. Node names match `scenes/ui/town/town.tscn` (`%Title, %DayCard, %Street, %Lobby, %Board, %Vs, %Results, %LevelUp, %Picker, %Market, %Bookshop, %Practice, %Poster, %Bracket, %EndScreen`).

---

## 9. Asset list: keep / redo / remove

| Asset (today) | Decision | Replacement |
|---|---|---|
| `assets/ui/pass/bg/*` (sky, crowd, stall frame, string lights, table, back counter) | **Remove from the duel** | Flat table (`TABLE` + plank lines + vignette) drawn in `_draw()` |
| `assets/ui/pass/ui/*` (bells, end buttons, heat, hp frame/fill, hype parts, order ticket, piles, portrait frames, rival tray, station board, stamps, emote bubble, chips) | **Redo as vectors** | Components in §5 |
| `assets/ui/town/street.png` | **Redo** | Flat street façades (§7.2) |
| `assets/pixel/icons/*`, `assets/icons/*.svg` | **Merge + redo** | One SVG icon set in `assets/vector/icons/` |
| `assets/pixel/card_art/*`, `assets/pixel/dishes/*`, `assets/ingredients/*` | **Redo** | Vector food art in `assets/vector/food/` (19 ingredients + 15 dishes + cloche/plate/burnt) |
| `assets/pixel/cards/*` (frames, backs) | **Redo** | Card skin from StyleBox/_draw (§4.2), card back (§5) |
| `assets/pixel/cuisine/*`, `assets/pixel/modifiers/*` | **Redo later (phase 5)** | Vector badges in the same style |
| `assets/fx/pixelfx/*` | **Keep** (VFX is out of scope) | — |
| 2D chef rig (`chef_rig_2d.gd`, portraits) | **Keep**, framed in the diamond badge | — |
| 3D chefs, `stage.tscn` | **Keep in project**, not shown in the duel | — |

---

## 10. Execution phases (for Sonnet)

Order matters: 1 → 2 → 3 → 4 → 5 → 6, then 7–10. Phase 2 is pure logic and may run in parallel with Phase 1. Each phase: implement → run the listed tests → screenshots via `tests/ui_drive.gd` / `tests/season_drive.gd` → commit on the worktree branch → merge into `main` (see CLAUDE.md) → tell the user to save/close open scenes first. **New systems are nodes in scenes** (`main.tscn`, `duel_ui.tscn`, `town.tscn`) with `@export` tuning; nothing new is spawned from code except per-card/per-chip instances that already work that way.

**Phase 1 — Foundations (no visible layout change yet)**
- Add `assets/fonts/PixelifySans-*.ttf` + `OFL.txt`; `assets/ui_theme_v2.tres` with the font, default size 22, StyleBoxes for Panel/Button variants (`theme_type_variation`: `BtnPrimary`, `BtnDanger`, `BtnGhost`, `BtnTeal`, `IconButton`, `Slab`, `Tooltip`, `Chip`).
- `scripts/ui/tokens.gd` (`class_name Tok`): safe area, spacing, type sizes, component sizes from §2/§4/§5. Extend `Pal` with §2.4.
- `PixelPost` node in `main.tscn` + `ui_pixelate.gdshader` (§3); hook the `P` key to it.
- Accept: game runs unchanged except font/theme; `P` toggles the new filter; `tests/sim.gd`, `fx_check.gd`, `audio_check.gd` pass.

**Phase 2 — Combo rules (logic only, no UI)**
Pure cards needs one rules change. Do it first so the UI phases build on tested logic.
- GDD §4 update: a finished dish still accepts cards. A topping that fits (same cuisine, §4.5) gives Quality +1 (cap `@export`, default +2). A topping that does not fit is a **combo break**: the dish is gone and the plate is scored as raw cards, so Perfect is lost.
- `RecipeMatch`: add `topping_fits(known, dish, card)` and `combo_state(known, stack)` → `raw | dish | broken`. Change the Garnish rule in `in_order` (line 61). Make `ticket()` report the state.
- `Duel`: add signals `dish_formed(side, station, recipe, first)` (first = `Almanac.discover_recipe` returned true) and `combo_broken(side, station, card)`. The UI listens to these only.
- `RivalAI`: do not play non-fitting toppings on its own finished dishes.
- Accept: new `tests/sim.gd` cases (fitting topping = +1, cap, non-fitting = broken + Perfect lost, rival never self-breaks). `tests/run_balance.gd` win rates are within ±5 % of before; report the numbers to the user.

**Phase 3 — Duel layout B (§4.4)**
- Keep the file names `duel_ui.tscn` / `duel_ui.gd` and every public method or `%Name` the tests use (`ui_drive`, `course_drive`, `season_drive`, `gimmick_drive`, `chef_drive`, `fx_drive`, `hit_probe`, `fx_check`, `gameplay_demo`): grep the tests first and list them. Rebuild the node tree inside. Do not fork a second duel scene.
- Tree under a `SafeArea` MarginContainer:
  - `RivalBox`: header, `%RivalBar`, `%RivalStage` with the 2D rig and `%PopUpSlot`.
  - `StationPanel`: `%InfoStrip` (Heat, Deck, Discard, Composure) and 2× `station_view.tscn`.
  - `DeckPanel`: `%HandGrid` (GridContainer, 3 columns, 5 cards, empty cells stay empty), `%PlayerBar`, `%TooltipSlot`, `%TurnLabel`, `%EndTurn`, `%PlayerBox` with the rig, and the pause button.
- New scene `scenes/ui/station_view.tscn` (used 2×): stack area and its own Serve button with a Heat cost badge. Build Pure cards only: no ticket.
- Remove the pass backdrop nodes and the rival station nodes from the duel. Hide the 3D stage during duels. Bring back the 2D rig via `chef_portrait.tscn` / `chef_rig_2d.gd`.
- Hover lifts the card 12 px with no scaling. Drag empties the grid cell.
- Accept: `ui_drive.gd` screenshots show every zone inside the safe rect and match the mockup `#duel-b-p-s1`…`s7`. `hit_probe.gd` passes at all window sizes. No Label under 17 px (add a tree-walk check in `ui_drive.gd`). All drive tests listed above still pass.

**Phase 4 — Pure cards station view + transform (§4.5)**
- `station_view`: cards side by side at step `min(128, (342 − 120)/(n − 1))`, no marks.
- Transform on `dish_formed`. Run all six beats for a first discovery (≈ 3.9 s, click skips) and beats 1, 3, 4 for a known recipe (≈ 0.6 s). Put the dim and the recipe panel on an overlay CanvasLayer node in `duel_ui.tscn` (`%ComboOverlay`). Every duration is `@export`.
- On `combo_broken`: the dish shakes red, bursts back into the cards, and shows the "COMBO BREAK!" pill.
- Hand glow: green glow and station badges ① ② on hand cards where `RecipeMatch.accepts_next` is true. Empty stations light nothing.
- Accept: `ui_drive.gd` captures the hand glow, mid-transform (NEW pill and panel visible), the settled dish card, a fitting topping (+1) and a combo break.

**Phase 5 — Rival in layout B**
- Every rival play is a card rising from the bottom of `%RivalStage` into `%PopUpSlot` (0.5 s, clipped), readable for a moment, then it sinks. The hand count chip updates.
- The rival's dish forms with the same transform (known-recipe length). On serve, the dish card flies to `%PlayerBox`, the damage number lands on `%PlayerBar` and the player rig shakes. The player's serve mirrors this toward the rival rig.
- The bubble comes out of the rival rig. The turn banner is a full-width strip at y 540.
- Accept: `ui_drive.gd` step captures a mid-rise and a dish fly. Fix the rival turn pacing (8.3 s against an 8 s limit) or retune it.

**Phase 6 — Chef's Flow modifier pick (§6.1b)**
- Restyle the existing `FlowPick` overlay and `flow_pick_card.tscn`: dim, sunburst, deal 1 → 3, glow cool-down, top-down dissolve (a shader on the card), the Rare diamond pulse, hover "Click to pick", and the chosen card flying to `%PlayerBox`. The offer logic in `Duel._make_offer` does not change.
- Accept: `ui_drive.gd` captures dealt backs, mid-dissolve, hover and the pick flight. `sim.gd` passes.

**Phase 7 — Tooltip + notifications**
- Layout B: one tooltip panel that always fills `%TooltipSlot` (no placement logic). Toasts from sources (§6.3); HOME/WEAK chips → status chips in the rival header.
- Accept: `ui_drive.gd` hover screenshots on grid cells 1 and 5 show the same slot, the text fits at 18 px and nothing overlaps.

**Phase 8 — Vector asset pass**
- Icon set + food art + card skin + card back + portrait badge + piles + buttons; delete the replaced PNGs (§9) once nothing references them (`grep -r "res://assets/pixel"`).
- Accept: no `assets/ui/pass/` or `assets/pixel/` references remain in the duel; screenshot review with the user at filter Off/×2/×3.

**Phase 9 — Town screens**
- Shared template (top bar, title block, button positions) on all `town.tscn` screens; flat Street (§7.2); results/lobby/market fixes.
- Accept: `season_drive.gd` screenshots, every screen inside the safe rect, top bar identical everywhere.

**Phase 10 — Polish**: modals, almanac sizes, VS crop, announcer contrast.

---

## 11. Open questions for the user
1. **Centre slot** in the pass: score, round counter, turn timer, or rival HP? (Reserved and empty for now.)
2. **Overlay text layer** filtered or crisp? (Default: crisp, same pixel font.)
3. **Pixel factor** default ×2 or ×3?
4. Show the rival's **deck/discard counts** (top-right), or only the hand count?
5. Town title block: plain text or a slim red ribbon?
6. ~~Layout A or B?~~ **Answered: B.** Now **B or C?** (§4.6). C changes rules: zones replace order, one kitchen instead of two stations.
7. ~~Ticket or Pure cards?~~ **Answered: Pure cards.**
8. ~~Toppings?~~ **Answered: same cuisine**, Quality +1 each (§4.5). Revisit the bonus after the Phase 2b balance run.
9. Pure cards removes the visible recipe list: check that first-time players still find recipes (hand glow + Almanac). Worth one playtest before locking.
