// FINALE — Realtime Kitchen Duel prototype: shared card data.
// Source of truth for card numbers until the Godot port (see REALTIME_DUEL.md §7).
// Plain script (no modules) so the pages work straight from file://.
// Speeds are tiles/s, ranges are tiles (edge to edge), hit = seconds between attacks.

window.KC = (function () {
  const SPEED = { slow: 0.75, medium: 1.0, fast: 1.4, veryfast: 1.8 };

  const ROLES = {
    swarm:    { icon: '🐝', label: 'Swarm',      tip: 'Many small bodies. Beats single-target hitters, loses to splash.' },
    splash:   { icon: '💥', label: 'Splash',     tip: 'Hits an area. Beats swarms.' },
    tank:     { icon: '🛡', label: 'Tank',       tip: 'Lots of HP. Soaks Station fire for the dishes behind it.' },
    killer:   { icon: '⚔', label: 'Tank killer', tip: 'High single-target damage. Melts tanks, loses to swarms.' },
    ranged:   { icon: '🎯', label: 'Anti-air',   tip: 'Hits Airborne dishes.' },
    air:      { icon: '🪽', label: 'Airborne',   tip: 'Flies. Ground-only dishes cannot hit it.' },
    siege:    { icon: '🏰', label: 'Siege',      tip: 'Only attacks buildings. Your win condition.' },
    building: { icon: '🏠', label: 'Building',   tip: 'Stays put. Pulls Siege dishes away from your Stations.' },
    spell:    { icon: '✨', label: 'Ingredient', tip: 'Instant area effect, anywhere on the field.' },
    support:  { icon: '💚', label: 'Support',    tip: 'Buffs or heals your own dishes.' },
  };

  const CUISINES = {
    HOME: '🏡 Home', ASIAN: '🥢 Asian', MEXICAN: '🌮 Mexican', ITALIAN: '🍝 Italian',
    FRENCH: '🥐 French', AMERICAN: '🍔 American',
  };

  // Units that only exist as spawns (not cards).
  const TOKENS = {
    meatball: { name: 'Meatball', icon: '🧆', unit: { hp: 220, dmg: 60, hit: 1.2, range: 0.4, speed: SPEED.medium, targets: 'buildings', radius: 0.35 } },
    skewer:   { name: 'Skewer Soldier', icon: '🍡', unit: { hp: 160, dmg: 70, hit: 1.1, range: 0.4, speed: SPEED.fast, targets: 'ground', radius: 0.35 } },
  };

  const CARDS = [
    // ───────────── Signature Dishes (max 1 per deck) ─────────────
    {
      id: 'family_omurice', name: 'Family Omurice', type: 'signature', owner: 'Apis', cost: 5, icon: '🍳', cuisine: 'HOME',
      roles: ['tank', 'support'],
      ability: 'Home Cooking: your dishes within 3 tiles regen 20 HP/s.',
      skillText: 'Golden Blanket (2 Hype, 12 s): 600 shield for 4 s and Taunts enemies within 4 tiles for 3 s.',
      strong: 'Long fights, protecting a push', weak: 'Swarms around it, Siege ignoring it',
      unit: { hp: 1700, dmg: 170, hit: 1.3, range: 0.5, speed: SPEED.medium, targets: 'ground', radius: 0.6, aura: { r: 3, hps: 20 } },
      skill: { id: 'golden_blanket', name: 'Golden Blanket', cost: 2, cd: 12 },
    },
    {
      id: 'dragon_ramen', name: 'Dragon Ramen', type: 'signature', owner: 'Tony', cost: 4, icon: '🍜', cuisine: 'ASIAN',
      roles: ['ranged', 'splash'],
      ability: 'Noodle Whip: every attack chains to 2 more enemies within 2 tiles (60% damage).',
      skillText: 'Slurp (1 Hype, 10 s): pulls the highest-HP enemy dish within 6 tiles next to it and stuns it 1 s.',
      strong: 'Swarms, ranged dishes hiding behind tanks', weak: 'Tank killers that reach it, Flambé',
      unit: { hp: 900, dmg: 100, hit: 1.1, range: 4.5, speed: SPEED.medium, targets: 'both', radius: 0.55, chain: { n: 2, r: 2, mult: 0.6 } },
      skill: { id: 'slurp', name: 'Slurp', cost: 1, cd: 10 },
    },
    {
      id: 'volcano_burrito', name: 'Volcano Burrito', type: 'signature', owner: 'Rosa', cost: 4, icon: '🌯', cuisine: 'MEXICAN',
      roles: ['killer', 'splash'],
      ability: 'Hot Filling: on death erupts for 300 damage in 2.5 tiles and burns.',
      skillText: 'Salsa Splash (2 Hype, 10 s): lobs salsa at the biggest enemy cluster within 5 tiles: 150 damage, slow 40% for 3 s.',
      strong: 'Swarms that surround it, fast pushes', weak: 'Airborne dishes, kiting ranged',
      unit: { hp: 1300, dmg: 130, hit: 1.3, range: 0.5, speed: SPEED.fast, targets: 'ground', radius: 0.55, onDeath: { explode: { dmg: 300, r: 2.5, burn: { dps: 20, dur: 3 } } } },
      skill: { id: 'salsa', name: 'Salsa Splash', cost: 2, cd: 10 },
    },
    {
      id: 'showtime_pizza', name: 'Showtime Pizza', type: 'signature', owner: 'Marco', cost: 5, icon: '🍕', cuisine: 'ITALIAN',
      roles: ['ranged', 'splash'],
      ability: 'Encore: every 3rd attack throws an extra slice (double damage).',
      skillText: 'Pizza Toss (3 Hype, 14 s): spins for 260 damage in 3 tiles and knocks enemies back.',
      strong: 'Swarms, Airborne swarms', weak: 'Tank killers, Siege that walks past it',
      unit: { hp: 1200, dmg: 90, hit: 1.0, range: 5, speed: SPEED.medium, targets: 'both', radius: 0.55, splash: 1.0, everyNth: { n: 3, mult: 2 } },
      skill: { id: 'pizza_toss', name: 'Pizza Toss', cost: 3, cd: 14 },
    },
    {
      id: 'mille_feuille', name: 'Mille-Feuille Knight', type: 'signature', owner: 'Élodie', cost: 5, icon: '🍰', cuisine: 'FRENCH',
      roles: ['tank', 'killer'],
      ability: 'Layers: 3 layers of 250 shield. Each broken layer gives +15% attack speed.',
      skillText: 'Glaze (2 Hype, 12 s): freezes enemies within 3 tiles for 1.5 s and restores 1 Layer.',
      strong: 'Big single hitters (layers eat the hits), pushes', weak: 'Swarms peel layers fast, Airborne',
      unit: { hp: 1000, dmg: 160, hit: 1.1, range: 0.5, speed: SPEED.medium, targets: 'ground', radius: 0.55, layers: { n: 3, hp: 250, atkBonus: 0.15 } },
      skill: { id: 'glaze', name: 'Glaze', cost: 2, cd: 12 },
    },
    {
      id: 'iron_tomahawk', name: 'Iron Tomahawk', type: 'signature', owner: 'Bruno', cost: 7, icon: '🥩', cuisine: 'AMERICAN',
      roles: ['tank', 'killer'],
      ability: 'Iron Will: below 50% HP gains +30% speed and damage.',
      skillText: 'Sear Charge (2 Hype, 15 s): dashes 4 tiles forward, 300 damage to everything in its path.',
      strong: 'Everything on the ground in front of it', weak: 'Swarms + Airborne, being kited by buildings',
      unit: { hp: 3400, dmg: 260, hit: 1.6, range: 0.6, speed: SPEED.slow, targets: 'ground', radius: 0.75, ironWill: 0.3 },
      skill: { id: 'sear', name: 'Sear Charge', cost: 2, cd: 15 },
    },

    // ───────────── Dishes ─────────────
    {
      id: 'dumpling_squad', name: 'Dumpling Squad', type: 'dish', cost: 2, icon: '🥟', cuisine: 'ASIAN', roles: ['swarm'],
      ability: 'Swarm ×4.', strong: 'Tanks, tank killers, Siege', weak: 'Splash, Chili Flakes, Pinch of Salt',
      unit: { count: 4, hp: 90, dmg: 45, hit: 1.0, range: 0.4, speed: SPEED.fast, targets: 'ground', radius: 0.32 },
    },
    {
      id: 'egg_guard', name: 'Egg Guard', type: 'dish', cost: 2, icon: '🥚', cuisine: 'HOME', roles: ['tank'],
      ability: 'Taunt: non-Siege enemies within 3 tiles must target it.', strong: 'Pulling hitters off your dishes', weak: 'Siege (ignores taunt), Swarms',
      unit: { hp: 650, dmg: 40, hit: 1.2, range: 0.4, speed: SPEED.medium, targets: 'ground', radius: 0.5, taunt: 3 },
    },
    {
      id: 'jalapeno_popper', name: 'Jalapeño Popper', type: 'dish', cost: 3, icon: '🫑', cuisine: 'MEXICAN', roles: ['ranged'],
      ability: 'Spicy Attacks: hits burn 15 HP/s for 3 s.', strong: 'Airborne, dishes behind a tank', weak: 'Ingredients, Baguette, fast melee',
      unit: { hp: 340, dmg: 85, hit: 1.1, range: 5.5, speed: SPEED.medium, targets: 'both', radius: 0.42, burn: { dps: 15, dur: 3 } },
    },
    {
      id: 'sushi_samurai', name: 'Sushi Samurai', type: 'dish', cost: 3, icon: '🍣', cuisine: 'ASIAN', roles: ['killer'],
      ability: 'Clean Cut: the first hit on each new target deals ×2.5.', strong: 'Tanks, Signatures, Siege', weak: 'Swarms, Airborne',
      unit: { hp: 700, dmg: 150, hit: 1.3, range: 0.5, speed: SPEED.medium, targets: 'ground', radius: 0.45, firstHit: 2.5 },
    },
    {
      id: 'dough_spinner', name: 'Dough Spinner', type: 'dish', cost: 4, icon: '🫓', cuisine: 'ITALIAN', roles: ['splash', 'tank'],
      ability: 'Spin: every attack hits all ground enemies within 1.5 tiles.', strong: 'Swarms, groups of melee', weak: 'Airborne, tank killers',
      unit: { hp: 1100, dmg: 120, hit: 1.4, range: 0.5, speed: SPEED.medium, targets: 'ground', radius: 0.5, spin: 1.5 },
    },
    {
      id: 'cotton_candy', name: 'Cotton Candy Wisps', type: 'dish', cost: 3, icon: '🍭', cuisine: 'AMERICAN', roles: ['air', 'swarm'],
      ability: 'Airborne. Swarm ×3.', strong: 'Ground-only dishes, Siege', weak: 'Splash anti-air, Chili Flakes',
      unit: { count: 3, hp: 120, dmg: 50, hit: 1.0, range: 2, speed: SPEED.fast, targets: 'both', radius: 0.34, air: true },
    },
    {
      id: 'souffle_cloud', name: 'Soufflé Cloud', type: 'dish', cost: 4, icon: '☁️', cuisine: 'FRENCH', roles: ['air', 'splash'],
      ability: 'Airborne. Splash 1.2 tiles.', strong: 'Ground swarms', weak: 'Anti-air (Popper), Ice Cubes',
      unit: { hp: 800, dmg: 110, hit: 1.6, range: 3, speed: SPEED.medium, targets: 'both', radius: 0.5, air: true, splash: 1.2 },
    },
    {
      id: 'roast_turkey', name: 'Roast Turkey', type: 'dish', cost: 5, icon: '🍗', cuisine: 'AMERICAN', roles: ['siege', 'tank'],
      ability: 'Siege: only attacks buildings.', strong: 'Stations, soaking fire for a push', weak: 'Swarms, Sushi Samurai, buildings',
      unit: { hp: 2600, dmg: 140, hit: 1.5, range: 0.5, speed: SPEED.slow, targets: 'buildings', radius: 0.7 },
    },
    {
      id: 'baguette_charger', name: 'Baguette Charger', type: 'dish', cost: 4, icon: '🥖', cuisine: 'FRENCH', roles: ['siege'],
      ability: 'Siege. Hop: jumps over the Pass anywhere.', strong: 'Fast Station damage, punishing a big push', weak: 'Buildings, Swarms, Egg Guard bodies',
      unit: { hp: 1000, dmg: 200, hit: 1.6, range: 0.5, speed: SPEED.veryfast, targets: 'buildings', radius: 0.5, hop: true },
    },
    {
      id: 'meatball_golem', name: 'Meatball Golem', type: 'dish', cost: 6, icon: '🍝', cuisine: 'ITALIAN', roles: ['siege', 'tank'],
      ability: 'Siege. On death: splits into 4 Meatballs (Siege).', strong: 'Slow, unstoppable pushes', weak: 'Swarms + tank killers, a counter-push in the other lane',
      unit: { hp: 2000, dmg: 120, hit: 1.5, range: 0.5, speed: SPEED.slow, targets: 'buildings', radius: 0.75, onDeath: { spawn: { id: 'meatball', count: 4 } } },
    },
    {
      id: 'skewer_grill', name: 'Skewer Grill', type: 'dish', cost: 4, icon: '🍢', cuisine: 'ASIAN', roles: ['building', 'swarm'],
      ability: 'Building (35 s). Spawns a Skewer Soldier now and every 4 s.', strong: 'Siege, slow pushes', weak: 'Flambé, Splash',
      unit: { hp: 900, dmg: 0, hit: 99, range: 0, speed: 0, targets: 'none', radius: 0.7, building: { lifetime: 35, spawn: 'skewer', every: 4 } },
    },
    {
      id: 'pressure_cooker', name: 'Pressure Cooker', type: 'dish', cost: 4, icon: '♨️', cuisine: 'HOME', roles: ['building', 'splash'],
      ability: 'Building turret (30 s), ground only, range 6. Overpressure: bursts for 200 in 2 tiles when it expires or breaks.', strong: 'Siege, ground pushes', weak: 'Airborne, Flambé',
      unit: { hp: 1000, dmg: 110, hit: 1.0, range: 6, speed: 0, targets: 'ground', radius: 0.7, building: { lifetime: 30 }, onDeath: { explode: { dmg: 200, r: 2 } } },
    },

    // ───────────── Cooking Ingredients ─────────────
    {
      id: 'pinch_salt', name: 'Pinch of Salt', type: 'ingredient', cost: 1, icon: '🧂', cuisine: 'HOME', roles: ['spell'],
      ability: 'Hit: 70 damage, slow 35% for 2 s.', strong: 'Finishing swarms, cycling', weak: '—',
      spell: { r: 1.5, dmg: 70, slow: { mult: 0.35, dur: 2 } },
    },
    {
      id: 'chili_flakes', name: 'Chili Flakes', type: 'ingredient', cost: 2, icon: '🌶️', cuisine: 'MEXICAN', roles: ['spell', 'splash'],
      ability: 'Hit: 110 damage, stun 0.5 s. Season: your dishes get Spicy Attacks for 6 s.', strong: 'Swarms, resetting wind-ups', weak: 'Tanks',
      spell: { r: 2.5, dmg: 110, stun: 0.5, season: { spicy: 6 } },
    },
    {
      id: 'olive_oil', name: 'Olive Oil', type: 'ingredient', cost: 2, icon: '🫒', cuisine: 'ITALIAN', roles: ['spell', 'support'],
      ability: 'Hit: slip, slow 50% for 3 s. Season: your dishes get a 200 shield for 5 s.', strong: 'Slowing a push, protecting a fight', weak: '—',
      spell: { r: 2.5, slow: { mult: 0.5, dur: 3 }, season: { shield: 200, shieldDur: 5 } },
    },
    {
      id: 'garlic_cloud', name: 'Garlic Cloud', type: 'ingredient', cost: 2, icon: '🧄', cuisine: 'FRENCH', roles: ['spell'],
      ability: 'Lingers 5 s. Rivals inside are Flustered: −40% attack speed.', strong: 'High-DPS dishes, Signatures', weak: 'Siege walking through it',
      spell: { r: 3, linger: 5, fluster: 0.4 },
    },
    {
      id: 'sugar_rush', name: 'Sugar Rush', type: 'ingredient', cost: 2, icon: '🍬', cuisine: 'AMERICAN', roles: ['spell', 'support'],
      ability: 'Season: your dishes get +35% move and attack speed for 6 s.', strong: 'Winning a fight, rushing a Station', weak: 'Wasted with no dishes there',
      spell: { r: 3, season: { rush: 0.35, rushDur: 6 } },
    },
    {
      id: 'ice_cubes', name: 'Ice Cubes', type: 'ingredient', cost: 3, icon: '🧊', cuisine: 'HOME', roles: ['spell'],
      ability: 'Hit: 60 damage, freeze 2.5 s.', strong: 'Stopping a push, Signature skills', weak: '—',
      spell: { r: 2.5, dmg: 60, freeze: 2.5 },
    },
    {
      id: 'warm_broth', name: 'Warm Broth', type: 'ingredient', cost: 3, icon: '🥣', cuisine: 'FRENCH', roles: ['spell', 'support'],
      ability: 'Season: heals your dishes 360 HP over 2 s.', strong: 'Saving a push from chip damage', weak: 'Burst it cannot outheal',
      spell: { r: 3, season: { heal: 360, healDur: 2 } },
    },
    {
      id: 'flambe', name: 'Flambé', type: 'ingredient', cost: 4, icon: '🔥', cuisine: 'FRENCH', roles: ['spell', 'splash'],
      ability: 'Hit: 420 damage, knocks back 1 tile.', strong: 'Ranged dishes, buildings, clumps', weak: 'Tanks',
      spell: { r: 2.5, dmg: 420, knock: 1 },
    },
  ];

  const BY_ID = {};
  CARDS.forEach(c => { BY_ID[c.id] = c; });

  const STARTER_DECK = ['dumpling_squad', 'egg_guard', 'jalapeno_popper', 'sushi_samurai', 'baguette_charger', 'chili_flakes', 'warm_broth', 'family_omurice'];

  const RIVALS = {
    tony: {
      id: 'tony', name: 'Tony', title: 'street noodle cook', icon: '🍜', color: '#d0473d',
      deck: ['dumpling_squad', 'egg_guard', 'sushi_samurai', 'skewer_grill', 'pinch_salt', 'chili_flakes', 'roast_turkey', 'dragon_ramen'],
      ai: { profile: 'greedy', reaction: 1.2, push: 5, spellValue: 260, mistake: 0.25 },
      specialty: 'ASIAN', weakness: 'FRENCH', hypeRate: 0.85,
      gimmick: 'Tutorial rival: Hype regen ×0.85, slow reactions.',
    },
    rosa: {
      id: 'rosa', name: 'Rosa', title: 'taco truck queen', icon: '🌯', color: '#e0761f',
      deck: ['jalapeno_popper', 'cotton_candy', 'dumpling_squad', 'chili_flakes', 'garlic_cloud', 'olive_oil', 'baguette_charger', 'volcano_burrito'],
      ai: { profile: 'trickster', reaction: 0.9, push: 6, spellValue: 200, mistake: 0.15 },
      specialty: 'MEXICAN', weakness: 'ASIAN', hypeRate: 1.0, spellDiscountEvery: 20,
      gimmick: 'Her next Ingredient costs 1 less every 20 s.',
    },
    marco: {
      id: 'marco', name: 'Marco', title: 'pizza showman', icon: '🍕', color: '#c03a7a',
      deck: ['dough_spinner', 'meatball_golem', 'jalapeno_popper', 'sugar_rush', 'flambe', 'egg_guard', 'cotton_candy', 'showtime_pizza'],
      ai: { profile: 'showman', reaction: 0.8, push: 9, spellValue: 300, mistake: 0.1 },
      specialty: 'ITALIAN', weakness: 'AMERICAN', hypeRate: 1.0, showtime: true,
      gimmick: 'Showtime: saves to 9+ Hype for a big push; a spotlight telegraphs the lane 2 s before it.',
    },
    elodie: {
      id: 'elodie', name: 'Élodie', title: 'rival pâtissière (Elite)', icon: '🍰', color: '#7a5bd0',
      deck: ['souffle_cloud', 'baguette_charger', 'pressure_cooker', 'sushi_samurai', 'ice_cubes', 'warm_broth', 'pinch_salt', 'mille_feuille'],
      ai: { profile: 'patient', reaction: 0.6, push: 7, spellValue: 220, mistake: 0.05 },
      specialty: 'FRENCH', weakness: 'MEXICAN', hypeRate: 1.0, stationHp: 1.15, studiesAfter: 2,
      gimmick: 'Stations +15% HP. After 2 Weakness dishes hit her buildings, the Weakness is Studied (off).',
    },
    bruno: {
      id: 'bruno', name: '"Iron" Bruno', title: 'butcher-turned-grill master (Boss)', icon: '🥩', color: '#8a2b22',
      deck: ['roast_turkey', 'dough_spinner', 'jalapeno_popper', 'dumpling_squad', 'flambe', 'olive_oil', 'pressure_cooker', 'iron_tomahawk'],
      ai: { profile: 'boss', reaction: 0.55, push: 7, spellValue: 220, mistake: 0.05 },
      specialty: 'AMERICAN', weakness: 'ITALIAN', weakness2: 'FRENCH', hypeRate: 1.0, chefHp: 3400, phase2Rate: 1.4, grillFlare: 30,
      gimmick: 'Chef 3400 HP. Phase 2 (Chef ≤ 50%): Hype ×1.4, Weakness switches to FRENCH. Grill Flare hits a lane every 30 s.',
    },
  };

  function validateDeck(ids) {
    const errors = [];
    if (ids.length !== 8) errors.push('A deck needs exactly 8 cards (' + ids.length + '/8).');
    if (new Set(ids).size !== ids.length) errors.push('No duplicate cards.');
    const sigs = ids.filter(id => BY_ID[id] && BY_ID[id].type === 'signature').length;
    if (sigs > 1) errors.push('Max 1 Signature Dish.');
    ids.forEach(id => { if (!BY_ID[id]) errors.push('Unknown card: ' + id); });
    return errors;
  }

  function canHitAir(card) {
    if (card.type === 'ingredient') return !!(card.spell.dmg || card.spell.freeze || card.spell.fluster);
    return card.unit.targets === 'both';
  }

  return { SPEED, ROLES, CUISINES, TOKENS, CARDS, BY_ID, STARTER_DECK, RIVALS, validateDeck, canHitAir };
})();
