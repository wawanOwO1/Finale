// Card illustrations, direction B "Burst" (chosen 9 Dec 2026): rays from the centre in the card's
// type color, the ingredient in action, and an effect that says what the card does
// (Quality = gold sparkle, Spicy = heat, Hype = confetti, Pressure = speed lines, Composure = calm
// teal glints, Fluster = dizzy swirls). Each CARD_ART entry paints the 54x40 art window (clipped).
// Needs pixel.js and hud.js first.

// ---- extra tones --------------------------------------------------------------------------------
const TOM = { lo: "#6a2e29", base: "#a24c43", mid: "#bf6359", hi: "#d98a74", spec: "#f3d8c4", flesh: "#d9705e", pulp: "#eb9a7e" };
const CRUST = { lo: "#7a4f2b", base: "#a8743c", mid: "#c08a4c", hi: "#e2ad5e", crumb: "#e9cfa0", pore: "#c9aa7a" };
const LEAF2 = { lo: K.sageLo, base: K.sage, hi: K.sageHi };

// ---- effect helpers (all clipped to the art window by card()) -----------------------------------
function bands(x, y, w, h, cols) { const n = cols.length; cols.forEach((c, i) => R(x, y + Math.floor(i * h / n), w, Math.ceil(h / n), c)); }
function glow(cx, cy, rx, ry, cols) { cols.forEach((c, i) => { const k = 1 - i / cols.length; ellipse(cx, cy, rx * k, ry * k, c); }); }
function burst(x, y, w, h, cx, cy, c1, c2, n = 14, spin = 0) {
  for (let j = y; j < y + h; j++) for (let i = x; i < x + w; i++) {
    const a = Math.atan2(j + 0.5 - cy, i + 0.5 - cx) + Math.PI + spin;
    P(i, j, Math.floor(a / (2 * Math.PI) * n) % 2 ? c1 : c2);
  }
}
function spark(x, y, big = false) {
  P(x, y, K.text);
  for (const [dx, dy] of [[-1, 0], [1, 0], [0, -1], [0, 1]]) P(x + dx, y + dy, K.goldHi);
  if (big) for (const [dx, dy] of [[-2, 0], [2, 0], [0, -2], [0, 2]]) P(x + dx, y + dy, K.gold);
}
function boardStrip(x, y, w, h, t = { base: K.d2, hi: K.m1, lo: K.d3 }) {
  R(x, y, w, h, t.base); R(x, y, w, 1, t.hi);
  for (let i = 0; i < w; i += 7) R(x + i + ((i * 3) % 5), y + 3 + (i % 3), 3, 1, t.lo);
}
function steam(x, y, h, c = K.l1) {
  for (let j = 0; j < h; j++) if (j % 3 !== 2) P(x + Math.round(Math.sin(j * 0.7) * 1.5), y - j, c);
}
function drop(x, y, c = TOM.mid) { R(x, y, 2, 2, c); P(x, y, TOM.spec); P(x + 1, y + 2, TOM.lo); }
function flame(x, y, h, w) {
  for (let j = 0; j < h; j++) {
    const t = j / h, hw = Math.max(0, Math.round(w * Math.sin(Math.PI * (1 - t) * 0.9) * (1 - t * 0.4)));
    const sway = Math.round(Math.sin(t * 5) * 1.2);
    R(x - hw + sway, y - j, 2 * hw + 1, 1, t > 0.75 ? K.redLo : K.red);
    if (hw > 1) R(x - hw + 1 + sway, y - j, 2 * hw - 1, 1, t > 0.6 ? K.red : K.lit);
    if (hw > 2 && t < 0.45) R(x - hw + 2 + sway, y - j, 2 * hw - 3, 1, K.litHi);
  }
}

// ---- detailed food --------------------------------------------------------------------------------
function tomato(cx, cy, r) {
  ellipse(cx + 1, cy + r - 1, r, Math.max(2, r / 4), "#1f1916");
  ellipse(cx, cy, r + 1, r, TOM.lo);
  ellipse(cx - 1, cy - 1, r, r - 1, TOM.base);
  ellipse(cx - r * 0.3, cy - r * 0.3, r * 0.6, r * 0.5, TOM.mid);
  ellipse(cx - r * 0.45, cy - r * 0.45, r * 0.25, r * 0.18, TOM.hi);
  R(cx - r * 0.55, cy - r * 0.55, 2, 1, TOM.spec); P(cx - r * 0.65, cy - r * 0.35, TOM.spec);
  // warm bounce light on the lower right rim
  for (let a = 0.2; a < 1.2; a += 0.12) P(cx + Math.cos(a) * (r - 0.5), cy + Math.sin(a) * (r - 1.5), "#c0704f");
  // lobes
  for (const dx of [-0.35, 0.3]) R(cx + dx * r, cy - r + 2, 1, Math.max(2, r * 0.35), TOM.lo);
  // calyx
  const s = Math.max(1, Math.round(r / 6));
  for (const [dx, dy] of [[-3, 0], [3, 0], [-2, -1], [2, -1], [0, -1], [-1, 1], [1, 1]]) R(cx + dx * s - 1, cy - r + dy * s - 1, s + 1, s, LEAF2.base);
  R(cx - 1, cy - r - 2 * s - 1, 2, 2 * s, LEAF2.lo); P(cx - 1, cy - r - 2 * s - 1, LEAF2.hi);
}
function tomatoHalf(cx, cy, r) {
  ellipse(cx + 1, cy + r - 1, r, Math.max(2, r / 4), "#1f1916");
  ellipse(cx, cy, r, r, TOM.lo);
  ellipse(cx - 0.5, cy - 0.5, r - 1, r - 1, TOM.base);
  ellipse(cx, cy, r - 2.5, r - 2.5, TOM.flesh);
  for (let k = 0; k < 3; k++) {
    const a = k * 2.09 - 1.57, ex = cx + Math.cos(a) * r * 0.42, ey = cy + Math.sin(a) * r * 0.42;
    ellipse(ex, ey, r * 0.3, r * 0.28, TOM.pulp);
    for (const [sx, sy] of [[0, 0], [1.5, 1], [-1, 1.5]]) P(ex + sx, ey + sy, "#f0d290");
  }
  ellipse(cx, cy, r * 0.18, r * 0.18, "#f3c4a8");
  R(cx - r + 2, cy - r * 0.5, 1, 2, TOM.spec);
}
function loaf(cx, cy, rx, ry) {
  ellipse(cx + 1, cy + ry - 1, rx, ry / 3, "#1f1916");
  ellipse(cx, cy, rx, ry, CRUST.lo);
  ellipse(cx - 1, cy - 1, rx - 1, ry - 1.5, CRUST.base);
  ellipse(cx - 2, cy - 3, rx - 4, ry - 4, CRUST.mid);
  // scoring: three diagonal cuts with the pale crumb showing
  for (let k = -1; k <= 1; k++) for (let j = 0; j < ry * 0.9; j++) {
    const px = cx + k * rx * 0.45 + 2 - j * 0.8, py = cy - ry * 0.55 + j;
    P(px, py, CRUST.crumb); P(px + 1, py, CRUST.hi);
  }
  R(cx - rx * 0.5, cy - ry + 2, 3, 1, CRUST.hi);
  for (const [dx, dy] of [[-0.6, -0.5], [0.1, -0.7], [0.5, -0.4], [-0.2, -0.3]]) P(cx + dx * rx, cy + dy * ry, K.l3);
}
function breadSlice(x, y, w, h) {
  S(x + 1, y + 2, w, h, "#1f1916", 2);
  S(x, y, w, h, CRUST.lo, 2); S(x + 1, y + 1, w - 2, h - 2, CRUST.crumb, 2);
  for (let k = 0; k < w * h / 9; k++) P(x + 2 + ((k * 7) % (w - 4)), y + 2 + ((k * 5) % (h - 4)), CRUST.pore);
  R(x + 2, y + 1, w - 4, 1, "#f5e2bd");
}
function chili(x0, y0, len, ang, bend, r0) {
  const pts = [];
  for (let i = 0; i <= 20; i++) {
    const t = i / 20, along = t * len, off = Math.sin(t * Math.PI * 0.85) * bend;
    pts.push([x0 + Math.cos(ang) * along - Math.sin(ang) * off, y0 + Math.sin(ang) * along + Math.cos(ang) * off, Math.max(1, r0 * (1 - t * 0.78))]);
  }
  for (const [x, y, r] of pts) ellipse(x + 1, y + 2, r, r, "#1f1916");
  for (const [x, y, r] of pts) ellipse(x, y, r, r, K.redLo);
  for (const [x, y, r] of pts) ellipse(x - 0.4, y - 0.6, r * 0.8, r * 0.75, K.red);
  pts.forEach(([x, y, r], i) => { if (i > 1 && i < 15 && i % 1 === 0) P(x - r * 0.35, y - r * 0.55, i % 3 ? K.redHi : TOM.spec); });
  const [sx, sy, sr] = pts[0];
  R(sx - Math.cos(ang) * (sr + 2) - 1, sy - Math.sin(ang) * (sr + 2) - 2, 3, 3, LEAF2.base);
  R(sx - Math.cos(ang) * (sr + 5) - 1, sy - Math.sin(ang) * (sr + 5) - 4, 2, 3, LEAF2.lo);
  P(sx - Math.cos(ang) * (sr + 2) - 1, sy - Math.sin(ang) * (sr + 2) - 2, LEAF2.hi);
}


// Burst ray tones per card type.
const BURST_TONES = new Map([[SAGE, ["#2c3524", "#37442c"]], [REDT, ["#3a1f1c", "#4a2722"]], [PLUMT, ["#2c2434", "#382d42"]], [TEALT, ["#22302e", "#2c3e3b"]]]);

const CARD_ART = {
    tomato(x, y, w, h) {
      burst(x, y, w, h, x + w / 2, y + h / 2, "#2c3524", "#37442c");
      tomato(x + 36, y + 17, 10);
      tomatoHalf(x + 20, y + 24, 11);
      for (const [dx, dy] of [[34, 30], [40, 33], [8, 10], [12, 6], [46, 28]]) drop(x + dx, y + dy);
      spark(x + 46, y + 6, true); spark(x + 6, y + 32);
    },
    bread(x, y, w, h) {
      burst(x, y, w, h, x + w / 2, y + h / 2, "#30271e", "#3d3125");
      loaf(x + 22, y + 24, 17, 9);
      breadSlice(x + 36, y + 12, 12, 14);
      for (const [dx, dy] of [[34, 28], [49, 30], [31, 9], [44, 31]]) R(x + dx, y + dy, 2, 1, CRUST.crumb);
      steam(x + 16, y + 13, 9); steam(x + 24, y + 12, 10);
      spark(x + 7, y + 7, true);
    },
    chili(x, y, w, h) {
      burst(x, y, w, h, x + w / 2, y + h, "#3a1f1c", "#4a2722", 12);
      flame(x + 15, y + 34, 22, 6); flame(x + 30, y + 36, 30, 8); flame(x + 44, y + 34, 20, 5);
      chili(x + 8, y + 30, 40, -0.32, -5, 5);
      for (const [dx, dy] of [[10, 6], [24, 3], [48, 9], [38, 5]]) P(x + dx, y + dy, K.litHi);
    },
};

// ---- more effects ------------------------------------------------------------------------------------
function rays(x, y, w, h, t, cy = y + h / 2) { const [a, b] = BURST_TONES.get(t); burst(x, y, w, h, x + w / 2, cy, a, b); }
function glint(x, y, c = K.tealHi, hi = "#a8c8c2") { P(x, y, hi); for (const [dx, dy] of [[-1, 0], [1, 0], [0, -1], [0, 1]]) P(x + dx, y + dy, c); }
function confetti(x, y, w, h, n) {
  const cs = [K.gold, K.goldHi, K.redHi, K.sageHi, K.tealHi, K.plumHi];
  for (let i = 0; i < n; i++) {
    const px = x + ((i * 37 + 11) % w), py = y + ((i * 23 + 5) % h);
    R(px, py, i % 3 ? 2 : 1, i % 3 ? 1 : 2, cs[i % cs.length]);
  }
}
function swirl(x, y) {
  for (const [dx, dy] of [[0, 0], [1, 0], [2, 1], [2, 2], [1, 3], [0, 3], [-1, 2], [-1, 1], [0, -1], [1, -1], [3, 0]]) P(x + dx, y + dy, K.plumHi);
  P(x + 1, y + 1, "#d7c6e2");
}
// A thick straight stroke from (x0, y0) at angle a: cols(j, width) picks the color across it.
function stroke(x0, y0, a, len, width, cols) {
  const ca = Math.cos(a), sa = Math.sin(a);
  for (let i = 0; i < len; i += 0.5) {
    const wd = typeof width === "function" ? width(i) : width;
    for (let j = 0; j < wd; j += 0.5) P(x0 + ca * i - sa * j, y0 + sa * i + ca * j, cols(Math.floor(j), wd));
  }
}

Object.assign(CARD_ART, {
  crowd(x, y, w, h) {
    rays(x, y, w, h, PLUMT, y + 16);
    for (const [dx, hy, t] of [[14, 23, PLUMT], [40, 23, PLUMT], [27, 19, TEALT]]) {
      const cx = x + dx, cy = y + hy;
      for (let k = 0; k < 8; k++) { R(cx - 6 - k * 0.6, cy + 6 - k, 2, 2, SKIN_T.lo); R(cx + 5 + k * 0.6, cy + 6 - k, 2, 2, SKIN_T.lo); }
      ellipse(cx, y + 41, 9, 14, t.lo, true); ellipse(cx - 1, y + 41, 8, 13, t.base, true);
      R(cx - 4, cy + 7, 3, 2, t.hi);
      rdisc(cx, cy, 5, SKIN_T, false);
      R(cx - 2, cy + 2, 4, 1, K.d3);
      for (const ex of [-2, 1]) P(cx + ex, cy - 1, K.d4);
    }
    confetti(x + 2, y + 2, w - 4, 22, 26);
  },
  knife(x, y, w, h) {
    rays(x, y, w, h, TEALT);
    for (let i = 0; i < 9; i++) R(x + 2 + (i * 13) % 20, y + 6 + i * 4, 8 + (i * 7) % 14, 1, "#3f5a56");
    // blade, edge lit along the bottom; handle with rivets
    stroke(x + 7, y + 11, 0.42, 30, (i) => Math.min(7, 2 + i * 0.6), (j, wd) => (j === 0 ? K.m2 : j >= wd - 1.5 ? K.l3 : K.l2));
    stroke(x + 34, y + 23, 0.42, 14, 5, (j) => (j === 0 ? K.m1 : K.d2));
    for (const k of [4, 9]) P(x + 34 + Math.cos(0.42) * k - 1, y + 25 + Math.sin(0.42) * k, K.l1);
    // carrot coins flying off the edge
    for (const [dx, dy] of [[10, 30], [18, 34], [26, 32], [6, 25]]) {
      R(dx + x - 4, dy + y + 1, 4, 1, "#6a4a34");
      ellipse(x + dx, y + dy, 2.5, 2, K.litLo); ellipse(x + dx - 0.5, y + dy - 0.5, 1.8, 1.4, K.lit); P(x + dx - 1, y + dy - 1, K.litHi);
    }
  },
  bowl(x, y, w, h) {
    rays(x, y, w, h, SAGE, y + 22);
    const cx = x + 27, ry = y + 25;
    ellipse(cx + 1, y + 38, 15, 2, "#1f1916");
    for (let j = 0; j < 13; j++) { const hw = Math.round(17 * Math.sqrt(1 - (j / 13) ** 2)); R(cx - hw, ry + j, 2 * hw, 1, j < 2 ? K.teal : K.tealLo); R(cx - hw, ry + j, 2, 1, K.tealHi); }
    R(cx - 4, ry + 5, 8, 2, K.goldLo);
    ellipse(cx, ry, 17, 4, K.teal); ellipse(cx, ry, 15, 3, "#6a4a34"); ellipse(cx - 2, ry - 1, 6, 1, K.litLo);
    // noodles lifted on chopsticks
    for (const dx of [-3, 0, 3]) for (let j = 0; j < 16; j++) R(cx + dx + (Math.floor(j / 4) % 2), ry - 1 - j, 2, 1, j % 5 ? K.l3 : K.l2);
    stroke(cx + 9, y + 1, 2.0, 16, 1, () => K.l1); stroke(cx + 15, y + 2, 2.15, 17, 1, () => K.m2);
    steam(x + 10, y + 21, 9); steam(x + 44, y + 22, 8);
    spark(x + 8, y + 7, true); spark(x + 46, y + 9);
  },
  garlic(x, y, w, h) {
    rays(x, y, w, h, REDT, y + 20);
    const cx = x + 23, cy = y + 23;
    ellipse(cx + 1, cy + 11, 13, 2, "#1f1916");
    for (const [dx, r] of [[-7, 8], [7, 8], [0, 10]]) { ellipse(cx + dx, cy + 1, r - 1, r + 1, K.l1); ellipse(cx + dx - 1, cy, r - 2, r - 0.5, K.l2); ellipse(cx + dx - 2, cy - 2, (r - 2) * 0.5, (r - 1) * 0.5, K.l3); }
    for (const dx of [-4, 4]) R(cx + dx, cy - 6, 1, 12, K.m2);
    R(cx - 1, cy - 14, 3, 6, K.l1); R(cx - 1, cy - 14, 1, 6, K.l3);
    // a loose clove
    ellipse(x + 44, y + 31, 4, 5, K.l1); ellipse(x + 43, y + 30, 3, 4, K.l3); P(x + 44, y + 25, K.m2);
    glint(x + 8, y + 8); glint(x + 44, y + 10); glint(x + 47, y + 20);
  },
  tortilla(x, y, w, h) {
    rays(x, y, w, h, SAGE, y + 24);
    for (let i = 2; i >= 0; i--) { ellipse(x + 28, y + 36 - i * 3, 17, 5, "#1f1916"); ellipse(x + 27, y + 34 - i * 3, 17, 5, i ? CRUST.lo : CRUST.base); ellipse(x + 26, y + 33 - i * 3, 15, 4, i ? CRUST.base : CRUST.hi); }
    for (const [dx, dy] of [[-8, 0], [4, 1], [9, -1], [-2, -2]]) P(x + 27 + dx, y + 27 + dy, "#8a5a33");
    // one flipping in the air, with a motion arc
    ellipse(x + 30, y + 11, 13, 3, CRUST.lo); ellipse(x + 29, y + 10, 12, 2, CRUST.hi); P(x + 25, y + 10, "#8a5a33"); P(x + 33, y + 11, "#8a5a33");
    for (let k = 0; k < 8; k++) P(x + 14 + k * 1.2, y + 20 - Math.round(Math.sin(k * 0.4) * 6), K.l1);
    spark(x + 8, y + 6, true); spark(x + 48, y + 20);
  },
  stock(x, y, w, h) {
    rays(x, y, w, h, SAGE, y + 18);
    const x0 = x + 11, y0 = y + 19;
    R(x0 + 1, y0 + 2, 32, 18, "#1f1916");
    S(x0, y0, 32, 18, COPPER.lo, 2); S(x0, y0, 30, 16, COPPER.base, 2); R(x0 + 2, y0 + 3, 3, 10, COPPER.hi);
    R(x0 - 4, y0 + 3, 4, 2, COPPER.lo); R(x0 + 32, y0 + 3, 4, 2, COPPER.lo);
    ellipse(x0 + 16, y0, 16, 3, COPPER.lo); ellipse(x0 + 16, y0, 14, 2, K.litLo);
    for (const [dx, dy] of [[-6, 0], [3, 0], [8, -1]]) P(x0 + 16 + dx, y0 + dy, K.litHi);
    for (const sx of [x0 + 7, x0 + 16, x0 + 25]) for (let j = 0; j < 16; j++) if (j % 4 !== 3) { const ox = Math.round(Math.sin(j * 0.6 + sx) * 1.5); R(sx + ox, y0 - 3 - j, 2, 1, j > 10 ? K.m2 : K.l1); }
    spark(x + 6, y + 6, true); spark(x + 48, y + 9);
  },
  soy(x, y, w, h) {
    rays(x, y, w, h, SAGE, y + 20);
    // bottle, tilted toward the dish
    stroke(x + 6, y + 30, -0.95, 22, 9, (j) => (j < 1 ? "#4a3028" : "#2a1a16"));
    stroke(x + 18, y + 13, -0.95, 7, 4, () => "#2a1a16");
    stroke(x + 21, y + 8, -0.95, 3, 4, () => K.red);
    stroke(x + 10, y + 25, -0.95, 9, 7, () => K.l3);
    // the pour arcs into a dish with a splash
    for (let k = 0; k < 12; k++) R(x + 25 + k * 1.3, y + 8 + Math.round(k * k * 0.14), 2, 2, k % 3 ? "#3a221c" : "#5a3a2c");
    ellipse(x + 41, y + 33, 11, 3, K.l1); ellipse(x + 41, y + 32, 10, 2, "#2a1a16");
    for (const [dx, dy] of [[34, 27], [47, 26], [38, 24], [45, 29]]) P(x + dx, y + dy, "#5a3a2c");
    spark(x + 8, y + 6, true); spark(x + 48, y + 12);
  },
  onion(x, y, w, h) {
    rays(x, y, w, h, PLUMT, y + 20);
    rdisc(x + 37, y + 20, 10, PLUMT);
    for (const dx of [-4, 0, 4]) R(x + 37 + dx, y + 12, 1, 15, K.plumLo);
    R(x + 36, y + 7, 2, 4, K.sage); P(x + 36, y + 7, K.sageHi);
    // the cut half shows its rings
    const cx = x + 19, cy = y + 26;
    ellipse(cx + 1, cy + 9, 11, 2, "#1f1916");
    ellipse(cx, cy, 11, 10, K.plumLo);
    for (let i = 0; i < 5; i++) ellipse(cx - 0.5, cy - 0.5, 10 - i * 2, 9 - i * 2, i % 2 ? "#d7c6e2" : K.plumHi);
    ellipse(cx, cy, 1.5, 1.5, "#efe4f2");
    swirl(x + 6, y + 5); swirl(x + 47, y + 32); swirl(x + 26, y + 4);
    for (const [dx, dy] of [[44, 8], [12, 13]]) { P(x + dx, y + dy, K.tealHi); R(x + dx - 1, y + dy + 1, 3, 2, K.teal); }
  },
});
const SKIN_T = { base: K.l2, hi: K.l3, lo: K.l1 };
