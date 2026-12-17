# CLAUDE.md — FINALE

Game jam deckbuilder (OpenGame Jam #1, upload deadline **18 Dec 2026**, first upload target 14 Dec).
Godot 4.7 project in `godot/`; the old Vite/TS version in `src/` is reference only.
All docs, code and in-game text are English.

## Docs

Current (keep these true to the code):

| Doc | What it covers |
|---|---|
| `GDD.md` | **Source of truth** for the game as built: Combo Stack duel (§4), calendar season (§5), content, tech |
| `COMBO_STACK.md` | Combo Stack design reasoning, sim results, open questions (rules summary lives in GDD §4) |
| `GAUNTLET.md` | Gauntlet, the second mode (built 15 Dec): plan, tuning, tests, next step Endless Ante (rules summary in GDD §5.11) |
| `GRAND_DESIGN.md` | Turn sequence, rival AI, RNG, Chef's Flow, Almanac (station parts superseded by the Combo Stack) |
| `MODIFIERS.md` | Every Chef's Flow modifier |
| `LEVEL_DESIGN.md` | Rival ladder, rewards, economy (Course Path §2/§6 superseded by the calendar) |
| `ART_DIRECTION.md`, `UI_REDESIGN.md` | Visual direction, HUD; layout D is the shipped duel layout |
| `JUICE_PLAN.md` | Juice pass of 17 Dec (built): music fades, per-card Serve attack, plain main menu, missing animations (backdrop, screen wipe and menu: GDD §7) |
| `FX_MASTERPLAN.md` | FX tiers, cutscenes, Web performance budget |
| `CHARACTER_PLAN.md`, `ANIMATION_DESIGN.md` | Characters, Blender → GLB pipeline, clips |
| `godot/README.md` | How to run, project structure, test table, FX/audio wiring |
| `RELEASE.md` | Web export + jam upload checklist |
| `WORKFLOW_AUDIT.md` | 8 Dec project audit and its open items |

Archive: `docs/archive/` holds dropped designs (`REALTIME_DUEL.md` + its HTML prototype, `ENDLESS.md`). Do not treat them as current.

## Workflow rules

1. **Merge into `main` when an implementation is done.** The user keeps the Godot editor open on the
   **main checkout** (`P:\PROJECT\OpenGameJam\godot`, branch `main`); sessions usually run in a worktree
   under `.claude/worktrees/…`, which the editor never sees. When a piece is finished and its tests pass:
   1. Commit on the worktree branch.
   2. `git -C P:/PROJECT/OpenGameJam status` first. Editor noise (reordered `project.godot`, `.import`, new `.uid`)
      is fine to leave if the merge does not touch those files. Any other uncommitted work there is the user's:
      stop and ask before merging over it.
   3. Merge into `main` **in the main checkout** (`git -C P:/PROJECT/OpenGameJam merge <branch>`). On conflicts,
      merge `main` into the branch in the worktree first, resolve, then merge again.
   4. Tell the user to save/close open scenes in the editor first if they may have unsaved edits.
2. **Docs move with the code.** Update `GDD.md` (and the doc that owns the system) in the same commit as the code
   change. When a design is replaced, rewrite the current doc and move the old one to `docs/archive/`;
   do not stack "superseded" banners on top of docs.
3. **Clean up after yourself.** Once a session's branch is merged into `main`, its worktree and branch may be
   removed (`git worktree remove`, `git branch -d`, or the app's archive/cleanup). Never remove a worktree
   that has uncommitted work or belongs to a running session.
4. **Commit every `.uid` file** Godot creates (Godot 4 tracks resources by UID). A fresh worktree generates
   its own UIDs for untracked scripts; if `main` already has one for that file, use main's.
5. Do not push unless asked.

## Godot conventions

- New systems are **nodes in scenes**, not spawned from code: system nodes in `scenes/main.tscn`
  (wired in `main.gd`), HUD pieces as unique-named nodes in `scenes/ui/duel_ui.tscn` (read via `%Name`).
  Tunable values are `@export` so they show in the Inspector.
- `scripts/core/` is pure logic (no nodes); visuals listen to `Duel` signals.
- Godot binary: `H:\Godot_v4.7.2-stable_win64_console.exe`. A fresh worktree (or after adding a `class_name`
  script) needs `--headless --path godot --import` first so the class cache knows it.
- Legacy paths still in the code (do not extend them): the two-Station duel (`Kitchen.combo = false`), the
  Course Path run (`RunDirector`, `course_path_view.gd`). Cleanup is planned after the jam upload (audit C1–C2).

## Tests

Run from the repo root (logs in `%TEMP%\finale_tests`):

```powershell
powershell -File tools\run_tests.ps1 -Quick      # sim + season_check + gauntlet_check + ui_drive, ~4 min, before every merge
powershell -File tools\run_tests.ps1             # full suite, ~15 min
powershell -File tools\run_tests.ps1 -Only hit_probe,fx_drive
```

| Group | Tests |
|---|---|
| Headless | `sim`, `combo_sim`, `season_check`, `gauntlet_check`, `audio_check`, `fx_check`, `glb_check` |
| Window (opens a game window) | `ui_drive` (timing-sensitive, rerun once), `hit_probe`, `season_drive`, `gauntlet_drive`, `debug_drive`, `coach_drive`, `town_gallery`, `juice_drive`, `course_drive`, `gimmick_drive`, `chef_drive`, `chef_rig_drive`, `fx_drive` |
| Measurements, not pass/fail | `run_sim` (whole calendar runs, GDD §5.10), `combo_balance` (single fights per tier), `gauntlet_sim` (whole Gauntlet runs), `balance` / `run_balance` (old duel, outdated) |
| Tools | `gameplay_demo` (Movie Maker recording, needs a window), `trailer/` (the trailer's shots, run by `tools/trailer/make_trailer.sh`), `glb_render` |

Details per test: `godot/README.md` → Tests.

Dev-only debug tool: `godot/debug/gauntlet_debug.tscn` (jump to a Gauntlet table, force a win, bot odds; GAUNTLET.md §6).
Keep debug code in `godot/debug/` (excluded from the Web export), never in `scripts/` or `main.tscn`.
