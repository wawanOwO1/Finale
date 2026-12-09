// Exports the approved town room backdrops (town_screens.html ROOMS, dimmed like the page) as the
// game's screen backgrounds: godot/assets/ui/town/room_<name>.png, 640x360 (each art pixel is 2x2).
// Run from the repo root: node art/canvas/export_town.mjs
import { execFileSync } from "node:child_process";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const here = dirname(fileURLToPath(import.meta.url));
const out = join(here, "../../godot/assets/ui/town");
// Room name → dim amount (the same table as draw() in town_screens.html).
const ROOMS = { lobby: 0.25, board: 0.25, market: 0.25, books: 0.25, practice: 0.25, vs: 0, results: 0 };
for (const [room, d] of Object.entries(ROOMS)) {
  const expr = `W = 320; H = 180; Z = 2; seed = 11; ROOMS.${room}(); W = 640; H = 360; Z = 1; dim(${d});`;
  execFileSync("node", [join(here, "render.mjs"), join(here, "town_screens.html"), join(out, `room_${room}.png`), "1", `--expr=${expr}`],
    { stdio: "inherit" });
}
