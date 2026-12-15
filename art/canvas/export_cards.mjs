// Exports every game card face (cards.html, direction B "Burst") and the card back at 1x
// (one grid pixel per texel; the game scales them by whole numbers with nearest filtering) to
// godot/assets/ui/cards/<card id>.png. Each PNG is 64x95: the 62x92 card plus its drop shadow.
// Run from the repo root: node art/canvas/export_cards.mjs
import { execFileSync } from "node:child_process";
import { mkdirSync, readFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const here = dirname(fileURLToPath(import.meta.url));
const out = join(here, "../../godot/assets/ui/cards");
mkdirSync(out, { recursive: true });
const page = join(here, "cards.html");
const ids = [...readFileSync(page, "utf8").matchAll(/id: "(\w+)"|Q\("(\w+)"/g)].map((m) => m[1] || m[2]);
const run = (name, expr) => execFileSync("node", [join(here, "render.mjs"), page, join(out, name + ".png"), "1", `--expr=${expr}`, "--crop=4,4,64,95"], { stdio: "inherit" });
// Optional ids after the script name export only those cards (node art/canvas/export_cards.mjs milk flour).
const only = process.argv.slice(2);
if (only.length) ids.splice(0, ids.length, ...ids.filter((id) => only.includes(id)));
for (const id of ids) run(id, `gameCard(4, 4, cardById("${id}"));`);
run("back", "cardBack(4, 4, 62, 92);");
// The art window alone (54x40, CARD_ART at 1x) for the Almanac tiles and detail pages: cards/art/<id>.png.
mkdirSync(join(out, "art"), { recursive: true });
for (const id of ids) execFileSync("node", [join(here, "render.mjs"), page, join(out, "art", id + ".png"), "1",
  `--expr=CARD_ART[cardById("${id}").art](0, 0, 54, 40);`, "--crop=0,0,54,40"], { stdio: "inherit" });

// Everyday-menu icons (lib/cardart_world.js): ingredient icons, the SWEET tag, the category emblems.
const px = join(here, "../../godot/assets/pixel");
const icon = (dir, name, expr, size) => execFileSync("node", [join(here, "render.mjs"), page, join(px, dir, name + ".png"), "1",
  `--expr=${expr}`, `--crop=0,0,${size},${size}`], { stdio: "inherit" });
for (const id of ["milk", "flour", "sugar", "fruit"]) icon("card_art", id, `WORLD_ICON.${id}();`, 30);
icon("icons", "SWEET", "WORLD_ICON.SWEET();", 26);
for (const id of ["breakfast", "handheld", "comfort", "grill", "sweets"]) icon("cuisine", id, `EMBLEM.${id}();`, 32);
