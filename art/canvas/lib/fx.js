// Shared overlay / FX kit for the in-duel moments (duel_start, almanac, duel_moments) and town_screens. Needs pixel.js, hud.js.

// Darken toward the sky, stronger away from (cx, cy): the radial dim behind the countdown.
function radialDim(cx, cy, r, inner, outer) {
  const img = X.getImageData(0, 0, W, H), d = img.data, sky = [0x16, 0x13, 0x12];
  for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
    const t = Math.min(1, Math.hypot((x - cx) / 1.6, y - cy) / r), a = inner + (outer - inner) * t * t, o = (y * W + x) * 4;
    for (let k = 0; k < 3; k++) d[o + k] = Math.round(d[o + k] + (sky[k] - d[o + k]) * a);
  }
  X.putImageData(img, 0, 0);
}
// Big beveled text with an optional slant (sx px per row) and a colored drop shadow.
function slamText(s, cx, y, k, t, shadow = K.shadow, sx = 0, depth = 3) {
  s = s.toUpperCase();
  const cells = [];
  let x = cx - Math.floor(textW(s) * k / 2);
  for (const ch of s) {
    if (ch === " ") { x += 3 * k; continue; }
    const g = FONT[ch];
    for (let j = 0; j < 5; j++) for (let i = 0; i < g[j].length; i++) if (g[j][i] === "#") cells.push([x + i * k + Math.round((2 - j) * sx), y + j * k, j, i, g]);
    x += (g[0].length + 1) * k;
  }
  for (let dd = depth; dd >= 1; dd--) for (const [px, py] of cells) R(px + dd, py + dd + 1, k, k, shadow);
  for (const [px, py] of cells) R(px, py, k, k, t.base);
  for (const [px, py, j, i, g] of cells) {
    if (j === 0 || g[j - 1][i] !== "#") R(px, py, k, 2, t.hi);
    if (j === 4 || g[j + 1][i] !== "#") R(px, py + k - 2, k, 2, t.lo);
  }
}
function speedLines(y0, y1, c, n = 26) {
  for (let i = 0; i < n; i++) {
    const y = y0 + Math.floor(rnd() * (y1 - y0)), len = 30 + Math.floor(rnd() * 120), x = Math.floor(rnd() * (W + 60)) - 60;
    R(x, y, len, 1, c);
  }
}
function letterbox(h) { R(0, 0, W, h, K.shadow); R(0, H - h, W, h, K.shadow); }

function vsMark(x, y) {
  const h = 46, t = 10;
  for (const pass of [0, 1]) for (let j = 0; j < h; j++) {
    const off = Math.round(j * 0.33), c = pass ? (j === 0 ? CREAM.hi : j > h - 3 ? CREAM.lo : CREAM.base) : K.shadow;
    const dx = pass ? 0 : 2, dy = pass ? 0 : 3;
    R(x + off + dx, y + j + dy, t, 1, c);
    R(x + 2 * 15 + 10 - off - t + 10 + dx, y + j + dy, t, 1, c);
  }
  const sx = x + 56;
  for (const [bx, by, bw, bh] of [[sx, y, 34, t], [sx, y, t, 24], [sx, y + 18, 34, t], [sx + 24, y + 18, t, 28], [sx, y + 36, 34, t]]) block(bx, by, bw, bh, CREAM, 2);
}

function flatBig(s, x, y, k, c) {
  s = s.toUpperCase();
  for (const ch of s) {
    if (ch === " ") { x += 3 * k; continue; }
    const g = FONT[ch];
    for (let j = 0; j < 5; j++) for (let i = 0; i < g[j].length; i++) if (g[j][i] === "#") R(x + i * k, y + j * k, k, k, c);
    x += (g[0].length + 1) * k;
  }
}
const cflatBig = (s, cx, y, k, c) => flatBig(s, cx - Math.floor(textW(s) * k / 2), y, k, c);
function pill(x, y, s, t, ink = K.text) {
  const w = textW(s) + 8;
  S(x, y + 1, w, 11, t.lo, 1); S(x, y, w, 10, t.base, 1); R(x + 1, y, w - 2, 1, t.hi);
  text(s, x + 4, y + 3, ink);
  return w;
}

// ---- Party FX: the luxe pick screens (Chef's Flow pick, level up) ----
// Light pass: gold rays + glows, blended over the dimmed table in one sweep.
function flowLight(cx, cy, halos) {
  const img = X.getImageData(0, 0, W, H), d = img.data, gold = [0xf0, 0xc5, 0x6a], warm = [0xd9, 0xa2, 0x3e];
  for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
    const o = (y * W + x) * 4, dx = (x - cx) / 1.5, dy = y - cy, r = Math.hypot(dx, dy);
    const a = Math.atan2(dy, dx) + 0.05, seg = (a + Math.PI) / (Math.PI / 12);
    const edge = Math.abs((seg % 1) - 0.5);           // 0 at ray center
    let ray = Math.floor(seg) % 2 === 0 ? Math.max(0, 1 - r / 300) * (edge < 0.32 ? 0.38 : 0.2) : 0;
    let glow = Math.max(0, 1 - r / 150) ** 2 * 0.55;
    for (const [hx, hy, hr, s] of halos) { const t = Math.max(0, 1 - Math.hypot((x - hx) / 1.25, y - hy) / hr); glow += t * t * s; }
    glow = Math.min(0.8, glow);
    for (let k = 0; k < 3; k++) {
      let v = d[o + k] + (warm[k] - d[o + k]) * ray;
      v = v + (gold[k] - v) * glow;
      d[o + k] = Math.round(v);
    }
  }
  X.putImageData(img, 0, 0);
}
function twinkle(x, y, s, c = K.goldHi, core = K.text) {
  R(x - s, y, 2 * s + 1, 1, c); R(x, y - s, 1, 2 * s + 1, c);
  if (s > 2) { R(x - 1, y - 1, 3, 3, c); }
  P(x, y, core);
}
// One confetti piece: flat rect, edge-on sliver, or a curled ribbon.
const CONF = [[K.gold, K.goldHi], [K.red, "#d9675c"], [K.teal, K.tealHi], [K.plum, K.plumHi], [K.text, "#fff4dc"], [K.sage, "#93a879"]];
function confettiBit(x, y, kind, ci) {
  const [c, hi] = CONF[ci % CONF.length];
  if (kind === 0) { R(x, y, 5, 3, c); R(x, y, 5, 1, hi); }
  else if (kind === 1) { R(x, y, 3, 5, c); R(x, y, 1, 5, hi); }
  else if (kind === 2) { R(x, y, 1, 5, hi); R(x + 1, y + 1, 1, 3, c); }
  else if (kind === 3) { R(x, y, 2, 2, c); R(x + 2, y + 1, 2, 2, c); R(x + 4, y, 2, 2, c); R(x + 6, y + 1, 2, 2, hi); }
  else if (kind === 4) { R(x, y, 2, 2, c); R(x + 1, y + 2, 2, 2, c); R(x, y + 4, 2, 2, hi); }
  else { R(x, y, 3, 3, hi); P(x + 1, y + 1, c); }
}
function popper(x, y, dir) {
  // Striped cone pointing up-inward, a puff of smoke at the mouth.
  for (let j = 0; j < 34; j++) {
    const w = 3 + Math.floor((33 - j) * 0.0) + Math.floor(j * 0.42), px = x + dir * Math.floor(j * 0.7);
    const c = Math.floor(j / 5) % 2 ? K.red : K.gold;
    R(dir > 0 ? px - Math.floor(w / 2) : px - Math.ceil(w / 2), y - j, w, 1, c);
    P(dir > 0 ? px - Math.floor(w / 2) : px + Math.floor(w / 2) - 1, y - j, Math.floor(j / 5) % 2 ? "#d9675c" : K.goldHi);
  }
  const mx = x + dir * 24, my = y - 36;
  for (const [dx, dy, r] of [[0, 0, 4], [dir * 6, -4, 3]]) ellipse(mx + dx, my + dy, r, r - 1, "#6e5a4c");
}
// Two popper sprays from the bottom corners, confetti falling at the top, gold dust; avoid(x, y) keeps text clear.
function partyBurst(avoid) {
  for (const [ox, oy, dir] of [[18, 350, 1], [622, 350, -1]]) {
    for (let i = 0; i < 300; i++) {
      const ang = (-90 + dir * (18 + rnd() * 50)) * Math.PI / 180, dist = 30 + rnd() ** 0.7 * 330;
      const x = Math.round(ox + Math.cos(ang) * dist), y = Math.round(oy + Math.sin(ang) * dist * 0.95 + (dist / 330) ** 2 * 40);
      if (y < 4 || avoid(x, y)) continue;
      confettiBit(x, y, Math.floor(rnd() * 6), Math.floor(rnd() * 6));
    }
  }
  for (let i = 0; i < 140; i++) { const x = Math.floor(rnd() * W), y = Math.floor(rnd() * 120); if (!avoid(x, y)) confettiBit(x, y, Math.floor(rnd() * 6), Math.floor(rnd() * 6)); }
  // Gold dust drifting around the cards.
  for (let i = 0; i < 90; i++) { const x = Math.floor(rnd() * W), y = 90 + Math.floor(rnd() * 220); if (!avoid(x, y)) P(x, y, rnd() < 0.5 ? K.goldHi : K.gold); }
}
