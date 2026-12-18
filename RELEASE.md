# RELEASE — Web build & jam upload checklist

OpenGame Game Jam #1 · first upload target **14 Dec 2026** · deadline **18 Dec 2026, 23:59 PT** (≈ 19 Dec 14:59 WIB).
Jam requirements come from GDD §9 ("Jam requirements checklist"); this file is the hands-on procedure.

## 1. One-time setup

- Export templates for **Godot 4.7.2** must be installed in `%APPDATA%\Godot\export_templates\4.7.2.stable\`
  (Editor → *Manage Export Templates* → *Download and Install*, or unzip the official
  `Godot_v4.7.2-stable_export_templates.tpz`; only `web_nothreads_debug.zip` / `web_nothreads_release.zip` are needed).
- The **Web** preset in `godot/export_presets.cfg` is ready:
  - Compatibility renderer (WebGL 2). Never switch the project to Forward+.
  - `variant/thread_support=false`, so the host needs no COOP/COEP headers (no SharedArrayBuffer).
  - `exclude_filter="tests/*, debug/*"`: test scripts and the dev-only debug tool (`debug/gauntlet_debug.tscn`) are not shipped.
- `project.godot` keeps `editor/export/convert_text_resources_to_binary=false`. Godot 4.7.2's text→binary
  conversion on export drops `RecipeDef.requires` (a PackedStringArray), so every recipe would need nothing in
  the Web build. Do not turn it back on.

## 2. Export

From the repo root:

```powershell
powershell -File tools\export_web.ps1
```

It exports the Web preset to `godot/build/web/` (git-ignored), copies the OpenGame SDK (`tools/opengame_sdk/`) next to
`index.html`, and fails if a file is missing or debug code got into the pack. Do not upload an export made from the
editor: it has no SDK file, so the ready signal is never sent (the game still runs).

**Ready signal:** node `OpenGameHost` in `main.tscn` (`scripts/opengame_host.gd`) calls `OpenGame.init()` and, after the first
frames of the title, `OpenGame.ready()`. Builds without threads must ship the SDK themselves
([docs](https://docs.opengame.io/engines/services)). To test it, load `index.html` in an iframe and listen for the message
`{og: 1, type: "ready", phase: "playable"}`.

**Achievements (19 Dec):** 8 declared in `tools/opengame_sdk/opengame.json`, the manifest `export_web.ps1` copies into the
build (title, kind and the rest as at the first publish). `OpenGameHost.unlock(id)` calls `og.achievements.unlock` once per
page and ignores the answer. Hooks: `watch(duel)` (first_win, signature, perfect_dish = 2 dishes in one Serve, big_combo =
300+ damage, flow_pick), `watch_almanac` (almanac_10 = 10 recipes), and Main's season / Gauntlet end screens
(championship, gauntlet_clear). Thresholds are `@export` on the node. Outside OpenGame the SDK answers `unavailable`;
a private preview answers `unavailable_in_preview`, so unlocks only show on the published game. Checked locally 19 Dec:
the tutorial's Toast + Omelette Serve and win sent `perfect_dish` and `first_win`, no console errors.

Check:

- [ ] Export log has no errors (warnings about unused files are fine).
- [ ] No debug or test code in the pack: `Select-String -Path godot\build\web\index.pck -Pattern gauntlet_debug,balance_runner -SimpleMatch -Quiet` prints `False`.
- [ ] `index.html` sits at the root of `build/web/` next to `index.pck`, `index.wasm`, `index.js`.
- [ ] Size: record it below. The jam limit is < 50 MB for the initial download. Uncompressed the build is ~62 MB
      (`index.wasm` 39.5 MB is the Godot engine itself), **~28.5 MB gzipped**; check that the host serves it compressed
      (uncompressed it is over the limit). The pck (22 MB) is mostly audio and textures: that is the part to shrink if needed.

## 3. Local browser test

Serve the folder over HTTP (opening `index.html` from disk does not work): the `web-build` config in
`.claude/launch.json`, or:

```powershell
python -m http.server 8060 --directory godot\build\web
```

Open http://localhost:8060/ in Chrome and Firefox and check:

- [ ] First frame < 10 s; title screen appears.
- [ ] A full day: hub → duel board → duel (drag cards, Serve, End Turn, Signature) → result → back to the hub. Screens wipe, the menu (Esc) changes the volume.
      Automated drag works only with the events Godot listens to: `mousedown` on the canvas, then `PointerEvent("pointermove")`
      in ~20 steps over ~0.4 s, then `mouseup` (an instant drag or `mousemove` is ignored).
- [ ] Recipes match in the Web build (a dish forms on the Counter; guards the binary-conversion bug above).
- [ ] Audio plays after the first click (browsers block audio before a user gesture).
- [ ] No errors in the browser console. F3 overlay: ≥ 45 fps on a real laptop GPU (SwiftShader numbers do not count).
      In the Claude browser pane, measure only while the pane is shown: hidden, it is throttled to ~3 fps.
- [ ] Window sizes: 1920×1080, 1366×768, 1280×720 (resize the browser; every button clickable).
- [ ] Text uses a real font, not Godot's fallback (the theme's SystemFont "Trebuchet MS" does not exist on the web;
      ship an OFL font in `assets/` and set it in `assets/ui_theme.tres` before the upload).
- [ ] Save/Continue survives a page reload (`user://` maps to IndexedDB on the web).

## 4. Upload (jam page)

OpenGame takes the build through its CLI ([jam guide](https://docs.opengame.io/guides/jams.md)); there is no zip to
upload by hand and no other host. From `godot/build/web/`:

```powershell
npm i -g @opengamehq/cli                     # once
opengame login                               # once
opengame check .
opengame deploy . --no-build --title "Finale" --wait
```

A deploy is only a private preview. The entry counts once it is **published** (deploy page: Confirm details → Enter
the jam → track, models used, sponsor account emails → Publish). The deploy must start before the deadline.

- [ ] Page: title, short pitch, controls (drag cards, E = End Turn, S = Serve, hold click = fast-forward, Esc = menu, F11 = fullscreen),
      3–5 screenshots, the gameplay video (kept in `P:\PROJECT\OpenGameJam_media`, not in git).
      Trailer: `finale_trailer.mp4` there (52 s, 1080p60). Rebuild with `sh tools/trailer/make_trailer.sh <out.mp4>`;
      the cut list is `CUTS` in `tools/trailer/cut.mjs` (`… cut` re-cuts without recording again).
- [x] Track: **Strategy**, no sponsor tracks (§5, 18 Dec).
- [ ] Credits on the page and in-game: fal, ElevenLabs, pixelfx (MIT, `godot/assets/fx/pixelfx/README`), Lumina SFX
      sources (CC0), fonts (OFL, with their license files), Godot Engine (MIT).
- [ ] Check the fal and ElevenLabs terms for commercial/jam use of generated assets.
- [ ] No login, ads, tracking or API keys in the build (`grep -ri "key" godot/build/web/*.js` finds nothing of ours).
- [x] Ready signal (`og.ready()`) via the OpenGame SDK (§2). Check on the real host that the page reports it.
- [ ] Optional: follow the page's pause and mute buttons (`onPause`, `audio.onHostMute`); the game ignores them now.
- [x] The OpenGame checks look for "a tip jar" under payments ([limits](https://docs.opengame.io/reference/limits)):
      our Skip Tag that pays in-game Tips is called **Windfall**.
- [ ] Play the uploaded build once on the jam host itself (first frame < 10 s there too).
- [x] Tag the commit: `jam-final` is the published build, version 1.2 (f1d0985, moved 19 Dec; earlier: 1.1 bf31b8d, first publish 02729e4).

## 5. Export log

| Date | Commit | Size (MB) | Result |
|---|---|---|---|
| 8 Dec 2026 | workflow-audit branch | 67 raw / ~34 gzip | Dry run in Chromium (Claude browser pane): title → Day 1 → VS → Recipe Book (recipe steps intact) → duel → End Turn → rival turn, no console errors. Not checked: dragging cards, a full duel, FPS on a real GPU, Firefox. |
| 16 Dec 2026 | bc9ec80 | 62 raw / ~28.5 gzip | Export clean, no test or debug code in the pack. Chromium (Claude browser pane), RTX 2060, 1600×900: Gauntlet → Grill → a full duel with Tony won in 3 turns by dragging cards → Victory. Recipes match, Serve notes play (do-re-mi, then the chord), 60 fps (one 100 ms frame at the KO), no console errors. Season save and Tips setting survive a reload; title and day card fine at 1366×768 and 1280×720. Found: the Overcook count was cut ("0 / 12" showed as "0 / 1"); fixed the same day and exported again. Not checked: Firefox, a weak laptop GPU, the sound by ear, Head Chef duels, the duel at small sizes, the upload host. |
| 16 Dec 2026 | OpenGame ready signal | 62 raw / ~28.5 gzip | Title loads; an iframe host page receives `ready` / `playable` 2.1 s after opening (local server). Not checked: the real OpenGame page. |
| 18 Dec 2026 | b5211e4 | 55 raw / ~26 on the wire | `opengame check` 0.13.30: no blockers (notes: size, and `alert` in Godot's loader, which the game never calls). Title loads in the Claude browser pane, no console errors. The game keeps 16:9, so it letterboxes at 3440×1440 and 1024×640; OpenGame lists that as a warning. Not checked: a duel, the real OpenGame page. |
| 18 Dec 2026 | 02729e4 | 55 raw / ~26 on the wire | **Published and entered** (wawan): https://opengame.io/g/94586fw37v, release 462dab5e, version 1.0. Track Strategy; models Claude, Claude Code, ElevenLabs, other (Google Flow Music); no sponsor tracks (fal assets are not visible in the game, ElevenLabs only a few SFX). Review passed with no blockers; the game boots on the jam page. Page media (18 Dec): the trailer, 9 screenshots and our own banner (trailer end frame at 48 s, `banner.png`), all kept in `P:\PROJECT\OpenGameJam_media`; the banner OpenGame generated is no longer used. |
| 19 Dec 2026 | bf31b8d | 55 raw / ~26 on the wire | **Redeployed, live as version 1.1** (release a669826a): the 8 OpenGame achievements (§2). Review passed; the jam entry stays Entered, track Strategy, with the same answers. |
| 19 Dec 2026 | f1d0985 | 55 raw / ~26 on the wire | **Redeployed, live as version 1.2** (release d88daccd): playtest juice (tip focus with muffled music, On Fire edge warning + alarm, last Heat blink + ding; JUICE_PLAN §8). Review passed; jam entry still Entered, track Strategy. |
