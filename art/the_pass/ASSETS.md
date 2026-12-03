# The Pass — UI/UX & background assets

Source look: `art/layout/the_pass_pixel.png` (Nano Banana Pro render of the *The Pass* wireframe).
Layout reference: `art/layout/the_pass_wireframe.png` (1920×1080, same as the Godot viewport).
Proof that the set works together: `the_pass_assembled.png` (all BG layers + UI sprites, no cards).

Scope: HUD / UX pieces and the background mood. **Not included:** cards (separate track) and the two chefs
(they become 3D).

## Pipeline

1. Crop the element out of the pixel render (`tools/imgtool.gd crop`).
2. **Nano Banana 2** (`fal-ai/nano-banana-2/edit`) with `[full render, crop]` as references, asked to redraw only
   that element on flat magenta `#FF00FF`. Raw outputs are kept in `raw/`.
3. Key magenta to alpha, despill the purple fringe, trim, and split sheets into one file per sprite
   (`tools/imgtool.gd key … [split]`). BG layers use `bgkey`: erase leftover areas, key, keep the full 16:9 frame
   so all layers line up.
4. Check: `tools/assemble.gd` + `tools/assemble_spec.txt` rebuild `the_pass_assembled.png`.

Run the tools with the Godot binary, for example:
`H:\Godot_v4.7.2-stable_win64_console.exe --headless -s art/the_pass/tools/imgtool.gd -- key raw/bells.png ui/bells split`

## 1. Background (full frame 2752×1536, stacked back to front)

| File | Layer | Notes |
|---|---|---|
| `bg/bg_sky_street.png` | Night sky + market street | Opaque. Bottom half is hidden by the table |
| `bg/bg_crowd.png` | Audience silhouettes | Alpha. Can bob/cheer on Hype |
| `bg/bg_back_counter.png` | Rival counter + side stoves and pots | Alpha. The 3D rival stands behind/at it. Steam = FX |
| `bg/bg_stall_frame.png` | Wooden stall beams and posts | Alpha |
| `bg/bg_string_lights.png` | Bulb strings | Alpha, hard-edged bulbs. Glow/flicker is done in the engine |
| `bg/bg_table.png` | Front wooden table | Alpha above the table edge |

## 2. UI sprites (`ui/`, trimmed, transparent)

| Group | Files |
|---|---|
| Rival | `portrait_frame_rival`, `rival_tray`, `chip_count_red`, `emote_bubble` |
| Confidence bar (both sides) | `hp_bar_frame`, `hp_bar_fill`, `icon_heart`, `icon_shield` |
| Hype | `hype_frame`, `hype_segment_on`, `hype_star_off`, `hype_star_on` |
| Station | `station_board`, `order_ticket`, `ticket_icon_{bread,egg,cheese,beef,lettuce}`, `bell_idle`, `bell_ready`, `stamp_perfect`, `stamp_cooked` |
| Player | `portrait_frame_player`, `heat_flame`, `heat_pip_on`, `heat_pip_off` |
| Piles | `pile_draw`, `pile_discard`, `chip_count_teal` |
| Buttons | `end_normal`, `end_pressed`, `end_disabled`, `btn_pause`, `btn_almanac` |

## 3. Icons (pixel art, used everywhere through `Ui.icon`)

`Ui.icon(name)` now prefers the pixel PNG over the flat SVG:

| Name | File | Used for |
|---|---|---|
| tag / status / UI names (`PROTEIN`, `heat`, `draw`, ...) | `godot/assets/pixel/icons/<name>.png` | Tooltips, chips, rival info row, Flow star |
| `card:<id>` | `godot/assets/pixel/card_art/<id>.png` (falls back to the tag icon) | Ticket steps, station stacks, Almanac |
| `cuisine:<asian/mexican/italian/french/american/unknown>` | `godot/assets/pixel/cuisine/<name>.png` | HOME / WEAK / KNOWS badges |

New in this pass (Nano Banana 2, one icon per request, style reference = the existing card_art icons,
keyed and box-filtered to 36 px / 32 px): `card_art/cheese, chili, garlic, noodles, soySauce, tomatoSauce,
tortilla` and all six cuisine emblems. Raw generations: `raw/icons/`.

Not baked (drawn by Godot with the pixel font so values can change): HP numbers, Heat number, pile/station counts,
the portrait letter or face, emote faces.

## Notes for the Godot pass

- Sprites are high resolution and not on one pixel grid yet. Before import, scale each one down to the 640×360
  art grid (nearest) so every sprite has the same pixel size, then show it at ×3.
- `station_board` is wider than the wireframe Station (the handle sticks out right). Either widen the Station
  rect or put the bell on the handle side.
- `hype_frame` is a thin strip. Place `hype_segment_on` copies inside it (10 slots).
- `hp_bar_fill` is meant to be cropped/scaled horizontally for the current value (NinePatch or region).
- Raw generations are in `raw/` (~41 MB). They are the source for re-keying; they can stay out of the build.
