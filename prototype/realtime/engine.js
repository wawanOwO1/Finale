// FINALE — Realtime Table Showdown: pure duel logic + simple AI (no DOM, no canvas).
// duel.html renders it; `node` can run it headless (see sim.mjs). Mirrors the future scripts/core/table_duel.gd.
// Side 0 = Apis (bottom), side 1 = rival (top). Station n faces the other side's Station n.

(function (root) {
  const K = root.KC;
  const R = K.RULES;

  function mulberry32(a) {
    return function () {
      a |= 0; a = a + 0x6D2B79F5 | 0;
      let t = Math.imul(a ^ a >>> 15, 1 | a);
      t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t;
      return ((t ^ t >>> 14) >>> 0) / 4294967296;
    };
  }

  function createDuel(opts) {
    const rng = mulberry32(opts.seed || 1);
    const rival = K.RIVALS[opts.rival] || K.RIVALS.tony;
    const N = opts.stations || R.stations;
    let uid = 1;

    const G = {
      t: 0, N, rival, rng, phase: 'play', winner: -1, reason: '', overtime: false, overtimeT: 0,
      sides: [], events: [], log: [],
    };

    function shuffle(a) { a = a.slice(); for (let i = a.length - 1; i > 0; i--) { const j = Math.floor(rng() * (i + 1)); [a[i], a[j]] = [a[j], a[i]]; } return a; }

    function makeSide(i, deck, conf, ai) {
      const q = shuffle(deck);
      return {
        i, conf, confMax: conf, hype: R.hypeStart, hypeRate: 1,
        hand: q.slice(0, 4), queue: q.slice(4), stations: new Array(N).fill(null),
        garlicUntil: -1, ai, aiT: 0.8 + rng() * 0.6, discount: 0, discountT: 0, showtimeLeft: 0,
        weakHits: 0, studied: false, phase2: false, flareT: 0,
        stats: { cards: 0, dmgConf: 0, dmgPlates: 0, sabotage: 0, recipes: 0, cleared: 0, hypeSpent: 0 },
      };
    }
    const pAi = opts.playerAi ? { profile: 'patient', reaction: 0.7, push: 7, mistake: 0.08 } : null;
    G.sides.push(makeSide(0, opts.deck, R.confidence, pAi));
    G.sides.push(makeSide(1, rival.deck, rival.confidence || R.confidence, rival.ai));
    G.sides[1].hypeRate = rival.hypeRate || 1;
    G.sides[1].flareT = rival.grillFlare || 0;
    G.sides[1].discountT = rival.spellDiscountEvery || 0;

    const emit = (type, data) => { G.events.push(Object.assign({ type, t: G.t }, data)); };
    const other = s => G.sides[1 - s.i];

    // ───────── card helpers ─────────
    function cardCost(side, card) { return Math.max(0, card.cost - (card.type === 'ingredient' ? side.discount : 0)); }
    function next(side) { return side.queue[0]; }

    function weaknessOf(side) { // cuisine that hurts this side (only the rival has one)
      if (side.i !== 1 || side.studied) return null;
      return side.phase2 && rival.weakness2 ? rival.weakness2 : rival.weakness;
    }

    function canTarget(side, card, tSide, st) {
      if (G.phase === 'over') return false;
      const ts = G.sides[tSide];
      if (!ts || st < 0 || st >= N) return false;
      const d = ts.stations[st];
      if (K.isDish(card)) return tSide === side.i && !d;
      switch (card.target) {
        case 'own': return tSide === side.i && !!d;
        case 'rival': return tSide !== side.i && !!d;
        case 'rivalStation': case 'rivalTable': return tSide !== side.i;
      }
      return false;
    }
    function targetSideOf(side, card) {
      if (K.isDish(card) || card.target === 'own') return side.i;
      return 1 - side.i;
    }
    function isRecipe(card, d) { return !!R.recipes && d && d.state === 'cooking' && d.card.recipe && d.card.recipe.with === card.id; }

    // Play hand[idx] on (tSide, st). Returns true when it happened.
    function play(sIdx, idx, tSide, st) {
      const side = G.sides[sIdx];
      const id = side.hand[idx];
      if (!id) return false;
      const card = K.BY_ID[id];
      const cost = cardCost(side, card);
      if (side.hype + 1e-9 < cost) return false;
      if (!canTarget(side, card, tSide, st)) return false;
      side.hype -= cost;
      side.stats.cards++; side.stats.hypeSpent += cost;
      if (card.type === 'ingredient' && side.discount) side.discount = 0;
      // cycle: played card to the back, Next comes into this slot
      side.queue.push(id);
      side.hand[idx] = side.queue.shift();
      emit('play', { side: sIdx, card: id, tSide, st });
      if (K.isDish(card)) placeDish(side, card, st);
      else applyIngredient(side, card, G.sides[tSide], st);
      return true;
    }

    function newDish(side, card, st, cooking) {
      const fm = side.i === 1 && rival.freshMult ? rival.freshMult : 1;
      const d = {
        uid: uid++, side: side.i, st, card, base: card, state: cooking ? 'cooking' : 'plated',
        cookTotal: card.cook, cookLeft: card.cook, fresh: card.fresh * fm, freshMax: card.fresh * fm,
        flavor: card.flavor, atkT: 0.5, born: G.t,
        frozen: 0, salted: 0, saltedPerm: false, spiced: 0, burn: 0, burnDps: 0, rushed: 0,
        pride: card.type === 'signature', shell: !!card.shell, smoky: !!card.smoky,
      };
      side.stations[st] = d;
      if (!cooking || card.cook <= 0) { d.state = 'cooking'; d.cookLeft = 0; plate(d); }
      else emit('cooking', { side: side.i, st, card: card.id });
      return d;
    }

    function placeDish(side, card, st) {
      if (card.platter) {
        const tok = K.RECIPES[card.platter];
        for (let s = 0; s < N; s++) if (s === st || !side.stations[s]) newDish(side, tok, s, true);
      } else newDish(side, card, st, true);
    }

    function plate(d) {
      d.state = 'plated'; d.atkT = 0.4;
      const side = G.sides[d.side], opp = other(side);
      emit('plated', { side: d.side, st: d.st, card: d.card.id, signature: d.card.type === 'signature' });
      const across = opp.stations[d.st];
      switch (d.card.plated) {
        case 'pop': if (across) hitDish(d, across, 80, { skill: true }); break;
        case 'golden_blanket':
          side.stations.forEach(x => { if (x) { heal(x, 250); x.salted = 0; x.saltedPerm = false; x.burn = 0; x.frozen = 0; } });
          emit('skill', { side: d.side, st: d.st, name: 'Golden Blanket' }); break;
        case 'dragon_breath':
          opp.stations.forEach(x => { if (x) hitDish(d, x, 150, { skill: true }); });
          emit('skill', { side: d.side, st: d.st, name: 'Dragon Breath' }); break;
        case 'salsa': if (across) burn(across, 50, 4); emit('skill', { side: d.side, st: d.st, name: 'Salsa' }); break;
        case 'slice_party':
          for (let s = 0; s < N; s++) if (!side.stations[s]) newDish(side, K.RECIPES.pizza_slice, s, false);
          emit('skill', { side: d.side, st: d.st, name: 'Slice Party' }); break;
        case 'chill_glaze':
          opp.stations.forEach(x => { if (x && x.state === 'cooking') freeze(x, 2); });
          emit('skill', { side: d.side, st: d.st, name: 'Chill Glaze' }); break;
        case 'searing_slam':
          if (across) hitDish(d, across, 200, { skill: true }); else hitConf(d, opp, 100);
          emit('skill', { side: d.side, st: d.st, name: 'Searing Slam' }); break;
      }
    }

    function heal(d, n) { d.fresh = Math.min(d.freshMax, d.fresh + n); emit('heal', { side: d.side, st: d.st, n }); }
    function freeze(d, s) {
      if (d.card.ironWill) { emit('immune', { side: d.side, st: d.st, what: 'Iron Will' }); return; }
      if (d.smoky) { d.smoky = false; emit('immune', { side: d.side, st: d.st, what: 'Smoky' }); return; }
      d.frozen = Math.max(d.frozen, s); emit('status', { side: d.side, st: d.st, what: 'frozen' });
    }
    function burn(d, dps, s) {
      if (d.card.crisp) { emit('immune', { side: d.side, st: d.st, what: 'Crisp' }); return; }
      d.burn = Math.max(d.burn, s); d.burnDps = Math.max(d.burnDps, dps);
    }

    function outMult(d) {
      let m = 1;
      if (d.salted > 0 || d.saltedPerm) m *= R.salted;
      if (d.spiced > 0) m *= R.spiced;
      if (d.card.encore && G.sides[d.side].stations.some(x => x && x !== d)) m *= 1.25;
      return m;
    }

    // damage from a dish (aroma or skill) to a dish
    function hitDish(src, d, amount, o) {
      o = o || {};
      let n = amount;
      const srcSide = G.sides[src.side];
      if (!o.skill) n *= outMult(src);
      n *= K.flavorMult(src.flavor, d.flavor);
      if (src.card.cuisine && src.card.cuisine === weaknessOf(G.sides[d.side])) { n *= R.weakness; noteWeak(G.sides[d.side], src); }
      if (d.state === 'cooking' && !o.skill) n *= R.cloche;
      if (src.card.cleanCut && d.fresh > src.card.cleanCut) n *= 2;
      if (src.card.crispyEdges && d.state === 'cooking') n *= src.card.crispyEdges;
      const edge = K.flavorMult(src.flavor, d.flavor);
      damageDish(d, n, { from: src, edge, srcSide: srcSide.i });
    }

    function damageDish(d, n, o) {
      if (!G.sides[d.side].stations[d.st] || G.sides[d.side].stations[d.st] !== d) return;
      if (d.shell) { d.shell = false; emit('blocked', { side: d.side, st: d.st, what: 'Caramel Shell' }); return; }
      if (d.card.layersCap) n = Math.min(n, d.card.layersCap);
      n = Math.round(n);
      d.fresh -= n;
      if (o.srcSide != null) G.sides[o.srcSide].stats.dmgPlates += n;
      emit('hitDish', { side: d.side, st: d.st, n, edge: o.edge || 1, from: o.from ? { side: o.from.side, st: o.from.st, flavor: o.from.flavor } : null, src: o.src });
      if (d.fresh <= 0) clear(d, true);
    }

    function hitConf(src, side, amount, o) {
      if (G.phase === 'over') return;
      o = o || {};
      let n = amount;
      if (src && !o.skill) n *= outMult(src);
      const cz = src ? src.card.cuisine : o.cuisine;
      if (cz && cz === weaknessOf(side)) { n *= R.weakness; noteWeak(side, src); }
      n = Math.round(n);
      side.conf = Math.max(0, side.conf - n);
      other(side).stats.dmgConf += n;
      emit('hitConf', { side: side.i, n, from: src ? { side: src.side, st: src.st, flavor: src.flavor } : null, src: o.src });
      if (G.overtime && n > 0) return end(1 - side.i, 'Sudden Taste');
      if (side.conf <= 0) end(1 - side.i, 'Confidence KO');
    }

    function noteWeak(side, src) {
      if (side.i !== 1 || !rival.studiesAfter || side.studied) return;
      if (!src) return;
      side.weakDishes = side.weakDishes || new Set();
      side.weakDishes.add(src.uid);
      if (side.weakDishes.size >= rival.studiesAfter) { side.studied = true; emit('banner', { text: rival.name + ' studied your Weakness cuisine! (no more bonus)' }); }
    }

    function clear(d, eaten) {
      const side = G.sides[d.side];
      if (side.stations[d.st] !== d) return;
      side.stations[d.st] = null;
      emit('cleared', { side: d.side, st: d.st, card: d.card.id });
      if (eaten) { other(side).stats.cleared++; if (R.outTasted) hitConf(null, side, d.freshMax * R.outTasted, { src: 'Out-tasted' }); }
      if (d.card.lastBite) {
        const opp = other(side), across = opp.stations[d.st];
        if (across) damageDish(across, d.card.lastBite, { srcSide: side.i, src: 'Last Bite' }); else hitConf(d, opp, d.card.lastBite, { skill: true, src: 'Last Bite' });
        emit('skill', { side: d.side, st: d.st, name: 'Last Bite' });
      }
    }

    function sabotageBlocked(d) {
      if (d.pride) { d.pride = false; emit('blocked', { side: d.side, st: d.st, what: "Chef's Pride" }); return true; }
      return false;
    }

    function applyIngredient(side, card, ts, st) {
      const d = ts.stations[st];
      if (card.sabotage) side.stats.sabotage++;
      if (isRecipe(card, d)) return upgrade(d, K.RECIPES[d.card.recipe.into], side);
      switch (card.id) {
        case 'egg': heal(d, 200); break;
        case 'warm_broth': heal(d, 300); side.stations.forEach(x => { if (x && x !== d) heal(x, 100); }); break;
        case 'chili_flakes': d.flavor = 'spicy'; d.spiced = 12; emit('status', { side: d.side, st, what: 'spiced' }); break;
        case 'sugar_rush':
          if (d.state === 'cooking') d.cookLeft = Math.max(0.05, d.cookLeft - 2.5); else d.rushed = 6;
          emit('status', { side: d.side, st, what: 'rushed' }); break;
        case 'over_salt':
          if (sabotageBlocked(d)) break;
          if (d.card.ironWill) { emit('immune', { side: d.side, st, what: 'Iron Will' }); break; }
          if (d.state === 'cooking') d.saltedPerm = true; else d.salted = 10;
          emit('status', { side: d.side, st, what: 'salted' }); break;
        case 'ice_cubes': if (!sabotageBlocked(d)) freeze(d, 3); break;
        case 'garlic': ts.garlicUntil = G.t + 6; emit('status', { side: ts.i, st: -1, what: 'garlic' }); break;
        case 'flambe':
          if (!d) hitConf(null, ts, 100, { cuisine: card.cuisine, src: 'Flambé' });
          else if (!sabotageBlocked(d)) damageDish(d, 320, { srcSide: side.i, src: 'Flambé' });
          emit('flambe', { side: ts.i, st }); break;
      }
    }

    function upgrade(d, into, side) {
      const ratio = d.fresh / d.freshMax;
      const fm = d.freshMax / d.card.fresh;
      d.card = into; d.flavor = into.flavor;
      d.freshMax = into.fresh * fm; d.fresh = d.freshMax * ratio;
      d.cookLeft += R.recipeExtraCook; d.cookTotal += R.recipeExtraCook;
      side.stats.recipes++;
      emit('recipe', { side: d.side, st: d.st, card: into.id });
    }

    function attack(d) {
      const side = G.sides[d.side], opp = other(side);
      const across = opp.stations[d.st];
      const dmg = d.card.dmg;
      emit('attack', { side: d.side, st: d.st, style: d.card.style });
      if (d.card.style === 'bold') {
        const guards = opp.stations.filter(x => x && x.state === 'plated' && x.card.style === 'comfort');
        if (guards.length) { guards.sort((a, b) => b.fresh - a.fresh); hitDish(d, guards[0], dmg, { guard: true }); }
        else hitConf(d, opp, dmg);
        return;
      }
      if (across) hitDish(d, across, dmg); else hitConf(d, opp, dmg);
      if (d.card.style === 'spread') {
        const mult = d.card.spreadFull ? 1 : R.spreadSplash;
        opp.stations.forEach(x => {
          if (x && x !== across) { hitDish(d, x, dmg * mult); if (d.card.simmer && opp.stations[x.st] === x) burn(x, 30, 3); }
        });
        if (d.card.simmer && across && opp.stations[across.st] === across) burn(across, 30, 3);
      }
    }

    function end(winner, reason) {
      if (G.phase === 'over') return;
      G.phase = 'over'; G.winner = winner; G.reason = reason;
      emit('over', { winner, reason });
    }

    // ───────── step ─────────
    function step(dt) {
      if (G.phase === 'over') return;
      G.t += dt;
      const rush = !G.overtime && G.t >= R.rushAt;
      G.rush = rush;

      for (const side of G.sides) {
        let rate = side.hypeRate * (G.overtime ? R.overtimeMult : rush ? R.rushMult : 1);
        if (side.phase2) rate *= rival.phase2Rate || 1;
        side.hype = Math.min(R.hypeMax, side.hype + dt * rate / R.hypeEvery);
      }

      // rival gimmicks
      const rv = G.sides[1];
      if (rival.spellDiscountEvery) { rv.discountT -= dt; if (rv.discountT <= 0) { rv.discountT = rival.spellDiscountEvery; rv.discount = 1; emit('banner', { text: rival.name + ': next Ingredient −1 Hype' }); } }
      if (rival.phase2Rate && !rv.phase2 && rv.conf <= rv.confMax / 2) { rv.phase2 = true; emit('banner', { text: rival.name + ' PHASE 2 — Hype ×' + rival.phase2Rate + ', Weakness → ' + rival.weakness2 }); }
      if (rival.grillFlare) {
        rv.flareT -= dt;
        if (rv.flareT <= 2 && !rv.flareWarned) { rv.flareWarned = true; const ps = G.sides[0].stations.map((x, i) => x ? i : -1).filter(i => i >= 0); rv.flareSt = ps.length ? ps[Math.floor(rng() * ps.length)] : Math.floor(rng() * N); emit('warn', { side: 0, st: rv.flareSt, text: 'GRILL FLARE' }); }
        if (rv.flareT <= 0) {
          rv.flareT = rival.grillFlare; rv.flareWarned = false;
          const d = G.sides[0].stations[rv.flareSt];
          if (d) damageDish(d, 150, { srcSide: 1, src: 'Grill Flare' });
          emit('flambe', { side: 0, st: rv.flareSt });
        }
      }

      for (const side of G.sides) {
        const garlic = side.garlicUntil > G.t ? 0.6 : 1;
        const home = side.stations.some(x => x && x.state === 'plated' && x.card.homeCooking);
        for (const d of side.stations.slice()) {
          if (!d || side.stations[d.st] !== d) continue;
          if (d.burn > 0) { d.burn -= dt; damageDish(d, d.burnDps * dt, { srcSide: 1 - side.i, src: 'burn', quiet: true }); if (side.stations[d.st] !== d) continue; }
          if (d.spiced > 0) { d.spiced -= dt; if (d.spiced <= 0 && d.flavor === 'spicy' && d.card.flavor !== 'spicy') d.flavor = d.card.flavor; }
          if (d.salted > 0) d.salted -= dt;
          if (d.rushed > 0) d.rushed -= dt;
          if (d.frozen > 0) { d.frozen -= dt; continue; }
          if (d.state === 'cooking') {
            d.cookLeft -= dt * garlic;
            if (d.cookLeft <= 0) plate(d);
            continue;
          }
          let cool = d.card.cool != null ? d.card.cool : R.cool;
          if (home && !d.card.homeCooking) cool *= 0.5;
          d.fresh -= d.freshMax * cool * dt;
          if (d.fresh <= 0) { clear(d, false); continue; }
          d.atkT -= dt * garlic * (d.rushed > 0 ? 1.5 : 1);
          if (d.atkT <= 0) { d.atkT += d.card.hit; attack(d); if (G.phase === 'over') return; }
        }
      }

      for (const side of G.sides) if (side.ai) aiStep(side, dt);

      // clock
      if (!G.overtime && G.t >= R.duration) {
        const a = G.sides[0].conf / G.sides[0].confMax, b = G.sides[1].conf / G.sides[1].confMax;
        if (Math.abs(a - b) < 0.01) { G.overtime = true; G.overtimeT = G.t; emit('banner', { text: 'SUDDEN TASTE! Next Confidence hit wins. Hype ×3' }); }
        else end(a > b ? 0 : 1, 'Time — higher Confidence');
      } else if (G.overtime && G.t >= G.overtimeT + R.overtime) end(-1, 'Draw');
    }

    // ───────── AI ─────────
    function aiStep(side, dt) {
      side.aiT -= dt;
      if (side.aiT > 0) return;
      const ai = side.ai;
      side.aiT = ai.reaction * (0.7 + rng() * 0.6);
      if (rng() < ai.mistake) return;
      const opp = other(side);
      const opts = side.hand.map((id, idx) => ({ idx, card: K.BY_ID[id] })).filter(o => side.hype + 1e-9 >= cardCost(side, o.card));
      if (!opts.length) return;
      const best = { score: -1e9, idx: -1, tSide: 0, st: 0 };
      const consider = (o, tSide, st, score) => { if (score > best.score && canTarget(side, o.card, tSide, st)) Object.assign(best, { score, idx: o.idx, tSide, st }); };
      const oppGuard = opp.stations.some(x => x && x.card.style === 'comfort');
      const oppBold = opp.stations.some(x => x && x.card.style === 'bold');
      const myGuard = side.stations.some(x => x && x.card.style === 'comfort');
      const showman = ai.profile === 'showman';
      const saving = showman && side.showtimeLeft <= 0 && side.hype < ai.push && side.conf > side.confMax * 0.5;

      for (const o of opts) {
        const c = o.card, cost = cardCost(side, c);
        if (K.isDish(c)) {
          for (let st = 0; st < N; st++) {
            if (side.stations[st]) continue;
            const across = opp.stations[st];
            let s = 0;
            if (across) {
              const fm = K.flavorMult(c.flavor, across.flavor);
              s += 30 + (fm - 1) * 60 + (across.card.cost || 2) * 4;
              if (c.cleanCut && across.fresh > c.cleanCut) s += 25;
              if (c.style === 'spread' && opp.stations.filter(Boolean).length > 1) s += 15;
            } else {
              s += side.hype >= ai.push || side.hype >= 9 ? 18 + c.cost * 3 : -20;
            }
            if (c.style === 'bold') s += oppGuard ? -25 : 22;
            if (c.style === 'comfort' && oppBold && !myGuard) s += 40;
            if (c.style === 'platter') s += side.stations.filter(x => !x).length * 6;
            if (c.type === 'signature') s += 8;
            s -= cost * 2;
            if (saving && side.hype + 0.01 < ai.push) s -= 60;
            consider(o, side.i, st, s);
          }
        } else {
          for (let st = 0; st < N; st++) {
            const mine = side.stations[st], theirs = opp.stations[st];
            let s = -1e9, tSide = targetSideOf(side, c);
            const v = theirs ? (theirs.card.type === 'signature' ? 8 : theirs.card.cost || 2) : 0;
            switch (c.id) {
              case 'egg': case 'chili_flakes': case 'warm_broth':
                if (!mine) break;
                if (isRecipe(c, mine)) s = 70;
                else if (c.id === 'chili_flakes' && theirs && K.flavorMult(mine.flavor, theirs.flavor) < 1 && mine.state === 'plated') s = 35;
                else if (c.id !== 'chili_flakes' && mine.fresh < mine.freshMax * 0.45 && mine.freshMax > 400) s = 30 + (c.id === 'warm_broth' ? 10 : 0);
                break;
              case 'sugar_rush':
                if (mine && mine.state === 'cooking' && mine.cookLeft > 2) s = 20 + mine.card.cost * 4;
                else if (mine && mine.state === 'plated' && mine.card.dmg >= 80) s = 25;
                break;
              case 'over_salt': if (theirs && !theirs.card.ironWill && !theirs.saltedPerm && theirs.card.dmg >= 55) s = 20 + v * 5 + (theirs.state === 'cooking' ? 15 : 0); break;
              case 'ice_cubes': if (theirs && theirs.frozen <= 0 && !theirs.card.ironWill && (theirs.state === 'cooking' ? theirs.cookLeft > 1 : theirs.card.dmg >= 60)) s = 15 + v * 6; break;
              case 'garlic': { const n = opp.stations.filter(Boolean).length; if (n >= 2 || (n && opp.stations.some(x => x && x.card.type === 'signature'))) s = 20 + n * 15; break; }
              case 'flambe':
                if (theirs) { if (!theirs.pride && (theirs.fresh <= 340 || theirs.state === 'cooking') && v >= 3) s = 30 + v * 7; else if (theirs.pride && v >= 6) s = 10; }
                else if (opp.conf <= 100 * 1.3) s = 200; // lethal chip
                break;
            }
            if (s > -1e9 && v && v < cost + 1 && c.sabotage) s -= 30; // avoid negative trades
            if (saving && side.hype - cost < ai.push && s < 60) s -= 40;
            consider(o, tSide, st, s);
          }
        }
      }
      // never sit at full Hype
      if (best.score < 0 && side.hype >= R.hypeMax - 0.3) {
        for (const o of opts) if (K.isDish(o.card)) for (let st = 0; st < N; st++) consider(o, side.i, st, 0);
      }
      if (best.idx >= 0 && best.score >= 0) {
        const card = K.BY_ID[side.hand[best.idx]];
        if (showman && K.isDish(card) && side.showtimeLeft <= 0 && side.hype >= ai.push) { side.showtimeLeft = 2; emit('banner', { text: 'SHOWTIME! ' + rival.name + ' goes all in' }); }
        if (play(side.i, best.idx, best.tSide, best.st)) {
          if (side.showtimeLeft > 0 && K.isDish(card)) { side.showtimeLeft--; if (side.showtimeLeft > 0) side.aiT = 0.25; }
        }
      }
    }

    // ───────── readability: forecasts for the HUD and placement previews (pure reads) ─────────
    const hitsAcross = d => d && d.card.style !== 'bold';
    function speedMult(d) { return (G.sides[d.side].garlicUntil > G.t ? 0.6 : 1) * (d.rushed > 0 ? 1.5 : 1); }
    function dpsVs(a, b) { // aroma damage per second plate a deals to plate b
      let n = a.card.dmg * outMult(a) * K.flavorMult(a.flavor, b.flavor);
      if (a.card.cuisine && a.card.cuisine === weaknessOf(G.sides[b.side])) n *= R.weakness;
      if (b.state === 'cooking') n *= R.cloche;
      if (a.card.cleanCut && b.fresh > a.card.cleanCut) n *= 2;
      if (a.card.crispyEdges && b.state === 'cooking') n *= a.card.crispyEdges;
      if (b.card.layersCap) n = Math.min(n, b.card.layersCap);
      return n / a.card.hit * speedMult(a);
    }
    function dpsConf(a, side) {
      let n = a.card.dmg * outMult(a);
      if (a.card.cuisine && a.card.cuisine === weaknessOf(side)) n *= R.weakness;
      return n / a.card.hit * speedMult(a);
    }
    function coolPerSec(d) {
      let c = d.card.cool != null ? d.card.cool : R.cool;
      if (G.sides[d.side].stations.some(x => x && x !== d && x.state === 'plated' && x.card.homeCooking)) c *= 0.5;
      return d.freshMax * c;
    }
    function readyIn(d) { // seconds until it is plated (0 when already plated)
      if (d.state !== 'cooking') return Math.max(0, d.frozen);
      return Math.max(0, d.frozen) + Math.max(0, d.cookLeft) / (G.sides[d.side].garlicUntil > G.t ? 0.6 : 1);
    }
    function timeToClear(a, b) { // seconds until plate a empties plate b (cooling of b included)
      const wait = readyIn(a), bReady = readyIn(b);
      let hp = b.fresh + (b.shell ? a.card.dmg : 0);
      const coolB = coolPerSec(b);
      hp -= Math.max(0, wait - bReady) * coolB;           // b cools while a still cooks
      if (hp <= 0) return wait;
      const bAs = Object.assign({}, b, { state: bReady > wait ? 'cooking' : 'plated' });
      const rate = dpsVs(a, bAs) + (bAs.state === 'plated' ? coolB : 0);
      return rate > 0 ? wait + hp / rate : Infinity;
    }
    function guardOf(side) { return side.stations.filter(x => x && x.state === 'plated' && x.card.style === 'comfort').sort((x, y) => y.fresh - x.fresh)[0] || null; }

    // What is going on in lane st, seen from side 0. kind: duel | openMine | openTheirs | empty
    function laneReport(st) {
      const me = G.sides[0], op = G.sides[1], a = me.stations[st], b = op.stations[st];
      const r = { st, a, b, bold: [] };
      for (const [d, mine] of [[a, true], [b, false]]) {
        if (!d || d.card.style !== 'bold') continue;
        const target = mine ? op : me, g = guardOf(target);
        r.bold.push({ mine, d, guard: g, dps: g ? dpsVs(d, g) : dpsConf(d, target), soon: d.state === 'cooking', inT: readyIn(d) });
      }
      if (a && b) {
        const tA = hitsAcross(a) ? timeToClear(a, b) : Infinity, tB = hitsAcross(b) ? timeToClear(b, a) : Infinity;
        r.kind = 'duel'; r.tA = tA; r.tB = tB; r.edge = K.flavorMult(a.flavor, b.flavor);
        r.win = tA < tB - 0.3 ? 1 : tB < tA - 0.3 ? -1 : 0;
      } else if (a && hitsAcross(a)) { r.kind = 'openMine'; r.dps = dpsConf(a, op); r.soon = a.state === 'cooking'; r.inT = readyIn(a); }
      else if (b && hitsAcross(b)) { r.kind = 'openTheirs'; r.dps = dpsConf(b, me); r.soon = b.state === 'cooking'; r.inT = readyIn(b); }
      else r.kind = a || b ? 'boldOnly' : 'empty';
      return r;
    }

    // Damage per second on a chef's Confidence: from plates now, and from dishes still cooking.
    function confPressure(sIdx) {
      const me = G.sides[sIdx], op = G.sides[1 - sIdx], g = guardOf(me);
      let now = 0, soon = 0;
      op.stations.forEach(d => {
        if (!d) return;
        let v = 0;
        if (d.card.style === 'bold') v = g ? 0 : dpsConf(d, me);
        else if (!me.stations[d.st]) v = dpsConf(d, me);
        if (d.state === 'plated') now += v; else soon += v;
      });
      return { now, soon };
    }

    function fakeDish(side, card, st) {
      const fm = side.i === 1 && rival.freshMult ? rival.freshMult : 1;
      return { side: side.i, st, card, state: card.cook > 0 ? 'cooking' : 'plated', cookLeft: card.cook, cookTotal: card.cook,
        fresh: card.fresh * fm, freshMax: card.fresh * fm, flavor: card.flavor, frozen: 0, salted: 0, saltedPerm: false,
        spiced: 0, rushed: 0, burn: 0, pride: card.type === 'signature', shell: !!card.shell, smoky: !!card.smoky };
    }
    // What happens if side sIdx cooks this card on its Station st.
    function previewPlace(sIdx, card, st) {
      const side = G.sides[sIdx], op = other(side);
      if (!K.isDish(card) || side.stations[st]) return null;
      const c = card.platter ? K.RECIPES[card.platter] : card;
      const f = fakeDish(side, c, st), b = op.stations[st];
      const out = { card: c, cook: c.cook, flavor: c.flavor, style: c.style };
      if (card.platter) out.plates = side.stations.filter((x, i) => !x || i === st).length;
      if (b && hitsAcross(b)) {
        const hitDuringCook = Math.max(0, c.cook - readyIn(b));
        out.cookDamage = Math.round(dpsVs(b, f) * hitDuringCook);
        out.diesCooking = out.cookDamage >= f.fresh && !f.pride;
      }
      if (c.style === 'bold') {
        const g = guardOf(op); out.kind = 'bold'; out.guard = g;
        out.dps = g ? dpsVs(f, g) : dpsConf(f, op);
      } else if (!b) { out.kind = 'open'; out.dps = dpsConf(f, op); }
      else {
        const tA = timeToClear(f, b), tB = hitsAcross(b) ? timeToClear(b, f) : Infinity;
        out.kind = 'duel'; out.vs = b; out.tA = tA; out.tB = tB; out.edge = K.flavorMult(c.flavor, b.flavor);
        out.win = tA < tB - 0.3 ? 1 : tB < tA - 0.3 ? -1 : 0;
      }
      if (c.style === 'comfort') out.blocks = op.stations.filter(x => x && x.card.style === 'bold').map(x => x.card.name);
      return out;
    }

    Object.assign(G, { play, step, canTarget, targetSideOf, cardCost, isRecipe, next, weaknessOf, laneReport, confPressure, previewPlace, readyIn, dpsVs, dpsConf });
    return G;
  }

  root.KCEngine = { createDuel, mulberry32 };
})(typeof window !== 'undefined' ? window : globalThis);
