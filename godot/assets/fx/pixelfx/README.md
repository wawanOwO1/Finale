# pixelfx sprite sheets

Effects from https://github.com/patch-gg/pixelfx (MIT, see `LICENSE` here), commit `5294518`.
Rendered to transparent sprite sheets with `node tools/render.mjs <id> --sheet --no-actor`.
Only the effect code is used. The "Patch Pixel" font in that repo is **not** MIT and is not included.

| File | pixelfx id | Frame size | Frames | Columns | FPS | Pivot (px in frame) | Notes |
|---|---|---|---|---|---|---|---|
| `hit-spark.png` | `impacts/hit-spark` | 136×80 | 16 | 4 | 30 | 44, 64 | default palette |
| `crit-hit.png` | `impacts/crit-hit` | 216×136 | 28 | 5 | 30 | 84, 106 | default palette |
| `collect-burst.png` | `pickups/collect-burst` | 112×108 | 42 | 7 | 30 | 56, 94 | warm gold palette via `--opts` |
| `poof.png` | `spawn/poof` | 112×92 | 49 | 7 | 30 | 56, 80 | brown smoke + ember sparks via `--opts` (Burnt Serve) |
| `smite.png` | `holy/smite` | 224×176 | 43 | 6 | 15 | 112, 148 | default gold palette, rendered `--fps 15` (Signature) |
| `firework-burst.png` | `explosions/firework-burst` | 240×248 | 55 | 8 | 15 | 120, 100 | warm palette via `--opts`, `--fps 15` (win) |

`--fps 15` halves the frame count (and the texture memory) for effects that are long. The sheet's fps is set on the node.
`firework-burst.png` is the biggest (1920×1736). Poof palette used:
`--opts '{"palette":["#1a1210","#3a2c26","#5e4a3e","#8a7466","#b8a898","#e0d4c4"],"stars":["#ff8a2a","#ffc857","#ffe39a"],"seed":21}'`.
Firework palette: `["#3a1206","#8a2a0c","#d8531a","#f2a02a","#ffd45a","#fff0b0","#ffffff"]`, seed 4.

Re-render with a warm palette:

```
node tools/render.mjs pickups/collect-burst --sheet --no-actor --opts '{"palette":["#2a1608","#6b3a12","#b5651d","#e89a2f","#ffc857","#ffe39a","#fff3d1","#ffffff"],"seed":3}'
```

Do not use effects that paint the stock dummy (everything in `status/`, `moves/`, acts), the dummy is baked in.
Each sheet is wired in `scenes/ui/duel_ui.tscn` as `PixelFxSprite` nodes under `%FxHud` (`Pfx<Kind>1`, `Pfx<Kind>2`).
