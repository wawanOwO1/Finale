// Exports the decoration of the approved duel overlays (duel_start.html, duel_moments.html) for
// Godot, at 1x (one HUD grid pixel per texel; the game shows them at 3x with nearest filtering):
// godot/assets/ui/duel/<name>.png. Text, chefs and numbers are drawn in the game (PixelText,
// ChibiArt), so only the shapes come from here. 9-patch pieces list their margins in Ui.PX_MARGINS.
// Run from the repo root: node art/canvas/export_moments.mjs
import { execFileSync } from "node:child_process";
import { mkdirSync, readFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const here = dirname(fileURLToPath(import.meta.url));
const out = join(here, "../../godot/assets/ui/duel");
mkdirSync(out, { recursive: true });
const run = (page, name, expr, crop, scale = 1) => execFileSync("node", [join(here, "render.mjs"), join(here, page), join(out, name + ".png"), String(scale),
  `--expr=${expr}`, `--crop=${crop}`], { stdio: "inherit" });

// Alpha copy of radialDim / dim: the sky color with the amount as alpha.
const RADIAL = (cx, cy, r, inner, outer) => `for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
  const t = Math.min(1, Math.hypot((x - ${cx}) / 1.6, y - ${cy}) / ${r}), a = ${inner} + (${outer} - ${inner}) * t * t;
  R(x, y, 1, 1, "rgba(22,19,18," + a.toFixed(3) + ")"); }`;

const M = "duel_moments.html", D = "duel_start.html";
const GOLD_HI2 = `{ base: K.goldHi, hi: "#fff4dc", lo: K.gold }`;
const PIECES = [
  // 9-patch pieces
  [M, "paper_panel", "paperPanel(4, 4, 48, 48);", "4,4,50,51"],
  [M, "gold_button", "bigButton(4, 4, 48, 26, '');", "4,4,49,28"],
  [M, "gold_button_hover", `block(4, 4, 48, 26, ${GOLD_HI2}, 3); S(7, 7, 42, 18, K.gold, 1); S(7, 7, 42, 17, K.goldHi, 1);`, "4,4,49,28"],
  [M, "hint_pill", "S(4, 4, 48, 13, '#1d1817', 3);", "4,4,48,13"],
  [M, "serve_frame", "S(6, 7, 48, 48, K.shadow, 4); S(4, 4, 48, 48, K.goldLo, 4); S(4, 4, 48, 47, K.gold, 4); S(7, 7, 42, 41, INK.base, 3); R(10, 7, 36, 1, INK.hi);", "4,4,50,51"],
  [M, "pill_gold", "S(4, 5, 20, 11, GOLD.lo, 1); S(4, 4, 20, 10, GOLD.base, 1); R(5, 4, 18, 1, GOLD.hi);", "4,4,20,12"],
  [M, "pill_grey", "const t = { base: K.m1, hi: K.m2, lo: K.d2 }; S(4, 5, 20, 11, t.lo, 1); S(4, 4, 20, 10, t.base, 1); R(5, 4, 18, 1, t.hi);", "4,4,20,12"],
  [M, "pill_brass", "S(4, 5, 20, 11, BRASS.lo, 1); S(4, 4, 20, 10, BRASS.base, 1); R(5, 4, 18, 1, BRASS.hi);", "4,4,20,12"],
  // Mod cards (Chef's Flow pick): frame, plate and the COMMON / RARE ribbon; text and icon in the game.
  ...[["mod_common", false], ["mod_rare", true]].map(([n, rare]) => [M, n,
    `const m = { name: "", rare: ${rare}, text: [], stack: "", icon: "none" }; modCard(8, 4, m); ellipse(76, 51, 20, 20, "#e8d6b6");`, "4,4,146,192"]),
  [M, "mod_glow", "S(5, 5, 142, 190, K.goldHi, 5);", "4,4,145,192"],
  [M, "flow_ribbon", `const bw = 300, bx = 26, by = 4;
    for (const [tx, dir] of [[bx - 22, 1], [bx + bw - 6, -1]]) {
      S(tx, by + 8, 28, 26, K.redLo, 1); R(tx, by + 8, 28, 1, K.goldLo); R(tx, by + 33, 28, 1, K.goldLo);
      for (let j = 0; j < 13; j++) { const n = 6 - Math.abs(j - 6); R(dir > 0 ? tx : tx + 28 - n, by + 8 + j * 2, n, 2, K.d4); } }
    S(bx + 2, by + 4, bw, 30, K.shadow, 2);
    S(bx, by, bw, 30, K.goldLo, 2); S(bx, by, bw, 29, K.gold, 2); R(bx + 2, by, bw - 4, 1, K.goldHi);
    S(bx + 3, by + 3, bw - 6, 23, K.redLo, 1); S(bx + 3, by + 3, bw - 6, 22, K.red, 1); R(bx + 4, by + 3, bw - 8, 1, "#d9675c");`, "4,4,345,35"],
  [M, "popper", "popper(4 + 30, 4 + 40, 1);", "4,4,40,46"],
  // Flow pick backdrop: dim + gold light as alpha, confetti, twinkles and poppers (lib/flow_fx.js).
  [M, "flow_fx", readFileSync(join(here, "lib/flow_fx.js"), "utf8"), "0,0,640,360"],
  // Recipe Book (duel_moments.html 1): cover, pages, spine, title tab, close X, pager arrows, rules,
  // the plate and the Perfect box; the text, dish pile and steps are drawn in the game. At grid (108, 18).
  [M, "book_spread", `S(111, 45, 420, 296, K.shadow, 6);
    S(110, 42, 420, 296, LEATHER.lo, 6); S(110, 42, 420, 293, LEATHER.base, 6); R(116, 42, 408, 1, LEATHER.hi);
    for (const [x, w] of [[120, 200], [320, 200]]) { S(x, 52, w, 278, PAGE_LO, 3); S(x, 52, w, 275, PAGE, 3); R(x + 3, 52, w - 6, 1, "#f0dcbc"); }
    for (let i = 0; i < 6; i++) { R(320 - i, 54, 1, 272, i < 3 ? PAGE_DK : PAGE); R(320 + i, 54, 1, 272, i < 2 ? PAGE_LO : i < 4 ? PAGE_DK : PAGE); }
    R(319, 52, 2, 278, LEATHER.lo);
    S(244, 22, 152, 26, K.shadow, 3); S(243, 20, 152, 26, LEATHER.lo, 3); S(243, 20, 152, 25, LEATHER.base, 3); R(246, 20, 146, 1, LEATHER.hi);
    block(506, 26, 26, 24, REDT, 3); cflatBig("X", 519, 33, 2, K.text);
    const cx = 220; ellipse(cx + 1, 172, 66, 18, "#a88a66"); ellipse(cx, 170, 66, 18, PAPERT.lo); ellipse(cx, 168, 62, 15, PAPERT.base); ellipse(cx, 168, 46, 10, "#e8d6b6");
    R(134, 300, 172, 1, PAGE_LO); arrowSide(134, 314, -1, INKP); arrowSide(298, 314, 1, INKP);
    R(334, 84, 172, 1, PAGE_LO); R(334, 226, 172, 1, PAGE_LO); S(334, 266, 172, 30, PAGE_DK, 2);`, "108,18,426,326"],
  ...[["basics", "SAGE"], ["grill", "REDT"], ["spice", "SPICE"], ["comfort", "BRASS"]].flatMap(([id, t]) => [false, true].map((on) => [M, `book_ribbon_${id}${on ? "_on" : ""}`,
    `const t = ${t}, y = 4, w = ${on ? 84 : 74};
    S(520 + 1, y + 2, w, 22, K.shadow, 1); S(520, y, w, 22, t.lo, 1); S(520, y, w, 21, t.base, 1); R(521, y, w - 2, 1, t.hi);
    for (let j = 0; j < 11; j++) { R(520 + w, y + j, 4 - Math.floor(j / 3), 1, t.lo); R(520 + w, y + 21 - j, 4 - Math.floor(j / 3), 1, t.lo); }`, "520,4,90,24"])),
  // Signature cut-in: the slanted ink bar with its gold rules (full width).
  [M, "cutin_bar", `const top = 3, h = 84;
    for (let j = 0; j < h; j++) { const off = Math.round((h - j) * 0.35); R(-10 + off, top + j, W + 20, 1, j < 3 ? "#3a302c" : j > h - 3 ? K.shadow : "#1d1817"); }
    R(0, top - 3, W, 2, K.goldHi); R(0, top + h + 1, W, 2, K.goldHi);`, "0,0,640,90"],
  // Victory confetti (static, as on the page) and the dims.
  [M, "victory_confetti", `seed = 4; const cs = [K.gold, K.goldHi, K.red, K.sage, K.teal, K.plumHi, K.text];
    for (let i = 0; i < 140; i++) { const x = Math.floor(rnd() * W), y = Math.floor(rnd() * 170); R(x, y, 3, 2, cs[i % cs.length]); if (i % 3 === 0) P(x + 1, y + 2, cs[(i + 3) % cs.length]); }`, "0,0,640,180"],
  [M, "dim_victory", RADIAL(320, 120, 260, 0.35, 0.8), "0,0,640,360"],
  [M, "dim_serve", RADIAL(320, 214, 200, 0.25, 0.7), "0,0,640,360"],
  [D, "dim_count", RADIAL(320, 160, 260, 0.45, 0.82), "0,0,640,360"],
  [D, "dim_fight", RADIAL(320, 160, 260, 0.35, 0.75), "0,0,640,360"],
  // Duel start.
  [D, "fight_band", `seed = 21; speedLines(2, 106, "#5a2a26", 40);
    for (let j = 0; j < 70; j++) { const y = 18 + j, x0 = 60 + Math.round((70 - j) * 0.9); R(x0, y, 520, 1, j < 3 ? K.redHi : j > 66 ? K.redLo : K.red); }
    R(0, 16, W, 1, K.shadow); R(0, 89, W, 1, K.shadow);`, "0,0,640,108"],
  [D, "turn_band", `const y = 4, h = 58; S(0, y + 3, W, h, K.shadow, 0);
    R(0, y, W, h, TEALT.lo); R(0, y + 2, W, h - 6, TEALT.base); R(0, y + 2, W, 1, TEALT.hi);
    for (let i = 0; i < 12; i++) R(40 + i * 50, y + 6 + (i % 3) * 14, 26, 1, TEALT.hi);`, "0,4,640,61"],
  ...[["turn_band_red", "REDT"], ["turn_band_gold", "{ base: K.goldLo, hi: K.gold, lo: \"#7a5220\" }"]].map(([n, t]) => [D, n, `const T = ${t}, y = 4, h = 58; S(0, y + 3, W, h, K.shadow, 0);
    R(0, y, W, h, T.lo); R(0, y + 2, W, h - 6, T.base); R(0, y + 2, W, 1, T.hi);
    for (let i = 0; i < 12; i++) R(40 + i * 50, y + 6 + (i % 3) * 14, 26, 1, T.hi);`, "0,4,640,61"]),
  [D, "turn_pointer", "for (let j = 0; j < 7; j++) R(10 - (6 - j), 4 + j, 2 * (6 - j) + 1, 1, j < 2 ? K.goldHi : K.gold);", "4,4,13,7"],
  ...[[3, 240], [2, 120], [1, 0]].map(([n, gold]) => [D, "count_ring_" + n, `const cx = 68, cy = 68;
    ellipse(cx + 1, cy + 2, 58, 58, K.shadow); ellipse(cx, cy, 57, 57, DEEP);
    for (let i = 0; i < 360; i++) { const a = -Math.PI / 2 + i / 360 * Math.PI * 2; for (let r = 58; r < 63; r++) P(Math.round(cx + Math.cos(a) * r), Math.round(cy + Math.sin(a) * r), i < ${gold} ? (r < 60 ? K.goldHi : K.gold) : K.d3); }`, "4,4,130,132"]),
  [D, "vs_band", `const top = 0, bot = 304;
    for (let y = top; y < bot; y++) { const cut = Math.round(380 - (y - top) * 0.5); R(0, y, cut, 1, "#4a3420"); R(cut, y, 4, 1, K.litHi); R(cut + 4, y, W, 1, "#2b1918"); }
    R(0, top, W, 2, K.shadow); R(0, bot - 2, W, 2, K.shadow);
    seed = 5; speedLines(top + 4, bot - 4, "#5a4030", 18);
    seed = 9; for (let i = 0; i < 14; i++) { const y = top + 6 + Math.floor(rnd() * (bot - top - 12)); R(400 + Math.floor(rnd() * 200), y, 40 + Math.floor(rnd() * 80), 1, "#3d2422"); }`, "0,0,640,304"],
  [D, "vs_mark", `const cx = 76, cy = 60;
    for (let i = 0; i < 16; i++) { const a = i / 16 * Math.PI * 2; for (let r = 48; r < 72; r++) P(Math.round(cx + Math.cos(a) * r), Math.round(cy + Math.sin(a) * r * 0.75), i % 2 ? K.litLo : K.lit); }
    ellipse(cx, cy, 50, 36, K.redLo); ellipse(cx - 1, cy - 1, 47, 33, K.red); vsMark(cx - 45, cy - 23);`, "4,4,145,116"],
];
// Almanac (almanac.html): the cover with pages, corners and close X at grid (34, 26); bookmark tabs
// (80x28 with shadow, open / shut); chapter ribbons (42x24) for the Recipes tab.
const A = "almanac.html";
const BOOKS_ALM = [["all", "{ base: K.m2, hi: K.l1, lo: K.m1 }", null], ["basics", "SAGE", "tomato"], ["grill", "REDT", "knife"], ["spice", "TAGT.SPICE", "chili"], ["comfort", "BRASS", "bowl"]];
PIECES.push(
  [A, "almanac_cover", `S(35, 45, 574, 306, K.shadow, 6); S(34, 42, 574, 306, LEATHER.lo, 6); S(34, 42, 574, 303, LEATHER.base, 6); R(40, 42, 562, 1, LEATHER.hi);
    for (const [x, y] of [[40, 48], [596, 48], [40, 336], [596, 336]]) { R(x, y, 6, 6, K.goldLo); R(x, y, 6, 1, K.gold); }
    for (const [x, w] of [[46, 274], [320, 276]]) { S(x, 52, w, 288, PAGE_LO, 3); S(x, 52, w, 285, PAGE, 3); R(x + 3, 52, w - 6, 1, "#f0dcbc"); }
    for (let i = 0; i < 6; i++) { R(320 - i, 54, 1, 282, i < 3 ? PAGE_DK : PAGE); R(320 + i, 54, 1, 282, i < 2 ? PAGE_LO : i < 4 ? PAGE_DK : PAGE); }
    R(319, 52, 2, 288, LEATHER.lo); block(586, 26, 26, 24, REDT, 3); cflatBig("X", 599, 33, 2, K.text);`, "34,26,580,326"],
  [A, "alm_tab_on", `S(5, 6, 80, 26, K.shadow, 3); S(4, 4, 80, 26, PAGE_LO, 3); S(4, 4, 80, 25, PAGE, 3); R(7, 4, 74, 1, "#f0dcbc");`, "4,4,81,28"],
  [A, "alm_tab_off", `S(5, 6, 80, 26, K.shadow, 3); S(4, 4, 80, 26, LEATHER.lo, 3); S(4, 4, 80, 25, "#5a3722", 3); R(7, 4, 74, 1, LEATHER.hi);`, "4,4,81,28"],
  ...BOOKS_ALM.flatMap(([id, t, art]) => [false, true].map((on) => [A, `alm_ribbon_${id}${on ? "_on" : ""}`,
    `const t = ${t}, x = 4, y = 4, w = ${on ? 38 : 30};
    S(x + 1, y + 2, w, 22, K.shadow, 1); S(x, y, w, 22, t.lo, 1); S(x, y, w, 21, t.base, 1); R(x + 1, y, w - 2, 1, t.hi);
    for (let j = 0; j < 11; j++) { R(x + w, y + j, 4 - Math.floor(j / 3), 1, t.lo); R(x + w, y + 21 - j, 4 - Math.floor(j / 3), 1, t.lo); }
    ${art ? `ICON.${art}(x + 16 + ${on ? 4 : 0}, y + 10, 0.42);` : "sprite(x + 12, y + 7, STAR, GOLDMAP);"}`, "4,4,43,24"])),
);
for (const [page, name, expr, crop] of PIECES) run(page, name, expr, crop);
