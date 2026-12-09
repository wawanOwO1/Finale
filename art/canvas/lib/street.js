// The town street scene (approved style). drawStreet() paints it on the shared source canvas.
// Needs lib/pixel.js.

// ---- scene ---------------------------------------------------------------------------------
function sky() {
  R(0, 0, W, H, K.sky0);
  R(0, 70, W, 82, K.sky1);
  ellipse(160, 66, 74, 62, K.halo);
}

function farTown() {
  const roofs = [[0, 98, 28], [24, 88, 26], [94, 96, 18], [216, 86, 24], [256, 96, 22], [294, 84, 26]];
  for (const [x, y, w] of roofs) {
    S(x, y, w, 152 - y, K.far, 1);
    roof(x - 1, x + w, y, x + Math.floor(w / 2), y - 8, K.far);
    R(x + 2, y, w - 4, 1, K.farHi);
    for (let k = x + 4; k < x + w - 4; k += 8) R(k, y + 6, 2, 2, K.farLit);
  }
  for (const [cx, cy, r] of [[52, 96, 9], [66, 102, 7], [228, 98, 8], [286, 104, 7]]) {
    ellipse(cx, cy, r, r, K.far);
    ellipse(cx - 2, cy - 2, r - 3, r - 3, K.farHi);
    ellipse(cx, cy, r - 2, r - 2, K.far);
  }
}

function ground() {
  R(0, 151, W, 7, K.walk);
  R(0, 151, W, 1, K.walkHi);
  R(0, 158, W, H - 158, K.road);
  R(0, 158, W, 1, K.shadow);
  // Rounded pebbles, sparse.
  for (let i = 0; i < 46; i++) {
    const x = Math.floor(rnd() * W), y = 162 + Math.floor(rnd() * 16);
    R(x, y, 2, 1, K.pebble);
  }
}

function grandPlate() {
  const cx = 160;
  // Hall: stone with pilasters (light strip + darker side, no lines).
  block(122, 76, 76, 76, STONE_DK, 2);
  courses(124, 92, 72, 54);
  for (const x of [128, 146, 172, 190]) { R(x, 92, 2, 54, K.m2); R(x + 2, 92, 1, 54, K.d2); }
  chips(124, 92, 72, 54, K.d2, K.m2, 10);
  // Dome: gold cloche, light crescent left, shade right, soft ribs.
  ellipse(cx + 1, 76, 46, 44, K.shadow, true);
  ellipse(cx, 76, 45, 43, K.gold, true);
  for (let y = 32; y < 76; y++) for (let x = cx - 46; x <= cx + 46; x++) {
    const dx = (x + 0.5 - cx) / 45, dy = (y + 0.5 - 76) / 43;
    if (dx * dx + dy * dy > 1) continue;
    if (dx > 0.5) P(x, y, K.goldLo);
    else if (dx < -0.45 && dx > -0.8 && y > 42) P(x, y, K.goldHi);
  }
  for (const s of [-0.62, -0.25, 0.12, 0.48]) for (let y = 36; y < 76; y++) {
    const dy = (y - 76) / 43;
    P(cx + Math.round(s * 45 * Math.sqrt(Math.max(0, 1 - dy * dy))), y, s > 0.3 ? "#8c5d25" : K.goldLo);
  }
  ellipse(cx, 31, 4, 3, K.goldLo); ellipse(cx, 30, 3, 2, K.goldHi);
  // Plate rim.
  block(108, 72, 104, 5, STONE, 2);
  // Towers with rounded red cones.
  for (const tx of [108, 202]) {
    block(tx, 54, 10, 98, STONE_DK, 2);
    courses(tx + 1, 58, 8, 88);
    block(tx - 1, 50, 12, 5, STONE_LT, 1, false);
    roof(tx - 3, tx + 12, 49, tx + 5, 32, K.redLo);
    roof(tx - 3, tx + 11, 47, tx + 5, 32, K.red);
    for (let y = 34; y < 47; y++) P(tx + 5 - Math.floor((y - 32) / 2), y, K.redHi);
    R(tx + 5, 24, 1, 8, K.d2);
    S(tx + 6, 24, 6, 4, K.gold, 1); R(tx + 6, 27, 5, 1, K.goldLo);
    for (const wy of [62, 84, 106]) win(tx + 3, wy, 4, 7, true);
  }
  // Ornate gold sign: a second, darker frame behind it and studs at the ends.
  S(115, 76, 90, 16, K.shadow, 3);
  S(114, 74, 92, 15, K.goldLo, 3);
  panel(117, 76, 86, 12, GOLD, ["THE GRAND PLATE"]);
  for (const ex of [112, 206]) { S(ex, 79, 3, 5, K.goldLo, 1); P(ex + 1, 80, K.goldHi); }
  // Arched windows.
  for (const x of [126, 139, 174, 187]) win(x, 95, 8, 11, true);
  // Banners with swallowtails.
  for (const bx of [132, 182]) {
    S(bx + 1, 112, 7, 22, K.shadow, 0);
    R(bx, 110, 7, 20, K.red);
    R(bx + 5, 110, 2, 20, K.redLo);
    R(bx, 110, 7, 1, K.redHi);
    R(bx, 130, 3, 2, K.red); R(bx + 4, 130, 3, 2, K.redLo);
    S(bx + 2, 115, 3, 3, K.gold, 1);
  }
  // Door: deep arch, warm inside, curtains.
  S(147, 112, 26, 40, K.d4, 4);
  S(153, 118, 14, 34, K.litLo, 3);
  S(155, 121, 10, 31, K.lit, 2);
  R(156, 121, 8, 1, K.litHi);
  R(149, 116, 4, 36, K.red); R(152, 116, 1, 36, K.redLo);
  R(167, 116, 4, 36, K.red); R(167, 116, 1, 36, K.redLo);
  S(147, 110, 26, 2, K.gold, 1);
  plinth(119, 26); plinth(175, 26);
  // Steps.
  block(cx - 18, 151, 36, 3, STONE_LT, 1, false);
  block(cx - 22, 154, 44, 3, STONE, 1, false);
  // Warm spill on the walk.
  for (let i = 0; i < 30; i += 2) P(cx - 15 + i, 157, "#4a3a2c");
}

function market() {
  panel(12, 50, 60, 13, TAN, ["MARKET"]);
  R(22, 63, 2, 11, K.d2); R(60, 63, 2, 11, K.d2);
  // Back wall and posts.
  block(5, 78, 78, 74, WOOD_DK, 1);
  block(3, 72, 4, 80, WOOD, 1);
  block(81, 72, 4, 80, WOOD, 1);
  // Awning: sage and tan stripes, rounded scallops, soft shadow under it.
  R(1, 74, 86, 1, K.d3);
  for (let i = 0; i < 14; i++) {
    const x = 1 + i * 6 + (i > 0 ? 0 : 0);
    const sage = i % 2 === 0;
    const base = sage ? K.sage : K.l2, hi = sage ? K.sageHi : K.l3, lo = sage ? K.sageLo : K.l1;
    R(x, 75, 6, 13, base);
    R(x, 75, 6, 1, hi);
    R(x + 5, 76, 1, 12, lo);
    ellipse(x + 3, 88, 3, 2.5, base);
    P(x + 2, 90, lo); P(x + 3, 90, lo);
  }
  R(6, 91, 76, 3, K.d4);
  // Inside: a shelf of jars and hanging pans, all in the wood ramp.
  R(6, 94, 76, 22, K.d3);
  R(6, 102, 76, 1, K.d2);
  for (let x = 10; x < 40; x += 6) { S(x, 97, 4, 5, K.m2, 1); R(x, 97, 4, 1, K.l1); }
  for (const x of [50, 62, 73]) { R(x, 94, 1, 3, K.d2); ellipse(x, 101, 4, 4, K.slate); ellipse(x - 1, 100, 2, 2, K.slateHi); }
  // Counter.
  block(6, 120, 76, 32, WOOD, 1);
  for (const y of [129, 140]) R(7, y, 74, 1, K.d2);
  // Crates with produce (two muted accents only).
  for (let i = 0; i < 4; i++) {
    const x = 9 + i * 18;
    const c = i % 2 === 0 ? [K.red, K.redHi] : [K.sage, K.sageHi];
    for (let k = 0; k < 4; k++) { ellipse(x + 2.5 + k * 3.4, 115, 2, 2, c[0]); P(x + 1 + Math.round(k * 3.4), 113, c[1]); }
    block(x, 115, 15, 5, WOOD_DK, 1, false);
  }
  // Lantern.
  R(86, 94, 1, 3, K.d2); S(85, 97, 3, 4, K.lit, 1); P(86, 98, K.litHi);
  for (let i = 0; i < 64; i += 2) P(12 + i, 157, "#3d322b");
}

function noticeBoard() {
  block(89, 110, 3, 48, WOOD_DK, 0);
  block(115, 110, 3, 48, WOOD_DK, 0);
  roof(84, 123, 96, 103, 90, K.d2);
  roof(85, 122, 95, 103, 90, K.m1);
  R(86, 95, 36, 1, K.d3);
  panel(87, 96, 33, 17, TAN, ["NOTICE", "BOARD"]);
  block(88, 115, 31, 28, WOOD, 1);
  S(90, 117, 27, 23, "#6a5040", 1);
  for (const [x, y, w, h] of [[91, 118, 7, 9], [100, 119, 6, 6], [91, 129, 6, 10], [109, 132, 7, 7]]) {
    S(x + 1, y + 1, w, h, K.d3, 0);
    S(x, y, w, h, K.l2, 0);
    for (let k = y + 2; k < y + h - 1; k += 2) R(x + 1, k, w - 2, 1, K.l1);
  }
  // Championship poster: the plum accent with a gold cup.
  S(108, 118, 9, 12, K.plum, 1);
  R(108, 118, 9, 1, K.plumHi);
  S(110, 120, 5, 3, K.gold, 1); R(111, 123, 3, 2, K.gold); R(110, 125, 5, 1, K.goldLo);
}

function kitchen() {
  // Chimney + smoke.
  block(246, 62, 7, 20, { base: K.brick, hi: K.brickHi, lo: K.brickLo }, 1);
  S(245, 60, 9, 3, K.brickLo, 1); R(246, 60, 7, 1, K.brickHi);
  for (const [x, y, r] of [[251, 53, 3], [255, 46, 4], [251, 38, 3]]) { ellipse(x, y, r, r, K.smoke); ellipse(x - 1, y - 1, r - 1.5, r - 1.5, K.smokeHi); }
  // Brick walls: tone dashes, no grid.
  block(210, 88, 52, 64, { base: K.brick, hi: K.brickHi, lo: K.brickLo }, 2);
  for (let row = 0; row < 15; row++) {
    const y = 92 + row * 4, off = row % 2 === 0 ? 0 : 6;
    for (let x = 212 + off; x < 258; x += 12) R(x, y, 5, 1, K.brickLo);
  }
  // Slate roof with rounded eaves.
  roof(203, 269, 90, 236, 62, K.slateLo);
  roof(204, 268, 88, 236, 62, K.slate);
  for (let y = 68; y < 88; y += 4) for (let x = 204; x < 269; x += 6) {
    const t = (y - 62) / 26, l = 236 + (204 - 236) * t, r = 236 + (268 - 236) * t;
    if (x > l + 1 && x + 3 < r - 1) R(x, y, 3, 1, K.slateLo);
  }
  for (let y = 63; y < 88; y++) { const t = (y - 62) / 26; P(Math.round(236 + (204 - 236) * t) + 1, y, K.slateHi); }
  S(203, 88, 66, 3, K.slateLo, 1); R(204, 88, 64, 1, K.slateHi);
  ellipse(236, 77, 3, 3, K.d3); ellipse(236, 77, 2, 2, K.lit);
  plinth(208, 56);
  panel(213, 92, 46, 17, TAN, ["PRACTICE", "KITCHEN"]);
  win(215, 113, 11, 11);
  win(246, 113, 11, 11);
  // Teal door, the kitchen's accent.
  S(229, 123, 14, 29, K.d3, 2);
  S(230, 124, 12, 28, K.teal, 2);
  R(239, 125, 3, 27, K.tealLo);
  R(232, 124, 8, 1, K.tealHi);
  S(232, 128, 7, 5, K.lit, 1);
  P(240, 139, K.goldHi);
  for (let i = 0; i < 40; i += 2) P(216 + i, 157, "#3d322b");
}

function books() {
  // Dark wood facade, stone cornice; the blue accent is the awning over the window.
  block(268, 62, 48, 90, WOOD_DK, 2);
  for (const x of [270, 313]) R(x, 64, 1, 86, K.m1);
  block(266, 57, 52, 5, STONE_LT, 2);
  plinth(266, 52);
  panel(274, 64, 36, 13, TAN, ["BOOKS"]);
  win(276, 81, 10, 11);
  win(298, 81, 10, 11);
  // Blue scalloped awning.
  const blue = "#4f6684", blueHi = "#647d9c", blueLo = "#3c4f68";
  R(271, 96, 30, 5, blue); R(271, 96, 30, 1, blueHi);
  for (let i = 0; i < 5; i++) { ellipse(274 + i * 6, 101, 3, 2, blue); P(273 + i * 6, 102, blueLo); }
  // Shop window full of books, spines in the wood/tan ramp with a few muted accents.
  S(271, 104, 29, 34, K.d3, 1);
  R(272, 105, 27, 32, K.litLo);
  const spines = [K.l2, K.red, K.m2, K.sage, K.l1, "#4f6684", K.m1, K.plum];
  for (let shelf = 0; shelf < 3; shelf++) {
    const y = 106 + shelf * 10;
    let x = 273, i = shelf * 3;
    while (x < 297) {
      const w = i % 3 === 0 ? 3 : 2, h = 7 + (i * 5) % 3;
      R(x, y + 9 - h, w, h, spines[i % spines.length]);
      R(x, y + 9 - h, w, 1, K.l3);
      x += w; i++;
    }
    R(272, y + 9, 27, 1, K.d3);
  }
  // Door.
  S(302, 118, 12, 34, K.d3, 2);
  block(303, 119, 10, 33, WOOD, 2, false);
  S(305, 123, 6, 6, K.lit, 1);
  P(311, 135, K.goldHi);
  R(300, 108, 1, 3, K.d2); S(299, 111, 3, 4, K.lit, 1); P(300, 112, K.litHi);
  for (let i = 0; i < 40; i += 2) P(272 + i, 157, "#3d322b");
}

function shrubs() {
  for (const [x, y, r] of [[1, 150, 5], [87, 151, 3], [121, 151, 3], [199, 151, 3], [265, 151, 4], [318, 150, 5]]) {
    ellipse(x, y, r + 1, r - 1, K.far, true);
    ellipse(x - 1, y - 1, r - 1, r - 2, K.farHi, true);
  }
}

function drawStreet() {
  seed = 7;
  sky(); farTown(); ground();
  grandPlate(); market(); kitchen(); books(); shrubs(); noticeBoard();
}

