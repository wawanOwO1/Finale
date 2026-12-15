// Everyday-menu art (15 Dec 2026): the four ingredients Milk, Flour, Sugar and Fruit, the SWEET tag
// icon and the five meal-category emblems. Each food is one function around (cx, cy), about 24x26 px,
// shared by the 54x40 card window and the 30x30 icon. Needs cardart.js and cardart_more.js first.

const MILK = { lo: "#9fb0b8", base: "#dfe6e4", hi: "#ffffff", glass: "#7f99a6" };
const SACK = { lo: "#8a6a44", base: "#c9a676", mid: "#d9bb8e", hi: "#ecd6ae" };
const BERRY = { lo: "#7c2430", base: "#c23b45", hi: "#e2686a", seed: "#f3d27a" };
const BANANA = { lo: "#a8782a", base: "#e8bf4a", hi: "#f8e08a" };
const FROST = { lo: "#b0566e", base: "#dd8a9c", hi: "#f3b9c2" };

function milkBottle(cx, cy) {
  S(cx - 6, cy - 4, 13, 17, MILK.glass, 2); S(cx - 5, cy - 3, 11, 15, MILK.base, 2);
  R(cx - 3, cy - 9, 7, 6, MILK.glass); R(cx - 2, cy - 9, 5, 7, MILK.base);
  R(cx - 4, cy - 12, 9, 3, TEALT.lo); R(cx - 4, cy - 12, 9, 1, TEALT.hi);
  R(cx - 4, cy - 2, 2, 11, MILK.hi); R(cx + 4, cy - 1, 1, 12, MILK.lo);
  R(cx - 5, cy + 2, 11, 6, TEALT.base); R(cx - 5, cy + 2, 11, 1, TEALT.hi);
  ellipse(cx, cy + 5, 2, 1.5, MILK.hi);
}
function flourSack(cx, cy) {
  S(cx - 10, cy - 5, 21, 18, SACK.lo, 3); S(cx - 10, cy - 5, 19, 17, SACK.base, 3); S(cx - 9, cy - 4, 12, 14, SACK.mid, 3);
  S(cx - 8, cy - 11, 17, 7, SACK.lo, 2); S(cx - 8, cy - 11, 15, 6, SACK.hi, 2); R(cx - 6, cy - 5, 13, 1, K.red);
  ellipse(cx, cy - 10, 6, 2, K.text);
  // wheat ear on the front
  R(cx, cy - 1, 1, 11, K.goldLo);
  for (let j = 0; j < 4; j++) { R(cx - 3, cy - 1 + j * 2, 3, 1, K.gold); R(cx + 1, cy - 1 + j * 2, 3, 1, K.gold); P(cx - 3, cy - 2 + j * 2, K.goldHi); P(cx + 3, cy - 2 + j * 2, K.goldHi); }
}
function sugarBowl(cx, cy) {
  for (let j = 0; j < 9; j++) { const hw = Math.round(10 * Math.sqrt(1 - (j / 10) ** 2)); R(cx - hw, cy + 3 + j, 2 * hw + 1, 1, j < 2 ? PLUMT.hi : PLUMT.base); R(cx + hw - 1, cy + 3 + j, 2, 1, PLUMT.lo); }
  R(cx - 4, cy + 12, 9, 1, PLUMT.lo);
  const cube = (x, y) => { R(x, y, 8, 8, "#c9c2c4"); R(x, y, 7, 7, "#f4eeee"); R(x, y, 7, 2, "#ffffff"); P(x + 2, y + 4, "#d8d0d2"); P(x + 5, y + 5, "#d8d0d2"); };
  cube(cx - 9, cy - 4); cube(cx + 1, cy - 5); cube(cx - 4, cy - 11);
}
function strawberry(cx, cy, r = 8) {
  for (let j = 0; j <= 2 * r; j++) {
    const t = j / (2 * r), hw = Math.round(r * (t < 0.3 ? 0.72 + t * 0.9 : Math.cos((t - 0.3) / 0.7 * 1.5)));
    R(cx - hw, cy - r + j, 2 * hw + 1, 1, BERRY.lo); R(cx - hw, cy - r + j, Math.max(1, 2 * hw - 1), 1, BERRY.base);
    if (j > 1 && j < r) R(cx - hw + 1, cy - r + j, 2, 1, BERRY.hi);
  }
  for (const [dx, dy] of [[-3, -3], [2, -4], [0, 0], [4, 0], [-4, 1], [1, 4], [-2, 4]]) P(cx + dx, cy + dy, BERRY.seed);
  R(cx - 5, cy - r - 1, 11, 2, LEAF2.base); R(cx - 3, cy - r - 2, 3, 2, LEAF2.hi); R(cx + 2, cy - r + 1, 3, 1, LEAF2.lo); R(cx, cy - r - 4, 2, 3, LEAF2.lo);
}
function banana(cx, cy) {
  for (let i = 0; i <= 24; i++) {
    const t = i / 24, x = cx - 12 + i, y = cy - Math.round(Math.pow(t * 2 - 1, 2) * 8), w = Math.round(2 + Math.sin(t * Math.PI) * 4);
    R(x, y, 1, w + 1, BANANA.lo); R(x, y, 1, w, BANANA.base); R(x, y, 1, 1, BANANA.hi);
  }
  R(cx - 13, cy - 9, 2, 3, "#5a3a2c"); R(cx + 12, cy - 9, 2, 3, "#5a3a2c");
}
function fruitPair(cx, cy) { banana(cx, cy + 6); strawberry(cx + 2, cy - 2, 8); }

const shade = (cx, cy, rx) => ellipse(cx + 1, cy, rx, 2, "#1f1916");
Object.assign(CARD_ART, {
  milk(x, y, w, h) {
    rays(x, y, w, h, SAGE, y + 22);
    shade(x + 20, y + 34, 10); milkBottle(x + 19, y + 21);
    // a full glass beside it, a drop jumping out
    shade(x + 38, y + 34, 8);
    for (let j = 0; j < 14; j++) { const hw = 6 - Math.floor(j / 6); R(x + 38 - hw, y + 20 + j, 2 * hw + 1, 1, j < 3 ? MILK.glass : MILK.base); R(x + 38 - hw, y + 20 + j, 1, 1, MILK.hi); R(x + 38 + hw, y + 20 + j, 1, 1, MILK.lo); }
    R(x + 33, y + 23, 11, 1, MILK.hi); R(x + 37, y + 13, 2, 3, MILK.hi); P(x + 41, y + 16, MILK.hi); P(x + 34, y + 17, MILK.hi);
    spark(x + 6, y + 7, true); spark(x + 47, y + 8, true);
  },
  flour(x, y, w, h) {
    rays(x, y, w, h, SAGE, y + 22);
    shade(x + 22, y + 35, 13); flourSack(x + 21, y + 21);
    // a heap on the table and a puff of dust
    for (let j = 0; j < 7; j++) R(x + 41 - j * 1.4, y + 28 + j, 2 + j * 2.8, 1, j < 2 ? "#ffffff" : K.text);
    for (const [dx, dy, r] of [[37, 13, 3], [43, 10, 4], [47, 15, 2.5]]) { ellipse(x + dx, y + dy, r, r * 0.8, "#b9ad9c"); ellipse(x + dx - 1, y + dy - 1, r - 1, r * 0.8 - 1, "#d8cdbb"); }
    for (const [dx, dy] of [[33, 20], [39, 22], [46, 22], [35, 7]]) P(x + dx, y + dy, K.text);
    spark(x + 5, y + 7, true);
  },
  sugar(x, y, w, h) {
    rays(x, y, w, h, SAGE, y + 22);
    shade(x + 24, y + 36, 12); sugarBowl(x + 24, y + 22);
    R(x + 39, y + 28, 8, 8, "#c9c2c4"); R(x + 39, y + 28, 7, 7, "#f4eeee"); R(x + 39, y + 28, 7, 2, "#ffffff");
    for (const [dx, dy] of [[37, 10], [41, 14], [38, 19], [44, 20], [35, 15]]) { P(x + dx, y + dy, "#ffffff"); P(x + dx, y + dy + 1, "#d8d0d2"); }
    spark(x + 8, y + 8, true); spark(x + 47, y + 8, true); spark(x + 7, y + 26);
  },
  fruit(x, y, w, h) {
    rays(x, y, w, h, SAGE, y + 22);
    shade(x + 22, y + 34, 15); banana(x + 20, y + 27); strawberry(x + 22, y + 17, 9); shade(x + 41, y + 34, 6); strawberry(x + 41, y + 26, 6);
    for (const [dx, dy] of [[34, 8], [38, 12], [10, 9]]) drop(x + dx, y + dy, BERRY.base);
    spark(x + 6, y + 6); spark(x + 47, y + 8, true);
  },
});

// Icons (transparent): 30x30 ingredients, 26x26 SWEET tag, 32x32 category emblems.
const WORLD_ICON = {
  milk() { milkBottle(14, 15); }, flour() { flourSack(14, 14); }, sugar() { sugarBowl(14, 15); }, fruit() { fruitPair(14, 15); },
  // a wrapped candy
  SWEET() {
    for (const s of [-1, 1]) for (let j = 0; j < 4; j++) R(s < 0 ? 1 + j : 22 - j + 1, 13 - (4 - j) - 1, 1, 2 * (4 - j) + 3, j % 2 ? FROST.base : FROST.hi);
    ellipse(13, 13, 8, 8, FROST.lo); ellipse(12.5, 12.5, 7, 7, FROST.base);
    for (let k = -3; k <= 3; k++) for (let j = -6; j <= 6; j++) if ((k + 9) % 3 === 0 && (k * 2 + j * 0.5) ** 2 + j * j < 42) P(13 + k * 2 + Math.round(j * 0.5), 13 + j, K.text);
    R(8, 8, 3, 1, "#ffffff");
  },
};
const EMBLEM = {
  // fried egg over a sunrise
  breakfast() {
    for (let i = 0; i < 9; i++) { const a = Math.PI + i / 8 * Math.PI; for (let r = 11; r < 15; r++) P(16 + Math.cos(a) * r, 15 + Math.sin(a) * r, K.goldHi); }
    ellipse(16, 15, 9, 9, K.gold, true);
    ellipse(16, 22, 14, 7, K.l1); ellipse(16, 21, 13, 6, K.text); ellipse(9, 18, 4, 3, K.text);
    ellipse(17, 20, 5, 4, K.litLo); ellipse(16.5, 19, 4, 3, K.lit); R(14, 17, 2, 1, K.litHi);
  },
  // burger
  handheld() {
    ellipse(16, 14, 13, 9, CRUST.lo, true); ellipse(16, 13, 12, 8, CRUST.mid, true); R(8, 9, 6, 1, CRUST.hi);
    for (const [x, y] of [[12, 8], [17, 7], [21, 10], [15, 11], [9, 12]]) R(x, y, 2, 1, K.text);
    for (let i = 0; i < 14; i++) R(3 + i * 2, 15 + (i % 2), 2, 2, i % 2 ? LEAF2.base : LEAF2.hi);
    R(4, 18, 25, 2, CHEESE.base); for (const x of [8, 19]) { R(x, 20, 5, 1, CHEESE.base); R(x + 1, 21, 3, 1, CHEESE.base); }
    S(4, 20, 25, 5, MEAT.lo, 1); R(5, 20, 23, 2, MEAT.base); for (const x of [8, 19]) { R(x, 20, 5, 1, CHEESE.base); R(x + 1, 21, 3, 1, CHEESE.hi); }
    S(4, 25, 25, 5, CRUST.lo, 2); S(4, 25, 25, 4, CRUST.base, 2);
  },
  // steaming bowl
  comfort() {
    for (const sx of [10, 16, 22]) for (let j = 0; j < 10; j++) R(sx + Math.round(Math.sin(j * 0.8 + sx) * 1.4), 12 - j, 2, 1, j > 6 ? K.l1 : K.text);
    for (let j = 0; j < 13; j++) { const hw = Math.round(14 * Math.sqrt(1 - (j / 14) ** 2)); R(16 - hw, 16 + j, 2 * hw, 1, j < 2 ? REDT.hi : j > 9 ? REDT.lo : REDT.base); }
    R(11, 29, 10, 1, REDT.lo); ellipse(16, 16, 14, 3, REDT.lo); ellipse(16, 16, 12, 2, K.lit); R(9, 15, 4, 1, LEAF2.hi); R(18, 16, 4, 1, K.text); R(14, 15, 2, 1, TOM.base);
  },
  // flame over a grate
  grill() {
    flame(10, 24, 16, 5); flame(22, 24, 17, 5); flame(16, 25, 23, 7);
    R(2, 23, 28, 2, K.m2); R(2, 23, 28, 1, K.l1); for (let i = 0; i < 6; i++) R(4 + i * 5, 22, 2, 5, K.m1);
    S(4, 26, 24, 4, K.d3, 1); R(5, 26, 22, 1, K.m1);
  },
  // cupcake
  sweets() {
    ellipse(16, 5, 3, 3, BERRY.lo); ellipse(15.5, 4.5, 2, 2, BERRY.base); P(15, 4, BERRY.hi);
    for (const [y, r] of [[18, 12], [13, 9], [9, 5]]) { ellipse(16, y, r, 4, FROST.lo); ellipse(15.5, y - 1, r - 1, 3, FROST.base); R(16 - r * 0.6, y - 3, r * 0.6, 1, FROST.hi); }
    for (const [x, y, c] of [[9, 17, K.goldHi], [20, 18, K.tealHi], [17, 13, K.goldHi], [12, 12, K.sageHi], [23, 15, K.text]]) R(x, y, 2, 1, c);
    for (let j = 0; j < 9; j++) { const hw = 11 - Math.floor(j / 3); for (let i = -hw; i <= hw; i++) P(16 + i, 21 + j, (i + 20) % 4 < 2 ? CRUST.base : CRUST.lo); }
  },
};
