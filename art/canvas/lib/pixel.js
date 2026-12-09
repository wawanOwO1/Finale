// Shared pixel-art kit for every canvas page: 320x180 source canvas, palette, primitives,
// tone sets, the 5 px font and the sign panel. Style rules: art/canvas/README.md.

// Source canvas at 1x. Every shape is drawn here: no outlines, only tone contrast.
// Scenes use the 320x180 grid. A HUD page sets GRID_SCALE = 2 before loading this file: its canvas
// is 640x360, the scene is drawn with Z = 2 (W/H set back to 320x180) and the HUD on top at Z = 1.
const GS = typeof GRID_SCALE !== "undefined" ? GRID_SCALE : 1;
let W = 320 * GS, H = 180 * GS, Z = 1;
const src = document.createElement("canvas");
src.width = W; src.height = H;
const X = src.getContext("2d");

// ---- palette -------------------------------------------------------------------------------
// Dark warm-neutral world, one tan/stone/wood ramp for every building, small muted accents.
const K = {
  sky0: "#161312", sky1: "#1b1716", halo: "#211c1a",
  far: "#262020", farHi: "#2d2625", farLit: "#4a3a2e",
  shadow: "#100d0d",
  // structure ramp (stone + wood share it)
  d4: "#2f2724", d3: "#3e332e", d2: "#54433a", m1: "#6e5848", m2: "#8b705b", l1: "#a8896f", l2: "#c3a284", l3: "#dcbf9c",
  inner: "#2b2321", text: "#f0e2c8",
  walk: "#2e2725", walkHi: "#3a312d", road: "#221d1c", pebble: "#2b2423",
  // accents
  gold: "#d9a23e", goldHi: "#f0c56a", goldLo: "#a06e2b",
  red: "#a24c43", redHi: "#bf6359", redLo: "#76352f",
  sage: "#73875a", sageHi: "#8ca06e", sageLo: "#57693f",
  teal: "#4c716c", tealHi: "#5f8a84", tealLo: "#3a5652",
  plum: "#76598a", plumHi: "#8f72a3", plumLo: "#5a4369",
  lit: "#e2ad5e", litHi: "#f3cf8c", litLo: "#a8743c",
  brick: "#82503f", brickHi: "#9a6450", brickLo: "#653c31",
  slate: "#4f4442", slateHi: "#655752", slateLo: "#3d3433",
  smoke: "#3d3431", smokeHi: "#4b413d",
};

// ---- primitives ----------------------------------------------------------------------------
// Snapped to whole pixels: fractional coords would smear in the browser.
// CLIP = [x, y, w, h] keeps drawing inside a box (card art windows); null = no clip.
let CLIP = null;
function R(x, y, w, h, c) {
  x = Math.floor(x); y = Math.floor(y); w = Math.round(w); h = Math.round(h);
  if (CLIP) {
    const [cx, cy, cw, ch] = CLIP, x1 = Math.min(x + w, cx + cw), y1 = Math.min(y + h, cy + ch);
    x = Math.max(x, cx); y = Math.max(y, cy); w = x1 - x; h = y1 - y;
  }
  if (w > 0 && h > 0) { X.fillStyle = c; X.fillRect(x * Z, y * Z, w * Z, h * Z); }
}
function P(x, y, c) { R(x, y, 1, 1, c); }

// Rect with stepped (beveled) corners: cut = how many px the corner steps in.
function S(x, y, w, h, c, cut = 1) {
  for (let j = 0; j < h; j++) {
    let k = 0;
    if (j < cut) k = cut - j;
    else if (j >= h - cut) k = j - (h - cut) + 1;
    R(x + k, y + j, w - 2 * k, 1, c);
  }
}

// A lit-from-above block: drop shadow, base, 1 px top highlight, 2 px bottom shade.
function block(x, y, w, h, t, cut = 1, shadow = true) {
  if (shadow) S(x + 1, y + 2, w, h, K.shadow, cut);
  S(x, y, w, h, t.lo, cut);
  S(x, y, w, h - 2, t.base, cut);
  R(x + cut, y, w - 2 * cut, 1, t.hi);
}

function ellipse(cx, cy, rx, ry, c, topOnly = false) {
  for (let y = Math.floor(cy - ry) - 1; y <= cy + ry + 1; y++) {
    if (topOnly && y >= cy) break;
    for (let x = Math.floor(cx - rx) - 1; x <= cx + rx + 1; x++) {
      const dx = (x + 0.5 - cx) / rx, dy = (y + 0.5 - cy) / ry;
      if (dx * dx + dy * dy <= 1) P(x, y, c);
    }
  }
}

// Triangle roof from (x0, base)..(x1, base) to a rounded peak.
function roof(x0, x1, base, px, py, c) {
  for (let y = py; y <= base; y++) {
    const t = (y - py) / (base - py);
    let l = Math.round(px + (x0 - px) * t), r = Math.round(px + (x1 - px) * t);
    if (y === py) { l = px - 1; r = px + 1; }
    R(l, y, r - l + 1, 1, c);
  }
}

// Deterministic noise for stone chips.
let seed = 7;
function rnd() { seed = (seed * 1103515245 + 12345) & 0x7fffffff; return seed / 0x7fffffff; }

// Sparse chips on a surface: a few darker and lighter pixels, so stone is not a flat box.
function chips(x, y, w, h, lo, hi, n) {
  for (let i = 0; i < n; i++) {
    const cx = x + Math.floor(rnd() * w), cy = y + Math.floor(rnd() * h);
    P(cx, cy, lo);
    if (rnd() < 0.5) P(cx + 1, cy, lo);
    P(cx, cy - 1, hi);
  }
}

// Big stone blocks: short dark seams with a light pixel above, staggered per course.
function courses(x, y, w, h) {
  for (let row = 0, cy = y; cy < y + h; row++, cy += 7) {
    R(x, cy + 6, w, 1, K.d2);
    for (let sx = x + (row % 2 ? 5 : 11); sx < x + w - 1; sx += 12) { R(sx, cy, 1, 6, K.d2); P(sx + 1, cy, K.m2); }
  }
}

// A rounded foundation plinth along the base of a building.
function plinth(x, w) {
  block(x, 146, w, 6, STONE, 2, false);
  for (let sx = x + 6; sx < x + w - 2; sx += 9) R(sx, 147, 1, 4, K.m1);
}

// ---- 5 px font (approved) -------------------------------------------------------------------
const FONT = {
  A: [".##.", "#..#", "####", "#..#", "#..#"], B: ["###.", "#..#", "###.", "#..#", "###."],
  C: [".###", "#...", "#...", "#...", ".###"], D: ["###.", "#..#", "#..#", "#..#", "###."],
  E: ["####", "#...", "###.", "#...", "####"], G: [".###", "#...", "#.##", "#..#", ".###"],
  H: ["#..#", "#..#", "####", "#..#", "#..#"], I: ["###", ".#.", ".#.", ".#.", "###"],
  K: ["#..#", "#.#.", "##..", "#.#.", "#..#"], L: ["#...", "#...", "#...", "#...", "####"],
  M: ["#...#", "##.##", "#.#.#", "#...#", "#...#"], N: ["#..#", "##.#", "#.##", "#..#", "#..#"],
  O: [".##.", "#..#", "#..#", "#..#", ".##."], P: ["###.", "#..#", "###.", "#...", "#..."],
  R: ["###.", "#..#", "###.", "#.#.", "#..#"], S: [".###", "#...", ".##.", "...#", "###."],
  T: ["###", ".#.", ".#.", ".#.", ".#."],
  F: ["####", "#...", "###.", "#...", "#..."], J: ["..##", "...#", "...#", "#..#", ".##."],
  Q: [".##.", "#..#", "#..#", "#.#.", ".#.#"], U: ["#..#", "#..#", "#..#", "#..#", ".##."],
  V: ["#...#", "#...#", ".#.#.", ".#.#.", "..#.."], W: ["#...#", "#...#", "#.#.#", "##.##", "#...#"],
  X: ["#..#", "#..#", ".##.", "#..#", "#..#"], Y: ["#.#", "#.#", ".#.", ".#.", ".#."],
  Z: ["####", "...#", ".##.", "#...", "####"],
  0: [".##.", "#.##", "##.#", "#..#", ".##."], 1: [".#.", "##.", ".#.", ".#.", "###"],
  2: ["###.", "...#", ".##.", "#...", "####"], 3: ["###.", "...#", ".##.", "...#", "###."],
  4: ["#..#", "#..#", "####", "...#", "...#"], 5: ["####", "#...", "###.", "...#", "###."],
  6: [".##.", "#...", "###.", "#..#", ".##."], 7: ["####", "...#", "..#.", ".#..", ".#.."],
  8: [".##.", "#..#", ".##.", "#..#", ".##."], 9: [".##.", "#..#", ".###", "...#", ".##."],
  ".": [".", ".", ".", ".", "#"], "·": [".", ".", "#", ".", "."], "!": ["#", "#", "#", ".", "#"],
  "?": ["###", "..#", ".#.", "...", ".#."], ":": [".", "#", ".", "#", "."], "/": ["..#", "..#", ".#.", "#..", "#.."],
  "-": ["...", "...", "###", "...", "..."], "'": ["#", "#", ".", ".", "."],
  "%": ["#..#", "...#", "..#.", ".#..", "#..#"], ",": [".", ".", ".", "#", "#"], "+": ["...", ".#.", "###", ".#.", "..."], "=": ["...", "###", "...", "###", "..."], "×": ["...", "#.#", ".#.", "#.#", "..."],
};
function textW(s) { s = s.toUpperCase(); let w = 0; for (const ch of s) w += (ch === " " ? 2 : FONT[ch][0].length) + 1; return w - 1; }
function text(s, x, y, c = K.text) {
  s = s.toUpperCase();
  for (const ch of s) {
    if (ch === " ") { x += 3; continue; }
    const g = FONT[ch];
    for (let j = 0; j < 5; j++) for (let i = 0; i < g[j].length; i++) if (g[j][i] === "#") P(x + i, y + j, c);
    x += g[0].length + 1;
  }
}

// Sign panel like the Item Shop cards: beveled frame (light top, thick dark bottom), dark inset.
function panel(x, y, w, h, f, lines) {
  S(x + 1, y + 2, w, h, K.shadow, 2);
  S(x, y, w, h, f.lo, 2);
  S(x, y, w, h - 2, f.base, 2);
  R(x + 2, y, w - 4, 1, f.hi);
  S(x + 2, y + 2, w - 4, h - 5, K.inner, 1);
  const total = lines.length * 6 - 1;
  let ty = y + 2 + Math.floor((h - 5 - total) / 2) + (h - 5 - total) % 2;
  for (const s of lines) { text(s, x + Math.floor((w - textW(s)) / 2), ty); ty += 6; }
}

const STONE = { base: K.m2, hi: K.l1, lo: K.m1 };
const STONE_DK = { base: K.m1, hi: K.m2, lo: K.d2 };
const STONE_LT = { base: K.l1, hi: K.l2, lo: K.m2 };
const WOOD = { base: K.m1, hi: K.m2, lo: K.d2 };
const WOOD_DK = { base: K.d2, hi: K.m1, lo: K.d3 };
const TAN = { base: K.l1, hi: K.l3, lo: K.m1 };
const GOLD = { base: K.gold, hi: K.goldHi, lo: K.goldLo };

// A lit window, recessed: dark sill below, light top, cross frame in a darker wood tone.
function win(x, y, w, h, arch = false) {
  S(x, y, w, h, K.d3, arch ? 2 : 1);
  S(x + 1, y + 1, w - 2, h - 2, K.lit, arch ? 2 : 0);
  R(x + 1, y + h - 2, w - 2, 1, K.litLo);
  R(x + (arch ? 2 : 1), y + 1, w - (arch ? 4 : 2), 1, K.litHi);
  if (!arch) { R(x + Math.floor(w / 2), y + 1, 1, h - 2, K.d3); R(x + 1, y + Math.floor(h / 2), w - 2, 1, K.d3); }
}


// ---- helpers for screens --------------------------------------------------------------------

// Big lettering: the 5 px font scaled up, each cell lit from above (light top row, shade bottom
// row) with a drop shadow. Used for logos and screen titles.
function bigText(s, x, y, k, t) {
  s = s.toUpperCase();
  const cells = [];
  let cx = x;
  for (const ch of s) {
    if (ch === " ") { cx += 3 * k; continue; }
    const g = FONT[ch];
    for (let j = 0; j < 5; j++) for (let i = 0; i < g[j].length; i++) if (g[j][i] === "#") cells.push([cx + i * k, y + j * k, j, i, g]);
    cx += (g[0].length + 1) * k;
  }
  for (const [px, py] of cells) R(px + 1, py + 2, k, k, K.shadow);
  for (const [px, py] of cells) R(px, py, k, k, t.base);
  for (const [px, py, j, i, g] of cells) {
    if (j === 0 || g[j - 1][i] !== "#") R(px, py, k, 1, t.hi);
    if (j === 4 || g[j + 1][i] !== "#") R(px, py + k - 1, k, 1, t.lo);
  }
}
function bigTextW(s, k) { return textW(s) * k; }

// Darken what is already drawn toward the sky color (amount 0..1). Lit window colors keep more
// of their light, so a dimmed scene still glows.
function dim(amount, keepLit = 0.45) {
  const img = X.getImageData(0, 0, W, H), d = img.data;
  const lit = new Set([K.lit, K.litHi, K.litLo].map((c) => c.toLowerCase()));
  const sky = [0x16, 0x13, 0x12];
  for (let o = 0; o < d.length; o += 4) {
    const hex = "#" + [d[o], d[o + 1], d[o + 2]].map((v) => v.toString(16).padStart(2, "0")).join("");
    const a = lit.has(hex) ? amount * keepLit : amount;
    for (let k = 0; k < 3; k++) d[o + k] = Math.round(d[o + k] + (sky[k] - d[o + k]) * a);
  }
  X.putImageData(img, 0, 0);
}

// A button: the sign panel at button size. Primary buttons get the gold frame.
function button(x, y, w, label, primary = false) {
  panel(x, y, w, 15, primary ? GOLD : TAN, [label]);
}

// A ribbon banner like the shop title: a plum band with folded tails.
function ribbon(x, y, w, h) {
  // Tails: a darker band behind each end, lower than the front, with a V notch cut in the outer edge.
  const th = h - 6, ty = y + 6, mid = (th - 1) / 2;
  for (const left of [true, false]) {
    const tx = left ? x - 12 : x + w - 4;
    for (let j = 0; j < th; j++) {
      const notch = Math.max(0, 4 - Math.round(Math.abs(j - mid)));
      const x0 = left ? tx + notch : tx, len = 16 - notch;
      R(x0 + 1, ty + j + 2, len, 1, K.shadow);
      R(x0, ty + j, len, 1, j === 0 ? K.plum : K.plumLo);
    }
  }
  S(x + 1, y + 2, w, h, K.shadow, 2);
  S(x, y, w, h, K.plumLo, 2);
  S(x, y, w, h - 2, K.plum, 2);
  R(x + 2, y, w - 4, 1, K.plumHi);
}
