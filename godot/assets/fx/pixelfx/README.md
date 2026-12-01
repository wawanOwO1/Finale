# pixelfx sprite sheets

Effects from https://github.com/patch-gg/pixelfx (MIT, see `LICENSE` here), commit `5294518`.
Rendered to transparent sprite sheets with `node tools/render.mjs <id> --sheet --no-actor`.
Only the effect code is used. The "Patch Pixel" font in that repo is **not** MIT and is not included.

| File | pixelfx id | Frame size | Frames | Columns | FPS | Pivot (px in frame) | Notes |
|---|---|---|---|---|---|---|---|
| `hit-spark.png` | `impacts/hit-spark` | 136×80 | 16 | 4 | 30 | 44, 64 | default palette |
| `crit-hit.png` | `impacts/crit-hit` | 216×136 | 28 | 5 | 30 | 84, 106 | default palette |
| `collect-burst.png` | `pickups/collect-burst` | 112×108 | 42 | 7 | 30 | 56, 94 | warm gold palette via `--opts` |

Re-render with a warm palette:

```
node tools/render.mjs pickups/collect-burst --sheet --no-actor --opts '{"palette":["#2a1608","#6b3a12","#b5651d","#e89a2f","#ffc857","#ffe39a","#fff3d1","#ffffff"],"seed":3}'
```

Do not use effects that paint the stock dummy (everything in `status/`, `moves/`, acts), the dummy is baked in.
Each sheet is wired in `scenes/ui/duel_ui.tscn` as `PixelFxSprite` nodes under `%FxHud` (`Pfx<Kind>1`, `Pfx<Kind>2`).
