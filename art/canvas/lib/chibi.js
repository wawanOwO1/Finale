// Chibi chefs: one modular, lineless rig for every chef (big rounded head, small body). Looks are
// the same plain data as the game's ChefLook (godot/scripts/core/chef_look.gd): named chefs are fixed
// specs, grunts roll parts from a seed + cuisine theme and gain gear per level. Spec colors are muted
// into the canvas palette by tones(). Needs lib/pixel.js. All sizes are in chibi pixels; drawChibi()
// draws at k grid pixels per chibi pixel.

// ---- color: mute a spec color into a base/hi/lo/dk ramp -------------------------------------------
function _rgb(h) { h = h.replace("#", ""); return [0, 2, 4].map((i) => parseInt(h.slice(i, i + 2), 16) / 255); }
function _hex(r, g, b) { return "#" + [r, g, b].map((v) => Math.max(0, Math.min(255, Math.round(v * 255))).toString(16).padStart(2, "0")).join(""); }
function _toHsl([r, g, b]) {
  const mx = Math.max(r, g, b), mn = Math.min(r, g, b), l = (mx + mn) / 2;
  if (mx === mn) return [0, 0, l];
  const d = mx - mn, s = l > 0.5 ? d / (2 - mx - mn) : d / (mx + mn);
  const h = mx === r ? (g - b) / d + (g < b ? 6 : 0) : mx === g ? (b - r) / d + 2 : (r - g) / d + 4;
  return [h / 6, s, l];
}
function _fromHsl(h, s, l) {
  if (s === 0) return _hex(l, l, l);
  const q = l < 0.5 ? l * (1 + s) : l + s - l * s, p = 2 * l - q;
  const f = (t) => { t = (t + 1) % 1; return t < 1 / 6 ? p + (q - p) * 6 * t : t < 1 / 2 ? q : t < 2 / 3 ? p + (q - p) * (2 / 3 - t) * 6 : p; };
  return _hex(f(h + 1 / 3), f(h), f(h - 1 / 3));
}
const _tones = new Map();
function tones(c) {
  if (_tones.has(c)) return _tones.get(c);
  let [h, s, l] = _toHsl(_rgb(c));
  s *= 0.62; l = Math.min(0.86, l * 0.9);
  const t = { base: _fromHsl(h, s, l), hi: _fromHsl(h, s * 0.9, Math.min(0.93, l + 0.09)), lo: _fromHsl(h, Math.min(1, s * 1.1), l * 0.72), dk: _fromHsl(h, s, l * 0.5) };
  _tones.set(c, t);
  return t;
}
const INKC = "#241b17", MOUTH = "#5a2a26", BLUSH = "#c98a76";
const METAL = { base: "#8a8e95", hi: "#b8bcc2", lo: "#5c5f66" };
const IRONC = { base: "#3e3634", hi: "#57504c", lo: "#2a2422" };
const WOODC = { base: "#8a6040", hi: "#a87a52", lo: "#5e3f2a" };

// Head w/h, torso w/h, arm width, leg length. Bruno ("huge") is a head taller than the rest.
const BODY = {
  normal: { hw: 22, hh: 19, tw: 14, th: 10, arm: 3, leg: 4 },
  thin: { hw: 21, hh: 19, tw: 11, th: 11, arm: 2, leg: 5 },
  round: { hw: 22, hh: 19, tw: 18, th: 11, arm: 3, leg: 4 },
  buff: { hw: 22, hh: 19, tw: 18, th: 11, arm: 4, leg: 4 },
  short: { hw: 21, hh: 18, tw: 13, th: 8, arm: 3, leg: 3 },
  tall: { hw: 21, hh: 20, tw: 13, th: 13, arm: 3, leg: 6 },
  huge: { hw: 25, hh: 21, tw: 24, th: 19, arm: 6, leg: 8 },
};

function rdisc2(cx, cy, r, t) { ellipse(cx, cy, r, r, t.lo); ellipse(cx - 0.5, cy - 0.5, r - 0.8, r - 0.8, t.base); P(cx - Math.round(r / 2), cy - Math.round(r / 2), t.hi); }

// Draw a chibi standing on fy, centred on cx, k grid pixels per chibi pixel (cx, fy in grid pixels).
function drawChibi(cx, fy, L, k = 1) {
  const z0 = Z, c0 = CLIP;
  Z = z0 * k;
  if (c0) CLIP = c0.map((v) => v / k);
  chibi(Math.round(cx / k), Math.round(fy / k), L);
  Z = z0; CLIP = c0;
}
// Height of a chibi in chibi pixels (feet to hat top), for layout.
function chibiHeight(L) {
  const b = BODY[L.body] || BODY.normal;
  const hat = (L.hat || {}).type || "none";
  return b.leg + b.th + b.hh + ({ toque: 8 + Math.round(((L.hat || {}).h || 0) * 12), sombrero: 9, cowboy: 8, paper: 5, beanie: 3, cap: 2 }[hat] || 2);
}

function chibi(cx, fy, L) {
  const b = BODY[L.body] || BODY.normal;
  const skin = tones(L.skin), hair = tones(L.hair.color), top = tones(L.top.color);
  const pants = tones(L.pants || "#3b2414"), shoes = tones(L.shoes || "#1e1410");
  const jaw = L.jaw || "round", hh = b.hh + (jaw === "long" ? 2 : 0), cut = jaw === "square" ? 3 : 6;
  const tx = cx - Math.floor(b.tw / 2), ty = fy - b.leg - b.th;
  const hx = cx - Math.floor(b.hw / 2), hy = ty - hh + 2;
  const ex = L.extras || [], tool = L.tool || "none", raise = !!L.raise;
  const hs = L.hair.style;
  const H = Object.assign({ type: "none", color: "#fbf3e2", band: "#fbf3e2", h: 0.25 }, L.hat || {});
  const hc = tones(H.color), hb = tones(H.band);
  const F = Object.assign({ eyes: "dot", mouth: "smile", brow: 4, angry: 0, raise: 0, blush: true, nose: "dot", mustache: "none", beard: "none", glasses: "none" }, L.face || {});

  // aura + ground shadow
  if (L.aura) { const a = tones(L.aura); const r = b.hw / 2 + 8, ry = (fy - hy) / 2 + 8; ellipse(cx, fy - ry + 4, r, ry, a.dk); ellipse(cx, fy - ry + 4, r - 3, ry - 3, _fromHsl(..._toHsl(_rgb(a.dk)).map((v, i) => (i === 2 ? v * 1.3 : v)))); }
  if (ex.includes("flames")) rageFlames(cx, fy, b, hy);
  ellipse(cx, fy, b.tw / 2 + 5, 2, K.shadow);

  // ---- behind the head: long hair, afro, ponytail, bun, sombrero brim back
  if (hs === "long") { S(hx - 2, hy + 3, b.hw + 4, hh + 5, hair.lo, 4); S(hx - 2, hy + 3, b.hw + 3, hh + 3, hair.base, 4); }
  if (hs === "bob") S(hx - 2, hy + 2, b.hw + 4, hh - 3, hair.lo, 5);
  if (hs === "afro") { ellipse(cx, hy + 6, b.hw / 2 + 5, 11, hair.lo); ellipse(cx - 1, hy + 5, b.hw / 2 + 4, 10, hair.base); for (let i = 0; i < 6; i++) P(hx + 2 + i * 4, hy - 3 + (i % 2), hair.hi); }
  if (hs === "ponytail") { const px = L.flip ? hx - 3 : hx + b.hw - 1; S(px, hy + 4, 4, 13, hair.lo, 2); R(px + 1, hy + 4, 2, 11, hair.base); }
  if (hs === "bun") rdisc2(cx, hy - 2, 5, hair);

  // ---- legs + shoes
  for (const side of [-1, 1]) {
    const lx = side < 0 ? cx - Math.ceil(b.tw / 4) - 1 : cx + Math.floor(b.tw / 4) - 1;
    const lw = b.body === "huge" ? 5 : 3;
    R(lx - (lw > 3 ? 1 : 0), fy - b.leg - 1, lw, b.leg, pants.base); R(lx - (lw > 3 ? 1 : 0) + lw - 1, fy - b.leg - 1, 1, b.leg, pants.lo);
    const sx = lx - (side < 0 ? 1 : 0) - (lw > 3 ? 1 : 0);
    R(sx, fy - 2, lw + 1, 2, shoes.base); R(sx, fy - 2, lw + 1, 1, shoes.hi);
  }

  // ---- torso + top
  S(tx, ty, b.tw, b.th, top.lo, 2);
  S(tx, ty, b.tw - 2, b.th - 1, top.base, 2);
  R(tx + 2, ty, b.tw - 5, 1, top.hi);
  const tt = L.top.type;
  if (tt === "tank") { R(tx + 3, ty, b.tw - 6, 2, skin.base); R(tx + 1, ty, 2, 3, skin.base); R(tx + b.tw - 3, ty, 2, 3, skin.lo); }
  if (tt === "stripe") for (let y = ty + 2; y < ty + b.th; y += 2) R(tx + 1, y, b.tw - 2, 1, top.lo);
  if (tt === "coat") for (let y = ty + 2; y < ty + b.th - 1; y += 3) { P(cx - 2, y, top.lo); P(cx + 1, y, top.lo); }
  if (tt === "wrap") for (let i = 0; i < b.th - 1; i++) P(tx + 3 + i, ty + i, top.lo);
  if (tt === "vest") { const sh = tones("#fbf3e2"); R(cx - 2, ty, 4, b.th - 1, sh.base); R(cx - 2, ty, 4, 1, sh.hi); P(cx + 2, ty + 3, K.gold); P(cx + 2, ty + 6, K.gold); }
  if (tt === "flannel") for (let y = ty + 1; y < ty + b.th - 1; y += 3) { R(tx + 1, y, b.tw - 3, 1, top.lo); for (let x = tx + 2; x < tx + b.tw - 2; x += 3) R(x, ty + 1, 1, b.th - 2, top.lo); }
  if (tt === "tee") { R(cx - 2, ty, 4, 1, skin.lo); }
  if (L.top.trim) { const tr = tones(L.top.trim); R(tx + 1, ty + b.th - 2, b.tw - 2, 1, tr.base); R(cx, ty + 1, 1, b.th - 2, tr.base); }

  // ---- apron
  const ap = tones((L.apron || {}).color || "#9c6a42"), at = (L.apron || {}).type || "none";
  if (at === "full" || at === "leather" || at === "denim") {
    S(tx + 2, ty + 2, b.tw - 4, b.th - 1, ap.lo, 1); S(tx + 2, ty + 2, b.tw - 5, b.th - 2, ap.base, 1); R(tx + 3, ty + 2, b.tw - 7, 1, ap.hi);
    R(tx + 2, ty, 1, 2, ap.lo); R(tx + b.tw - 3, ty, 1, 2, ap.lo);
    if (at === "full") R(cx - 2, ty + 5, 4, 2, ap.lo);
    if (at === "denim") { R(cx - 3, ty + 4, 6, 3, ap.lo); P(tx + 2, ty + 2, K.gold); P(tx + b.tw - 3, ty + 2, K.gold); }
    if (at === "leather") for (let x = tx + 3; x < tx + b.tw - 3; x += 4) P(x, ty + b.th - 2, ap.dk);
  } else if (at === "waist") {
    R(tx + 1, ty + b.th - 4, b.tw - 2, 1, ap.lo);
    S(tx + 2, ty + b.th - 3, b.tw - 4, 4, ap.base, 1); R(tx + 2, ty + b.th - 3, b.tw - 4, 1, ap.hi);
  } else if (at === "serape") {
    const s2 = tones("#f2b632");
    for (let i = 0; i < b.th; i++) R(tx + 1 + i, ty + i, 4, 1, i % 3 === 0 ? s2.base : ap.base);
  }
  if (ex.includes("belt")) { const bl = tones("#3b2414"); R(tx, ty + b.th - 4, b.tw, 2, bl.base); R(cx - 1, ty + b.th - 4, 2, 2, K.gold); for (let i = 0; i < 3; i++) R(tx + 2 + i * 2, ty + b.th - 6, 1, 2, METAL.hi); }
  if (ex.includes("pens")) { R(cx - 3, ty + 4, 1, 3, K.redHi); R(cx - 2, ty + 3, 1, 4, K.tealHi); }
  if (ex.includes("medal")) { R(cx + 2, ty + 1, 1, 3, K.redHi); rdisc2(cx + 3, ty + 5, 2, GOLD); }
  if (ex.includes("towel")) { R(tx + 1, ty - 1, 3, b.th - 1, K.l3); R(tx + 3, ty - 1, 1, b.th - 1, K.l1); }

  // ---- neckwear
  const nk = L.neck || { type: "none" };
  if (nk.type === "kerchief") { const n = tones(nk.color); R(cx - 4, ty, 8, 2, n.base); R(cx - 2, ty + 2, 4, 1, n.base); P(cx - 1, ty + 3, n.lo); P(cx, ty + 3, n.lo); R(cx - 4, ty, 8, 1, n.hi); }
  if (nk.type === "scarf") { const n = tones(nk.color), n2 = tones(nk.color2 || nk.color); R(tx + 1, ty, b.tw - 2, 2, n.base); R(tx + 1, ty, b.tw - 2, 1, n.hi); R(cx + 2, ty + 2, 3, 5, n2.base); R(cx + 2, ty + 6, 3, 1, n.base); }
  if (nk.type === "bowtie") { const n = tones(nk.color); R(cx - 3, ty, 2, 3, n.base); R(cx + 1, ty, 2, 3, n.base); R(cx - 1, ty + 1, 2, 1, n.lo); P(cx - 3, ty, n.hi); }
  if (nk.type === "chain") for (let i = -3; i <= 3; i++) P(cx + i, ty + 2 + (Math.abs(i) < 2 ? 1 : 0), i % 2 ? K.goldHi : K.gold);

  // ---- arms + hands (tool hand: right unless flipped)
  const sleeve = tt === "tank" || tt === "wrap" ? skin : top;
  const ay = ty + 1, aw = b.arm, ah = b.th - 3;
  const toolRight = !L.flip;
  let hand = null;
  for (const side of [-1, 1]) {
    const ax = side < 0 ? tx - aw + 1 : tx + b.tw - 1;
    const holds = (side > 0) === toolRight && tool !== "none";
    if (holds && raise) {
      R(ax, ay - 6, aw, ah, sleeve.base); R(ax + (side > 0 ? aw - 1 : 0), ay - 6, 1, ah, sleeve.lo);
      R(ax, ay - 8, aw, 2, skin.base);
      hand = [ax + Math.floor(aw / 2), ay - 8];
    } else {
      R(ax, ay, aw, ah, sleeve.base); R(side < 0 ? ax : ax + aw - 1, ay, 1, ah, sleeve.lo);
      if (ex.includes("guards")) { R(ax, ay + ah - 4, aw, 3, METAL.base); R(ax, ay + ah - 4, aw, 1, METAL.hi); }
      const mitt = ex.includes("mitt") && side < 0;
      R(ax, ay + ah, aw, 2, mitt ? K.red : skin.base); R(ax, ay + ah + 1, aw, 1, mitt ? K.redLo : skin.lo);
      if (holds) hand = [ax + Math.floor(aw / 2), ay + ah + 1];
    }
  }
  if (ex.includes("pads")) { const pc = tones(L.pad_color || "#c98a3d"); for (const px of [tx - b.arm, tx + b.tw - 4]) { S(px, ty - 1, b.arm + 4, 4, pc.lo, 1); R(px + 1, ty - 1, b.arm + 2, 1, pc.hi); } }

  // ---- head
  R(hx - 1, hy + 8, 2, 5, skin.lo); R(hx + b.hw - 1, hy + 8, 2, 5, skin.lo);
  if (ex.includes("hoops")) for (const ox of [hx - 2, hx + b.hw + 1]) { P(ox, hy + 13, K.gold); P(ox, hy + 15, K.gold); P(ox + (ox < cx ? -1 : 1), hy + 14, K.goldHi); }
  S(hx, hy, b.hw, hh, skin.lo, cut);
  S(hx, hy, b.hw - 1, hh - 2, skin.base, cut);
  S(hx + 3, hy + 3, 5, 3, skin.hi, 1);

  // ---- face
  const ey = hy + Math.round(hh * 0.5), exL = hx + Math.round(b.hw * 0.27), exR = hx + b.hw - Math.round(b.hw * 0.27) - 2;
  const facial = tones(F.facial || L.hair.color);
  const below = hh - (ey - hy);
  if (F.beard === "full") { S(hx + 1, ey + 3, b.hw - 2, below - 1, facial.lo, 4); S(hx + 1, ey + 3, b.hw - 3, below - 3, facial.base, 4); R(cx - 3, ey + 5, 6, 2, skin.lo); }
  if (F.beard === "chinstrap") { R(hx + 1, ey + 2, 2, below - 4, facial.base); R(hx + b.hw - 4, ey + 2, 2, below - 4, facial.base); S(hx + 2, hy + hh - 4, b.hw - 5, 2, facial.base, 1); }
  if (F.beard === "goatee") { R(cx - 2, ey + 7, 4, 3, facial.base); P(cx - 2, ey + 9, facial.lo); }
  if (F.beard === "stubble") for (let y = ey + 5; y < hy + hh - 3; y += 2) for (let x = hx + 3 + (y % 2); x < hx + b.hw - 4; x += 2) P(x, y, skin.lo);
  if (F.freckles) for (const [dx, dy] of [[-2, 3], [0, 4], [1, 3]]) { P(exL + dx, ey + dy, skin.lo); P(exR + 1 - dx, ey + dy, skin.lo); }
  for (const [i, x0] of [[0, exL], [1, exR]]) {
    if (F.glasses === "patch" && i === 0) { R(x0 - 1, ey - 1, 4, 4, INKC); R(hx, ey - 2, b.hw - 1, 1, INKC); continue; }
    if (F.eyes === "sleepy") { R(x0, ey + 1, 3, 1, INKC); R(x0, ey + 2, 3, 1, skin.lo); if (F.lashes) P(i ? x0 + 3 : x0 - 1, ey, INKC); }
    else if (F.eyes === "wink" && i === 1) { P(x0, ey + 1, INKC); P(x0 + 1, ey, INKC); P(x0 + 2, ey + 1, INKC); }
    else if (F.eyes === "glow") { R(x0, ey, 2, 3, K.redHi); P(x0, ey, K.litHi); }
    else if (F.eyes === "wide") { R(x0 - 1, ey - 1, 4, 4, K.text); R(x0, ey, 2, 2, INKC); }
    else { R(x0, ey, 2, 3, INKC); P(x0, ey, K.text); if (F.lashes) P(i ? x0 + 2 : x0 - 1, ey - 1, INKC); }
  }
  if (F.glasses === "round") for (const x0 of [exL, exR]) { R(x0 - 2, ey - 2, 6, 1, INKC); R(x0 - 2, ey + 3, 6, 1, INKC); R(x0 - 2, ey - 1, 1, 4, INKC); R(x0 + 3, ey - 1, 1, 4, INKC); }
  if (F.glasses === "shades") { R(exL - 2, ey - 1, 6, 4, INKC); R(exR - 1, ey - 1, 6, 4, INKC); R(exL + 4, ey - 1, exR - exL - 5, 1, INKC); P(exL - 1, ey, "#5c5f66"); P(exR, ey, "#5c5f66"); }
  const bw = F.brow > 6 ? 2 : 1;
  if (F.glasses !== "shades") for (const [i, x0] of [[0, exL], [1, exR]]) {
    if (F.glasses === "patch" && i === 0) continue;
    const inner = i === 0 ? x0 + 2 : x0 - 1, outer = i === 0 ? x0 - 1 : x0 + 2;
    const by = ey - 3 - Math.round((F.raise || 0) * (i === 1 ? 1 : 0));
    R(Math.min(inner, outer), by, 4, bw, hair.base);
    if (F.angry > 0.3) { P(inner, by + bw, hair.base); P(outer, by - 1, hair.base); }
  }
  if (F.blush !== false) { R(exL - 2, ey + 4, 3, 1, BLUSH); R(exR + 1, ey + 4, 3, 1, BLUSH); }
  if (F.nose === "big") R(cx - 1, ey + 3, 3, 2, skin.lo); else P(cx, ey + 3, skin.lo);
  if (F.mole) P(exR + 3, ey + 6, INKC);
  if (F.scar) for (let q = 0; q < 4; q++) P(exL + 1 + (q > 1 ? 1 : 0), ey - 3 + q, "#d8a99a");
  const my = ey + 5 + (F.beard === "full" ? 1 : 0);
  if (F.mouth === "grin") { R(cx - 3, my, 6, 2, MOUTH); R(cx - 2, my, 4, 1, K.text); }
  else if (F.mouth === "smirk") { R(cx - 1, my, 3, 1, INKC); P(cx + 2, my - 1, INKC); }
  else if (F.mouth === "frown") { R(cx - 2, my, 4, 1, INKC); P(cx - 3, my + 1, INKC); P(cx + 2, my + 1, INKC); }
  else if (F.mouth === "snarl") { R(cx - 3, my, 6, 2, MOUTH); P(cx - 2, my, K.text); P(cx + 1, my, K.text); }
  else if (F.mouth === "o") R(cx - 1, my, 2, 2, MOUTH);
  else if (F.mouth === "flat") R(cx - 2, my, 4, 1, INKC);
  else { R(cx - 2, my + 1, 4, 1, INKC); P(cx - 3, my, INKC); P(cx + 2, my, INKC); }
  if (F.mustache === "handlebar") { R(cx - 4, my - 1, 8, 1, facial.base); P(cx - 5, my - 2, facial.base); P(cx + 4, my - 2, facial.base); P(cx - 6, my - 3, facial.base); P(cx + 5, my - 3, facial.base); }
  if (F.mustache === "pencil") R(cx - 2, my - 1, 4, 1, facial.base);
  if (F.mustache === "chevron") R(cx - 3, my - 2, 6, 2, facial.base);
  if (F.mustache === "walrus") { R(cx - 4, my - 2, 8, 2, facial.base); R(cx - 4, my, 2, 1, facial.base); R(cx + 2, my, 2, 1, facial.base); }

  // ---- hair on top
  const hairCap = (h, t = hair) => { S(hx - 1, hy - 1, b.hw + 2, h, t.lo, cut); S(hx - 1, hy - 1, b.hw + 1, h - 1, t.base, cut); R(hx + 3, hy - 1, b.hw - 8, 1, t.hi); };
  if (hs === "spiky") { hairCap(6); for (let i = 0; i < 5; i++) { const sx = hx + 1 + i * 4; R(sx, hy - 3, 3, 2, hair.base); P(sx + 1, hy - 4, hair.base); P(sx, hy - 3, hair.hi); } }
  else if (hs === "topknot") { hairCap(5); rdisc2(cx, hy - 4, 4, hair); }
  else if (hs === "slick") { hairCap(6); R(hx + 4, hy + 1, 8, 1, hair.hi); }
  else if (hs === "long" || hs === "bob") { hairCap(7); R(hx - 1, hy + 5, 3, 8, hair.base); R(hx + b.hw - 2, hy + 5, 3, 8, hair.lo); }
  else if (hs === "bangs") { hairCap(8); for (let x = hx + 2; x < hx + b.hw - 2; x += 3) P(x, hy + 7, hair.lo); }
  else if (hs === "buzz") { S(hx, hy, b.hw - 1, 4, hair.lo, cut); for (let x = hx + 2; x < hx + b.hw - 3; x += 2) P(x, hy + 1, hair.base); }
  else if (hs === "curly" || hs === "afro") { hairCap(6); for (let i = 0; i < 6; i++) rdisc2(hx + 2 + i * 4, hy, 2, hair); }
  else if (hs === "mohawk") { R(hx + 2, hy + 2, b.hw - 5, 2, skin.lo); S(cx - 2, hy - 5, 5, 8, hair.lo, 1); R(cx - 2, hy - 5, 4, 7, hair.base); P(cx - 1, hy - 5, hair.hi); }
  else if (hs === "bald") R(hx + 5, hy + 1, 5, 1, skin.hi);
  else if (hs === "ponytail" || hs === "bun" || hs === "short") hairCap(5);

  // ---- hat
  if (H.type === "toque") {
    const ph = 7 + Math.round(H.h * 12);
    for (const [dx, r] of [[-6, 6], [6, 6], [0, 7]]) ellipse(cx + dx, hy - ph + 6, r, ph / 2 + 1, hc.lo);
    for (const [dx, r] of [[-6, 6], [6, 6], [0, 7]]) ellipse(cx + dx - 1, hy - ph + 5, r - 1, ph / 2, hc.base);
    ellipse(cx - 5, hy - ph + 2, 3, 2, hc.hi);
    S(hx, hy - 1, b.hw, 5, hb.lo, 1); S(hx, hy - 1, b.hw - 1, 4, hb.base, 1); R(hx + 1, hy - 1, b.hw - 3, 1, hb.hi);
    if (H.knot) { R(hx + b.hw - 1, hy, 3, 2, hb.base); P(hx + b.hw + 1, hy + 2, hb.lo); }
  } else if (H.type === "headband") {
    R(hx - 1, hy + 3, b.hw + 2, 3, hc.base); R(hx - 1, hy + 3, b.hw + 2, 1, hc.hi);
    for (let q = 0; q < 6; q++) R(hx - 2 - q, hy + 4 + Math.round(q * 0.6), 2, 2, hc.lo);
  } else if (H.type === "bandana") {
    S(hx - 1, hy - 2, b.hw + 2, 8, hc.lo, 4); S(hx - 1, hy - 2, b.hw + 1, 7, hc.base, 4); R(hx + 4, hy - 2, b.hw - 9, 1, hc.hi);
    for (let i = 0; i < 4; i++) P(hx + 3 + i * 5, hy + 1 + (i % 2), hb.base);
    R(hx + b.hw, hy + 3, 3, 2, hc.base); R(hx + b.hw + 1, hy + 5, 2, 3, hc.lo);
  } else if (H.type === "paper") {
    for (let j = 0; j < 7; j++) R(hx + 1 + Math.floor(j / 2), hy - 6 + j, b.hw - 2 - 2 * Math.floor(j / 2) - (j < 2 ? 2 : 0), 1, j === 0 ? hc.hi : hc.base);
    R(hx, hy, b.hw, 2, hb.base); R(hx, hy + 1, b.hw, 1, hb.lo);
  } else if (H.type === "hairnet") {
    S(hx - 1, hy - 2, b.hw + 2, 7, hc.lo, cut);
    for (let y = hy - 1; y < hy + 4; y += 2) for (let x = hx + (y % 2); x < hx + b.hw; x += 2) P(x, y, hc.base);
  } else if (H.type === "cap") {
    S(hx - 1, hy - 3, b.hw + 1, 7, hc.lo, 4); S(hx - 1, hy - 3, b.hw, 6, hc.base, 4); R(hx + 3, hy - 3, b.hw - 8, 1, hc.hi);
    const bx = L.flip ? hx - 6 : hx + b.hw - 4; R(bx, hy + 2, 10, 2, hb.base); R(bx, hy + 3, 10, 1, hb.lo);
    P(cx, hy - 3, hb.base);
  } else if (H.type === "beret") {
    ellipse(cx - 2, hy, b.hw / 2 + 3, 4, hc.lo); ellipse(cx - 3, hy - 1, b.hw / 2 + 2, 3, hc.base); R(cx - 1, hy - 5, 2, 2, hc.lo); R(cx - 6, hy - 3, 6, 1, hc.hi);
  } else if (H.type === "sombrero") {
    ellipse(cx, hy + 1, b.hw / 2 + 9, 3, hc.lo); ellipse(cx, hy, b.hw / 2 + 8, 2, hc.base);
    S(cx - 6, hy - 9, 12, 10, hc.lo, 4); S(cx - 6, hy - 9, 11, 9, hc.base, 4); R(cx - 6, hy - 2, 12, 2, hb.base); R(cx - 3, hy - 9, 5, 1, hc.hi);
  } else if (H.type === "cowboy") {
    const bw = b.hw / 2 + 8;
    R(cx - bw, hy, bw * 2, 2, hc.lo); R(cx - bw, hy, bw * 2, 1, hc.base);
    R(cx - bw - 1, hy - 2, 3, 2, hc.base); R(cx + bw - 2, hy - 2, 3, 2, hc.base);
    S(cx - 6, hy - 6, 12, 7, hc.lo, 2); S(cx - 6, hy - 6, 11, 6, hc.base, 2); R(cx - 1, hy - 6, 2, 2, hc.lo); R(cx - 6, hy - 2, 12, 1, hb.base);
  } else if (H.type === "beanie") {
    S(hx - 1, hy - 5, b.hw + 2, 9, hc.lo, 6); S(hx - 1, hy - 5, b.hw + 1, 8, hc.base, 6);
    for (let x = hx + 1; x < hx + b.hw; x += 2) R(x, hy - 3, 1, 5, hc.lo);
    R(hx - 1, hy + 1, b.hw + 2, 3, hb.base); R(hx - 1, hy + 1, b.hw + 2, 1, hb.hi);
  }
  if (ex.includes("crown")) { for (let i = 0; i < 3; i++) R(cx - 4 + i * 3, hy - 5 - (i === 1 ? 1 : 0), 2, 3, K.gold); R(cx - 4, hy - 3, 9, 1, K.goldLo); }

  // ---- tool in the hand
  if (hand) drawTool(tool, hand[0], hand[1], toolRight ? 1 : -1, L.scale_tool || 1, ex.includes("fire_tool"));

  // ---- steam / flames (rage)
  if (ex.includes("steam")) for (const [dx, dy] of [[-8, -4], [9, -6], [-11, -9]]) { const sx = (dx < 0 ? hx : hx + b.hw) + dx / 3; ellipse(sx, hy + dy, 2, 2, K.l1); P(sx - 1, hy + dy - 1, K.l3); }
}

// Rage fire behind the body: wide teardrop tongues that lean and curl, red rim, orange body, yellow
// core at the base, plus a few embers. Drawn before the body so it reads as a blaze, not candles.
function rageFlames(cx, fy, b, hy) {
  const tongue = (x0, h, w, lean) => {
    for (const [col, shrink, top] of [[K.redLo, 0, 1], [K.red, 1, 0.92], [K.lit, 2, 0.7], [K.litHi, 3, 0.38]]) {
      const hh = Math.round(h * top);
      for (let j = 0; j < hh; j++) {
        const t = j / h, half = Math.max(0, w * Math.sqrt(1 - t) * (t < 0.15 ? 0.8 + t : 1) - shrink);
        if (half < 0.5) continue;
        const xc = x0 + lean * t * t * h * 0.5 + Math.sin(t * 5 + x0) * 0.8;
        R(Math.round(xc - half), fy - 1 - j, Math.max(1, Math.round(half * 2)), 1, col);
      }
    }
  };
  const span = b.tw / 2 + b.arm + 3, tall = fy - hy;
  [[-span, 0.55, 5, -1], [-span * 0.55, 0.8, 6, -0.6], [0, 0.95, 7, 0.3], [span * 0.55, 0.75, 6, 0.6], [span, 0.5, 5, 1]]
    .forEach(([dx, hf, w, lean]) => tongue(cx + dx, Math.round(tall * hf), w, lean));
  for (const [dx, dy] of [[-span - 3, 0.7], [span + 2, 0.62], [-4, 1.05], [span * 0.4, 0.98]]) P(Math.round(cx + dx), Math.round(fy - tall * dy), K.litHi);
}

// Tools: handle down from the hand, head up. dir = 1 when held on the right side.
function drawTool(tool, hx, hy, dir, k, fire) {
  const up = (len, c = WOODC) => { for (let i = 0; i < len; i++) P(hx + dir * Math.floor(i / 4), hy - i, i % 4 === 0 ? c.hi : c.base); return [hx + dir * Math.floor((len - 1) / 4), hy - len]; };
  if (tool === "spoon" || tool === "ladle") { const [x, y] = up(8, METAL); ellipse(x + dir, y - 2, tool === "ladle" ? 3 : 2, 3, METAL.lo); ellipse(x + dir - 0.5, y - 2.5, tool === "ladle" ? 2 : 1.5, 2, METAL.hi); }
  else if (tool === "spatula") { const [x, y] = up(6); S(x - 1, y - 6, 4, 6, METAL.base, 1); R(x - 1, y - 6, 4, 1, METAL.hi); }
  else if (tool === "whisk") { const [x, y] = up(5, METAL); ellipse(x, y - 4, 3, 5, METAL.lo); for (let j = 0; j < 8; j++) { P(x - 2, y - 1 - j, METAL.hi); P(x + 2, y - 1 - j, METAL.base); P(x, y - 1 - j, METAL.hi); } }
  else if (tool === "fork") { const [x, y] = up(7, METAL); R(x - 2, y - 1, 5, 1, METAL.base); for (const dx of [-2, 0, 2]) R(x + dx, y - 5, 1, 4, METAL.hi); }
  else if (tool === "tongs") { for (let i = 0; i < 10; i++) { P(hx - 1 + dir * Math.floor(i / 5), hy - i, METAL.base); P(hx + 1 + dir * Math.floor(i / 3), hy - i, METAL.hi); } }
  else if (tool === "skewers") { for (const dx of [-2, 1]) { for (let i = 0; i < 12; i++) P(hx + dx, hy - i, WOODC.hi); for (const [j, c] of [[3, K.red], [6, K.sage], [9, K.litLo]]) R(hx + dx - 1, hy - j - 1, 3, 2, c); } }
  else if (tool === "knife") { R(hx, hy - 2, 2, 3, IRONC.base); S(hx - (dir < 0 ? 1 : 0), hy - 9, 3, 7, METAL.base, 1); R(hx, hy - 9, 1, 7, METAL.hi); }
  else if (tool === "cleaver") {
    const bw = Math.round(8 * k), bh = Math.round(6 * k), bx = dir > 0 ? hx - 1 : hx - bw + 2;
    R(hx, hy - 4, 2, 5, IRONC.base);
    S(bx, hy - 4 - bh, bw, bh, METAL.base, 1); R(bx, hy - 4 - bh, bw, 1, METAL.hi); R(bx, hy - 5, bw, 1, METAL.lo);
    if (fire) for (let i = 0; i < bw; i += 2) { P(bx + i, hy - 5 - bh - 1, K.lit); P(bx + i + 1, hy - 5 - bh - 2, K.redHi); }
  }
  else if (tool === "wok" || tool === "pan") {
    const wx = dir > 0 ? hx + 1 : hx - 13;
    R(dir > 0 ? hx - 2 : hx, hy - 1, 4, 2, IRONC.lo);
    ellipse(wx + 6, hy, 7, tool === "wok" ? 3 : 2, IRONC.lo); ellipse(wx + 6, hy - 1, 6, 2, IRONC.base); R(wx + 2, hy - 2, 5, 1, IRONC.hi);
    if (tool === "wok") for (const [dx, c] of [[3, K.sage], [6, K.red], [8, K.litLo]]) P(wx + dx, hy - 2, c);
  }
  else if (tool === "sauce") { const bx = dir > 0 ? hx - 1 : hx - 2; S(bx, hy - 8, 4, 9, K.red, 1); R(bx, hy - 8, 4, 1, K.redHi); R(bx + 3, hy - 7, 1, 7, K.redLo); R(bx + 1, hy - 11, 2, 3, K.l2); R(bx, hy - 5, 4, 2, K.l3); }
  else if (tool === "dough") rdisc2(hx, hy - 4, 5, { base: K.l3, hi: K.text, lo: K.l1 });
  else if (tool === "peel") { const [x, y] = up(10); S(x - 3, y - 7, 7, 7, WOODC.base, 2); R(x - 2, y - 7, 5, 1, WOODC.hi); }
  else if (tool === "rollingpin") { R(hx - 5, hy - 2, 11, 3, WOODC.base); R(hx - 5, hy - 2, 11, 1, WOODC.hi); R(hx - 7, hy - 1, 2, 1, WOODC.lo); R(hx + 6, hy - 1, 2, 1, WOODC.lo); }
  else if (tool === "piping") { const px = dir > 0 ? hx - 1 : hx - 4; for (let j = 0; j < 9; j++) R(px + Math.floor(j / 3), hy - 9 + j, Math.max(1, 5 - Math.floor(j / 2)), 1, j < 2 ? K.l1 : K.l3); P(px + 2, hy + 1, K.m2); }
}

// ---- named chefs (ChefLook.named) -----------------------------------------------------------------
const _D = { body: "normal", jaw: "round", pants: "#3b2414", shoes: "#1e1410", top: { type: "coat", color: "#fbf3e2" }, apron: { type: "none" }, neck: { type: "none" }, extras: [], hat: { type: "none" } };
const NAMED = {
  apis: Object.assign({}, _D, { skin: "#f6d3b3", hair: { style: "spiky", color: "#5a3722" }, hat: { type: "toque", color: "#fbf3e2", band: "#e07b28", h: 0.18, knot: true }, face: { brow: 4.5 }, apron: { type: "full", color: "#c8742f" }, neck: { type: "kerchief", color: "#2f6f7a" }, tool: "spoon", pants: "#5a3722", shoes: "#3b2414", extras: ["pens"] }),
  tony: Object.assign({}, _D, { skin: "#eec29b", hair: { style: "topknot", color: "#1e1410" }, hat: { type: "headband", color: "#d8342c", band: "#d8342c" }, face: { mouth: "grin", brow: 7, angry: 0.6 }, top: { type: "tank", color: "#fbf3e2" }, apron: { type: "waist", color: "#3b2414" }, tool: "wok", pants: "#d8342c", extras: ["towel"], flip: true }),
  rosa: Object.assign({}, _D, { skin: "#b97d52", hair: { style: "long", color: "#2a1a10" }, hat: { type: "bandana", color: "#e0508a", band: "#fbf3e2" }, face: { eyes: "sleepy", mouth: "smirk", raise: 1, lashes: true, mole: true }, top: { type: "tee", color: "#2f6f7a" }, apron: { type: "serape", color: "#d8342c" }, neck: { type: "chain" }, tool: "sauce", pants: "#2e5e2c", shoes: "#7a4e30", extras: ["hoops", "crown"], flip: true }),
  marco: Object.assign({}, _D, { body: "round", skin: "#eec29b", hair: { style: "slick", color: "#2a1a10" }, hat: { type: "toque", color: "#fbf3e2", band: "#4d9a4a", h: 0 }, face: { eyes: "wink", mouth: "grin", brow: 6, mustache: "handlebar", nose: "big" }, apron: { type: "waist", color: "#4d9a4a" }, neck: { type: "scarf", color: "#d8342c", color2: "#fbf3e2" }, tool: "dough", raise: true, flip: true }),
  elodie: Object.assign({}, _D, { body: "tall", jaw: "long", skin: "#f6d3b3", hair: { style: "bob", color: "#e8c46a" }, hat: { type: "toque", color: "#ffffff", band: "#3f7fae", h: 0.75 }, face: { eyes: "sleepy", mouth: "smirk", brow: 3.5, raise: 1, lashes: true, mole: true, blush: false }, top: { type: "coat", color: "#ffffff", trim: "#f2b632" }, neck: { type: "kerchief", color: "#3f7fae" }, tool: "piping", pants: "#1e1410", extras: ["medal"], aura: "#8a3fb0", flip: true }),
  bruno: Object.assign({}, _D, { body: "huge", jaw: "square", skin: "#d9a477", hair: { style: "bald", color: "#3b2414" }, face: { mouth: "frown", brow: 9, angry: 1, beard: "full", scar: true, blush: false, nose: "big", facial: "#3b2414" }, top: { type: "tank", color: "#5c5f66" }, apron: { type: "leather", color: "#5a3722" }, tool: "cleaver", scale_tool: 1.55, pants: "#2a1a10", extras: ["guards", "belt", "pads"], pad_color: "#5c5f66", flip: true }),
};
NAMED.bruno_rage = Object.assign({}, NAMED.bruno, { face: Object.assign({}, NAMED.bruno.face, { eyes: "glow", mouth: "snarl", angry: 1.4 }), aura: "#d8342c", extras: ["guards", "belt", "pads", "steam", "flames", "fire_tool"] });

// ---- grunts (ChefLook.grunt): parts from a seed + cuisine theme, gear per level ---------------------
const SKINS = ["#f6d3b3", "#eec29b", "#d9a477", "#b97d52", "#8d5a3b", "#6b4129"];
const HAIR_COLORS = ["#2a1a10", "#3b2414", "#5a3722", "#8a5a2b", "#c98a3d", "#e8c46a", "#9a9a9a", "#d8342c", "#f2efe6"];
const HAIR_A = ["short", "spiky", "slick", "buzz", "curly", "mohawk", "bald", "topknot", "afro"];
const HAIR_B = ["long", "bob", "ponytail", "bun", "bangs", "curly", "afro", "short"];
const CUISINE_COLORS = { ASIAN: "#d8342c", MEXICAN: "#e07b28", ITALIAN: "#4d9a4a", FRENCH: "#3f7fae", AMERICAN: "#7a4e30" };
const THEMES = {
  ASIAN: { hats: ["headband", "bandana", "paper", "hairnet", "toque"], tops: ["wrap", "tank", "coat", "tee"], colors: ["#d8342c", "#1e1410", "#fbf3e2", "#2f6f7a"], tools: ["wok", "cleaver", "knife", "ladle"], apron: "waist", stache: ["pencil", "chevron"], aprons: ["#1e1410", "#d8342c", "#2f6f7a"] },
  MEXICAN: { hats: ["sombrero", "bandana", "cap", "none"], tops: ["tee", "vest", "flannel"], colors: ["#4d9a4a", "#e07b28", "#e0508a", "#f2b632", "#3f7fae"], tools: ["sauce", "tongs", "skewers", "pan"], apron: "serape", stache: ["chevron", "walrus", "handlebar"], aprons: ["#d8342c", "#4d9a4a"] },
  ITALIAN: { hats: ["toque", "beret", "none", "paper"], tops: ["coat", "vest", "stripe"], colors: ["#fbf3e2", "#4d9a4a", "#d8342c"], tools: ["peel", "rollingpin", "dough", "ladle"], apron: "full", stache: ["handlebar", "walrus", "chevron"], aprons: ["#4d9a4a", "#d8342c", "#fbf3e2"] },
  FRENCH: { hats: ["toque", "beret", "toque"], tops: ["stripe", "coat", "vest"], colors: ["#3f7fae", "#fbf3e2", "#1e1410"], tools: ["whisk", "piping", "knife", "pan"], apron: "waist", stache: ["pencil", "handlebar"], aprons: ["#1e1410", "#3f7fae", "#fbf3e2"] },
  AMERICAN: { hats: ["cap", "cowboy", "paper", "beanie"], tops: ["flannel", "tee", "tank"], colors: ["#d8342c", "#3f7fae", "#f2b632", "#7a4e30"], tools: ["spatula", "tongs", "fork", "pan"], apron: "denim", stache: ["walrus", "chevron"], aprons: ["#3f6a9a", "#7a4e30"] },
};
// Same rolls as the game, on a JS rng (so a seed gives a different grunt than in Godot).
function grunt(seedN, level, cuisine) {
  let s0 = seedN >>> 0 || 1;
  const rand = () => { s0 = (s0 + 0x6d2b79f5) >>> 0; let t = s0; t = Math.imul(t ^ (t >>> 15), t | 1); t ^= t + Math.imul(t ^ (t >>> 7), t | 61); return ((t ^ (t >>> 14)) >>> 0) / 4294967296; };
  const pick = (a) => a[Math.floor(rand() * a.length)];
  const chance = (p) => rand() < p;
  const t = THEMES[cuisine] || THEMES.ASIAN;
  const lashes = chance(0.45), old = chance(0.15);
  const s = Object.assign({}, _D, {
    body: pick(["normal", "normal", "thin", "round", "buff", "short", "tall"]),
    jaw: pick(["round", "round", "square", "long"]),
    skin: pick(SKINS),
    hair: { style: pick(lashes ? HAIR_B : HAIR_A), color: old ? pick(["#9a9a9a", "#f2efe6"]) : pick(HAIR_COLORS) },
    hat: { type: chance(0.85) ? pick(t.hats) : "none", color: pick(t.colors.concat(["#fbf3e2"])), band: pick(t.colors), h: rand() * 0.4 },
    face: { eyes: pick(["dot", "dot", "dot", "sleepy", "wide"]), mouth: pick(["smile", "grin", "flat", "smirk", "frown", "o"]), brow: 3 + Math.floor(rand() * 5), lashes, blush: chance(0.6), nose: chance(0.25) ? "big" : "dot", freckles: chance(0.15), mustache: !lashes && chance(0.4) ? pick(t.stache) : "none", beard: !lashes && chance(0.25) ? pick(["full", "goatee", "stubble", "chinstrap"]) : "none", glasses: chance(0.12) ? "round" : "none", mole: chance(0.1) },
    top: { type: pick(t.tops), color: pick(t.colors) },
    apron: { type: pick([t.apron, t.apron, "none", "full", "waist"]), color: pick(t.aprons) },
    tool: level <= 2 ? pick(["spoon", "ladle", "spatula", "whisk"]) : pick(t.tools),
    pants: pick(["#3b2414", "#1e1410", "#2b4a78", "#5a3722", "#2e5e2c"]),
    shoes: pick(["#1e1410", "#3b2414", "#fbf3e2", "#7a4e30"]),
    flip: chance(0.5), extras: [], neck: { type: "none" },
  });
  if (s.top.type === "coat" && s.top.color !== "#fbf3e2" && chance(0.6)) s.top.color = "#fbf3e2";
  if (s.hat.color === s.top.color && s.hat.type !== "toque") s.hat.color = pick(t.colors);
  if (s.hat.type === "toque") s.hat.color = pick(["#fbf3e2", "#ffffff"]);
  if (s.tool === "dough") s.raise = true;
  if (s.apron.type === "denim") s.apron.color = "#3f6a9a";
  if (level >= 2) s.neck = { type: pick(["kerchief", "bowtie", "scarf"]), color: pick(t.colors.concat(["#2f6f7a", "#e07b28"])) };
  if (level >= 3) s.extras.push(pick(["towel", "mitt", "pens"]));
  if (level >= 4) { s.extras.push("belt"); s.face.angry = 0.7; if (chance(0.5)) s.face.scar = true; }
  if (level >= 5) { s.extras.push(pick(["pads", "medal"])); s.top = Object.assign({}, s.top, { trim: "#f2b632" }); }
  if (level >= 6) { s.aura = CUISINE_COLORS[cuisine] || "#d8342c"; s.extras.push("guards"); }
  if (level >= 7) { s.extras.push("steam"); s.face.mouth = "snarl"; if (s.face.glasses === "none") s.face.glasses = chance(0.5) ? "shades" : "patch"; }
  return s;
}
