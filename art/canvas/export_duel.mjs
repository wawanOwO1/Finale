// Exports the approved duel art for Godot (duel_hud.html, lib/duelhud.js):
// - the kitchen backdrop as godot/assets/ui/duel/kitchen.png (640x360, each scene pixel 2x2),
// - the HUD sprites at 3x (one HUD grid pixel = 3 px at 1080p). Sprites that replace the old generated
//   ones keep their file names in godot/assets/ui/pass/ui/ so the scenes stay wired; new 9-patch pieces go
//   to godot/assets/ui/px/ (margins in Ui.PX_MARGINS).
// Run from the repo root: node art/canvas/export_duel.mjs
import { execFileSync } from "node:child_process";
import { mkdirSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const here = dirname(fileURLToPath(import.meta.url));
const godot = join(here, "../../godot/assets/ui");
mkdirSync(join(godot, "duel"), { recursive: true });
const page = join(here, "duel_hud.html");
const run = (out, scale, expr, crop) => execFileSync("node", [join(here, "render.mjs"), page, out, String(scale), `--expr=${HELP}\n${expr}`,
  ...(crop ? [`--crop=${crop}`] : [])], { stdio: "inherit" });

const HELP = `
function diamondShape(cx, cy, r, t) {
  for (let dy = -r; dy <= r; dy++) { const hw = r - Math.abs(dy); R(cx - hw + 1, cy + dy + 2, 2 * hw + 1, 1, K.shadow); }
  for (let dy = -r; dy <= r; dy++) { const hw = r - Math.abs(dy); R(cx - hw, cy + dy, 2 * hw + 1, 1, dy < 0 ? t.hi : t.lo); }
  for (let dy = -(r - 2); dy <= r - 2; dy++) { const hw = r - 2 - Math.abs(dy); R(cx - hw, cy + dy, 2 * hw + 1, 1, t.base); }
}
function endShape(x, y, rim, face, label) {
  const w = 60, h = 60;
  S(x + 1, y + 3, w, h, K.shadow, 12);
  S(x, y, w, h, rim.lo, 12); S(x, y, w, h - 3, rim.base, 12); R(x + 12, y, w - 24, 1, rim.hi);
  S(x + 5, y + 5, w - 10, h - 12, face.lo, 9); S(x + 5, y + 5, w - 10, h - 14, face.base, 9); R(x + 14, y + 5, w - 28, 1, face.hi);
  bigText("END", x + Math.floor((w - bigTextW("END", 2)) / 2), y + 22, 2, label);
}
function bellShape(ox, oy, t) {
  const X0 = ox - 476, Y0 = oy - 206;
  R(476 + X0, 220 + Y0, 26, 3, K.d2); R(476 + X0, 220 + Y0, 26, 1, K.m1); R(477 + X0, 223 + Y0, 26, 1, K.shadow);
  ellipse(489 + X0, 220 + Y0, 10, 10, t.lo, true);
  ellipse(488.5 + X0, 219.5 + Y0, 9, 9, t.base, true);
  for (let i = 0; i < 4; i++) P(484 + i + X0, 213 - Math.floor(i / 2) + Y0, t.hi);
  R(488 + X0, 208 + Y0, 3, 2, t.lo); P(488 + X0, 208 + Y0, t.hi);
}
const GOLD_HI = { base: K.goldHi, hi: "#fff4dc", lo: K.gold };
const RED_HI = { base: K.redHi, hi: "#d98278", lo: K.red };
const GREY = { base: K.m1, hi: K.m2, lo: K.d2 };
const GREY_DK = { base: K.d3, hi: K.d2, lo: K.d4 };
const BRASS_HI = { base: K.litHi, hi: "#fff4dc", lo: K.lit };
const TEAL_B = { base: K.tealLo, hi: K.teal, lo: "#2a3e3b" };
`;

// Backdrop.
run(join(godot, "duel/kitchen.png"), 1, "W = 320; H = 180; Z = 2; drawKitchen();");

// name: [dir, draw code at origin (4,4), crop w, crop h]
const P = "pass/ui", X = "px";
const SPRITES = {
  portrait_frame_rival: [P, "diamondShape(17, 17, 13, REDT);", 28, 29],
  portrait_frame_player: [P, "diamondShape(17, 17, 13, GOLD);", 28, 29],
  heat_flame: [P, "sprite(4, 4, FLAME, FIRE);", 9, 11],
  heat_pip_on: [P, "rdisc(7, 7, 3, BRASS, true);", 8, 9],
  heat_pip_off: [P, "rdisc(7, 7, 3, GREY_DK, true);", 8, 9],
  icon_heart: [P, "sprite(4, 4, HEART, { r: K.red, R: K.redHi, d: K.redLo });", 9, 8],
  icon_shield: [P, "sprite(4, 4, SHIELD, { b: K.slateLo, T: K.slateHi, t: K.slate });", 9, 9],
  hype_star_on: [P, "sprite(4, 4, STAR, GOLDMAP);", 7, 7],
  hype_star_off: [P, "sprite(4, 4, STAR, { h: K.m2, o: K.d2 });", 7, 7],
  chip_count_teal: [P, "rdisc(11, 11, 7, TEAL_B);", 16, 17],
  chip_count_red: [P, "rdisc(11, 11, 7, REDT);", 16, 17],
  pile_draw: [P, "for (let i = 2; i >= 0; i--) cardBack(4 + i, 4 + i * 2, 28, 38);", 32, 46],
  pile_discard: [P, "dashed(4, 4, 28, 38, K.m1);", 28, 38],
  end_normal: [P, "endShape(4, 4, GOLD, REDT, CREAM);", 61, 63],
  end_hover: [P, "endShape(4, 4, GOLD_HI, RED_HI, CREAM);", 61, 63],
  end_pressed: [P, "endShape(4, 5, GOLD, REDT, CREAM);", 61, 63],
  end_disabled: [P, "endShape(4, 4, GREY, GREY_DK, { base: K.m2, hi: K.l1, lo: K.m1 });", 61, 63],
  btn_almanac: [P, "block(4, 8, 33, 33, WOOD, 3); R(13, 14, 15, 19, K.redLo); R(13, 14, 14, 18, K.red); R(13, 14, 14, 1, K.redHi); R(25, 15, 2, 17, K.l3);", 38, 42],
  btn_almanac_dot: [P, "block(4, 8, 33, 33, WOOD, 3); R(13, 14, 15, 19, K.redLo); R(13, 14, 14, 18, K.red); R(13, 14, 14, 1, K.redHi); R(25, 15, 2, 17, K.l3); rdisc(35, 10, 3, REDT, false);", 38, 42],
  bell_idle: [P, "bellShape(4, 4, BRASS);", 28, 19],
  bell_ready: [P, "bellShape(4, 4, BRASS_HI);", 28, 19],
  // 9-patch pieces.
  frame_deep: [X, "frame(4, 4, 48, 48, STONE_DK, DEEP);", 49, 50],
  frame_counter: [X, 'frame(4, 4, 48, 48, WOOD, "#241e1c");', 49, 50],
  frame_gold_deep: [X, "frame(4, 4, 48, 48, GOLD, DEEP);", 49, 50],
  band: [X, "S(5, 6, 60, 21, K.shadow, 2); S(4, 4, 60, 21, DEEP, 2); R(6, 4, 56, 1, K.goldLo);", 61, 23],
  box_teal: [X, "S(4, 4, 40, 15, TEALT.lo, 1); S(4, 4, 40, 14, TEALT.base, 1); R(5, 4, 38, 1, TEALT.hi);", 40, 15],
  box_red: [X, "S(4, 4, 40, 15, REDT.lo, 1); S(4, 4, 40, 14, REDT.base, 1); R(5, 4, 38, 1, REDT.hi);", 40, 15],
  frame_tip: [X, "frame(4, 4, 48, 48, TAN, DEEP, 2, 2);", 49, 50],
  well: [X, "S(4, 4, 34, 46, DEEP, 1); R(5, 4, 32, 1, K.shadow);", 34, 46],
};
for (const [name, [dir, code, w, h]] of Object.entries(SPRITES))
  run(join(godot, dir, name + ".png"), 3, code, `4,4,${w},${h}`);
