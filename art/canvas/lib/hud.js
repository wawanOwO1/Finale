// Shared HUD kit on the 640x360 grid (approved with the duel HUD, 9 Dec 2026): tone sets, text with
// shadow, beveled frames, sprites, badges, bars, food icons and cards. Needs pixel.js first.

const SAGE = { base: K.sage, hi: K.sageHi, lo: K.sageLo };
const REDT = { base: K.red, hi: K.redHi, lo: K.redLo };
const PLUMT = { base: K.plum, hi: K.plumHi, lo: K.plumLo };
const TEALT = { base: K.teal, hi: K.tealHi, lo: K.tealLo };
const BRASS = { base: K.lit, hi: K.litHi, lo: K.litLo };
const CREAM = { base: K.text, hi: "#fff4dc", lo: K.l2 };
const INK = { base: K.d4, hi: K.d3, lo: K.shadow };
const DEEP = "#1d1817";
const ART_BG = new Map([[SAGE, "#2e3626"], [REDT, "#382321"], [PLUMT, "#30273a"], [TEALT, "#233230"]]);

// ---- small helpers --------------------------------------------------------------------------
function stext(s, x, y, c = K.text) { text(s, x, y + 1, K.shadow); text(s, x, y, c); }
function ctext(s, cx, y, c = K.text, shadow = true) {
  const x = Math.round(cx - textW(s) / 2);
  shadow ? stext(s, x, y, c) : text(s, x, y, c);
}
function rtext(s, rx, y, c = K.text) { stext(s, rx - textW(s), y, c); }

// A HUD panel: beveled frame lit from above, the inset reads as a recess (dark top lip).
function frame(x, y, w, h, f, inset = K.inner, b = 3, cut = 3) {
  S(x + 1, y + 2, w, h, K.shadow, cut);
  S(x, y, w, h, f.lo, cut);
  S(x, y, w, h - 2, f.base, cut);
  R(x + cut, y, w - 2 * cut, 1, f.hi);
  S(x + b, y + b, w - 2 * b, h - 2 * b - 1, inset, 1);
  R(x + b + 1, y + b, w - 2 * b - 2, 1, K.shadow);
}

// Pixel sprite from a char map.
function sprite(x, y, rows, map) {
  rows.forEach((row, j) => { for (let i = 0; i < row.length; i++) if (map[row[i]]) P(x + i, y + j, map[row[i]]); });
}
const HEART = [".rr...rr.", "rRRr.rrrr", "rRrrrrrrr", "rrrrrrrrd", ".rrrrrrd.", "..rrrrd..", "...rrd...", "....d...."];
const FLAME = ["....r....", "...rr....", "...rrr.r.", "..rrorrr.", ".rroorrr.", ".rrooorrd", "rrooyoorr", "rrooyyord", "rroyyyord", ".rroyyrd.", "..rrrrd.."];
const SHIELD = ["bTTTTTTTb", "bTttttttb", "bTttttttb", "bTttttttb", ".bTttttb.", ".bTttttb.", "..bTttb..", "...bTb...", "....b...."];
const STAR = ["...h...", "..hho..", "hhhhooo", ".hhooo.", "..hooo.", ".ho.oo.", "ho...oo"];
const LEAF = ["...gg", ".gGgg", "gGgg.", "gg...", "g...."];
const FIRE = { r: K.red, o: K.lit, y: K.litHi, d: K.redLo };
const GOLDMAP = { h: K.goldHi, o: K.gold };

// Round thing seen from above (same light as the backdrop's disc()).
function rdisc(cx, cy, r, t, shadow = true) {
  if (shadow) ellipse(cx + 1, cy + 2, r, r, K.shadow);
  ellipse(cx, cy, r, r, t.lo);
  ellipse(cx - 0.5, cy - 0.5, r - 0.8, r - 0.8, t.base);
  for (let y = Math.floor(cy - r); y <= cy + r; y++) for (let x = Math.floor(cx - r); x <= cx + r; x++) {
    const a = (x + 0.5 - cx) ** 2 + (y + 0.5 - cy) ** 2, b = (x + 0.5 - cx - 1.2) ** 2 + (y + 0.5 - cy - 1.2) ** 2;
    if (a <= (r - 0.8) ** 2 && b > (r - 0.8) ** 2) P(x, y, t.hi);
  }
}

// Number badge: a small dark disc with the count.
function badge(cx, cy, s, t = { base: K.tealLo, hi: K.teal, lo: "#2a3e3b" }) {
  const r = Math.max(5, Math.ceil(textW(s) / 2) + 3);
  rdisc(cx, cy, r, t);
  text(s, Math.round(cx - textW(s) / 2), cy - 2, K.text);
}

// Beveled diamond emblem with a big letter.
function diamond(cx, cy, r, t, letter, ink) {
  for (let dy = -r; dy <= r; dy++) { const hw = r - Math.abs(dy); R(cx - hw + 1, cy + dy + 2, 2 * hw + 1, 1, K.shadow); }
  for (let dy = -r; dy <= r; dy++) { const hw = r - Math.abs(dy); R(cx - hw, cy + dy, 2 * hw + 1, 1, dy < 0 ? t.hi : t.lo); }
  for (let dy = -(r - 2); dy <= r - 2; dy++) { const hw = r - 2 - Math.abs(dy); R(cx - hw, cy + dy, 2 * hw + 1, 1, t.base); }
  const lw = textW(letter) * 2, lx = cx - Math.floor(lw / 2) + 1, g = FONT[letter];
  for (let j = 0; j < 5; j++) for (let i = 0; i < g[j].length; i++) if (g[j][i] === "#") {
    R(lx + i * 2, cy - 4 + j * 2, 2, 2, ink.base);
    if (j === 0 || g[j - 1][i] !== "#") R(lx + i * 2, cy - 4 + j * 2, 2, 1, ink.hi);
  }
}

// Trough bar with a fill fraction and a centered label.
function bar(x, y, w, frac, t, label) {
  S(x + 1, y + 2, w, 9, K.shadow, 1);
  S(x, y, w, 9, K.d3, 1);
  R(x + 1, y + 1, w - 2, 7, DEEP);
  const fw = Math.round((w - 2) * frac);
  R(x + 1, y + 1, fw, 7, t.base); R(x + 1, y + 1, fw, 1, t.hi); R(x + 1, y + 7, fw, 1, t.lo);
  if (label) ctext(label, x + w / 2, y + 2);
}

// ---- food and tool icons (cx, cy = centre, k = size) ---------------------------------------
const ICON = {
  tomato(cx, cy, k) {
    const r = Math.round(11 * k);
    rdisc(cx, cy + 1, r, REDT);
    ellipse(cx - r * 0.4, cy - r * 0.35, r * 0.25, r * 0.2, K.redHi);
    sprite(cx - 2, cy - r - 2, LEAF, { g: K.sage, G: K.sageHi });
  },
  bread(cx, cy, k) {
    const rx = Math.round(16 * k), ry = Math.round(9 * k);
    ellipse(cx + 1, cy + 2, rx, ry, K.shadow);
    ellipse(cx, cy, rx, ry, K.litLo);
    ellipse(cx - 1, cy - 1, rx - 1, ry - 2, "#c08a4c");
    for (let i = -1; i <= 1; i++) for (let j = 0; j < 4 * k; j++) P(cx + i * Math.round(8 * k) - j + 2, cy - 3 * k + j, K.litHi);
  },
  chili(cx, cy, k) {
    const n = 14;
    for (let i = 0; i <= n; i++) {
      const t = i / n, x = cx - 14 * k + 26 * k * t, y = cy - 4 * k + 9 * k * Math.sin(Math.PI * t * 0.9);
      const r = Math.max(1.5, (5 - 3.2 * t) * k);
      ellipse(x + 1, y + 2, r, r, K.shadow);
    }
    for (let i = 0; i <= n; i++) {
      const t = i / n, x = cx - 14 * k + 26 * k * t, y = cy - 4 * k + 9 * k * Math.sin(Math.PI * t * 0.9);
      const r = Math.max(1.5, (5 - 3.2 * t) * k);
      ellipse(x, y, r, r, K.red); ellipse(x - 0.6, y - 0.8, r * 0.5, r * 0.4, K.redHi);
    }
    R(cx - 19 * k, cy - 7 * k, 5 * k, 2, K.sage); R(cx - 19 * k, cy - 7 * k, 5 * k, 1, K.sageHi);
  },
  crowd(cx, cy, k) {
    for (const [dx, dy, t] of [[-11, 2, PLUMT], [11, 2, PLUMT], [0, -1, TEALT]]) {
      const x = cx + dx * k, y = cy + dy * k;
      ellipse(x, y + 10 * k, 7 * k, 6 * k, t.lo, true); ellipse(x, y + 10 * k, 6 * k, 5 * k, t.base, true);
      rdisc(x, y, 4 * k, { base: K.l1, hi: K.l2, lo: K.m1 }, false);
    }
    for (const [dx, dy] of [[-17, -10], [16, -12], [6, -14]]) sprite(cx + dx * k - 2, cy + dy * k - 2, ["..h..", ".hoh.", "hhohh", ".hoh.", "..h.."], { h: K.goldHi, o: K.gold });
  },
  knife(cx, cy, k) {
    const x0 = cx - 18 * k, len = Math.round(24 * k), bh = Math.max(3, Math.round(6 * k));
    R(x0 + 1, cy - 1, len + 14 * k, bh + 1, K.shadow);
    for (let j = 0; j < bh; j++) R(x0 + Math.max(0, bh - 1 - j) * 2 - (bh - 1) * 0, cy - 3 + j, len - Math.max(0, bh - 1 - j) * 2, 1, j === bh - 1 ? K.l3 : K.l2);
    R(x0 + len, cy - 2, Math.round(13 * k), Math.max(2, bh - 2), K.d2); R(x0 + len, cy - 2, Math.round(13 * k), 1, K.m1);
    for (const [dx, dy] of [[-12, 9], [-4, 11], [5, 9], [-8, 13]]) { R(cx + dx * k, cy + dy * k, 3, 2, K.lit); P(cx + dx * k, cy + dy * k, K.litHi); }
  },
  bowl(cx, cy, k) {
    const r = Math.round(11 * k);
    rdisc(cx, cy, r, { base: K.tealLo, hi: K.teal, lo: "#2a3e3b" });
    ellipse(cx, cy, r - 3, r - 3, "#6a4a34");
    for (let i = -1; i <= 1; i++) for (let x = -r + 4; x < r - 4; x++) if ((x + i * 2) % 4 !== 0) P(cx + x, cy + i * 3 + ((x & 2) ? 1 : 0), K.l3);
  },
  unknown(cx, cy, k) {
    rdisc(cx, cy, Math.round(10 * k), { base: K.m2, hi: K.l1, lo: K.m1 });
    bigText("?", cx - 3, cy - 5, 2, INK);
  },
};

// ---- cards -----------------------------------------------------------------------------------
const CW = 62, CH = 92;
function card(x, y, c, lifted = false) {
  const t = c.t;
  S(x + 2, y + (lifted ? 6 : 3), CW, CH, K.shadow, 3);
  S(x, y, CW, CH, t.lo, 3);
  S(x, y, CW, CH - 2, t.base, 3);
  R(x + 3, y, CW - 6, 1, t.hi);
  // name plate
  S(x + 3, y + 3, CW - 6, 11, K.l3, 1);
  R(x + 4, y + 13, CW - 8, 1, K.l1);
  text(c.name, x + 16 + Math.floor((CW - 19 - textW(c.name)) / 2), y + 6, K.d3);
  // art window
  // c.paint(x, y, w, h) draws an illustrated window (clipped); otherwise a flat bg + icon.
  const paint = c.paint || (!c.flat && typeof CARD_ART !== "undefined" && CARD_ART[c.art]);
  if (paint) { CLIP = [x + 4, y + 16, CW - 8, 40]; paint(x + 4, y + 16, CW - 8, 40); CLIP = null; }
  else { R(x + 4, y + 16, CW - 8, 40, ART_BG.get(t)); ICON[c.art](x + CW / 2, y + 36, 1); }
  R(x + 4, y + 16, CW - 8, 1, K.shadow);
  // value + keyword
  S(x + 4, y + 59, CW - 8, CH - 65, K.inner, 1);
  const val = c.val, vw = textW(val) * 2 + (c.star ? 10 : 0), vx = x + Math.floor((CW - vw) / 2);
  if (c.star) sprite(vx, y + 64, STAR, GOLDMAP);
  bigText(val, vx + (c.star ? 10 : 0), y + 63, 2, c.vt || GOLD);
  ctext(c.key, x + CW / 2, y + 78, K.l2, false);
  // cost
  badge(x + 6, y + 6, String(c.cost));
}

function miniCard(x, y, t, art) {
  S(x + 1, y + 2, 34, 46, K.shadow, 2);
  S(x, y, 34, 46, t.lo, 2);
  S(x, y, 34, 44, t.base, 2);
  R(x + 2, y, 30, 1, t.hi);
  if (typeof BURST_TONES !== "undefined") { const [a, b] = BURST_TONES.get(t); burst(x + 3, y + 3, 28, 38, x + 17, y + 22, a, b, 12); }
  else R(x + 3, y + 3, 28, 38, ART_BG.get(t));
  R(x + 3, y + 3, 28, 1, K.shadow);
  ICON[art](x + 17, y + 22, 0.75);
}

function cardBack(x, y, w, h) {
  S(x + 1, y + 2, w, h, K.shadow, 2);
  S(x, y, w, h, K.tealLo, 2);
  S(x, y, w, h - 2, K.teal, 2);
  R(x + 2, y, w - 4, 1, K.tealHi);
  R(x + 3, y + 3, w - 6, h - 8, "#2c4340");
  const cx = x + w / 2, cy = y + h / 2 - 1;
  for (let dy = -5; dy <= 5; dy++) { const hw = 5 - Math.abs(dy); R(cx - hw, cy + dy, 2 * hw + 1, 1, dy < 0 ? K.gold : K.goldLo); }
}

function dashed(x, y, w, h, c) {
  for (let i = 0; i < w; i += 4) { R(x + i, y, 2, 1, c); R(x + i, y + h - 1, 2, 1, c); }
  for (let j = 0; j < h; j += 4) { R(x, y + j, 1, 2, c); R(x + w - 1, y + j, 1, 2, c); }
}

