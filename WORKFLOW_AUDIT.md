# FINALE — Project & Workflow Audit (8 Dec 2026)

A snapshot of the whole repo after the Combo Stack and layout D work (`main` at 7cc291b), as input for a
cleanup/refinement session. Jam deadline: **18 Dec 2026** (first upload target **14 Dec**), so ~6 days to
the first upload. Items are ranked: **P1** = do before the first upload, **P2** = worth it, **P3** = nice to have.

---

## 1. Git and worktrees

| # | Finding | Pri | Suggested action |
|---|---|---|---|
| G1 | **36 worktrees** under `.claude/worktrees/` (1.8 GB). 35 of their branches are fully merged into `main`. | P1 | Remove merged worktrees + branches (`git worktree remove`, `git branch -d`). Keep only the active one. |
| G2 | `claude/duel-logic-progress-dda77c` is **not merged** (1 commit, `ba45a47` "Add Course Path…", 22 Nov). The Course Path was later built differently and is itself superseded by the calendar. | P2 | Confirm with the user, then delete the branch (nothing to keep). |
| G3 | Uncommitted work in 4 old worktrees: `pixel-font-continuation` (8 modified files incl. `duel_ui.tscn`, `duel_ui.gd`, `ui_theme.tres`, new `assets/fonts/`), `opengame-jam-free-credits` (`scripts/nano-banana.ts`, package.json), `gameplay-video-ffmpeg` (`media/`), `ui-ux-layout-rework` (`art/the_pass/raw/`). | P1 | Ask the user per worktree: keep (copy out / commit) or discard. The pixel-font edits are against an old `duel_ui` and will not merge cleanly; salvage only `assets/fonts/` if wanted. |
| G4 | `main` is **95 commits ahead of `origin/main`**, last push 25 Nov. No off-machine backup of two weeks of work. | P1 | Push `main` (user's call). |
| G5 | Editor noise in the main checkout: modified `project.godot`, two character `.jpg.import`, 10 untracked `.uid`. | P2 | Decide one rule: commit all `.uid` files (Godot 4 recommends tracking them). Today 88 `.uid` are tracked, but 10 test/shader ones are not, which is inconsistent. Commit the `.import`/`project.godot` changes once if they are real editor upgrades. |

## 2. Documentation

12 design docs at the root (~3,600 lines). Several describe systems that are no longer in the game.

| # | Finding | Pri | Suggested action |
|---|---|---|---|
| D1 | No single "what is true now" doc. A new session has to read GDD + COMBO_STACK + UI_REDESIGN + LEVEL_DESIGN and the supersede notes at the top of each. | P1 | Make `GDD.md` the single source of truth for the current game; move superseded docs to `docs/archive/`. |
| D2 | `REALTIME_DUEL.md` (v2, realtime) was prototyped in `prototype/realtime/` and **dropped**; the game went to Combo Stack (v3). `GRAND_DESIGN.md` still opens with "the duel is being reworked into a realtime card battler". | P1 | Archive `REALTIME_DUEL.md` + `prototype/realtime/`; fix the GRAND_DESIGN banner (or archive the turn/duel parts that Combo Stack replaced). |
| D3 | `COMBO_STACK.md` status line still says "For review with the user before any game code", but it is in the game and tuned. | P1 | Update the status to "implemented, 7 Dec" and keep it as the Combo Stack spec, or fold it into GDD §4. |
| D4 | `LEVEL_DESIGN.md`: Course Path spine (§2, §6) superseded by the calendar run (3 Dec). | P2 | Archive the superseded parts; keep the rival ladder / economy that still apply. |
| D5 | `FX_MASTERPLAN.md` is written in Indonesian; `godot/README.md` has Indonesian sections (FX part). Rule: docs are English. | P2 | Translate. |
| D6 | `CLAUDE.md` lists design docs but not `LEVEL_DESIGN`, `FX_MASTERPLAN`, `ANIMATION_DESIGN`, `CHARACTER_PLAN`; it still points to `REALTIME_DUEL.md` as current. Test list misses `balance.gd`, `run_balance.gd`, `gameplay_demo.gd`, `glb_render.gd`. | P1 | Rewrite CLAUDE.md: a short "current docs" list, an "archive" line, a test table (headless vs window, what each covers, how long it takes). |
| D7 | `godot/README.md` line 65 says `main.gd` is "cookbook → duel"; structure section and TS port table are from the Nov migration. References `tests/portrait_render.gd`, which does not exist. | P2 | Refresh the README (structure, current flow, test commands) and drop the TS port table. |
| D8 | `main.gd` Balance group comment points to `tests/balance.gd`, which measures the old two-station duel. | P3 | Point it to `tests/combo_balance.gd`. |

## 3. Code (Godot)

No TODO/FIXME markers and no orphan scripts (every script is referenced by a scene or class name).
The weight is in **legacy modes kept alive behind flags**:

| # | Finding | Pri | Suggested action |
|---|---|---|---|
| C1 | **Two duel models live side by side**: the two-station model (`Kitchen.combo = false`, default in `Duel`) and Combo Stack (`main.combo_stack = true`). `duel.gd` has ~20 `k.combo` branches, `duel_ui.gd` ~28. Rivals still use two stations by design. | P2 | Decide: is two-station Apis ever coming back? If not, remove the player-side two-station paths (and make `combo` the default) after the jam upload, not before. |
| C2 | **Three run modes**: calendar (`SeasonDirector`), old Course Path (`RunDirector`, `course_path_view.gd`, `run_state.gd`, `rewards.gd`), and single duel. Course Path is superseded. | P2 | Keep single duel (dev/practice). Retire Course Path + `course_drive.gd` once nothing in the calendar depends on `RunState`/`rewards.gd` (check: `main._rewards` still uses `run_director`). |
| C3 | Huge files: `duel_ui.gd` 2,468 lines, `duel_ui.tscn` 3,123, `town.tscn` 1,783, `duel.gd` 1,581, `tests/sim.gd` 1,535. | P3 | Split `duel_ui.gd` by concern (counter tray, pass/score, rival side, count-up) into child-node scripts once C1 is done. Not before the jam. |
| C4 | Old balance harnesses `tests/balance.gd` and `tests/run_balance.gd` still run the two-station duel / Course Path. Their numbers no longer describe the shipped game. | P2 | Retire them, or port `run_balance` to the calendar + Combo Stack (whole-run win rate is still missing; `combo_balance.gd` covers single fights). |
| C5 | Rival damage is too low on Hard and Élodie (4–5 per turn): win rate 95–100 % against a 60–65 % target. | P1 | Tune rival damage (open follow-up from the 7 Dec balance pass). |

## 4. Repo root (non-Godot)

| # | Finding | Pri | Suggested action |
|---|---|---|---|
| R1 | The old Vite/TS game is still at the root: `src/`, `index.html`, `vite.config.ts`, `tsconfig.json`, `package.json`, `dist/` (built), `node_modules/` (62 MB, ignored). `scripts/*.ts` export data/icons for the Godot migration. | P2 | Move to `legacy/web/` (or delete; it is in git history). Check first whether `scripts/export-godot-*.ts` or `scripts/sim.ts` are still used — likely not. |
| R2 | `art/` is 112 MB with 243 tracked files (mockups, raw sheets, Blender). `.git` is 123 MB. | P3 | Fine for now. Keep big raw art out of git going forward (or Git LFS). |
| R3 | `godot/.gitignore` correctly ignores `.godot/` and `build/`. The root `.gitignore` has no rule for scratch output like `media/` (video renders). | P3 | Add `media/` if videos keep being rendered into the repo. |

## 5. Tests (run on 8 Dec, `main` = 7cc291b)

Full run took ~35 min (incl. two 10-min timeouts).

| Test | Result | Time |
|---|---|---|
| sim | PASS | 112 s |
| combo_sim | PASS | 239 s |
| season_check | PASS | <1 s |
| audio_check | PASS (exit-time "resources still in use" engine error, harmless) | 1 s |
| fx_check | PASS | 35 s |
| glb_check | PASS | 1 s |
| balance / run_balance | run, but measure the **old** duel/Course Path (→ C4) | ~105 s each |
| course_drive, season_drive, gimmick_drive, chef_drive, chef_rig_drive, fx_drive | PASS | 2–62 s |
| ui_drive | **flaky**: first run failed ("rival turn is paced (2-8 s): 1830 ms", End Turn, Chef's Flow pick, then an out-of-bounds script error at `ui_drive.gd:206`); the rerun passed | ~2 min |
| **hit_probe** (1366×768) | **FAIL, 8 misses**: the **End Turn button** (rect 1656,828 180×189) is partly covered by an unnamed `@Control@33` created from code, so clicks on its upper part do not reach it. Introduced with layout D. | 24 s |
| gameplay_demo | hangs headless (it needs a window; it is a video recorder, not a test) | — |

New items from the run:

| # | Finding | Pri | Suggested action |
|---|---|---|---|
| T1 | End Turn partly unclickable (hit_probe). A real player-facing bug. | **P1** | Find the code-spawned Control over the button (likely layout D count-up/overlay), set `mouse_filter = IGNORE` or move it into the scene as a named node. |
| T2 | ui_drive is timing-sensitive; one failing check cascades into a script error. | P2 | Widen the pacing window or measure in game time; guard the Chef's Flow array index so a failure reports instead of crashing. |
| T3 | `gameplay_demo.gd` lives in `tests/` but is a tool. | P3 | Move to `tools/` or document it as "not a test". |

## 6. Workflow (how sessions work)

| # | Finding | Pri | Suggested action |
|---|---|---|---|
| W1 | Every session makes a new worktree and never cleans it up (→ G1). | P1 | Add a step to the CLAUDE.md workflow: after merging into `main`, the session's worktree may be removed (the app's archive/cleanup does this). |
| W2 | The full test suite takes ~15 min and there is no single command for it. Sessions pick tests ad hoc. | P1 | Add `tools/run_tests.ps1` (headless group + window group, summary table, `-Quick` flag for sim + season_check + ui_drive). Reference it in CLAUDE.md. |
| W3 | Window drives need an output folder argument; each session invents one. | P3 | Default to `user://drive_out` when no argument is given. |
| W4 | `.uid` handling is inconsistent (→ G5), which leaves the user's main checkout dirty after every editor session. | P2 | Track all `.uid` files. |
| W5 | Docs drift: each feature session adds a supersede banner instead of updating the current doc (→ D1). | P1 | CLAUDE.md rule: "update GDD.md to match the code in the same commit; archive, don't banner". |
| W6 | Jam release path not written down: no Web export check, no upload checklist (itch.io page, build size, sponsor credits for fal/ElevenLabs). `export_presets.cfg` exists. | P1 | Add a `RELEASE.md` checklist and do one test Web export before 14 Dec. |

## 7. Suggested order for the refinement session

0. T1 End Turn click bug (small, player-facing).
1. G4 push (user's call), G3 decide on stray work, G1/G2 clean worktrees and branches.
2. W2 test runner script, G5/W4 `.uid` rule.
3. D1–D7 docs: archive superseded docs, rewrite CLAUDE.md and README.
4. W6 Web export dry run + release checklist.
5. C5 rival damage tuning.
6. After the jam upload: C1–C4 code cleanup, R1 legacy web removal.

## 8. Status after the refinement session (8 Dec)

| Item | Status |
|---|---|
| T1 | Not a game bug: the "cover" was the Announcer's YOUR TURN banner (a deliberate click blocker) still playing when the probe started. `hit_probe` now waits for it and names blockers by path/script/rect. |
| G1/G2 | Done: 34 worktrees + branches removed, incl. `duel-logic-progress-dda77c`. Kept: this session's, `game-asset-layout-design`, `ingredient-card-balance` (live sessions). |
| G3 | Video and `art/the_pass/raw` moved to `P:\PROJECT\OpenGameJam_media` (outside git); pixel-font edits and `nano-banana.ts` discarded (user's call). |
| G4 | Done: `main` pushed. |
| G5/W4 | Done: all `.uid` tracked (main's values), editor `.import`/`project.godot` committed. |
| W2 | Done: `tools/run_tests.ps1` (`-Quick`, `-Headless`, `-Only`); counts FAIL lines and script errors too. |
| D1–D8, W1, W5, R3 | Done: GDD = source of truth, realtime duel archived, banners fixed, FX docs translated, README + CLAUDE.md rewritten, `/media/` ignored. |
| W6 | Done: templates installed, Web export works (67 MB raw / ~34 MB gzip), dry run in Chromium OK. See RELEASE.md for what is still unchecked. |
| C5 | Done: `hard_pressure` 1.7, `elite_pressure` 2.3 (GDD §4.1). |
| T2 | Done: ui_drive waits on state; the root cause of the failures was Tony sometimes dying to the big example Serve. |
| Open | C1–C4, R1 (after the jam upload), T3, W3, R2. Fixed in this session: the Recipe Book footer said "any order still cooks". New: the rival "..." think bubble looked placed over Apis's slab in the Web build (check). |
