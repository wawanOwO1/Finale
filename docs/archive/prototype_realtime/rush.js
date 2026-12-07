// FINALE — Kitchen Rush variant (comparison prototype for Table Showdown, see REALTIME_DUEL.md §13).
// A dish cooks on your Station, then SERVES once down its lane and leaves. Readability first:
// every cooking dish can tell you exactly what its serve will do (predict()).
// Uses the card list in cards.js (names, icons, flavors, costs) with Rush numbers below.

(function (root) {
  const K = root.KC;

  const RULES = {
    stations: 3, confidence: 2000,
    hypeMax: 10, hypeStart: 5, hypeEvery: 2.8,
    duration: 180, rushAt: 120, rushMult: 2, overtime: 60, overtimeMult: 3,
    edge: 1.5, disadvantage: 0.75, weakness: 1.25,
    spoil: 2,            // a serve that lands on a dish still cooking knocks the pan: x2
  };

  const ROLES = {
    quick:  { label: 'QUICK',  color: '#4fb0ff', tip: 'Cooks fast. Serve it into a lane where the rival is still cooking to SPOIL their dish first.' },
    heavy:  { label: 'HEAVY',  color: '#c98a3a', tip: 'Slow cook, big Taste. Lands hard if nothing stops it in time.' },
    bold:   { label: 'BOLD',   color: '#e2463a', tip: 'Ignores everything in the lane: always hits Confidence. Low Freshness, easy to sabotage.' },
    guard:  { label: 'GUARD',  color: '#7fd38a', tip: 'Does not serve. Once ready it shields its lane and soaks serves until it breaks or time runs out.' },
    spread: { label: 'SPREAD', color: '#c06ad8', tip: 'Serves all 3 lanes at once with lower Taste. Beats Platters and guards spread thin.' },
    platter:{ label: 'PLATTER',color: '#f2b134', tip: 'Fills every empty Station of yours with small quick dishes.' },
  };

  // cook s · taste (serve damage) · fresh (HP while cooking / guard HP) · role · extra
  const NUM = {
    family_omurice:  { role: 'guard', cook: 6, fresh: 450, guardHp: 1600, guardFor: 25, ready: 'golden_blanket', text: 'Golden Blanket: when ready, +200 Confidence. Guard 1600 for 25 s.' },
    dragon_ramen:    { role: 'spread', cook: 6, taste: 150, fresh: 420, text: 'Serves 150 to every lane.' },
    volcano_burrito: { role: 'heavy', cook: 5, taste: 420, fresh: 380, text: 'Huge single serve.' },
    showtime_pizza:  { role: 'heavy', cook: 6, taste: 320, fresh: 420, ready: 'slice_party', text: 'Slice Party: on serve, fills your empty Stations with quick Pizza Slices.' },
    mille_feuille:   { role: 'guard', cook: 6, fresh: 400, guardHp: 1300, guardFor: 25, ready: 'chill_glaze', text: 'Chill Glaze: when ready, freezes every rival cooking dish for 2 s. Guard 1300.' },
    iron_tomahawk:   { role: 'bold', cook: 7, taste: 520, fresh: 480, ironWill: true, text: 'Iron Will: cannot be frozen or salted.' },

    dim_sum:         { role: 'platter', cook: 2, taste: 70, fresh: 120, token: 'dumpling', text: 'Every empty Station of yours gets a Dumpling (quick, 70).' },
    plain_rice:      { role: 'quick', cook: 2.5, taste: 120, fresh: 200 },
    tortilla:        { role: 'quick', cook: 2, taste: 100, fresh: 180 },
    jalapeno_popper: { role: 'quick', cook: 1.5, taste: 90, fresh: 140 },
    garden_salad:    { role: 'guard', cook: 1.5, fresh: 200, guardHp: 450, guardFor: 15 },
    fresh_noodles:   { role: 'heavy', cook: 3.5, taste: 230, fresh: 300 },
    hot_wings:       { role: 'bold', cook: 3, taste: 170, fresh: 160 },
    creme_brulee:    { role: 'heavy', cook: 3, taste: 200, fresh: 260, shell: true, text: 'Caramel Shell: the first spoil or sabotage on it is blocked.' },
    sushi_platter:   { role: 'heavy', cook: 4, taste: 260, fresh: 300, cleanCut: true, text: 'Clean Cut: ×2 Taste against Guards.' },
    pumpkin_soup:    { role: 'guard', cook: 3, fresh: 300, guardHp: 1100, guardFor: 20 },
    baked_ziti:      { role: 'spread', cook: 4.5, taste: 85, fresh: 320 },
    hot_pot:         { role: 'spread', cook: 5, taste: 105, fresh: 380 },
    bbq_ribs:        { role: 'bold', cook: 5.5, taste: 320, fresh: 320, smoky: true, text: 'Smoky: the first Ice on it is ignored.' },

    egg:          { needsCooking: true, text: 'Your cooking dish: Taste ×1.3 (a Guard: +250 HP).' , anyOwn: true },
    chili_flakes: { needsCooking: true, text: 'Your cooking dish turns Spicy, Taste ×1.2.' },
    sugar_rush:   { needsCooking: true, text: 'Your cooking dish finishes 2.5 s sooner (beat the rival to the pass).' },
    warm_broth:   { text: 'Your dish: +300 Freshness (cooking) or +300 Guard HP.' },
    over_salt:    { needsCooking: true, text: 'Rival cooking dish: Taste ×0.6.' },
    ice_cubes:    { needsCooking: true, text: 'Rival cooking dish: frozen 3 s (its timer stops).' },
    garlic:       { text: 'Every rival cooking dish cooks 40% slower for 6 s.' },
    flambe:       { text: '320 to the dish on that rival Station. Empty: 100 to Confidence.' },
  };
  const TOKENS = {
    dumpling:    { id: 'dumpling', name: 'Dumpling', icon: '🥟', flavor: 'fresh', cuisine: 'ASIAN', type: 'dish', cost: 1, role: 'quick', cook: 2, taste: 70, fresh: 120 },
    pizza_slice: { id: 'pizza_slice', name: 'Pizza Slice', icon: '🍕', flavor: 'rich', cuisine: 'ITALIAN', type: 'dish', cost: 1, role: 'quick', cook: 1.5, taste: 80, fresh: 160 },
  };

  // Rush view of a card: shared identity + Rush numbers
  const CARD = {};
  K.CARDS.forEach(c => { CARD[c.id] = Object.assign({}, c, NUM[c.id] || {}); });
  Object.values(TOKENS).forEach(t => { CARD[t.id] = t; });

  function flavorMult(a, b) {
    if (!a || !b || a === b) return 1;
    if (K.FLAVORS[a].beats === b) return RULES.edge;
    if (K.FLAVORS[b].beats === a) return RULES.disadvantage;
    return 1;
  }

  function createDuel(opts) {
    const rng = root.KCEngine.mulberry32(opts.seed || 1);
    const rival = K.RIVALS[opts.rival] || K.RIVALS.tony;
    const N = opts.stations || RULES.stations;
    let uid = 1;
    const G = { mode: 'rush', t: 0, N, rival, phase: 'play', winner: -1, reason: '', overtime: false, overtimeT: 0, rush: false, sides: [], events: [] };
    const emit = (type, data) => G.events.push(Object.assign({ type, t: G.t }, data));
    const shuffle = a => { a = a.slice(); for (let i = a.length - 1; i > 0; i--) { const j = Math.floor(rng() * (i + 1)); [a[i], a[j]] = [a[j], a[i]]; } return a; };
    function makeSide(i, deck, conf, ai) {
      const q = shuffle(deck);
      return { i, conf, confMax: conf, hype: RULES.hypeStart, hypeRate: 1, hand: q.slice(0, 4), queue: q.slice(4), stations: new Array(N).fill(null),
        garlicUntil: -1, ai, aiT: 1 + rng(), discount: 0, discountT: 0, phase2: false, flareT: 0,
        stats: { cards: 0, served: 0, dmgConf: 0, spoiled: 0, blocked: 0, sabotage: 0, hypeSpent: 0 } };
    }
    const PLAYER_AI = { reaction: 0.7, mistake: 0.08, push: 7 };
    G.sides.push(makeSide(0, opts.deck, RULES.confidence, opts.playerAi ? PLAYER_AI : null));
    G.sides.push(makeSide(1, rival.deck, rival.confidence || RULES.confidence, rival.ai));
    G.sides[1].hypeRate = rival.hypeRate || 1;
    G.sides[1].flareT = rival.grillFlare || 0;
    G.sides[1].discountT = rival.spellDiscountEvery || 0;
    const other = s => G.sides[1 - s.i];
    const isDish = c => c.type !== 'ingredient';

    function weaknessOf(side) { if (side.i !== 1) return null; return side.phase2 && rival.weakness2 ? rival.weakness2 : rival.weakness; }
    function cardCost(side, c) { return Math.max(0, c.cost - (c.type === 'ingredient' ? side.discount : 0)); }

    function canTarget(side, c, tSide, st) {
      if (G.phase === 'over' || st < 0 || st >= N) return false;
      const d = G.sides[tSide].stations[st];
      if (isDish(c)) return tSide === side.i && !d;
      const own = tSide === side.i;
      switch (c.id) {
        case 'egg': case 'chili_flakes': case 'sugar_rush': return own && !!d && (d.state === 'cooking' || (c.id === 'egg' && d.state === 'guard'));
        case 'warm_broth': return own && !!d;
        case 'over_salt': case 'ice_cubes': return !own && !!d && d.state === 'cooking';
        case 'garlic': case 'flambe': return !own;
      }
      return false;
    }
    function targetSideOf(side, c) { return isDish(c) || ['egg', 'chili_flakes', 'sugar_rush', 'warm_broth'].includes(c.id) ? side.i : 1 - side.i; }

    function play(sIdx, idx, tSide, st) {
      const side = G.sides[sIdx], id = side.hand[idx];
      if (!id) return false;
      const c = CARD[id], cost = cardCost(side, c);
      if (side.hype + 1e-9 < cost || !canTarget(side, c, tSide, st)) return false;
      side.hype -= cost; side.stats.cards++; side.stats.hypeSpent += cost;
      if (c.type === 'ingredient' && side.discount) side.discount = 0;
      side.queue.push(id); side.hand[idx] = side.queue.shift();
      emit('play', { side: sIdx, card: id, tSide, st });
      if (isDish(c)) {
        if (c.role === 'platter') { for (let s = 0; s < N; s++) if (s === st || !side.stations[s]) newDish(side, CARD[c.token], s); }
        else newDish(side, c, st);
      } else ingredient(side, c, G.sides[tSide], st);
      return true;
    }

    function newDish(side, c, st) {
      const fm = side.i === 1 && rival.freshMult ? rival.freshMult : 1;
      const d = { uid: uid++, side: side.i, st, c, state: 'cooking', cookLeft: c.cook, cookTotal: c.cook, fresh: c.fresh * fm, freshMax: c.fresh * fm,
        taste: c.taste || 0, flavor: c.flavor, frozen: 0, pride: c.type === 'signature', shell: !!c.shell, smoky: !!c.smoky, guardLeft: 0 };
      side.stations[st] = d;
      emit('cooking', { side: side.i, st, card: c.id });
      return d;
    }

    function cookRate(d) { return d.frozen > 0 ? 0 : (G.sides[d.side].garlicUntil > G.t ? 0.6 : 1); }
    function timeLeft(d) { // seconds until it is ready (approximate for frozen / garlic)
      const side = G.sides[d.side];
      let t = d.frozen;
      const garlicLeft = Math.max(0, side.garlicUntil - G.t - d.frozen);
      const slow = Math.min(garlicLeft * 0.6, d.cookLeft);
      return t + (slow / 0.6) + (d.cookLeft - slow);
    }

    function blockedBy(d, what) { emit('blocked', { side: d.side, st: d.st, what }); }

    function ingredient(side, c, ts, st) {
      const d = ts.stations[st];
      if (ts !== side) side.stats.sabotage++;
      const shielded = () => { if (d.pride) { d.pride = false; blockedBy(d, "Chef's Pride"); return true; } if (d.shell) { d.shell = false; blockedBy(d, 'Caramel Shell'); return true; } return false; };
      switch (c.id) {
        case 'egg': if (d.state === 'guard') { d.fresh += 250; d.freshMax += 250; } else d.taste = Math.round(d.taste * 1.3); emit('buff', { side: d.side, st, text: d.state === 'guard' ? '+250 Guard' : 'Taste ×1.3' }); break;
        case 'chili_flakes': d.flavor = 'spicy'; d.taste = Math.round(d.taste * 1.2); emit('buff', { side: d.side, st, text: '🌶 now SPICY, Taste ×1.2' }); break;
        case 'sugar_rush': d.cookLeft = Math.max(0.05, d.cookLeft - 2.5); emit('buff', { side: d.side, st, text: '−2.5 s' }); break;
        case 'warm_broth': d.fresh += 300; d.freshMax = Math.max(d.freshMax, d.fresh); emit('buff', { side: d.side, st, text: '+300' }); break;
        case 'over_salt':
          if (shielded()) break; if (d.c.ironWill) { blockedBy(d, 'Iron Will'); break; }
          d.taste = Math.round(d.taste * 0.6); emit('debuff', { side: d.side, st, text: '🧂 Taste ×0.6' }); break;
        case 'ice_cubes':
          if (shielded()) break; if (d.c.ironWill) { blockedBy(d, 'Iron Will'); break; } if (d.smoky) { d.smoky = false; blockedBy(d, 'Smoky'); break; }
          d.frozen = Math.max(d.frozen, 3); emit('debuff', { side: d.side, st, text: '🧊 Frozen 3 s' }); break;
        case 'garlic': ts.garlicUntil = G.t + 6; emit('debuff', { side: ts.i, st: -1, text: '🧄 Cooking −40%' }); break;
        case 'flambe':
          emit('flambe', { side: ts.i, st });
          if (!d) { hitConf(ts, 100, side.i, 'Flambé', null); break; }
          if (shielded()) break;
          hurt(d, 320, side.i, 'Flambé'); break;
      }
    }

    function hurt(d, n, bySide, src) {
      n = Math.round(n);
      d.fresh -= n;
      emit('hurt', { side: d.side, st: d.st, n, src });
      if (d.fresh <= 0) {
        G.sides[d.side].stations[d.st] = null;
        G.sides[bySide].stats.spoiled++;
        emit(d.state === 'guard' ? 'guardBroken' : 'spoiled', { side: d.side, st: d.st, card: d.c.id });
      }
    }

    function hitConf(side, n, bySide, src, cuisine) {
      if (cuisine && cuisine === weaknessOf(side)) n *= RULES.weakness;
      n = Math.round(n);
      side.conf = Math.max(0, side.conf - n);
      G.sides[bySide].stats.dmgConf += n;
      emit('hitConf', { side: side.i, n, src });
      if (G.overtime && n > 0) return end(bySide, 'Sudden Taste');
      if (side.conf <= 0) end(bySide, 'Confidence KO');
    }

    // What one serve does to one lane right now: { kind: 'conf'|'guard'|'spoil', target, n }
    function laneResult(d, opp, lane, taste) {
      const t = opp.stations[lane];
      const conf = () => ({ kind: 'conf', n: Math.round(taste * (d.c.cuisine === weaknessOf(opp) ? RULES.weakness : 1)) });
      if (d.c.role === 'bold' || !t) return conf();
      let n = taste * flavorMult(d.flavor, t.flavor);
      if (t.state === 'guard') { if (d.c.cleanCut) n *= 2; return { kind: 'guard', target: t, n: Math.round(n), edge: flavorMult(d.flavor, t.flavor) }; }
      return { kind: 'spoil', target: t, n: Math.round(n * RULES.spoil), edge: flavorMult(d.flavor, t.flavor) };
    }

    function ready(d) {
      const side = G.sides[d.side], opp = other(side);
      if (d.c.ready === 'golden_blanket') { side.conf = Math.min(side.confMax, side.conf + 200); emit('skill', { side: d.side, st: d.st, name: 'Golden Blanket +200 Confidence' }); }
      if (d.c.ready === 'chill_glaze') { opp.stations.forEach(x => { if (x && x.state === 'cooking' && !x.c.ironWill) x.frozen = Math.max(x.frozen, 2); }); emit('skill', { side: d.side, st: d.st, name: 'Chill Glaze' }); }
      if (d.c.role === 'guard') {
        d.state = 'guard'; d.fresh = d.c.guardHp * (d.freshMax / d.c.fresh); d.freshMax = d.fresh; d.guardLeft = d.c.guardFor;
        emit('guardUp', { side: d.side, st: d.st, card: d.c.id });
        return;
      }
      // SERVE
      side.stations[d.st] = null;
      side.stats.served++;
      const lanes = d.c.role === 'spread' ? [...Array(N).keys()] : [d.st];
      emit('serve', { side: d.side, st: d.st, card: d.c.id, lanes, signature: d.c.type === 'signature' });
      for (const L of lanes) {
        const r = laneResult(d, opp, L, d.taste);
        if (r.kind === 'conf') hitConf(opp, d.taste, side.i, d.c.name, d.c.cuisine);
        else {
          const t = r.target;
          if (t.pride) { t.pride = false; blockedBy(t, "Chef's Pride"); }
          else if (t.shell) { t.shell = false; blockedBy(t, 'Caramel Shell'); }
          else { if (t.state === 'guard') side.stats.blocked++; hurt(t, r.n, side.i, d.c.name); }
          emit('laneHit', { side: d.side, from: d.st, lane: L, kind: r.kind, n: r.n });
        }
        if (G.phase === 'over') return;
      }
      if (d.c.ready === 'slice_party') { for (let s = 0; s < N; s++) if (!side.stations[s]) newDish(side, CARD.pizza_slice, s); emit('skill', { side: d.side, st: d.st, name: 'Slice Party' }); }
    }

    // Plain-language forecast of a cooking dish's serve, used by the HUD and the AI.
    function predict(d) {
      const side = G.sides[d.side], opp = other(side);
      const inT = timeLeft(d);
      if (d.c.role === 'guard') return { inT, lanes: [{ lane: d.st, kind: 'guard', text: 'becomes a GUARD (' + Math.round(d.c.guardHp) + ')' }] };
      const lanes = d.c.role === 'spread' ? [...Array(N).keys()] : [d.st];
      return { inT, lanes: lanes.map(L => {
        const t = opp.stations[L];
        if (d.c.role !== 'bold' && t && t.state === 'cooking') {
          const tt = timeLeft(t);
          if (tt < inT) { // the rival dish finishes first
            if (t.c.role === 'guard') return { lane: L, kind: 'guard', n: Math.round(d.taste * flavorMult(d.flavor, t.flavor) * (d.c.cleanCut ? 2 : 1)), text: 'into ' + t.c.name + ' GUARD', later: true };
            return { lane: L, kind: 'conf', n: confN(d, opp), text: t.c.name + ' serves first, then you hit Confidence', later: true };
          }
        }
        const r = laneResult(d, opp, L, d.taste);
        if (r.kind === 'conf') return { lane: L, kind: 'conf', n: r.n, text: r.n + ' to Confidence' };
        if (r.kind === 'guard') return { lane: L, kind: 'guard', n: r.n, edge: r.edge, text: r.n + ' into ' + r.target.c.name + ' (guard ' + Math.ceil(r.target.fresh) + ')' };
        if (r.target.pride || r.target.shell) return { lane: L, kind: 'spoil', n: 0, kills: false, tValue: 0, text: 'BLOCKED by ' + r.target.c.name + (r.target.pride ? " (Chef's Pride)" : ' (Caramel Shell)') };
        const kills = r.n >= r.target.fresh;
        return { lane: L, kind: 'spoil', n: r.n, edge: r.edge, kills, tValue: r.target.taste + r.target.c.cost * 25, text: (kills ? 'SPOILS ' : 'hits ') + r.target.c.name + ' (' + r.n + ' vs ' + Math.ceil(r.target.fresh) + ')' };
      }) };
    }
    function confN(d, opp) { return Math.round(d.taste * (d.c.cuisine === weaknessOf(opp) ? RULES.weakness : 1)); }

    // Forecast for a card you are about to place (preview before playing).
    function previewPlace(sIdx, c, st) {
      const side = G.sides[sIdx];
      if (!isDish(c) || side.stations[st]) return null;
      const fake = { side: sIdx, st, c: c.role === 'platter' ? CARD[c.token] : c, cookLeft: c.role === 'platter' ? CARD[c.token].cook : c.cook, frozen: 0, flavor: c.flavor, taste: c.role === 'platter' ? CARD[c.token].taste : c.taste, fresh: c.fresh, pride: c.type === 'signature' };
      const p = predict(fake);
      // is my dish in danger before it serves?
      const across = other(side).stations[st];
      let danger = null;
      if (across && across.state === 'cooking' && across.c.role !== 'bold' && across.c.role !== 'guard' && timeLeft(across) < p.inT) {
        const n = Math.round(across.taste * flavorMult(across.flavor, fake.flavor));
        danger = n >= fake.fresh && !fake.pride ? across.c.name + ' serves first and SPOILS it' : across.c.name + ' serves first (−' + n + ')';
      }
      return Object.assign(p, { danger });
    }

    function end(w, reason) { if (G.phase === 'over') return; G.phase = 'over'; G.winner = w; G.reason = reason; emit('over', { winner: w, reason }); }

    function step(dt) {
      if (G.phase === 'over') return;
      G.t += dt;
      G.rush = !G.overtime && G.t >= RULES.rushAt;
      for (const s of G.sides) {
        let rate = s.hypeRate * (G.overtime ? RULES.overtimeMult : G.rush ? RULES.rushMult : 1);
        if (s.phase2) rate *= rival.phase2Rate || 1;
        s.hype = Math.min(RULES.hypeMax, s.hype + dt * rate / RULES.hypeEvery);
      }
      const rv = G.sides[1];
      if (rival.spellDiscountEvery) { rv.discountT -= dt; if (rv.discountT <= 0) { rv.discountT = rival.spellDiscountEvery; rv.discount = 1; emit('banner', { text: rival.name + ': next Ingredient −1 Hype' }); } }
      if (rival.phase2Rate && !rv.phase2 && rv.conf <= rv.confMax / 2) { rv.phase2 = true; emit('banner', { text: rival.name + ' PHASE 2: Hype ×' + rival.phase2Rate }); }
      if (rival.grillFlare) {
        rv.flareT -= dt;
        if (rv.flareT <= 0) {
          rv.flareT = rival.grillFlare;
          const ps = G.sides[0].stations.filter(Boolean);
          if (ps.length) { const d = ps[Math.floor(rng() * ps.length)]; emit('flambe', { side: 0, st: d.st }); hurt(d, 150, 1, 'Grill Flare'); emit('banner', { text: 'GRILL FLARE! 150 to your ' + d.c.name }); }
        }
      }
      for (const s of G.sides) {
        for (const d of s.stations.slice()) {
          if (!d || s.stations[d.st] !== d) continue;
          if (d.state === 'guard') { d.guardLeft -= dt; if (d.guardLeft <= 0) { s.stations[d.st] = null; emit('guardEnd', { side: s.i, st: d.st }); } continue; }
          if (d.frozen > 0) { d.frozen -= dt; continue; }
          d.cookLeft -= dt * cookRate(d);
          if (d.cookLeft <= 0) { ready(d); if (G.phase === 'over') return; }
        }
      }
      for (const s of G.sides) if (s.ai) aiStep(s, dt);
      if (!G.overtime && G.t >= RULES.duration) {
        const a = G.sides[0].conf / G.sides[0].confMax, b = G.sides[1].conf / G.sides[1].confMax;
        if (Math.abs(a - b) < 0.01) { G.overtime = true; G.overtimeT = G.t; emit('banner', { text: 'SUDDEN TASTE! Next Confidence hit wins' }); }
        else end(a > b ? 0 : 1, 'Time: higher Confidence');
      } else if (G.overtime && G.t >= G.overtimeT + RULES.overtime) end(-1, 'Draw');
    }

    // ───────── AI: value = damage it will deal + damage it prevents, per Hype ─────────
    function aiStep(side, dt) {
      side.aiT -= dt;
      if (side.aiT > 0) return;
      const ai = side.ai;
      side.aiT = ai.reaction * (0.7 + rng() * 0.6);
      if (rng() < ai.mistake) return;
      const opp = other(side);
      const threats = opp.stations.map(t => t && t.state === 'cooking' ? predict(t) : null);
      let best = { v: -1e9 };
      side.hand.forEach((id, idx) => {
        const c = CARD[id], cost = cardCost(side, c);
        if (side.hype + 1e-9 < cost) return;
        for (let st = 0; st < N; st++) {
          for (const tSide of [side.i, opp.i]) {
            if (!canTarget(side, c, tSide, st)) continue;
            let v = 0;
            if (isDish(c)) {
              const p = previewPlace(side.i, c, st);
              for (const l of p.lanes) v += l.kind === 'conf' ? l.n : l.kind === 'spoil' ? (l.kills ? l.tValue : l.n * 0.5) : l.kind === 'guard' ? l.n * 0.4 : 0;
              const across = opp.stations[st];
              if (across && across.state === 'cooking') {
                const tp = threats[st];
                const myT = p.inT;
                if (c.role === 'guard' && across.c.role !== 'bold' && myT < tp.inT) v += across.taste * 1.1; // shield the lane in time
                if (c.role !== 'guard' && c.role !== 'bold' && myT < tp.inT) v += across.taste * 0.9 + across.c.cost * 20; // spoil race
              }
              if (p.danger && p.danger.includes('SPOILS')) v -= 150;
              if (c.role === 'guard' && !across) v = 40;
              if (c.role === 'platter') v = p.lanes.length * 50 + side.stations.filter(x => !x).length * 50;
            } else {
              const d = G.sides[tSide].stations[st];
              switch (c.id) {
                case 'ice_cubes': if (d.c.role !== 'guard' && timeLeft(d) < 2.5) v = d.taste * 0.9; break;
                case 'over_salt': if (d.c.role !== 'guard') v = d.taste * 0.45; break;
                case 'flambe': v = d ? (d.fresh <= 320 ? d.taste + d.c.cost * 25 : 120) : (opp.conf <= 110 ? 999 : 60); break;
                case 'garlic': v = opp.stations.filter(x => x && x.state === 'cooking').length * 70; break;
                case 'sugar_rush': { const a = opp.stations[st]; if (a && a.state === 'cooking' && timeLeft(d) > timeLeft(a) && timeLeft(d) - 2.5 < timeLeft(a)) v = 200; else v = 30; break; }
                case 'egg': v = d.state === 'guard' ? 80 : d.taste * 0.3; break;
                case 'chili_flakes': v = d.taste * 0.2 + 20; break;
                case 'warm_broth': v = d.state === 'guard' ? 120 : 60; break;
              }
            }
            const score = v / Math.max(1, cost);
            if (score > best.v) best = { v: score, idx, tSide, st, raw: v };
          }
        }
      });
      const threshold = side.hype >= RULES.hypeMax - 0.5 ? 0 : side.hype >= (ai.push || 7) ? 35 : 70;
      if (best.idx != null && best.v >= threshold) play(side.i, best.idx, best.tSide, best.st);
    }

    Object.assign(G, { play, step, canTarget, targetSideOf, cardCost, predict, previewPlace, timeLeft, weaknessOf, next: s => s.queue[0] });
    return G;
  }

  root.KR = { RULES, ROLES, CARD, TOKENS, NUM, flavorMult, createDuel };
})(typeof window !== 'undefined' ? window : globalThis);
