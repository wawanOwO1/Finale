// Flow pick backdrop as one RGBA layer: dim 0.8, flowLight (rays + halos) as alpha, then the confetti,
// twinkles and poppers opaque on top (duel_moments.html 4).
{
  const xs = [106, 252, 398], halos = xs.map((x, i) => [x + 68, 196, i === 1 ? 130 : 105, i === 2 ? 0.45 : 0.32]);
  const sky = [22, 19, 18], gold = [0xf0, 0xc5, 0x6a], warm = [0xd9, 0xa2, 0x3e], cx = 320, cy = 190;
  for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
    const dx = (x - cx) / 1.5, dy = y - cy, r = Math.hypot(dx, dy);
    const a = Math.atan2(dy, dx) + 0.05, seg = (a + Math.PI) / (Math.PI / 12), edge = Math.abs((seg % 1) - 0.5);
    const ray = Math.floor(seg) % 2 === 0 ? Math.max(0, 1 - r / 300) * (edge < 0.32 ? 0.38 : 0.2) : 0;
    let glow = Math.max(0, 1 - r / 150) ** 2 * 0.55;
    for (const [hx, hy, hr, s] of halos) { const t = Math.max(0, 1 - Math.hypot((x - hx) / 1.25, y - hy) / hr); glow += t * t * s; }
    glow = Math.min(0.8, glow);
    const A = 1 - 0.2 * (1 - ray) * (1 - glow);
    const c = [0, 1, 2].map((k) => Math.round((sky[k] * 0.8 * (1 - ray) * (1 - glow) + warm[k] * ray * (1 - glow) + gold[k] * glow) / A));
    R(x, y, 1, 1, `rgba(${c[0]},${c[1]},${c[2]},${A.toFixed(3)})`);
  }
  seed = 21;
  const inText = (x, y) => (x > 236 && x < 404 && ((y > 20 && y < 36) || (y > 74 && y < 92))) || (x > 140 && x < 500 && y > 34 && y < 76);
  const inCard = (x, y) => inText(x, y) || xs.some((cx, i) => x > cx - 6 && x < cx + 142 && y > (i === 1 ? 88 : 96) && y < 292);
  partyBurst(inCard);
  for (const [x, y, s] of [[104, 102, 3], [244, 288, 2], [250, 94, 4], [390, 92, 3], [398, 290, 2], [536, 104, 4], [136, 36, 3], [506, 34, 3], [470, 76, 2], [168, 78, 2], [320, 300, 2], [60, 160, 2], [586, 200, 3]]) twinkle(x, y, s);
  popper(14, 358, 1); popper(626, 358, -1);
}
