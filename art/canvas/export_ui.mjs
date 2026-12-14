// Exports the approved town UI pieces (frames, buttons, title banners, tags, the door) from the canvas
// kit as 9-patch PNGs for Godot: godot/assets/ui/px/<name>.png at 3x (one grid pixel = 3 stage pixels,
// the town Stage is 1920x1080 = the 640x360 grid x3). The 9-patch margins are in Ui.PX_PIECES.
// Run from the repo root: node art/canvas/export_ui.mjs
import { execFileSync } from "node:child_process";
import { mkdirSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const here = dirname(fileURLToPath(import.meta.url));
const out = join(here, "../../godot/assets/ui/px");
mkdirSync(out, { recursive: true });

// Shared drawing helpers, run after the town_screens page scripts.
const HELP = `
function bannerShape(x, y, w, h, t) {
  const th = h - 10, ty = y + 8, mid = (th - 1) / 2;
  for (const left of [true, false]) {
    const tx = left ? x - 18 : x + w - 6;
    for (let j = 0; j < th; j++) {
      const notch = Math.max(0, 6 - Math.round(Math.abs(j - mid)));
      const x0 = left ? tx + notch : tx, len = 24 - notch;
      R(x0 + 1, ty + j + 2, len, 1, K.shadow);
      R(x0, ty + j, len, 1, j === 0 ? t.base : t.lo);
    }
  }
  S(x + 1, y + 2, w, h, K.shadow, 3); S(x, y, w, h, t.lo, 3); S(x, y, w, h - 3, t.base, 3); R(x + 3, y, w - 6, 1, t.hi);
}
function paper(x, y, w, h, cut, t = PAPER, sx = 1, sy = 2) {
  S(x + sx, y + sy, w, h, K.shadow, cut); S(x, y, w, h, t.lo, cut); S(x, y, w, h - 2, t.base, cut); R(x + cut, y, w - 2 * cut, 1, t.hi);
}
function bigBody(x, y, w, h, t) {
  // One flat face over the rim (15 Dec: the inner shade line read as a stray line across the button).
  block(x, y, w, h, t, 3);
}
function doorShape(cx, cy, t) {
  rdisc(cx, cy, 14, t);
  // The 11 x 7 arrow centred on the disc (it sat 2 px left and 2 px high before 15 Dec).
  sprite(cx - 6, cy - 4, ["......#....", "......##...", "##########.", "###########", "##########.", "......##...", "......#...."].map((r) => r.replace(/#/g, "c")), { c: K.text });
}
const GOLD_HI = { base: K.goldHi, hi: "#fff4dc", lo: K.gold };
const TAN_HI = { base: K.l2, hi: K.text, lo: K.l1 };
const RED_HI = { base: K.redHi, hi: "#d98278", lo: K.red };
`;

// name: [draw code (origin 4,4), crop w, crop h]
const F = (t, inset, b = 3, cut = 3) => [`frame(4, 4, 48, 48, ${t}, ${inset}, ${b}, ${cut});`, 49, 50];
const PIECES = {
  frame_wood: F("WOOD", "K.inner"),
  frame_gold: F("GOLD", "K.inner"),
  frame_tan: F("TAN", "K.inner"),
  frame_stone: F("STONE_DK", '"#211c1b"'),
  frame_red: F("REDT", '"#221d1c"'),
  frame_board: F("WOOD", '"#4d3a2d"', 6, 4),
  chip: ["frame(4, 4, 24, 21, STONE_DK, DEEP, 2, 2);", 25, 23],
  button_tan: ["panel(4, 4, 40, 15, TAN, []);", 41, 17],
  button_tan_hover: ["panel(4, 4, 40, 15, TAN_HI, []);", 41, 17],
  button_gold: ["panel(4, 4, 40, 15, GOLD, []);", 41, 17],
  button_gold_hover: ["panel(4, 4, 40, 15, GOLD_HI, []);", 41, 17],
  big_button: ["bigBody(4, 4, 60, 26, GOLD);", 61, 28],
  big_button_hover: ["bigBody(4, 4, 60, 26, GOLD_HI);", 61, 28],
  paper: ["paper(4, 4, 48, 48, 3);", 49, 50],
  poster: ["paper(4, 4, 48, 48, 2, PAPER, 2, 3);", 50, 51],
  day_page: ["paper(4, 4, 48, 60, 3); S(4, 4, 48, 30, REDT.lo, 3); S(4, 4, 48, 28, REDT.base, 3); R(7, 4, 42, 1, REDT.hi);", 49, 62],
  stamp: ["S(4, 4, 40, 30, REDT.lo, 1); S(4, 4, 40, 28, REDT.base, 1); R(5, 4, 38, 1, REDT.hi);", 40, 30],
  tag: ["paper(4, 4, 30, 11, 1);", 31, 13],
  tag_gold: ["paper(4, 4, 30, 11, 1, GOLD);", 31, 13],
  pill: ["S(4, 5, 40, 13, K.shadow, 2); S(4, 4, 40, 13, K.d4, 2);", 40, 14],
  tab: ["S(5, 6, 68, 16, K.shadow, 2); S(4, 4, 68, 16, K.goldLo, 2); R(6, 4, 64, 1, K.gold);", 69, 18],
  tab_on: ["S(5, 6, 68, 16, K.shadow, 2); S(4, 4, 68, 16, K.l3, 2); R(6, 4, 64, 1, K.text);", 69, 18],
  door: ["doorShape(19, 19, REDT);", 32, 33],
  door_hover: ["doorShape(19, 19, RED_HI);", 32, 33],
};
for (const [c, t] of Object.entries({ red: "REDT", plum: "PLUMT", sage: "SAGE", blue: "BLUE", brick: "BRICK", teal: "TEALT" }))
  PIECES["banner_" + c] = [`bannerShape(22, 4, 80, 40, ${t});`, 117, 42];

for (const [name, [code, w, h]] of Object.entries(PIECES)) {
  execFileSync("node", [join(here, "render.mjs"), join(here, "town_screens.html"), join(out, name + ".png"), "3",
    `--expr=${HELP}\n${code}`, `--crop=4,4,${w},${h}`], { stdio: "inherit" });
}
