// The approved duel HUD pieces (layout D, 640x360 grid), shared by duel_hud, almanac and duel_start.
// Needs pixel.js, kitchen.js, hud.js, cardart.js.
// ---- HUD pieces ------------------------------------------------------------------------------
function rivalPanel() {
  frame(22, 17, 92, 116, STONE_DK);
  diamond(68, 37, 13, REDT, "T", CREAM);
  ctext("TONY", 68, 55);
  ctext("NOODLE COOK", 68, 63, K.l1);
  bar(28, 73, 80, 1, REDT, "594/594");
  // Intent: the rival's plan for its next serve.
  for (const [x, label, art] of [[28, "HOME", "bowl"], [70, "WEAK", "unknown"]]) {
    S(x, 88, 38, 28, DEEP, 1);
    R(x + 1, 88, 36, 1, K.shadow);
    ICON[art](x + 19, 99, 0.6);
    ctext(label, x + 19, 109, K.l2);
  }
  for (const [i, c] of [[0, K.gold], [1, K.m1], [2, K.m1]]) R(61 + i * 6, 123, 3, 3, c);
}

function rivalBoard() {
  frame(126, 59, 388, 72, STONE_DK, DEEP);
  miniCard(134, 68, REDT, "bowl");
  miniCard(174, 68, REDT, "chili");
  rtext("SHORT DISHES", 504, 118, K.m1);
}

function scoreBand() {
  S(21, 141, 598, 21, K.shadow, 2);
  S(20, 139, 600, 21, DEEP, 2);
  R(22, 139, 596, 1, K.goldLo);
  stext("TONY", 28, 142, K.redHi);
  stext("YOU", 28, 151, K.tealHi);
  rtext("RECIPE ORDER MAKES DISHES", 612, 147, K.l1);
  // Base x Mult = damage
  frame(214, 136, 212, 27, GOLD, DEEP);
  for (const [x, t, label, n] of [[220, TEALT, "BASE", "12"], [302, REDT, "MULT", "2"]]) {
    S(x, 141, 68, 15, t.lo, 1);
    S(x, 141, 68, 14, t.base, 1);
    R(x + 1, 141, 66, 1, t.hi);
    text(label, x + 4, 146, K.text);
    bigText(n, x + 63 - textW(n) * 2, 143, 2, CREAM);
  }
  bigText("×", 292, 143, 2, CREAM);
  bigText("=", 375, 143, 2, CREAM);
  bigText("24", 412 - bigTextW("24", 2) / 2, 143, 2, GOLD);
}

function playerPanel() {
  frame(22, 171, 92, 116, WOOD);
  diamond(68, 191, 13, GOLD, "A", INK);
  ctext("APIS", 68, 209);
  sprite(27, 219, HEART, { r: K.red, R: K.redHi, d: K.redLo });
  bar(38, 219, 70, 1, REDT, "100/100");
  // Heat, pips and block.
  sprite(28, 235, FLAME, FIRE);
  stext("3", 39, 241);
  for (let i = 0; i < 3; i++) rdisc(52 + i * 9, 241, 3, BRASS, true);
  sprite(98, 236, SHIELD, { b: K.slateLo, T: K.slateHi, t: K.slate });
  // Flow (star) meter.
  bar(28, 256, 68, 0.18, GOLD, "");
  sprite(99, 255, STAR, GOLDMAP);
  for (const [i, c] of [[0, K.gold], [1, K.m1], [2, K.m1]]) R(61 + i * 6, 276, 3, 3, c);
}

function counter() {
  frame(126, 171, 388, 85, WOOD, "#241e1c");
  // Ingredients laid in order, the next one goes on the right end.
  miniCard(134, 182, SAGE, "bread");
  miniCard(174, 182, SAGE, "tomato");
  dashed(214, 182, 34, 46, K.m1);
  ctext("DROP", 231, 202, K.m1, false);
  // Overcook meter.
  ctext("OVERCOOK", 449, 177, K.l1, false);
  for (let i = 0; i < 12; i++) {
    const y = 236 - i * 4, on = i < 2;
    R(442, y, 14, 3, on ? K.lit : K.d4);
    R(442, y, 14, 1, on ? K.litHi : K.d3);
  }
  ctext("2/12", 449, 243, K.l1, false);
  // Serve bell.
  R(476, 220, 26, 3, K.d2); R(476, 220, 26, 1, K.m1); R(477, 223, 26, 1, K.shadow);
  ellipse(489, 220, 10, 10, BRASS.lo, true);
  ellipse(488.5, 219.5, 9, 9, BRASS.base, true);
  for (let i = 0; i < 4; i++) P(484 + i, 213 - Math.floor(i / 2), BRASS.hi);
  R(488, 208, 3, 2, BRASS.lo); P(488, 208, BRASS.hi);
  ctext("SERVE", 489, 230);
  badge(502, 205, "1", REDT);
}

function piles() {
  for (let i = 2; i >= 0; i--) cardBack(534 + i, 198 + i * 2, 28, 38);
  badge(562, 240, "19");
  dashed(578, 198, 28, 38, K.m1);
  badge(604, 240, "0");
}

function endButton() {
  const x = 552, y = 274, w = 60, h = 60;
  S(x + 1, y + 3, w, h, K.shadow, 12);
  S(x, y, w, h, K.goldLo, 12);
  S(x, y, w, h - 3, K.gold, 12);
  R(x + 12, y, w - 24, 1, K.goldHi);
  S(x + 5, y + 5, w - 10, h - 12, REDT.lo, 9);
  S(x + 5, y + 5, w - 10, h - 14, REDT.base, 9);
  R(x + 14, y + 5, w - 28, 1, REDT.hi);
  bigText("END", x + Math.floor((w - bigTextW("END", 2)) / 2), y + 22, 2, CREAM);
}

function cornerButtons() {
  block(589, 3, 37, 37, GOLD, 3);
  for (const [dx, dy] of [[8, 7], [20, 7], [8, 19], [20, 19]]) { R(589 + dx, 3 + dy, 9, 9, K.goldLo); R(589 + dx, 3 + dy, 9, 1, "#8a5c22"); }
  block(591, 47, 33, 33, WOOD, 3);
  R(600, 53, 15, 19, K.redLo); R(600, 53, 14, 18, K.red); R(600, 53, 14, 1, K.redHi); R(612, 54, 2, 17, K.l3);
  rdisc(622, 49, 3, REDT, false);
}

function hand() {
  const cards = [
    { name: "BREAD", t: SAGE, art: "bread", cost: 0, star: true, val: "1", key: "QUALITY" },
    { name: "CHILI", t: REDT, art: "chili", cost: 1, val: "2", key: "SPICY", vt: REDT },
    { name: "CROWD", t: PLUMT, art: "crowd", cost: 1, val: "+20", key: "HYPE", vt: { base: K.plumHi, hi: "#b39ac4", lo: K.plum } },
    { name: "TOMATO", t: SAGE, art: "tomato", cost: 0, star: true, val: "1", key: "QUALITY", lift: true },
    { name: "CHOP", t: TEALT, art: "knife", cost: 1, val: "6", key: "PRESSURE", vt: { base: K.tealHi, hi: "#7fa8a1", lo: K.teal } },
  ];
  cards.forEach((c, i) => { if (!c.lift) card(150 + i * 66, 268, c); });
  cards.forEach((c, i) => { if (c.lift) card(150 + i * 66, 246, c, true); });
}

function tooltip() {
  const x = 222, y = 214, w = 124, h = 52;
  frame(x, y, w, h, TAN, DEEP, 2, 2);
  sprite(x + 6, y + 6, LEAF, { g: K.sage, G: K.sageHi });
  stext("INGREDIENT", x + 14, y + 6, K.sageHi);
  const lines = ["DRAG ONTO THE COUNTER.", "IT GOES ON THE RIGHT END:", "RECIPES IN ORDER MAKE", "DISHES. +1 OVERCOOK."];
  lines.forEach((s, i) => text(s, x + 6, y + 15 + i * 7, K.text));
}

// The whole HUD in its mid-turn state.
function duelHud(withTooltip = true) {
  rivalPanel(); rivalBoard(); cornerButtons();
  scoreBand();
  playerPanel(); counter(); piles(); endButton();
  hand(); if (withTooltip) tooltip();
}
