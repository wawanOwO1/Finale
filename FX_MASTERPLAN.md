# FINALE — FX, Impact Frame & Cutscene Masterplan (v0.1)

> Companion to [GDD.md](GDD.md) §4.6, [ART_DIRECTION.md](ART_DIRECTION.md) §1 pillar 4 + §7, and
> [GRAND_DESIGN.md](GRAND_DESIGN.md) §1. Written 24 Nov 2026 (translated to English 8 Dec).
> Focus: **"over-the-top anime cooking"** while staying at **60 fps in the browser** (Web export, Compatibility renderer / WebGL2).
> Phases F0–F5 are done (§9). Moment names in §3.2 date from the two-Station duel; the cues still fire from the same `Duel` signals.

---

## 0. One-paragraph summary

All FX are triggered from **`Duel` signals** (the logic knows nothing about FX), through one node **`FxDirector`**
in `main.tscn`. Every game moment maps to an **`FxCue`** (a `.tres` Resource, tunable in the Inspector) with a
**tier T0–T3**. The tier sets the budget: how long the hitstop is, how strong the shake, whether a flash is allowed,
how many particles. Full-screen effects (flash, impact frame, chromatic, desaturation) are **merged into the existing
post shader** (`pixel_post.gdshader`) through a few uniforms, so they add no pass. Cutscenes are made
**in real time in the engine** (AnimationPlayer + a second camera + a 2D overlay), **not video**.

---

## 1. FX pillars

1. **Clear first, loud second.** FX must not cover the damage numbers, cards or tickets. Effects peak in ≤ 0.3 s, then the UI is readable again.
2. **Tiered.** Not every action explodes. If everything is T3, nothing feels T3. Most actions are T0/T1.
3. **Stillness before the blast.** Anime impact = *anticipation → freeze → release*. Hitstop and 1–3 "impact frames" hit harder than lots of particles.
4. **Cheap on the GPU.** One post-process pass, few and small particles, textures in an atlas, no video.
5. **Can be sped up and skipped.** Rival fast-forward (×3) and click-to-skip on cutscenes must always work.
6. **Safe.** *Reduce Flashing* and *Screen Shake* options in the menu. A full white flash at most 3× per second.

---

## 2. Web technical limits (they shape every decision)

| Limit | Effect on FX | Decision |
|---|---|---|
| **Compatibility renderer (WebGL2)** | No compute shaders, limited glow/SSAO/SSR, no normal buffer | No `Environment.glow`. Fake "bloom" = additive sprites. Screen effects via `screen_texture` + `depth_texture` in the existing post shader |
| **`thread_support=false`** (single-thread export, so it runs without COOP/COEP headers) | All GDScript, audio mixing and rendering on one thread | Avoid heavy logic in `_process`. Particles on the GPU, not GDScript loops. Never instantiate scenes in the middle of a hit |
| **Shader compilation on first use** | In WebGL, a new shader/material causes a 50–300 ms *stutter* exactly when the effect first appears (worst on the Signature) | **Prewarm**: render every FX material for 1 frame off-screen while loading (see §7.1) |
| **Laptop GPU fill rate (iGPU)** | Large overlapping transparent sprites (overdraw) cost more than particle count | Small particles. At most 2 full-screen overlays at once |
| **Download size** | Video, WAV audio and big PNGs slow down the first load | No video. `.ogg` audio. FX textures in 1–2 small atlases (pixel art, 640×360 grid) |
| **Background browser tab / weak devices** | Unstable frame time | All FX are time-based (seconds), not frame-based. **FX Quality: Low** switches on automatically if the average FPS is < 45 for 3 s |

### 2.1 Performance budget (target)

| Metric | Target | Hard limit |
|---|---|---|
| FPS in Chrome, laptop iGPU (Intel Iris Xe class) | 60 | ≥ 45 |
| Active full-screen passes | 1 (pixel_post) | 2 (during a cutscene) |
| Live particles at once | ≤ 150 | 300 |
| Active emitters at once | ≤ 6 | 10 |
| Draw calls (2D + 3D) | ≤ 150 | 250 |
| Total FX textures | ≤ 2 MB (VRAM) | 4 MB |
| Stutter on first FX use | 0 | < 16 ms |

### 2.2 Notes from the existing code (24 Nov)

- `StageViewport` is already scaled down when the pixel filter is on (`Main.pixel_height = 270`, via `stretch_shrink`,
  MSAA off). Only the unfiltered mode (P key) renders full 1080p 3D + MSAA 2×. For the Web build,
  consider keeping the filter always on, or shrinking ×2 also when the filter is off.
- `TurnDirector._process` **overwrote `Engine.time_scale` every frame** (fast-forward), which cancelled any hitstop
  using `Engine.time_scale`. Fix: `FxDirector` becomes the **only owner of time scale**
  (see §4.2); TurnDirector only asks for a fast-forward factor.
- Already there: chef position shake (`Stage._shake`), Signature cut-in (`DuelUI._play_cutin`, `CutInRays` shader),
  announcer slam, floating numbers (`_float`), emotes. This masterplan **wraps and raises** what exists; it does not replace it.

---

## 3. Moment taxonomy → tier

### 3.1 Tier definitions

| Tier | Feel | Hitstop | Shake | Flash / impact frame | Particles | Camera | Total length |
|---|---|---|---|---|---|---|---|
| **T0 Micro** | "a nice click" | — | — | — | ≤ 8 | — | 0.1–0.25 s |
| **T1 Hit** | a normal hit | 40–60 ms | trauma 0.25 | — | ≤ 24 | — | 0.3–0.5 s |
| **T2 Big** | "WOAH" | 80–120 ms | trauma 0.5 | thin flash (α ≤ 0.35) | ≤ 60 | 3% punch zoom | 0.6–0.9 s |
| **T3 Finisher** | anime moment | 150–250 ms | trauma 0.8 | **2–3 impact frames** | ≤ 120 | cut to a close-up camera | 1.5–3 s (cutscene) |

### 3.2 `Duel` signal → cue map

| Signal / moment | Condition | Tier | Effect |
|---|---|---|---|
| `card_played` (ingredient onto the Counter) | always | T0 | Card "thunk" (squash 0.9→1.05→1), small dust + crumbs in the tag color, tick SFX |
| `card_played` (technique) | always | T0 | Quick swipe line from the card to the target, technique icon pops |
| Correct Order Ticket step | order matches | T0 | Small stamp on the ticket, 1-frame shine |
| `status_applied` | Spicy/Flustered/etc. | T0 | Status icon drops onto the chef + a puff in the status color |
| `composure_gained` | > 0 | T0 | Shield shine on the bar |
| `dish_served` / `dish_revealed` | Cooked / Improvised | T1 | Steam + plate "clang", damage number flies, short hitstop, target chef flinches |
| `dish_revealed` | **Perfect** or damage ≥ 15 | T2 | + thin flash, short speed lines, punch zoom, Shocked emote, crowd jumps together |
| `dish_revealed` | **Burnt** | T1 (variant) | Black smoke, screen slightly desaturated for 0.3 s, falling "fssh" SFX |
| `confidence_lost` | amount ≥ 25% of max | T2 | Confidence bar cracks (crack sprite), brief chromatic offset |
| `signature_ready` | Hype full | T1 | Gold Hype ribbon lights up, aura appears on Apis (cheap loop) |
| `signature_served` | Apis | **T3** | **Signature cutscene** (§6.2) |
| `duel_ended` | win / loss | **T3** | **Finish cutscene** (§6.3), then the existing announcer |
| `flow_offer` / `modifier_gained` | | T0/T1 | Modifier card spins in, purple shine |
| Duel start | | T2 | VS intro (§6.4) before 3·2·1, Head Chefs only |
| Boss phase (Bruno) | stretch | T3 | Short "phase 2" cutscene |

> **Anti-flood rule:** when several cues land on the same frame (a Serve fires `dish_served` + `pressure_dealt` +
> `confidence_lost`), `FxDirector` **takes the highest tier** for hitstop/shake/flash, and the rest only
> run their local parts (numbers, small particles). Hitstops do not stack.

---

## 4. Architecture

Follows the project conventions (CLAUDE.md): systems = **nodes in scenes**, tunables = `@export`, `scripts/core/` stays pure.

```
main.tscn
├─ StageView/StageViewport/Stage
│   ├─ Camera3D                 (duel camera, existing)
│   │   └─ PixelPost            (post shader: + FX uniforms, §5.1)
│   ├─ CutCamera                (NEW: close-up Camera3D, off by default)
│   ├─ CutMarkers/…             (NEW: Marker3D camera positions per cutscene)
│   └─ FxPool3D                 (NEW: reusable 3D emitters)
├─ DuelUI
│   └─ %FxLayer (CanvasLayer)   (NEW: speed lines, 2D impact frame, flash, 2D particles, letterbox)
├─ FxDirector                   (NEW: fx_director.gd)
│   ├─ HitStop                  (child node: owns time scale)
│   ├─ Shake                    (trauma → 3D camera offset + UI Root offset)
│   └─ CutscenePlayer           (AnimationPlayer + cutscene scenes)
├─ TurnDirector                 (asks HitStop for fast-forward, never sets time_scale itself)
└─ AlmanacKeeper
```

### 4.1 `FxCue` (Resource, `scripts/data/fx_cue.gd`, files in `data/fx/*.tres`)

```gdscript
class_name FxCue extends Resource
@export var id: StringName
@export_enum("T0", "T1", "T2", "T3") var tier := 0
@export var hitstop := 0.0              # seconds
@export var trauma := 0.0               # 0..1, shake
@export var flash := 0.0                # 0..1 peak alpha
@export var flash_color := Color.WHITE
@export var impact_frame := 0           # number of frames (0 = none)
@export var zoom_punch := 0.0           # 0.03 = 3%
@export var particles: Array[StringName] = []   # emitter ids in the pool
@export var sfx: StringName
@export var cutscene: PackedScene       # T3 only
```

The designer (you) tunes the feel in the Inspector without touching code. One file per moment: `serve_cooked.tres`,
`serve_perfect.tres`, `serve_burnt.tres`, `signature.tres`, `ko_win.tres`, and so on.

### 4.2 Time scale: one owner

```
Engine.time_scale = fast_forward_factor × hitstop_factor × cutscene_factor
```

- `HitStop.request(seconds)`: `hitstop_factor = 0.02` for `seconds` of **real time** (`Time.get_ticks_msec`, not delta), then back to 1.
- `TurnDirector` calls `HitStop.set_fast_forward(3.0 / 1.0)` instead of writing `Engine.time_scale`.
- UI tweens that must keep running during a hitstop (e.g. the flash) use `set_ignore_time_scale(true)`.

### 4.3 Trauma-based shake

- `trauma` 0..1, falls linearly at ~1.5/s. Offset = `trauma²` × amplitude × noise (1D `FastNoiseLite`, built in, cheap).
- 3D: `Camera3D.h_offset / v_offset` (does not move the transform, so it does not break `_fit_camera` or `screen_pos`).
- 2D: shift `%Root` by a few pixels, **rounded to a 3 px grid** (pixel art 640×360 ×3) so it stays crisp.
- The existing chef shake (`Stage._shake`) stays; that is a character reaction, not a camera move.

### 4.4 Pooling

- Every emitter is **in the scene from the start** (`FxPool3D`, `%FxLayer`) and reused with `restart()` + a position change.
- No `instantiate()` during a hit. Floating numbers (`_float`) should be pooled too (they currently create a new node per number).

---

## 5. Effect techniques (cheap recipes)

### 5.1 Full-screen effects

> **Decision F0:** flash and desaturation are **not** put into `pixel_post` but into the `%FxScreen` overlay
> (`fx_screen.gdshader`, a ColorRect above the HUD). Reason: `pixel_post` is only active while the pixel filter is on
> and only covers the 3D world, while the flash has to cover the HUD too. The overlay is `visible = false` while its
> values are 0, so its screen-copy cost only exists while an effect runs. Effects that really are 3D-world only
> (depth-based impact frame, `fx_zoom`) stay planned for `pixel_post` (F2).

Original plan (uniforms in `pixel_post.gdshader`):

The post shader already reads `screen_texture` and `depth_texture` in Compatibility. Add:

| Uniform | Effect | Cost |
|---|---|---|
| `fx_flash` (float) + `fx_flash_color` | Mix toward the flash color | ~0 |
| `fx_impact` (float 0/1) | **Impact frame**: luminance → 2 colors (ink `#1a0f08` / cream) by threshold, optional invert | ~0 |
| `fx_chroma` (float px) | Shift the R/B channels outward from the center | 2 extra samples, only when > 0 (uniform branch) |
| `fx_desat` (float) | Desaturation (Burnt, loss) | ~0 |
| `fx_zoom` (float) + `fx_center` | Punch zoom: scale UVs from the target point | ~0 |
| `fx_radial` (float) | Cheap radial blur, **4 taps** only, T3 only | 4 samples, only when > 0 |

Because this is one shader, **there is no new compilation mid-game** and no extra render target.
Note: this post pass only covers the 3D world. For the HUD, flash/impact is also done in `%FxLayer` (a ColorRect + the same small shader).

### 5.2 Impact frame (anime style)

> **Decision F2:** **ink/cream** colors (`#3b2414` / `#fbf3e2`, ART_DIRECTION palette). Done in `fx_screen.gdshader`
> (brightness threshold over the whole screen, HUD included), not depth-based in `pixel_post`: one shader, works with or
> without the pixel filter. White character silhouettes and the pre-drawn illustration (frame 2 below) are not made yet.

T3 sequence (60 fps):

| Frame | Content |
|---|---|
| 0 | Hitstop starts. `fx_impact = 1` (the world becomes a black/cream silhouette). In `%FxLayer`: full black radial speed lines + white character silhouette |
| 1 | Same, inverted (cream ↔ ink): the classic anime "blink" |
| 2 | (optional) a **pre-drawn** 640×360 illustration frame, 1 per Signature |
| 3+ | `fx_impact = 0`, white flash α 0.6 → 0 over 0.15 s, shake trauma 0.8, particles burst, big number slam |

- **Reduce Flashing** version: skip frame 1 (invert) and the flash; use desaturation + speed lines only.
- Impact frames are timed in **real time** (`impact_frame × 1/60 s`), not rendered frame count, so they look the same at 30 and 144 Hz.

### 5.3 Speed lines & rays

- The `CutInRays` shader already exists. Turn it into one **general procedural shader** (`fx_lines.gdshader`): radial mode (focus), horizontal mode (dash), concentric mode (shockwave). All procedural, **no textures**.
- One full-screen `ColorRect` in `%FxLayer`, `visible = false` when unused (no cost while hidden).

### 5.4 Particles

| Need | Choice | Reason |
|---|---|---|
| Crumbs, steam, puffs (2D over the HUD) | `GPUParticles2D`, 8–40 particles, 8×8 / 16×16 atlas texture | Cheap on the GPU, no GDScript load |
| Steam/smoke on the 3D table | `GPUParticles3D` with a **billboard quad** + unshaded material | Looks pixelated because the viewport is low-res |
| Very small bursts (≤ 6) | `CPUParticles2D` | No new shader needed; safe if GPU particles misbehave on some drivers |
| Not allowed | Sub-emitters, trails, collision, attractors, turbulence | Expensive or not fully supported in Compatibility |

All particles: `one_shot`, high `explosiveness`, `lifetime` ≤ 0.8 s, `fixed_fps = 30` (enough for the pixel style, half the cost).

> **Decision F1:** HUD particles use **`CPUParticles2D`**, not GPU. At 12–20 particles per burst the CPU cost is
> tiny, and there is no particle shader for WebGL to compile on the first Serve. No textures:
> each particle is a scaled pixel square (fits the pixel style, no atlas to download). An atlas stays
> optional if shapes are needed later (stars, flames).

### 5.5 "Bloom" and aura without glow

- Signature aura: 2 additive sprites (soft circle + 4-frame flame flipbook) behind Apis, not `Environment.glow`.
- Card/gold shine: a `CanvasItem` shader with a moving diagonal band (procedural, similar to `_pulse`).

### 5.5a Celebration screens stay alive (9 Dec 2026)

Pick and celebration screens never stand still while they are open (Vampire Survivors level-up / chest feel).
One scene does the backdrop everywhere: **`LuxeFx`** (`scenes/ui/fx/luxe_fx.tscn`, script `scripts/ui/fx/luxe_fx.gd`),
instanced in the Chef's Flow pick (`FlowPick/Fx`, dim 0.8 + a halo behind each card), the Victory overlay
(`Overlay/VictoryFx`), town Level up and the champion End screen. While shown:

- **Light** child: `assets/shaders/luxe_light.gdshader` on a full-screen `ColorRect` (no textures). Gold rays turn
  (`spin`), the glow and card halos breathe (`pulse`, `pulse_speed`), the glow is banded. Worked out per 640×360
  grid cell, so the turning rays stay pixel-stepped. Colors from `art/canvas/lib/fx.js` flowLight.
- **Confetti** drawn in `_draw` on whole grid pixels, falling slowly like snow: `start_count` pieces are spread
  over the screen when it opens, more enter at the top (`fall_rate`), each drifts down at `fall_speed` with a
  side-to-side `sway`, and the strips tumble (flat → edge-on → upright, `tumble`). At most `max_bits` alive.
  No corner poppers (dropped 10 Dec 2026, with their sprite).
- **Twinkles** blink in turn (`twinkles`, `twinkle_speed`).
- Hidden → `_process` off and the confetti array is freed. The node runs with `process_mode = Always`.
- **FX Quality Low** (`FxDirector` sets `LuxeFx.low_quality`): half the confetti (start count, fall rate, cap).

Cards on those screens bob gently: **`IdleBob`** (`scripts/ui/fx/idle_bob.gd`), a node under the card that moves its
parent ±`amplitude` grid px, snapped to the 3 px grid, out of phase with its neighbours. It takes anything else
that moves the card (a container, a hover tween) as the new rest position, and `hold` parks it while the card is
hovered. The Flow pick card (`flow_pick_card.tscn` → `Bob`) lifts 8 grid px on hover and its `mod_glow` halo
breathes; the town Level up and Card picker cards get one each (`TownView.idle_bob`); the Card picker keeps its
`HoverPillar` (rising motes). The Signature cut-in rays (`CUTIN_SHADER`) turn for the whole 1.6 s cut-in.

### 5.6 Numbers & text

- Damage numbers: big pop → hold → fall, colored by tier. T2/T3 use the same **slam** as the announcer.
- Manga-style SFX text ("SIZZLE!", "CHOP!", "BAM!") as a Label with an ink outline, 1 font, pooled. Cheap and very "anime".

---

## 6. Cutscenes

### 6.1 Principles

- **Real time in the engine, not video.** Godot only plays Theora `.ogv`; on the web that decodes on a single CPU thread, is heavy, and the files are big. Real time also automatically matches the characters/dishes in play.
- **One scene per cutscene**, played by `CutscenePlayer` (`AnimationPlayer`) with tracks for: camera (`CutCamera` transform/FOV), node visibility, method calls (`chef.perform("victory")`, `Audio.sfx`, `FxDirector.impact()`), UI properties in `%FxLayer`.
- **Always skippable** (click / Space / Esc). Skip = jump to the last frame; duel state never depends on a cutscene.
- **Short.** Jam judges play 1–2 runs and will see the same Signature several times. The long version plays **once per run**, after that the short version (≤ 1.2 s).
- **Letterbox** (2 black ColorRects sliding in from top/bottom) = a cheap, effective "cutscene" signal.

### 6.2 Signature Dish (T3, ±2.5 s long / ±1.2 s short)

> **Decision F3:** long version 2.3 s, short 1.0 s, long version **once per session**. The world is frozen during the close-up
> (`HitStop.cutscene_factor = 0.02`), while the cutscene `AnimationPlayer` (manual mode), Apis (`Chef.set_anim_speed`),
> the cut-in and the SLASH word run in real time. `FxDirector.hold` holds the damage/KO cues until the impact beat, so the numbers
> and the rival's reaction land exactly on the impact frame. The camera returns to the duel **on** the impact frame (the two-color
> silhouette hides the cut). No voice line yet (waiting for assets).

| t (s) | Camera / world | 2D overlay | Audio |
|---|---|---|---|
| 0.00 | Hitstop, world desaturated, letterbox in | Radial speed lines, "SIGNATURE!" slam | whoosh |
| 0.25 | Cut to `CutCamera` close-up on Apis (low angle), aura on | Slanted cut-in panel (the existing bar) with the dish name | Apis voice line |
| 0.90 | Apis `perform("chop")` sped up, fire/steam particles | Manga text "SLASH! SLASH!" | chop ×3 |
| 1.40 | **Impact frame** (§5.2) | Black/cream silhouette | heavy hit |
| 1.55 | Cut back to the duel camera, dish appears on the table, rival flinches + Shocked | Damage number ×2 slam, flash | crowd roar |
| 2.30 | Letterbox out, control returns | — | — |

Short version: skip 0.25–0.90 (the close-up) and go straight to the impact frame.

### 6.3 Finish / KO (T3, ±2 s, then the existing announcer)

> **Decision F4:** `FinishCutscene` (win 1.5 s, lose 1.8 s) uses the same `FxCutscene` base class as the
> Signature. The camera starts **from the duel camera's transform** and glides to the marker (no cut). The HUD fades
> during the cutscene; the announcer waits for `FxDirector.finish_pending()`. A KO by Signature: the Finish is held until
> the Signature impact.

- **Win:** a long 0.25 s hitstop on the last Serve → impact frame → slow motion (`cutscene_factor = 0.3`) for 0.6 s while the camera slowly pushes toward the rival → rival `perform("lose")` → normal time scale → `FINISHED` → `YOU WINS!` (Announcer).
- **Loss:** no impact frame. Gradual desaturation, the camera slowly lowers toward Apis kneeling, the crowd goes quiet (stops bobbing). Then the existing `LOSER`.

### 6.4 VS intro (T2, ±2 s, before 3·2·1, Head Chefs only since 16 Dec)

> **Decision F4:** portraits were rendered from the GLB (360×420, transparent), not drawn. *(Replaced 4 Dec: the 2D rig `ChefPortrait`; the PNGs and their render script were removed.)*
> Only Apis and Tony at first; other rivals show name + title until their models exist.

- Diagonal split screen in `%FxLayer`: Apis on the left, the rival on the right. Uses **pre-rendered 2D portraits**
  (1 PNG per chef, made once), not a live render into an extra SubViewport: no extra 3D pass.
- Chef names slam, "VS" spins, horizontal lines move. All 2D, almost no cost.

### 6.5 Stretch

- Bruno phase 2: the camera orbits 180° around the table (Marker3D path), the `Sun` light turns red.
- Crowd "wave" (sine phase per column) when Hype is full.

---

## 7. Web optimization checklist

### 7.1 Shader & material prewarm (required)
- While loading (behind the Recipe Book / before 3·2·1): show **every** FX material, particle (`restart()` + 1 frame), the `fx_lines` shader, and set every `fx_*` uniform to a value > 0 for 1 frame under a black overlay.
- The goal is for WebGL to compile every variant before the big moments. Without this, the first Signature stutters.

### 7.2 Other
- [ ] StageViewport at 640×360 (or 960×540 as a compromise), `msaa_3d` off.
- [ ] `render_target_update_mode`: a 3D viewport that is not visible (CutCamera unused) is **not** rendered. Use one viewport and switch the `current` camera, not two viewports.
- [ ] FX textures: one atlas, `nearest` filter, no mipmaps.
- [ ] Every FX node `visible = false` when idle (hidden CanvasItems are not drawn).
- [ ] Particles `fixed_fps = 30`, `one_shot`, `local_coords` as needed.
- [ ] No `instantiate()`, `load()` or node `new()` on the hit path. `preload` everything.
- [ ] FX audio as short mono `.ogg`. Voice lines preloaded before the Signature is available.
- [ ] **F3** debug overlay: FPS, `Performance.TIME_PROCESS`, draw calls, active particles. Used when testing the Web build.
- [ ] **FX Quality Low** (automatic or manual): particles ×0.5 (LuxeFx confetti too), `fx_chroma`/`fx_radial` off, short cutscene version, crowd does not bob.
- [ ] Test in a real Web build (not the editor): Chrome + Firefox, laptop iGPU, 1600×900 and 1280×720 tabs.

---

### 7.3 F5 results (24 Nov 2026)

| Measure | Before | After | Notes |
|---|---|---|---|
| Draw calls during a duel, desktop 1280×720 | 254 | 169 | Crowd of 32 capsules → 1 MultiMesh (−85). Biggest remainder: HUD ±130 |
| Draw calls during a duel, Web build | 272 | 174–188 | F3 overlay in Chromium |
| First-use frame spike (fx_drive) | – | ×1.9–2.2 median | Limit ×4; prewarm works |
| Median frame with FX vs idle | – | +3–5 ms (software renderer) | Small |
| Worst-case particles | – | 92 / 150 | fx_check |

- Web build tested in Chromium (WebGL 2, SwiftShader = CPU rendering): loads, VS, duel, card drag, Serve + FX, no
  console errors. FPS there (±7) does not represent a real GPU, so auto-quality picked Low right away: **needs a test
  on a real laptop** for FPS numbers.
- Found and fixed: the Web export dropped `RecipeDef.requires` (Godot 4.7.2 text→binary conversion); the conversion
  is turned off in `project.godot` (`export/convert_text_resources_to_binary=false`, see [RELEASE.md](RELEASE.md)).
- Open note: Chromium reports "GPU stall due to ReadPixels" at start (reported 4× then hidden). Source unknown
  (possibly the `hint_screen_texture`/depth copy in `pixel_post`); check on a real GPU.
- The HUD (±130 draw calls) is the next optimization candidate, outside the FX scope.

## 8. Assets needed

| Asset | Count | Format | Source |
|---|---|---|---|
| Particle atlas (crumbs per tag, steam, smoke, star, sparks, 4-frame flame) | 1 atlas 128×128 | PNG, nearest | Hand-drawn / Nano Banana, then cleaned to the 24-color palette |
| Confidence bar crack | 3 stages | small PNG | Hand-drawn |
| VS portraits (Apis, Tony, Rosa, Marco, Élodie, Bruno) | 6 | PNG 320×360 | 3D model render + pixel filter, screen capture |
| Signature impact frame illustration (optional) | 1–2 | PNG 640×360, 2 colors | Hand-drawn |
| Manga SFX text font | 1 | bold pixel font | The theme exists; check whether it is enough |
| SFX: whoosh, heavy hit, clang, sizzle, crowd roar/gasp, glass crack | ±8 | OGG | ElevenLabs SFX |
| Voice: Apis Signature shout, KO line per rival | 1 + 6 | OGG | ElevenLabs |

Shaders (all procedural, no textures): `pixel_post` (extended), `fx_lines`, `fx_shine`, `fx_flash_ui`.

---

## 9. Roadmap

Ordered by **biggest impact per hour of work**. Every finished phase = commit + tests + merge into `main` (CLAUDE.md).

| Phase | Content | Estimate | Visible result |
|---|---|---|---|
| **F0 Foundation** ✅ | `FxDirector` + `HitStop` (time scale owner, TurnDirector adjusted) + trauma `Shake` + `FxCue` resource + flash/desat uniforms + prewarm | 1 day | Serve feels "heavy" even without particles |
| **F1 Juice T0–T2** ✅ | Particle pool (crumbs, steam, smoke), number slam per tier, punch zoom, manga SFX text, bar crack, crowd jumps together | 1–1.5 days | Every action has feedback; Perfect feels different from Cooked |
| **F2 Impact frame** ✅ | `fx_impact`, `fx_chroma`, general `fx_lines`, Reduce Flashing version | 0.5 day | The first "anime" moment |
| **F3 Signature cutscene** ✅ | `CutCamera`, `CutscenePlayer`, letterbox, long + short versions, skip | 1–1.5 days | GDD Signature moment delivered |
| **F4 Finish + VS intro** ✅ | KO win/lose, 2D VS screen | 1 day | Duel start and end feel like a TV show |
| **F5 Optimization & QA** ✅ | 640×360 viewport, F3 overlay, FX Quality Low, Web build test in 2 browsers | 0.5–1 day | ≥ 45 fps on an iGPU |
| **Stretch** | Bruno phase 2, crowd wave, pre-drawn impact frame illustrations | — | — |

> Part of F5 was best done **before F1** (viewport + F3 overlay), so every FX is judged in its final conditions.

**Cut order if time runs short:** Stretch → VS intro (text banner only) → long Signature cutscene
(short version only) → `fx_radial`/`fx_chroma` → manga text. **Never cut:** hitstop, shake, impact frame,
prewarm. They are the cheapest and the most felt.

---

## 10. Tests

| Test | Kind | Content |
|---|---|---|
| `tests/fx_check.gd` | headless | Every `data/fx/*.tres` is valid, tier ↔ budget (e.g. T0 may not have a flash), every `Duel` signal in §3.2 has a cue |
| `tests/fx_drive.gd` | window | Plays Serve Cooked / Perfect / Signature / KO, saves screenshots on the impact frame, measures the max frame time (fails on any frame > 50 ms after prewarm) |
| `tests/ui_drive.gd` | window | FX never blocks drag/click (FxLayer `mouse_filter = IGNORE`); the Flow pick and Victory backdrops keep moving (two frames 1 s apart differ) and the pick FX stops when it closes |
| `tests/town_gallery.gd` | window | Level up and End screen LuxeFx keep moving, an idle Card picker card bobs on the 3 px grid, LuxeFx stops when its screen closes |
| `tests/hit_probe.gd` | window | UI shake does not move click areas permanently |

---

## 11. Open questions

- [x] ~~Impact frame: 2 colors or black and white?~~ → **ink/cream**, F2.
- [ ] May rivals have a mini cut-in (T2) on a big Serve, or does the Signature stay visually exclusive to Apis?
- [ ] Voice lines: how many are realistic from ElevenLabs before 13 Dec?
- [x] ~~Long cutscene "once per run" or "once per duel"?~~ → once per session (`long_once`), F3.
