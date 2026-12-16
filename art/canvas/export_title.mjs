// Exports the title screen pieces of title.html at x3: the pattern tile (opaque, repeats both ways) and
// one gold corner (the scene flips it for the other three). Run: node art/canvas/export_title.mjs
import { execFileSync } from "node:child_process";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const here = dirname(fileURLToPath(import.meta.url));
const out = join(here, "../../godot/assets/ui/town");
const PIECES = {
  title_pattern: ["R(0, 0, W, H, T_BG); patternTile(0, 0);", "0,0,160,120"],
  title_ribbon: ["ribbon(14, 2, 248, 54);", "0,0,280,62"],
  title_corner: ["corner(0, 0, 1, 1);", "0,0,34,34"],
};
for (const [name, [code, crop]] of Object.entries(PIECES))
  execFileSync("node", [join(here, "render.mjs"), join(here, "title.html"), join(out, name + ".png"), "3",
    `--expr=${code}`, `--crop=${crop}`], { stdio: "inherit" });
