// The approved kitchen duel backdrop (top-down), shared by kitchen_duel.html and duel_hud.html.
// Duel backdrop, seen from above: the rival's stone counter at the top, the pass (a shelf with the
// ticket rail and heat lamps) across the middle, the player's butcher-block table at the bottom.
// The HUD sits on top (HUD layout button); props live in the gaps between the HUD pieces.
// Everything stays in the dark half of the value range so cards and panels read first.

const ROCK = { base: "#2a2321", hi: "#332b29", lo: "#211b1a" };   // rival counter slabs
const SHELF = { base: K.d2, hi: K.m1, lo: K.d3 };                 // the pass
const PLANK = { base: K.d3, hi: "#4a3d36", lo: K.d4 };            // player table
const PLATE = { base: K.m1, hi: K.m2, lo: K.d2 };
const IRON = { base: K.slateLo, hi: K.slate, lo: "#2e2827" };
const COPPER = { base: "#7a4a35", hi: "#946049", lo: "#5c3628" };
const BOARD = { base: K.m1, hi: K.m2, lo: K.d2 };

// A round thing seen from above: drop shadow, dark rim lower right, light rim upper left.
function disc(cx, cy, r, t, shadow = true) {
  if (shadow) ellipse(cx + 1, cy + 2, r, r, K.shadow);
  ellipse(cx, cy, r, r, t.lo);
  ellipse(cx - 0.5, cy - 0.5, r - 0.8, r - 0.8, t.base);
  for (let y = Math.floor(cy - r); y <= cy + r; y++) for (let x = Math.floor(cx - r); x <= cx + r; x++) {
    const a = (x + 0.5 - cx) ** 2 + (y + 0.5 - cy) ** 2, b = (x + 0.5 - cx - 1.2) ** 2 + (y + 0.5 - cy - 1.2) ** 2;
    if (a <= (r - 0.8) ** 2 && b > (r - 0.8) ** 2) P(x, y, t.hi);
  }
}

function rivalCounter() {
  R(0, 0, W, 68, ROCK.base);
  // Big slabs: a dark seam right/bottom, a light edge top/left.
  for (let y = 0; y < 68; y += 22) {
    R(0, y + 21, W, 1, ROCK.lo);
    R(0, y, W, 1, ROCK.hi);
    const off = (y / 22) % 2 ? 18 : 0;
    for (let x = off; x < W; x += 36) { R(x + 35, y, 1, 21, ROCK.lo); R(x, y + 1, 1, 20, ROCK.hi); }
  }
  chips(0, 2, W, 62, ROCK.lo, ROCK.hi, 40);
  // Rival's stove, right of the board: two burners with a faint ember.
  block(262, 12, 30, 50, { base: "#262021", hi: "#2f2829", lo: "#1d1818" }, 2);
  for (const by of [24, 48]) {
    ellipse(277, by, 8, 8, "#1a1516");
    ellipse(277, by, 6, 6, IRON.lo);
    ellipse(277, by, 4, 4, "#1a1516");
    for (const [dx, dy] of [[-1, -1], [1, 0], [0, 1]]) P(277 + dx, by + dy, K.redLo);
  }
  // A copper pot on the back burner, a ladle beside it.
  disc(277, 48, 7, COPPER);
  ellipse(277, 48, 5, 5, "#3a221c");
  ellipse(276.5, 47.5, 4, 4, K.redLo);
  R(269, 47, 2, 2, COPPER.lo); R(284, 47, 2, 2, COPPER.lo);
  // Hanging rail of utensils along the very top (above the HUD chips line).
  R(64, 2, 190, 1, IRON.base);
  for (let x = 72; x < 250; x += 14) { R(x, 3, 1, 3, IRON.hi); disc(x, 7, 2, IRON, false); }
}

function thePass() {
  // The shelf between the two kitchens.
  R(0, 66, W, 1, K.shadow);
  block(0, 67, W, 18, SHELF, 0, false);
  R(0, 84, W, 2, K.shadow);
  // Ticket rail along the back edge, with order tickets clipped on the right.
  R(0, 70, W, 1, K.goldLo);
  for (const x of [264, 280, 296]) {
    S(x + 1, 72, 11, 9, K.shadow, 0);
    S(x, 71, 11, 9, K.m2, 1);
    R(x, 71, 11, 1, K.l1);
    for (let k = 74; k < 79; k += 2) R(x + 2, k, 7, 1, K.m1);
    R(x + 5, 70, 1, 2, K.gold);
  }
  // Heat lamps: warm pools on the shelf.
  for (const lx of [40, 160, 280]) for (let i = -14; i <= 14; i += 2) if (Math.abs(i) < 14) P(lx + i, 82, "#6a4a34");
}

function playerTable() {
  R(0, 86, W, H - 86, PLANK.base);
  // Long boards running across, staggered butt joints, a light top edge on each board.
  for (let y = 86, row = 0; y < H; y += 12, row++) {
    R(0, y, W, 1, PLANK.hi);
    R(0, y + 11, W, 1, PLANK.lo);
    for (let x = (row % 2 ? 40 : 100); x < W; x += 130) { R(x, y + 1, 1, 10, PLANK.lo); P(x + 1, y + 1, PLANK.hi); }
  }
  // Wood grain: short darker streaks.
  for (let i = 0; i < 70; i++) {
    const x = Math.floor(rnd() * W), y = 88 + Math.floor(rnd() * 90);
    if ((y - 86) % 12 > 1 && (y - 86) % 12 < 10) R(x, y, 3 + Math.floor(rnd() * 5), 1, "#382e29");
  }
  // Right of the piles: a cutting board with a knife.
  block(262, 128, 12, 30, BOARD, 2);
  R(266, 130, 4, 2, K.d3);
  R(279, 172, 26, 2, K.l1); R(279, 172, 26, 1, K.l2);
  R(305, 171, 8, 4, K.d2); R(305, 171, 8, 1, K.m1);
  // A stack of plates in the right column, under the almanac button.
  for (let i = 0; i < 3; i++) disc(305, 54 - i, 9, PLATE, i === 0);
  ellipse(304.5, 51.5, 5, 5, K.m1);
  // A bowl of tomatoes bottom left, under the player panel.
  disc(6, 176, 6, BOARD);
  for (const [x, y] of [[4, 174], [8, 175], [6, 178]]) disc(x, y, 2, { base: K.red, hi: K.redHi, lo: K.redLo }, false);
  // A folded towel on the left edge.
  R(0, 92, 9, 20, "#3f4535");
  for (let y = 94; y < 112; y += 4) R(0, y, 9, 1, "#4b5340");
  R(9, 92, 1, 20, K.shadow);
}

function drawKitchen() {
  seed = 11;
  rivalCounter();
  thePass();
  playerTable();
}
