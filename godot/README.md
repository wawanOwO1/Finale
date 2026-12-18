# FINALE — Godot 4.7 project

The jam game. Rules and current design: [`../GDD.md`](../GDD.md) (source of truth). The old Vite/TS version in
`../src` is reference only.

## Open the project

1. Launch Godot 4.7.2 (`H:\Godot_v4.7.2-stable_win64.exe`).
2. Project Manager → **Import** → choose `godot/project.godot`.
3. Press **F5**. Main scene: `scenes/main.tscn`.

What F5 starts is set on the **Main** node in the Inspector:

| `Main` export | Effect |
|---|---|
| `Use Course` + `Calendar` (both on, default) | The calendar season (GDD §5): title → hub → Arena duels → Championship, via `SeasonDirector` |
| `Use Course` on, `Calendar` off | The old Course Path run (`RunDirector`, superseded, kept for `course_drive`) |
| `Use Course` off | One single duel against `Enemy Id` (dev/practice) |
| `Dev Deck`, `Start Hype` | Debug deck / start with Hype filled |
| `Combo Stack` | On = the Combo Stack duel (GDD §4). Off = the old two-Station duel (legacy) |
| Balance / Cuisine (= kind of dish, GDD §4.11) / Combo Stack groups | Tunables, measured with `tests/combo_balance.gd` |

**How to play (Combo Stack, GDD §4):** cards are **dragged**. Ingredient → drag onto the **Counter**; it goes on the
right end and order matters. Technique → drag up out of the hand and release. Recipes found as contiguous runs in the
Counter are **dishes**; the live `Base × Mult = damage` slot shows what a **Serve** (the bell, 1 Heat) would deal.
Every card adds Overcook; ending a turn **On Fire** burns the Counter. **Clear** empties it for free once per turn.

Match flow: (VS intro, Head Chefs only) → 3 · 2 · 1 → ROUND N / FIGHT! → YOUR TURN / RIVAL'S TURN banners → FINISHED → YOU WINS! or LOSER
(`scripts/ui/announcer.gd`; the announcer blocks clicks while it plays). The rival shows emotes beside its head
(`scripts/ui/emote_bubble.gd`).

In-game shortcuts: **E** = End Turn, **S** = Serve, **hold click / Space** during the rival's turn or the Serve count-up = ×3 speed,
**F11** = fullscreen, **F3** = FX debug overlay, **Shift+F3** = FX Quality Low.

The design resolution is 1920x1080 (`canvas_items` stretch + `keep`: other window shapes get black bars, so every screen always lays out at 16:9), but the window opens at **1600x900**
(`window_*_override`) so the window + title bar fit on a 1080p screen. The UI follows any window size;
`tests/hit_probe.gd` makes sure every button is fully clickable after a resize.

> If you run from the editor and cannot click anything: in the editor's **Game** tab, make sure input mode
> is active (not *Select* 2D/3D mode), or turn off *Embed Game* so the game runs in its own window.
>
> If clicks **miss** (you have to click slightly below the button): the floating Game window is bigger than the
> screen, and Windows shifts it while the embedded game does not follow. Shrink that Game window
> to fit the screen, or use **F11** for fullscreen. Do not drag the window past the screen.

## Structure

```
godot/
  project.godot           Renderer: Compatibility (required for Web export)
  export_presets.cfg      "Web" preset → build/web/index.html (see ../RELEASE.md)
  data/                   ALL content, 1 .tres file per item (edit in the Inspector)
    cards/ recipes/ enemies/ books/ decks/ modifiers/ fx/ …
  assets/                 icons/, characters/ (GLB), shaders/, fx/pixelfx/, audio, ui_theme.tres
  scripts/
    main.gd               Entry point: wires the system nodes, starts the season / Course / single duel
    season_director.gd    Calendar run (GDD §5): days, Arena, Championship, save
    run_director.gd       Old Course Path run (superseded; still used for rewards)
    almanac_keeper.gd     Almanac persistence
    game_db.gd            GameDB: loads every .tres in data/ then looks up by id
    core/                 Pure logic, no nodes: Duel, RecipeMatch, RivalAI, SeededRng, CardInstance, RunState
    data/                 Resource classes: CardDef, RecipeDef, EffectDef, EnemyDef, IntentDef, FxCue, …
    stage/                Stage (3D diorama), Chef
    ui/                   DuelUI (HUD + drag), TurnDirector, CardView, Announcer, Ui (builder), Pal (palette), Keywords
    ui/hud/               HUD widgets placed in duel_ui.tscn (counter marks, Overcook meter, bars, badges)
    ui/town/              TownView: title, hub, shops, Arena screens
    ui/pause_menu.gd      The menu (Esc): volume, back to the title
    ui/fx/                ScreenWipe (between screens), Pop (windows), stamps, button motion
    fx/                   FxDirector, HitStop, Shake, FxHud, cutscenes, VS intro
    audio/                Audio autoload
  scenes/
    main.tscn             Stage + DuelUI + town + system nodes (FxDirector, TurnDirector, SeasonDirector, …)
    stage/                stage.tscn, chef.tscn, counter.tscn  ← position/camera/lights in the 3D editor
    ui/                   duel_ui.tscn (layout D), card_view.tscn, town/town.tscn, …  ← layout in the 2D editor
  tests/                  See "Tests" below
```

Principles (GDD §9): **data-driven**, **composable effects**, **logic separated from visuals**
(`Duel` is a `RefCounted` with no nodes; visuals only listen to its signals). Systems are nodes in scenes with `@export` tunables.

### 3D characters

Models are in `assets/characters/` (made with `../art/blender/chef_anims.py`, see `../ANIMATION_DESIGN.md`).
In `stage.tscn`, each chef (`Player`, `Rival`) has child models named after the character id (`apis`, `tony`);
`Chef.character` chooses which one shows, and without a matching model (e.g. Rosa) a capsule placeholder appears.
The model's scale and height are set in that child's transform. Clips follow duel events (`main.gd` → `_bind_chefs`):
card played → `chop`, dish served → `busy`, duel finished → `victory` / `lose` (held until the next duel).

## Adding / changing content

- **New card:** FileSystem → right-click `data/cards/` → *New Resource…* → `CardDef`. Fill in `id`
  (unique), `name`, `cost`, `tags`, `quality`, `effects`. No code needed.
- **Recipe:** `RecipeDef`. `requires` is ordered to match the Recipe Book (this order = Perfect Order ×1.5).
  It holds tags (`FAT`) or key cards (`card:beef`).
- **Rival:** `EnemyDef` with a `pattern` of `IntentDef` (attack `-1` = does not attack,
  status `none` = no status).
- **Starting kitchen:** `StarterKitchenDef` (`data/kitchens/`): deck, books, first hand, the dishes shown on the pick screen (`season_check` checks they match the deck).
- **Deck / recipe book:** `DeckDef` / `BookDef`, drag `.tres` files into the arrays in the Inspector.

The `.tres` files in `data/` are now the **source of truth**. `../scripts/export-godot-data.ts` was only used
once for the migration; running it again will **overwrite** edits made in Godot.

## Tests

From the repo root, one command runs them all and prints a summary table (logs and screenshots go to `%TEMP%\finale_tests`):

```powershell
powershell -File tools\run_tests.ps1 -Quick      # sim + season_check + gauntlet_check + ui_drive, ~4 min: run before every merge
powershell -File tools\run_tests.ps1 -Headless   # all headless tests, ~7 min
powershell -File tools\run_tests.ps1             # everything, ~15 min (window drives open a game window)
powershell -File tools\run_tests.ps1 -Only sim,hit_probe
```

A fresh checkout or worktree has no `.godot/` class cache yet; the runner imports first. By hand:
`& "H:\Godot_v4.7.2-stable_win64_console.exe" --headless --path godot --import`.

| Test | Kind | Time | Covers |
|---|---|---|---|
| `sim.gd` | headless | ~2 min | Duel logic: cards, recipes, statuses, rival AI, Chef's Flow, bot duels |
| `combo_sim.gd` | headless | ~4 min | Combo Stack scoring, dishes, Links, Overcook |
| `season_check.gd` | headless | <1 s | Calendar run: days, Arena, levels, Championship, shops, save |
| `gauntlet_check.gd` | headless | <1 s | Gauntlet (GDD §5.11): tables per Ante, Tony unskippable, skip Tags, Boss Rules in the duel opts, rewards and level-ups, loss ends the run, Champion, records |
| `audio_check.gd` | headless | 1 s | Audio keys and signal wiring (an exit-time "resources still in use" error is harmless) |
| `fx_check.gd` | headless | ~35 s | FX cue budgets per tier, signal mapping, particle limits |
| `glb_check.gd` | headless | 1 s | apis/tony.glb contain the 5 clips with loop flags |
| `ui_drive.gd` | window | ~2 min | Full duel through the real UI with simulated mouse input + screenshots (timing-sensitive; rerun once on a pacing failure); checks the Flow pick and Victory FX keep moving (`7e2_…`, `9c_…` shots) |
| `hit_probe.gd` | window | ~25 s | Every HUD button fully clickable at 1366×768 and after resizes |
| `season_drive.gd` | window | ~1 min | Screens between duels: title, hub, Market, duel board, loss, Continue, Championship |
| `debug_drive.gd` | window | ~60 s | The Gauntlet debug tool (`debug/gauntlet_debug.tscn`): jump to Ante 2 Big, odds buttons, Win this duel, jump to Ante 3's Head Chef |
| `gauntlet_drive.gd` | window | ~40 s | Gauntlet: title → kitchen pick → Ante screen → Tony → hub → skip → Rosa with her Boss Rule → card pick + level-up → Ante 2 → loss → record on the title |
| `coach_drive.gd` | window | ~40 s | Tips (Coach): Menu Board tip, Day 1 duel steps drag → score → serve → end turn, a town tip with its dim, Skip tips |
| `juice_drive.gd` | window | ~25 s | Small motions: card flight to the Deck, Tips count, shake, SOLD / WON / SERVED stamps, the arrow on the Ante and bracket, ticket swing, Flow pick flight, Hype fill; the wipe between screens, the Almanac over the hub, the menu (volume, keys, back to the title); each plays and cleans up |
| `town_gallery.gd` | window | ~20 s | Opens every screen between duels straight from code and saves a screenshot of each ; checks the luxe FX keeps moving (`t10b_…`, `t14b_…` shots), picker cards bob, the FX stops on close |
| `course_drive.gd` | window | ~30 s | Old Course Path run (legacy) |
| `gimmick_drive.gd` | window | ~20 s | Rival gimmick HUD (Marco Showtime, Bruno flare + phase 2) |
| `chef_drive.gd` | window | ~20 s | Chef clips follow duel events |
| `chef_rig_drive.gd` | window | ~10 s | 2D chef rig sheets (PNG output, always exits 0) |
| `fx_drive.gd` | window | ~1 min | Every FX cue + cutscene once; fails on a frame spike > 4× median |

Not tests (measurements and tools, run by hand):

| Script | What it does |
|---|---|
| `run_sim.gd` | **Whole calendar runs** (GDD §5.10): bots pick Arena tiers, shop, level up and play the Championship with the tuning read from `main.tscn`. Prints champion %, free-day win rate per tier, Confidence in/out per Championship round, champion % by free-day record, run length. ~1 s per run; `-- n=100 rows=gdd\|picks`, `bot= pick= shop=`, `s.<Season property>=` |
| `gauntlet_sim.gd` | **Whole Gauntlet runs** (GDD §5.11): the run_sim bots fight (or skip) every table, pick cards, level up and shop. Prints champion %, where runs end, turns per table. `-- n=60 bot= shop= skip=none\|ante2\|all`, `g.<GauntletDirector property>=` (arrays comma-separated) |
| `combo_balance.gd` | Combo Stack win rate and duel length per single fight and rival tier (fixed decks per stage) |
| `balance.gd`, `run_balance.gd` (+ `balance_runner.gd`) | Old two-Station duel / Course Path balance; numbers no longer describe the game. `balance_runner.gd` holds the smart / simple / hint duel bots that `combo_balance` (`bots=smart,hint,simple only=tony`) and `run_sim` (`bot=hint`) use; `hint` follows the recipe-hint numbers like a new player |
| `gameplay_demo.gd` | Plays one duel for a Movie Maker recording (needs a window, never exits on its own headless) |
| `glb_render.gd` | Renders the character models to PNG sheets |

## Web export for the jam

See [`../RELEASE.md`](../RELEASE.md): export steps, size budget and the upload checklist.

## UI notes

- Font: the approved 5 px canvas font as a bitmap font, `assets/fonts/pixel5.fnt` (+ `.png`), exported by
  `node art/canvas/export_font.mjs` and set as the theme default (`assets/ui_theme.tres`, cards: `card_view.tscn`). It is
  caps-only (lowercase draws as capitals) and imported with integer scaling: a label draws at round(size / 5) × the
  5 px glyphs, so sizes 10–12 give ×2, 13–17 ×3, 18–22 ×4. Bitmap fonts draw no outline, so text over art uses a hard
  drop shadow one font pixel down-right (`Ui.pixel_shadow`). Same file on Web, no system font needed.
- Big pixel words (VS, countdown, FIGHT!, YOUR TURN, YOU WINS!, Almanac names) are `PixelText` nodes (`scripts/ui/pixel_text.gd`, `@tool`): the canvas `bigText` drawn from the font glyphs at k × 3 px, styles FLAT / BIG / SLAM. Chefs are drawn by `ChibiArt` (the canvas chibi rig, 112×128 px, feet at (56, 118)) through `ChefPortrait`; `PxDraw` has the canvas box / ellipse / pill primitives on the 640×360 grid (×3).
- Canvas textures default to **Nearest** filtering (project setting) so the pixel font and pixel art stay sharp.
- The 3D lighting is calibrated by hand: in the Compatibility renderer the shadow-casting sun is rendered as a separate
  pass added after the sRGB conversion, so its energy is deliberately small (sun 0.35, ambient 0.15).

## FX (hitstop, shake, flash)

The **`FxDirector`** node in `main.tscn` (`scripts/fx/`, see `../FX_MASTERPLAN.md`) listens to `Duel` signals.
The feel of every moment is one `FxCue` in `data/fx/*.tres` (hitstop, trauma shake, flash, desaturation, punch zoom,
particles, manga word, crowd jump, Confidence bar crack), tuned in the Inspector.
Child nodes: **`HitStop`** (the only writer of `Engine.time_scale`; TurnDirector only sets `fast_forward`)
and **`Shake`** (stage camera offset + HUD CanvasLayer offset, rounded to a 3 px grid).
Flash/desaturation go through `%FxScreen` in `duel_ui.tscn` (`assets/shaders/fx_screen.gdshader`), hidden while unused.
Particles and manga words go through `%FxHud` (`scripts/fx/fx_hud.gd`): 2 `CPUParticles2D` per kind (`Crumbs`, `Steam`,
`Sparks`, `Smoke`, `Shards`, used in turn, no textures) + labels `Word1`/`Word2`. Shape the particles on the nodes themselves.
Damage numbers ≥ `DuelUI.slam_number_at` (15) are *slammed* big instead of floating.
**Impact frame** (Signature, win): 3 two-color ink/cream silhouette frames in `%FxScreen`, the 2nd inverted. Each frame
lasts at least 1/60 s and 1 drawn frame. With *Reduce Flashing* it becomes a short desaturation. Speed lines / shock rings
go through `%FxLines` (`assets/shaders/fx_lines.gdshader`, procedural, 3 px grid); the chromatic split is in `%FxScreen` too.

| Moment | Cue | Tier | Content |
|---|---|---|---|
| Ingredient placed | `place` | T0 | crumbs in the tag color |
| A Serve that lands | `serve` | T1 | steam, "CLANG!", small crowd reaction |
| Big Serve (≥ `big_pressure`, 15) | `serve_big` | T2 | steam + sparks, "BAM!!", short speed lines, cream flash, punch zoom, crowd |
| Burnt Serve | `serve_burnt` | T1 | smoke, "FSSHH...", short desaturation |
| Losing ≥ 25% Confidence in one hit | `big_hit` | T2 | red shards + "CRACK!" on the cracked bar, red flash, chromatic |
| Signature Dish | `signature` | T3 | **impact frame**, speed lines, chromatic, gold flash, sparks + steam, punch zoom, full crowd |
| Win / loss | `win` / `lose` | T3 | **impact frame** + speed lines + shards + rival bar crack / smoke + long desaturation |

**Signature Dish cutscene** (`SignatureCutscene` in `main.tscn`, `scripts/fx/signature_cutscene.gd`): its beats are
method keys in the child `AnimationPlayer` (`long` 2.3 s, `short` 1.0 s); move the keys in the animation editor to change
the tempo. The long version plays once per session (`long_once`), then the short one. Long sequence: cut-in + letterbox,
the world freezes (`HitStop.cutscene_factor`) → the `CutCamera` close-up moves from `CutMarkers/SigFrom` to `SigTo`
(position them in `stage.tscn`), the HUD fades, "SLASH!" ×2 → impact frame, back to the duel camera, every cue held by
`FxDirector` (damage, KO) lands together → letterbox out. Click / Space / Esc = jump to the impact.
The cut-in, letterbox and every FX overlay live in `%FxLayer` (a CanvasLayer above the HUD) so the HUD can fade on its own.

**Finish cutscene** (`FinishCutscene` in `main.tscn`, animations `win` 1.5 s / `lose` 1.8 s): plays before the FINISHED
announcer. Win: KO impact frame, slow motion ×0.3, the camera glides from the duel view to `CutMarkers/KoWin` (the rival),
the crowd cheers. Loss: slow motion ×0.5, the screen fades, the camera lowers to `KoLose` (Apis), the crowd goes quiet. If
a Signature ends the duel, the Finish starts exactly on the Signature impact. Click to skip. Both cutscenes use the
`FxCutscene` base class (`scripts/fx/fx_cutscene.gd`).

**VS screen** (`%VsIntro` in `duel_ui.tscn`, `scripts/fx/vs_intro.gd`): ±2 s before 3·2·1 of a Head Chef duel (`Season.has_vs_intro`), a diagonal split screen,
both chefs drawn by the 2D rig (`ChefPortrait`, ART_DIRECTION §2.4); grunts use their rolled look (`next_look`, set by
Main). A rival without a look shows only its name. Click to skip.

**Debug & quality:** **F3** = overlay (FPS, frame time, draw calls, particles, FX state). **Shift+F3** = FX Quality
Low (particles ×0.5, no chromatic, Signature always short). In the Web build `FxDirector` switches to Low by itself
when the average FPS is < 45 for 3 s (`auto_quality`, Web only). The crowd is drawn as one MultiMesh.
`tests/fx_drive.gd` (window): every cue + cutscene once, fails on a frame spike > 4× the median
(a shader compiled on first use).

**pixelfx sprites:** `FxCue.pixel_fx` (`hit_spark`, `crit_hit`, `collect_burst`, `poof`, `smite`, `firework_burst`) plays a pixel-art effect from
[patch-gg/pixelfx](https://github.com/patch-gg/pixelfx) (MIT) at the cue's spot, on top of the particles. Sheets live in
`assets/fx/pixelfx/` (see its README for the render command, frame data and credits). Each is a `PixelFxSprite` node
(`scripts/fx/pixel_fx_sprite.gd`, two per kind under `%FxHud`, named `Pfx<Kind>1/2`) that builds its `SpriteFrames` from the
sheet grid; `pixel_scale` 3 matches the 640×360 art grid. `FxHud.pixel()` plays them, `pixel_fx_size` on the cue scales them.
Cues using it: `serve` (hit_spark), `serve_big` (collect_burst), `big_hit` (crit_hit), `serve_burnt` (poof), `signature` (smite), `win` (firework_burst). To add one: render a sheet
with `tools/render.mjs <id> --sheet --no-actor`, add two nodes in `duel_ui.tscn`, add the kind to the `pixel_fx` enum.
Never use effects that bake in pixelfx's stock dummy (`status/`, `moves/`, acts).

Several cues on the same frame do not stack: the strongest value per field wins.
Test: `tests/fx_check.gd` (headless) checks each tier's budget, the signal mapping, hitstop, shake, overlay, the particle
limit (≤ 150 alive), one word per frame, the crack, punch zoom, crowd and slammed numbers.

## Audio

The **`Audio`** autoload (`scripts/audio/audio.gd`) listens to `Duel` signals; the duel logic knows nothing about audio.
Buses: `Music` (-6 dB) and `SFX` in `default_bus_layout.tres`. Test: `tests/audio_check.gd` (headless).

| Condition | File |
|---|---|
| Title and every screen between duels (hub, shops, Recipe Book) | `music/Main_Menu_03.mp3` (loop) |
| A normal duel (rival without `boss`) | `music/Battle_02_Theme.mp3` (loop) + `sfx/Round start` |
| Boss / grand final duel (`EnemyDef.boss = true`) | `sfx/Boss appearance sting`, the battle theme is **not** played |
| Win | `sfx/Round won` + `music/Clear_Victory.mp3` (Continue fades it, or the lose song, into the menu song: `Main.result_music_fade`) |
| Lose | `music/Game_Over_Smile.mp3` |
| New turn | `sfx/Turn change` |
| Any card played (either side) | event `card_place` |
| Ingredient placed on the Counter (player, combo) | event `stack_note`, `step` = cards on the Counter - 1 (major-scale ladder) |
| Serve count-up: each card, dish, Link and Chain, then a chord on the slam | event `stack_note`, one step higher each time (`DuelUI._cu_note`, `_cu_chord`) |
| Ingredient placed (either side) | event `chop` |
| Technique card played | event `sizzle` |
| Signature Dish card played | `sfx/Signature Dish activation` |
| Serve | `sfx/Ingredient added to a pot` then `sfx/Cooking bell ding` |
| Burnt / Spicy status | `sfx/Burn status applied` / `sfx/Poison status applied` |
| Other statuses | `sfx/Debuff applied` / `sfx/Buff applied` |
| Player draws cards (turn start, draw effects) | `sfx/Card draw`, one per card (max 5), 0.07 s apart (matches the hand deal-in) |
| Any Confidence loss (either side) | event `hit`, `intensity` = loss / (25 % of max Confidence); ducks the music |
| Signature cutscene chops | event `chop` with `semitones = 2 × n` (each chop higher) |
| Pointer moves onto a hand card (it lifts) | `sfx/Card draw`, softer (-4 dB) and throttled to one per 60 ms; `DuelUI.card_hovered` -> `Audio.card_hover()` wired in `main.gd` |
| Any button pressed | `sfx/UI click` (every `BaseButton`, hooked via `node_added`) |
| Perfect Serve / big Serve (FxCue serve_big) | `sfx/Perfect serve` |
| Burnt Serve (FxCue serve_burnt) | `sfx/Burnt serve` |
| Big Confidence hit (FxCue big_hit) | `sfx/Big hit` |
| Signature Dish impact (FxCue signature; waits for the cutscene impact) | `sfx/Signature boom` |
| KO win / lose (FxCue win / lose) | `sfx/KO finish` / `sfx/Lose sting` |
| VS screen slam | `sfx/VS slam` |
| Chef's Flow offer (player) | `sfx/Flow offer` |
| Serve into the rival's weakness (player) | `sfx/Weak spot hit` |

**Layered events** (`Audio.play_event(key, opts)`): an `SfxEvent` (`data/sfx/*.tres`, listed in `Audio.EVENTS`) holds
`SfxLayer`s. Each layer has a pool of takes (no take twice in a row), its level, a delay, a random pitch (± semitones)
and level jitter, a `chance` and a `min_intensity`. The event adds a shared random pitch, `intensity_db` /
`intensity_semitones` (opts `intensity` 0..1), a `ladder` of semitones (opts `step`; past the end it climbs by
octaves), a `cooldown_ms` and a music duck. Layers with `follow_pitch` off keep their own pitch under a ladder note.
Delays and the duck run in real time, so hitstop does not stretch them. Tune everything in the Inspector.

The layer takes in `audio/sfx/layers/` were rendered with [earshot](https://github.com/Leonxlnx/earshot)
(offline, MIT; rendered sounds are free for any use, no credit): `knife/chop`, `complete/chop`, `paper/card`
(cut to the slap), `tock/wood`, `thump/book`, `hit/slap`, `hit/punch`, `kick/punch`, `hit/crit`, `pan/sizzle`
(0.9 s), and the notes `mallet/marimba` (glockenspiel) + `note/marimba`, both at C5 (checked: 523 Hz).
Each is mono, peak -1 dBFS; the balance lives in the `.tres`.

`Card draw`, `UI click` and the big-moment sounds were rendered with [Lumina SFX](https://github.com/LuminaBench/lumina-sfx)
(offline generator, CC0 source recordings, no credit required). Recipes: `loadout-card-fan-deck` +
`tracing-paper-swipe-right` + `paper-title-card-seat`, `clay-brick-corner-glancing-projectile-hit`, `mechanical-ui-click`; the big moments are layers such as `rune-puzzle-solved` + `steel-parry-and-release`, `glass-wall-collapse` + `close-concussion-wave`, `cinematic-chapter-card-thump` + `stone-archway-concussion`.

**Sound on an FX cue:** every `FxCue` (data/fx/*.tres) has a "Sound" group (`sfx` key + `sfx_db`). The sound plays with the cue, at the end of the frame (once per key), and waits for the impact when a cutscene holds the cue.

**Volume balance:** `Audio.GAIN_DB` holds a per-key dB offset on top of the caller's volume. Targets (RMS of the audible part): small frequent sounds ~-29 dB, status / turn ~-27, big moments ~-21. Retune one number there, no need to touch the file.

**Muting keys:** `Audio.muted_keys` silences SFX / event keys (empty in the game). The trailer recordings (`tests/trailer/`) mute the Music bus and every sting that is a short melody (`TRAILER_MUTED` in `trailer_shots.gd`: round start / won, Signature activation, Perfect serve, Flow offer, Lose sting, Boss sting, the count-up notes, Buff / Debuff applied, Weak spot hit), so the edit's battle song is the only music; impacts stay. `Audio.sound_played` reports each key as it plays (the recordings log it as `SND` lines).

Not used yet because the features do not exist: `Stun or freeze`
(no stun status yet), `Timer running out warning` (no timer yet). The keys are already registered,
just call `Audio.sfx("stun")` / `Audio.sfx("timer")`.

## Gameplay video

`tests/gameplay_demo.gd` plays one full duel through the real UI (bot moves, drawn cursor). Record it with
Movie Maker, then add the "PROTOTYPE 1 / WORK IN PROGRESS" title and badge with ffmpeg (`../tools/video_overlay.sh`):

```powershell
& "H:\Godot_v4.7.2-stable_win64_console.exe" --path godot --fixed-fps 60 --write-movie "$env:TEMP\raw.avi" --script res://tests/gameplay_demo.gd
sh tools/video_overlay.sh "$env:TEMP\raw.avi" media/finale_prototype1_gameplay.mp4
```

`media/` is git-ignored; keep finished videos outside the repo (e.g. `P:\PROJECT\OpenGameJam_media`).
