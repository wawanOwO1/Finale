# Canvas art — pixel style guide

Every 2D scene is designed here first, as a canvas page, and only goes into the game once **all**
scenes are approved. Then each page's **Export PNG** (or `render.mjs`) gives the game asset.

| Page | Scene | Status |
|---|---|---|
| `town_street.html` | Town street (clickable places) | Approved 9 Dec 2026, style reference; in the game as `godot/assets/ui/town/street.png` (1×) |
| `title.html` | Title screen (flat dark color, faint kitchen-icon pattern, gold corners, logo ribbon + buttons) | Built 17 Dec 2026 |
| `kitchen_duel.html` | Former duel backdrop, top-down: rival counter, the pass, player table (HUD layout overlay) | Replaced 17 Dec 2026 by the drifting tablecloth; kept hidden in the scene |
| `duel_hud.html` | Duel HUD on the kitchen backdrop: 640×360 HUD grid (×3) over the 320×180 scene (×6); panels, score band, cards, Counter, piles, END | Approved 9 Dec 2026 |
| `town_screens.html` | Town screens (Prev/Next): 1–7 Arena lobby, duel board, Market, Bookshop, Practice Kitchen, VS, results; 8–13 day card, level-up, card picker, Championship poster, bracket, end screen. Room at ×6, UI at ×3; chef busts stand in for the ChefRig2D portraits | All approved 9 Dec 2026 (lobby without the red carpet; 9 Level up uses the Chef's Flow pick luxe FX from lib/fx.js; 10 hover light pillar; 11 poster with the chibi Bruno; 12 bracket with chibis; 13 end screen with the luxe FX and the chibi Apis on a podium) |
| `card_art.html` | Card art window study: NOW (flat icon) vs A still life, B burst, C scene; tomato, bread, chili | B (Burst) approved 9 Dec 2026, on every card |
| `characters.html` | Chibi chefs (Prev/Next): 1 named cast, 2 random grunts, 3 grunt gear LV1–7, 4–6 VS screens (Tony, grunt, Bruno boss). Modular rig in `lib/chibi.js` (ChefLook parts) | Approved for now 9 Dec 2026 (Bruno rage fire as tongues behind the body) |
| `almanac.html` | Almanac book over the paused duel (Prev/Next): 1 Ingredients, 2 Techniques, 3 Recipes + combination finder + chapter ribbons, 4 Rivals (chibi tiles, silhouettes when unmet), 5 Keywords (icon list + worked example) | Approved for now 9 Dec 2026 |
| `duel_start.html` | Duel start key frames (Prev/Next): 1 VS slam, 2 countdown 3·2·1, 3 FIGHT!, 4 first YOUR TURN banner | Approved for now 9 Dec 2026 |
| `cards.html` | Every card in the game with its Burst art (`lib/cardart.js` + `lib/cardart_more.js`) | Burst art approved 9 Dec 2026; in the game as `godot/assets/ui/cards/` |
| `duel_moments.html` | The rest of the duel overlays (Prev/Next): 1 Recipe Book spread, 2 Serve banner, 3 Signature cut-in, 4 Chef's Flow pick (gold rays, glow, confetti falling like snow; the corner poppers were dropped 10 Dec 2026), 5 Victory, 6 Defeat | Approved for now 9 Dec 2026 |
| `progression_modes.html` | Brainstorm (Prev/Next, Indonesian captions under the canvas): other progression modes next to the locked Season. Overview, Gauntlet (Balatro-style antes), Endless score attack, Journal meta unlocks, compare | Brainstorm 14 Dec 2026; the Gauntlet was built (GDD §5.11) |

Open a page with `node art/canvas/serve.mjs` (http://localhost:5184/, launch config `art-canvas`); a
file:// snapshot cannot load `lib/`. Buttons: **Art**, **Value check** (grayscale),
**HUD area / HUD layout** (the town chips strip, or the page's own `hudOverlay`), **Export PNG** (320×180, 1×).

Render without a browser (same drawing code):

```powershell
node art/canvas/render.mjs art/canvas/title.html title_x3.png 3
node art/canvas/render.mjs art/canvas/title.html title_value.png 3 --value
```

## Files

| File | What |
|---|---|
| `lib/pixel.js` | Source canvas (320×180, or 640×360 with `GRID_SCALE = 2` and zoom `Z`), palette `K`, primitives (`R`, `S`, `block`, `ellipse`, `roof`), tone sets, 5 px font, `panel`, `button`, `ribbon`, `bigText`, `dim` |
| `lib/street.js` | The street scene, `drawStreet()` |
| `lib/kitchen.js` | The kitchen duel backdrop, `drawKitchen()` |
| `lib/hud.js` | HUD kit on the 640×360 grid: tone sets, `frame`, `stext`/`ctext`, sprites, `badge`, `bar`, food `ICON`s, `card`, `miniCard`, `cardBack` |
| `lib/cardart.js` | Card illustrations, direction B "Burst": `CARD_ART[art](x, y, 54, 40)` paints the art window (rays in the type color, the ingredient in action, the keyword effect); `card()` uses it unless `flat` |
| `lib/cardart_more.js` | Burst art for the cards not drawn in `cardart.js` |
| `lib/chibi.js` | Modular chibi chef rig (ChefLook parts), `drawChibi` |
| `lib/viewer.js` | The page viewer (scale, value check, export) |
| `lib/page.css` | Page chrome |
| `render.mjs` | Node renderer: runs a page's scripts, writes a PNG (supports `rgba()` fills, written as alpha) |
| `export_town.mjs` | Exports the town room backdrops (town_screens ROOMS) as `godot/assets/ui/town/room_*.png` |
| `export_title.mjs` | Exports the title pattern tile, logo ribbon and gold corner as `godot/assets/ui/town/title_*.png`, and the duel backdrop's icon tile `godot/assets/ui/duel/backdrop_icons.png` |
| `export_ui.mjs` | Exports frames, buttons, title banners, tags and the door as 9-patch PNGs at ×3 in `godot/assets/ui/px/` (margins in `Ui.PX_MARGINS`) |
| `export_duel.mjs` | Exports the duel kitchen backdrop (`godot/assets/ui/duel/kitchen.png`), the HUD sprites at ×3 (same names in `godot/assets/ui/pass/ui/`) and the duel 9-patch pieces (`px/`) |
| `export_cards.mjs` | Exports every card face and its 54×40 art window (`godot/assets/ui/cards/`, `cards/art/<id>.png`) |
| `export_moments.mjs` | Exports the duel start / moments / Almanac pieces (count ring, FIGHT band, Recipe Book spread and ribbons, Almanac cover, tabs and chapter ribbons, Flow FX) to `godot/assets/ui/duel/` |
| `export_font.mjs` | Exports the 5 px font as the game's bitmap font `godot/assets/fonts/pixel5.fnt` + `.png` (lowercase = capitals, a few extra glyphs) |

## Motion notes (for the Godot implementation)

Canvas pages show one frozen frame; these are the moving parts to build later.

| Where | Motion |
|---|---|
| Card picker (town 10), and every pick-one-of-N choice | On mouse hover a **gold light pillar** fades in behind the card, running the full screen height (top to bottom) at the card's width with soft sides; motes drift up inside it. The card **pops up** (about 4 px on the 320 grid, ease-out ~0.12 s) with a **gold halo** around it. Mouse out: the card settles back, halo and pillar fade (~0.15 s). Moving to another card moves the pillar with it. Frame drawn in `town_screens.html` screen 10 (`pillarGlow`, `hoverGlow`) |

## Rules (approved)

| Rule | Value |
|---|---|
| Resolution | 320×180, shown ×6 at 1920×1080 (nearest). Draw at 1×, never scale down |
| View | Flat front view, no vanishing point |
| Lines | **None.** Shapes separate by tone only: 1 px light top, 2 px dark bottom, a drop shadow (`#100d0d`) 1 right / 2 down |
| Corners | No plain boxes: corners step in (`S(..., cut)`), 2 px on buildings, panels and buttons; roofs end in rounded peaks; foundations are rounded plinths |
| Background | Dark warm neutral (`#161312` / `#1b1716`), distant shapes a step lighter, no detail |
| Palette | One stone/wood/tan ramp (`d4`…`l3`) for every structure. Each place gets **one** small muted accent (sage, teal, blue, plum); gold + red belong to The Grand Plate only |
| Panels / buttons | Tan beveled frame, dark inset `#2b2321`, cream text. Gold frame = the primary choice or the main goal. Plum ribbon = a screen title |
| Text | The 5 px bitmap font (approved), cream `#f0e2c8`; `bigText` scales it for logos with a lit top and shaded bottom |
| Value order | 1 the main goal (gold) and lit doors · 2 text and lit windows · 3 walls of clickable places · 4 sky, far town, road. Check with **Value check** |
| Detail | On what the player clicks; sky and road stay plain |
| Text over a busy area | Put a dark plate (`K.inner`) under it |
