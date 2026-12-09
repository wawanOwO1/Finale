// Burst art for the rest of the game's cards (same rules as lib/cardart.js: rays in the card's
// type color, the food in action, an effect that says what the card does). Needs cardart.js first.

BURST_TONES.set(GOLD, ["#33281a", "#433422"]);
const MEAT = { lo: "#5c2a26", base: "#8a3f36", mid: "#a8574a", hi: "#c97a66", fat: "#ecd9c0" };
const BUTTER = { lo: "#b08a3a", base: "#e2c46a", hi: "#f5e29a", spec: "#fff6d0" };
const CHEESE = { lo: "#b0842c", base: "#e0b24a", hi: "#f3d27a", hole: "#a8782a" };
const CHICK = { lo: "#8a5428", base: "#c07a3a", mid: "#d6944c", hi: "#ecb874", bone: "#efe4d0" };
const SHROOM = { lo: "#5e3d2c", base: "#86583e", hi: "#a87454", stem: "#dcc9a8", stemLo: "#b09a7a" };
const FISH = { lo: "#3e5c66", base: "#5e8290", hi: "#8fb2bc", belly: "#d8e2e0" };

function pan(cx, cy, rx, ry, handle = 1) {
  ellipse(cx + 1, cy + ry + 1, rx, Math.max(2, ry / 2), "#1f1916");
  ellipse(cx, cy, rx, ry, K.d3); ellipse(cx, cy - 1, rx - 1, ry - 1, K.d4);
  for (let a = 3.6; a < 5.6; a += 0.15) P(cx + Math.cos(a) * rx, cy - 1 + Math.sin(a) * ry, K.m1);
  const hx = handle > 0 ? cx + rx - 1 : cx - rx - 13;
  R(hx, cy - 2, 14, 3, K.d3); R(hx, cy - 2, 14, 1, K.m1);
}
function sizzle(x, y, n) { for (let i = 0; i < n; i++) { const px = x + ((i * 17) % 40), py = y + ((i * 11) % 8); P(px, py, K.litHi); P(px + 1, py - 1, K.lit); } }
function speed(x, y, w, n, c = "#3f5a56") { for (let i = 0; i < n; i++) R(x + (i * 13) % 20, y + i * 4, 8 + (i * 7) % 14, 1, c); }

Object.assign(CARD_ART, {
  beef(x, y, w, h) {
    rays(x, y, w, h, SAGE, y + 24);
    pan(x + 25, y + 28, 19, 6);
    // a thick steak with the fat cap and grill marks
    const cx = x + 25, cy = y + 23;
    ellipse(cx, cy, 14, 7, MEAT.lo); ellipse(cx - 1, cy - 1, 13, 6, MEAT.base); ellipse(cx - 3, cy - 2, 8, 3, MEAT.mid);
    for (let a = 3.3; a < 4.6; a += 0.1) R(cx + Math.cos(a) * 13, cy - 1 + Math.sin(a) * 6, 2, 1, MEAT.fat);
    for (const dx of [-7, -1, 5]) for (let j = 0; j < 7; j++) P(cx + dx + j, cy - 4 + j, "#4a2420");
    R(cx - 5, cy - 4, 3, 1, MEAT.hi);
    sizzle(x + 6, y + 30, 9);
    for (const sx of [x + 14, x + 26, x + 36]) steam(sx, y + 14, 9);
    spark(x + 7, y + 6, true); spark(x + 47, y + 8, true); spark(x + 44, y + 19);
  },
  butter(x, y, w, h) {
    rays(x, y, w, h, SAGE, y + 22);
    pan(x + 26, y + 30, 20, 6, -1);
    // melting pool
    ellipse(x + 27, y + 29, 12, 3, BUTTER.lo); ellipse(x + 26, y + 28, 10, 2, BUTTER.base); R(x + 22, y + 27, 4, 1, BUTTER.spec);
    // the block, sliding down
    const bx = x + 18, by = y + 13;
    R(bx + 1, by + 2, 17, 12, "#1f1916");
    R(bx, by, 17, 12, BUTTER.lo); R(bx, by, 16, 10, BUTTER.base); R(bx, by, 16, 3, BUTTER.hi); R(bx + 2, by + 1, 5, 1, BUTTER.spec);
    for (const [dx, l] of [[3, 4], [9, 6], [13, 3]]) R(bx + dx, by + 10, 2, l, BUTTER.base);
    // wrapper corner
    R(bx + 12, by + 3, 6, 8, K.l3); R(bx + 12, by + 3, 1, 8, K.l1); R(bx + 14, by + 5, 3, 1, K.red);
    spark(x + 6, y + 7, true); spark(x + 47, y + 10, true); spark(x + 9, y + 22);
  },
  cheese(x, y, w, h) {
    rays(x, y, w, h, SAGE, y + 20);
    // a wedge, lit on top
    const x0 = x + 8, y0 = y + 14;
    for (let j = 0; j < 20; j++) { const l = 30 - Math.floor(j * 0.2); R(x0 + 1, y0 + j + 2, l, 1, "#1f1916"); }
    for (let j = 0; j < 8; j++) R(x0 + 24 - j * 3, y0 + j, 6 + j * 3, 1, CHEESE.hi);
    R(x0, y0 + 8, 30, 12, CHEESE.base); R(x0, y0 + 19, 30, 1, CHEESE.lo); R(x0 + 29, y0 + 8, 1, 12, CHEESE.lo);
    for (const [dx, dy, r] of [[6, 13, 2.5], [16, 16, 2], [23, 11, 1.5], [12, 4, 1.5], [21, 3, 1]]) ellipse(x0 + dx, y0 + dy, r, r, CHEESE.hole);
    // a stretched pull to a little slice
    for (let k = 0; k < 10; k++) R(x0 + 30 + k, y0 + 12 - Math.round(Math.sin(k * 0.3) * 6), 1, 2, CHEESE.hi);
    R(x + 40, y + 20, 8, 5, CHEESE.base); R(x + 40, y + 20, 8, 1, CHEESE.hi);
    spark(x + 6, y + 6, true); spark(x + 46, y + 8, true); spark(x + 48, y + 32);
  },
  chicken(x, y, w, h) {
    rays(x, y, w, h, SAGE, y + 20);
    // roast drumstick, tilted, bone up-right
    const cx = x + 22, cy = y + 24;
    ellipse(cx + 1, cy + 9, 12, 2, "#1f1916");
    ellipse(cx, cy, 12, 9, CHICK.lo); ellipse(cx - 1, cy - 1, 11, 8, CHICK.base); ellipse(cx - 3, cy - 3, 6, 4, CHICK.mid); R(cx - 6, cy - 5, 3, 1, CHICK.hi);
    stroke(cx + 8, cy - 4, -0.6, 12, 3, (j) => (j === 0 ? K.l3 : CHICK.bone));
    for (const [dx, dy] of [[19, -12], [21, -10]]) ellipse(cx + dx, cy + dy, 2.5, 2.5, CHICK.bone);
    for (const [dx, dy] of [[-5, 2], [1, 4], [4, -1]]) P(cx + dx, cy + dy, CHICK.lo);
    steam(x + 12, y + 13, 9); steam(x + 20, y + 11, 10);
    spark(x + 6, y + 6, true); spark(x + 47, y + 26, true); spark(x + 45, y + 6);
  },
  egg(x, y, w, h) {
    rays(x, y, w, h, SAGE, y + 26);
    pan(x + 25, y + 30, 19, 6);
    // the fried egg in the pan
    ellipse(x + 25, y + 29, 11, 4, K.l2); ellipse(x + 24, y + 28, 10, 3, K.text); ellipse(x + 24, y + 28, 3.5, 2.5, K.litLo); ellipse(x + 23, y + 27, 2.5, 1.8, K.lit); P(x + 22, y + 27, K.litHi);
    // a cracked shell above, the yolk dropping
    const sx = x + 34, sy = y + 9;
    ellipse(sx, sy, 6, 5, K.l1); ellipse(sx - 1, sy - 1, 5, 4, K.l3); R(sx - 6, sy + 2, 12, 2, "#2b2321");
    for (let i = 0; i < 6; i++) P(sx - 5 + i * 2, sy + 1 + (i % 2), K.l3);
    ellipse(sx - 3, sy + 9, 2, 2, K.lit); P(sx - 4, sy + 8, K.litHi);
    spark(x + 7, y + 7, true); spark(x + 47, y + 20, true); spark(x + 10, y + 18);
  },
  fish(x, y, w, h) {
    rays(x, y, w, h, TEALT, y + 22);
    // a fish leaping out of a splash
    const cx = x + 27, cy = y + 18;
    for (let i = 0; i < 26; i++) {
      const t = i / 25, r = Math.max(1, Math.sin(Math.PI * Math.min(1, t * 1.15)) * 6), px = cx - 12 + i, py = cy + Math.round(Math.sin(t * 2.6 - 0.8) * 4);
      R(px, py - r, 1, 2 * r, FISH.lo); R(px, py - r + 1, 1, r, FISH.base); R(px, py, 1, r - 1, FISH.belly);
    }
    for (let j = -5; j <= 5; j++) R(cx + 14, cy + 2 + j, 1 + Math.floor((5 - Math.abs(j)) / 2), 1, FISH.lo);
    R(cx - 9, cy - 3, 2, 2, K.text); P(cx - 9, cy - 3, K.d4);
    for (let i = 0; i < 6; i++) P(cx - 3 + i * 3, cy - 3, FISH.hi);
    // splash
    ellipse(x + 27, y + 35, 16, 3, K.tealLo); ellipse(x + 27, y + 34, 14, 2, K.teal);
    for (const [dx, dy] of [[10, 28], [14, 25], [40, 27], [44, 24], [37, 30]]) R(x + dx, y + dy, 2, 2, "#a8c8c2");
    glint(x + 8, y + 8); glint(x + 46, y + 9); glint(x + 6, y + 22);
  },
  mushroom(x, y, w, h) {
    rays(x, y, w, h, SAGE, y + 22);
    for (const [dx, dy, r] of [[19, 20, 11], [38, 26, 7]]) {
      const cx = x + dx, cy = y + dy;
      ellipse(cx + 1, cy + r + 4, r * 0.8, 2, "#1f1916");
      R(cx - r * 0.35, cy, r * 0.7, r + 3, SHROOM.stemLo); R(cx - r * 0.35, cy, r * 0.55, r + 2, SHROOM.stem);
      ellipse(cx, cy, r, r * 0.7, SHROOM.lo, true); ellipse(cx - 0.5, cy - 0.5, r - 1, r * 0.7 - 1, SHROOM.base, true);
      ellipse(cx - r * 0.35, cy - r * 0.4, r * 0.35, r * 0.18, SHROOM.hi);
      R(cx - r, cy, 2 * r + 1, 1, SHROOM.lo);
      for (const [sx, sy] of [[0.3, -0.35], [-0.5, -0.15], [0.55, -0.1]]) P(cx + sx * r, cy + sy * r, K.l3);
    }
    spark(x + 6, y + 6, true); spark(x + 46, y + 8, true); spark(x + 48, y + 16);
  },
  pasta(x, y, w, h) {
    rays(x, y, w, h, SAGE, y + 22);
    // a plate with a twirl of spaghetti on a fork, lifted
    ellipse(x + 27, y + 34, 20, 4, K.l1); ellipse(x + 27, y + 33, 18, 3, K.text); ellipse(x + 27, y + 33, 12, 2, CRUST.hi);
    for (const [dx, dy] of [[-6, 0], [4, 0], [-1, -1]]) R(x + 27 + dx, y + 32 + dy, 3, 1, TOM.base);
    const cx = x + 27, cy = y + 18;
    for (let i = 0; i < 6; i++) ellipse(cx, cy + i * 1.5 - 4, 7 - Math.abs(i - 2.5), 2, i % 2 ? CRUST.mid : CRUST.hi);
    for (let j = 0; j < 8; j++) P(cx - 2 + (j % 3), cy + 5 + j, CRUST.hi);
    R(cx - 1, y + 2, 2, 9, K.l2); for (const dx of [-3, -1, 1, 3]) R(cx + dx, y + 9, 1, 3, K.l3);
    R(cx - 2, y + 8, 6, 1, K.l1);
    spark(x + 7, y + 7, true); spark(x + 47, y + 10, true); spark(x + 44, y + 22);
  },
  rice(x, y, w, h) {
    rays(x, y, w, h, SAGE, y + 22);
    // two onigiri, one with a bite; grains popping up (Draw)
    for (const [dx, dy, s] of [[17, 18, 11], [37, 22, 9]]) {
      const cx = x + dx, cy = y + dy;
      ellipse(cx + 1, cy + s + 1, s, 2, "#1f1916");
      for (let j = 0; j <= 2 * s; j++) { const hw = Math.round(Math.min(s, j * 0.75 + 2)); R(cx - hw, cy - s + j, 2 * hw + 1, 1, j < 3 ? K.l3 : K.text); }
      R(cx - s + 2, cy + 2, 2 * s - 3, s - 2, "#26302c"); R(cx - s + 2, cy + 2, 2 * s - 3, 1, "#3a4a44");
      for (let i = 0; i < 6; i++) P(cx - s + 2 + ((i * 5) % (2 * s - 2)), cy - s + 4 + (i % 3) * 2, K.l2);
    }
    for (const [dx, dy] of [[8, 5], [14, 3], [28, 4], [44, 7], [48, 12]]) { R(x + dx, y + dy, 2, 1, K.text); P(x + dx, y + dy + 1, K.l2); }
    spark(x + 6, y + 10, true); spark(x + 47, y + 32);
  },
  tomatoSauce(x, y, w, h) {
    rays(x, y, w, h, SAGE, y + 20);
    // a saucepan of bubbling red sauce, a ladle pouring
    const x0 = x + 9, y0 = y + 21;
    R(x0 + 1, y0 + 2, 30, 14, "#1f1916");
    S(x0, y0, 30, 14, K.d3, 2); S(x0, y0, 28, 12, K.d2, 2); R(x0 + 2, y0 + 2, 2, 8, K.m1);
    R(x0 + 30, y0 + 2, 12, 3, K.d3); R(x0 + 30, y0 + 2, 12, 1, K.m1);
    ellipse(x0 + 15, y0, 15, 3, K.d3); ellipse(x0 + 15, y0, 13, 2, TOM.base); ellipse(x0 + 12, y0 - 1, 5, 1, TOM.mid);
    for (const [dx, r] of [[6, 1.5], [17, 2], [23, 1]]) { ellipse(x0 + dx, y0 - 2, r, r, TOM.mid); P(x0 + dx, y0 - 3, TOM.spec); }
    stroke(x + 38, y + 4, 2.3, 14, 2, () => K.l1); ellipse(x + 30, y + 13, 4, 2, K.l2);
    for (let k = 0; k < 4; k++) R(x + 28, y + 15 + k * 1.5, 2, 1, TOM.base);
    drop(x + 44, y + 22); drop(x + 6, y + 14);
    steam(x + 14, y + 16, 8); steam(x + 22, y + 15, 9);
    spark(x + 6, y + 5, true); spark(x + 48, y + 30, true);
  },
  deepBreath(x, y, w, h) {
    rays(x, y, w, h, TEALT, y + 20);
    // a teacup with a slow calm curl of steam (Composure)
    const cx = x + 26, cy = y + 28;
    ellipse(cx + 1, cy + 8, 15, 2, "#1f1916");
    ellipse(cx, cy + 6, 15, 3, K.l1); ellipse(cx, cy + 5, 13, 2, K.text);
    for (let j = 0; j < 9; j++) { const hw = Math.round(10 - j * 0.45); R(cx - hw, cy - 4 + j, 2 * hw, 1, j < 1 ? K.text : K.l3); R(cx - hw, cy - 4 + j, 1, 1, K.l1); }
    ellipse(cx, cy - 4, 9, 2, K.l1); ellipse(cx, cy - 4, 8, 1, K.teal);
    for (let k = 0; k < 6; k++) P(cx + 11 + Math.round(Math.sin(k * 0.9) * 2), cy - 2 + k, K.l1);
    for (let j = 0; j < 18; j++) { const ox = Math.round(Math.sin(j * 0.35) * 5); P(cx + ox, cy - 6 - j, j % 4 === 3 ? K.tealHi : "#a8c8c2"); P(cx + ox + 1, cy - 6 - j, K.tealHi); }
    glint(x + 8, y + 8); glint(x + 45, y + 7); glint(x + 47, y + 22); glint(x + 7, y + 24);
  },
  flambe(x, y, w, h) {
    rays(x, y, w, h, REDT, y + 30);
    pan(x + 26, y + 31, 18, 5);
    // a whoosh of fire from the pan
    flame(x + 18, y + 29, 22, 6); flame(x + 28, y + 30, 30, 9); flame(x + 38, y + 29, 20, 5);
    speed(x + 1, y + 6, 20, 3, "#5a2c26");
    for (const [dx, dy] of [[8, 5], [46, 4], [12, 14], [48, 16]]) { P(x + dx, y + dy, K.litHi); P(x + dx + 1, y + dy + 1, K.lit); }
  },
  miseEnPlace(x, y, w, h) {
    rays(x, y, w, h, TEALT, y + 20);
    // little prep bowls in a row on a board, each filled (Draw)
    boardStrip(x + 2, y + 27, 50, 8);
    const fills = [[K.sage, K.sageHi], [TOM.base, TOM.mid], [K.lit, K.litHi], [K.plumHi, "#b39ac4"]];
    fills.forEach(([c, hi], i) => {
      const cx = x + 9 + i * 12, cy = y + 24;
      ellipse(cx + 1, cy + 4, 5, 1.5, "#1f1916");
      for (let j = 0; j < 5; j++) { const hw = Math.round(5 * Math.sqrt(1 - (j / 5) ** 2)); R(cx - hw, cy + j, 2 * hw, 1, j ? K.l2 : K.l3); }
      ellipse(cx, cy, 5, 1.5, K.l1); ellipse(cx, cy - 0.5, 4, 1, c); P(cx - 2, cy - 1, hi);
    });
    // two cards flying up out of the line (Draw 2)
    for (const [dx, dy, d] of [[17, 5, 0], [29, 3, 1]]) { R(x + dx + 1, y + dy + 1, 8, 11, "#1f1916"); R(x + dx, y + dy, 8, 11, K.tealLo); R(x + dx + 1, y + dy + 1, 6, 9, "#2c4340"); P(x + dx + 4, y + dy + 5, K.gold); }
    speed(x + 4, y + 4, 14, 3, "#3f5a56");
    glint(x + 8, y + 8); glint(x + 46, y + 12);
  },
  stareDown(x, y, w, h) {
    rays(x, y, w, h, REDT, y + 20);
    // two glaring eyes under a furrowed brow, a jolt between them (Rattled)
    for (const dx of [14, 40]) {
      const cx = x + dx, cy = y + 21, s = dx < 27 ? 1 : -1;
      ellipse(cx, cy, 8, 5, K.text); ellipse(cx, cy + 1, 8, 4, K.l3);
      ellipse(cx + s * 2, cy + 1, 3, 3, K.d4); P(cx + s * 2 - 1, cy, K.text);
      for (let k = 0; k < 12; k++) R(cx - 7 + k, cy - 7 + Math.round(s * (k - 6) * 0.35), 1, 3, K.d4);
    }
    for (const [dx, dy] of [[25, 8], [27, 11], [25, 14], [28, 17], [26, 20]]) R(x + dx, y + dy, 3, 2, K.litHi);
    for (const [dx, dy] of [[6, 33], [46, 34], [26, 34]]) { R(x + dx, y + dy, 2, 3, "#a8c8c2"); P(x + dx, y + dy - 1, K.text); }
    for (const [dx, dy] of [[4, 5], [49, 6]]) { P(x + dx, y + dy, K.redHi); P(x + dx + 1, y + dy + 1, K.redHi); P(x + dx + 2, y + dy, K.redHi); }
  },
  signature(x, y, w, h) {
    rays(x, y, w, h, GOLD, y + 20);
    // the cloche lifting off a plated dish, a crown of light above
    const cx = x + 27, cy = y + 30;
    ellipse(cx + 1, cy + 4, 20, 3, "#1f1916"); ellipse(cx, cy + 2, 20, 3, K.l1); ellipse(cx, cy + 1, 18, 2, K.text);
    ellipse(cx, cy - 1, 9, 3, TOM.base); ellipse(cx - 2, cy - 2, 4, 1, TOM.mid); R(cx + 3, cy - 3, 3, 2, LEAF2.base);
    const ly = y + 13;
    ellipse(cx + 4, ly, 14, 7, K.goldLo, true); ellipse(cx + 3, ly - 0.5, 13, 6, K.gold, true); ellipse(cx - 2, ly - 3, 5, 2, K.goldHi);
    R(cx - 10, ly, 28, 1, K.goldLo); R(cx + 2, ly - 9, 3, 2, K.goldHi);
    for (const [dx, dy] of [[-12, -8], [-15, -2], [-10, 4], [17, -9], [19, -3]]) { P(cx + dx, ly + dy, K.goldHi); P(cx + dx + 1, ly + dy, K.gold); }
    spark(x + 6, y + 6, true); spark(x + 48, y + 6, true); spark(x + 6, y + 30); spark(x + 48, y + 28);
  },
});
