// FINALE — Realtime Table Showdown prototype: shared card data.
// Source of truth for card numbers until the Godot port (see REALTIME_DUEL.md §6).
// Plain script (no modules) so the pages work straight from file://.
// Units: fresh = Freshness (HP), dmg = damage per aroma attack, hit = seconds between attacks,
// cook = seconds under the cloche, cool = share of max Freshness lost per second once plated.

window.KC = (function () {
  const RULES = {
    stations: 2,          // Stations per chef (URL #stations=3 to try three)
    confidence: 2000,     // both chefs (Bruno overrides)
    hypeMax: 10, hypeStart: 5, hypeEvery: 2.8,
    duration: 180, rushAt: 120, rushMult: 2, overtime: 60, overtimeMult: 3,
    cool: 0.015,          // default cooling (1.5% of max Freshness per second)
    cloche: 0.5,          // aroma damage to a dish that is still cooking
    edge: 1.5, disadvantage: 0.75, weakness: 1.25,
    salted: 0.65, spiced: 1.2, spreadSplash: 0.5,
    recipeExtraCook: 0.5,
    outTasted: 0.15,      // a plate eaten by the rival (not cooled) costs its chef this share of its max Freshness in Confidence
  };

  // Spicy › Rich › Fresh › Spicy
  const FLAVORS = {
    spicy: { icon: '🌶', label: 'Spicy', color: '#e2463a', beats: 'rich' },
    rich:  { icon: '🧈', label: 'Rich',  color: '#e0a526', beats: 'fresh' },
    fresh: { icon: '🌿', label: 'Fresh', color: '#3fb56a', beats: 'spicy' },
  };
  function flavorMult(att, def) {
    if (!att || !def || att === def) return 1;
    if (FLAVORS[att].beats === def) return RULES.edge;
    if (FLAVORS[def].beats === att) return RULES.disadvantage;
    return 1;
  }

  const STYLES = {
    front:   { icon: '🎯', label: 'Front',   tip: 'Hits the plate across. Empty Station across: hits Confidence.' },
    spread:  { icon: '💥', label: 'Spread',  tip: 'Hits its target and 50% to every other rival plate. Beats Platters.' },
    bold:    { icon: '🔥', label: 'Bold',    tip: 'Ignores plates, hits Confidence directly. Stopped by a Comfort Guard.' },
    comfort: { icon: '🛡', label: 'Comfort', tip: 'Huge Freshness. Guard: takes every Bold hit aimed at its chef.' },
    platter: { icon: '🥟', label: 'Platter', tip: 'Fills every empty Station of yours with small plates. Weak to Spread.' },
  };

  const TARGETS = {
    own:          'one of your dishes',
    rival:        'a rival dish',
    rivalStation: 'a rival Station (plate or empty)',
    rivalTable:   'the whole rival table',
  };

  const CUISINES = {
    HOME: '🏡 Home', ASIAN: '🥢 Asian', MEXICAN: '🌮 Mexican', ITALIAN: '🍝 Italian',
    FRENCH: '🥐 French', AMERICAN: '🍔 American',
  };

  // Dishes that only exist through recipes or skills (not deck cards).
  const RECIPES = {
    fried_rice:  { id: 'fried_rice', name: 'Golden Fried Rice', type: 'dish', cost: 2, icon: '🍛', cuisine: 'ASIAN', flavor: 'rich', style: 'spread', fresh: 700, dmg: 55, hit: 1.4, cook: 2.5, ability: 'Recipe result (Plain Rice + Egg).' },
    spicy_taco:  { id: 'spicy_taco', name: 'Spicy Taco', type: 'dish', cost: 2, icon: '🌮', cuisine: 'MEXICAN', flavor: 'spicy', style: 'bold', fresh: 450, dmg: 70, hit: 1.6, cook: 2, ability: 'Recipe result (Tortilla + Chili Flakes).' },
    noodle_soup: { id: 'noodle_soup', name: 'Noodle Soup', type: 'dish', cost: 3, icon: '🍲', cuisine: 'ASIAN', flavor: 'rich', style: 'comfort', fresh: 1200, dmg: 45, hit: 1.6, cook: 3, ability: 'Recipe result (Fresh Noodles + Warm Broth).' },
    dumpling:    { id: 'dumpling', name: 'Dumpling', type: 'dish', cost: 1, icon: '🥟', cuisine: 'ASIAN', flavor: 'fresh', style: 'platter', fresh: 220, dmg: 30, hit: 1.0, cook: 1.5, cool: 0.03, ability: 'Part of a Dim Sum Basket.' },
    pizza_slice: { id: 'pizza_slice', name: 'Pizza Slice', type: 'dish', cost: 1, icon: '🍕', cuisine: 'ITALIAN', flavor: 'rich', style: 'front', fresh: 300, dmg: 40, hit: 1.2, cook: 0, cool: 0.03, ability: 'Served by Showtime Pizza.' },
  };

  const CARDS = [
    // ───────────── Signature Dishes (max 1 per deck) ─────────────
    { id: 'family_omurice', name: 'Family Omurice', type: 'signature', owner: 'Apis', cost: 6, icon: '🍳', cuisine: 'HOME',
      flavor: 'rich', style: 'comfort', fresh: 1500, dmg: 55, hit: 1.5, cook: 6, homeCooking: true, plated: 'golden_blanket',
      ability: 'Home Cooking: your other plates cool 50% slower. Guard.',
      skillText: 'Golden Blanket (plated): all your plates +250 Freshness and are cleansed.',
      strong: 'Bold pressure, long fights', weak: 'Spicy Spread, Sushi Platter' },
    { id: 'dragon_ramen', name: 'Dragon Ramen', type: 'signature', owner: 'Tony', cost: 6, icon: '🍜', cuisine: 'ASIAN',
      flavor: 'spicy', style: 'spread', fresh: 1000, dmg: 70, hit: 1.6, cook: 6, spreadFull: true, plated: 'dragon_breath',
      ability: 'Its spread hits the other plates for 100% (not 50%).',
      skillText: 'Dragon Breath (plated): 150 to every rival plate.',
      strong: 'Platters, Rich plates', weak: 'Fresh plates across, Ice while it cooks' },
    { id: 'volcano_burrito', name: 'Volcano Burrito', type: 'signature', owner: 'Rosa', cost: 5, icon: '🌯', cuisine: 'MEXICAN',
      flavor: 'spicy', style: 'front', fresh: 950, dmg: 110, hit: 1.8, cook: 5, lastBite: 250, plated: 'salsa',
      ability: 'Last Bite: when cleared, erupts for 250 to the plate across (Confidence if empty).',
      skillText: 'Salsa (plated): Burns the plate across (50/s for 4 s).',
      strong: 'Rich tanks across', weak: 'Fresh plates, Over-Salt' },
    { id: 'showtime_pizza', name: 'Showtime Pizza', type: 'signature', owner: 'Marco', cost: 6, icon: '🍕', cuisine: 'ITALIAN',
      flavor: 'rich', style: 'front', fresh: 1100, dmg: 85, hit: 1.6, cook: 6, encore: true, plated: 'slice_party',
      ability: 'Encore: +25% damage while you have another plate.',
      skillText: 'Slice Party (plated): fills your empty Stations with Pizza Slices.',
      strong: 'Fresh plates, open tables', weak: 'Spicy Spread (hits all the slices)' },
    { id: 'mille_feuille', name: 'Mille-Feuille Knight', type: 'signature', owner: 'Élodie', cost: 6, icon: '🍰', cuisine: 'FRENCH',
      flavor: 'fresh', style: 'comfort', fresh: 1300, dmg: 60, hit: 1.4, cook: 6, layersCap: 90, plated: 'chill_glaze',
      ability: 'Layers: takes at most 90 per hit. Guard.',
      skillText: 'Chill Glaze (plated): freezes every rival dish that is still cooking for 2 s.',
      strong: 'Big single hits (Sushi, Flambé, Bold)', weak: 'Many small hits, Rich plates across' },
    { id: 'iron_tomahawk', name: 'Iron Tomahawk', type: 'signature', owner: 'Bruno', cost: 7, icon: '🥩', cuisine: 'AMERICAN',
      flavor: 'rich', style: 'bold', fresh: 1400, dmg: 140, hit: 2.2, cook: 7, ironWill: true, plated: 'searing_slam',
      ability: 'Iron Will: cannot be frozen or salted.',
      skillText: 'Searing Slam (plated): 200 to the plate across (100 to Confidence if empty).',
      strong: 'Tables without a Guard', weak: 'Comfort Guard, Flambé while it cooks' },

    // ───────────── Dishes ─────────────
    { id: 'dim_sum', name: 'Dim Sum Basket', type: 'dish', cost: 2, icon: '🥟', cuisine: 'ASIAN',
      flavor: 'fresh', style: 'platter', fresh: 220, dmg: 30, hit: 1.0, cook: 1.5, cool: 0.03, platter: 'dumpling',
      ability: 'Fills every empty Station of yours with a Dumpling plate.',
      strong: 'Single big hitters, holding the table', weak: 'Spread dishes' },
    { id: 'plain_rice', name: 'Plain Rice', type: 'dish', cost: 2, icon: '🍚', cuisine: 'HOME',
      flavor: 'rich', style: 'front', fresh: 450, dmg: 40, hit: 1.5, cook: 2.5, recipe: { with: 'egg', into: 'fried_rice' },
      ability: 'Recipe: add 🥚 Egg while it cooks → Golden Fried Rice (Spread).',
      strong: 'Fresh plates', weak: 'Spicy plates' },
    { id: 'tortilla', name: 'Tortilla Wrap', type: 'dish', cost: 2, icon: '🥙', cuisine: 'MEXICAN',
      flavor: 'fresh', style: 'front', fresh: 400, dmg: 45, hit: 1.4, cook: 2, recipe: { with: 'chili_flakes', into: 'spicy_taco' },
      ability: 'Recipe: add 🌶 Chili Flakes while it cooks → Spicy Taco (Bold).',
      strong: 'Spicy plates', weak: 'Rich plates' },
    { id: 'jalapeno_popper', name: 'Jalapeño Popper', type: 'dish', cost: 2, icon: '🧆', cuisine: 'MEXICAN',
      flavor: 'spicy', style: 'front', fresh: 300, dmg: 50, hit: 1.2, cook: 1.5, plated: 'pop',
      ability: 'Fast and fragile.', skillText: 'Pop! (plated): 80 to the plate across.',
      strong: 'Rich plates, finishing hurt plates', weak: 'Fresh plates, Spread' },
    { id: 'garden_salad', name: 'Garden Salad', type: 'dish', cost: 2, icon: '🥗', cuisine: 'HOME',
      flavor: 'fresh', style: 'comfort', fresh: 650, dmg: 25, hit: 1.5, cook: 1.5, crisp: true,
      ability: 'Cheap Guard. Crisp: immune to Burn.',
      strong: 'Bold dishes, Spicy plates', weak: 'Rich plates, Spread' },
    { id: 'fresh_noodles', name: 'Fresh Noodles', type: 'dish', cost: 3, icon: '🍝', cuisine: 'ASIAN',
      flavor: 'fresh', style: 'front', fresh: 600, dmg: 55, hit: 1.5, cook: 3, recipe: { with: 'warm_broth', into: 'noodle_soup' },
      ability: 'Recipe: add 🥣 Warm Broth while it cooks → Noodle Soup (Comfort).',
      strong: 'Spicy plates', weak: 'Rich plates' },
    { id: 'hot_wings', name: 'Hot Wings', type: 'dish', cost: 3, icon: '🍗', cuisine: 'AMERICAN',
      flavor: 'spicy', style: 'bold', fresh: 380, dmg: 60, hit: 1.5, cook: 2.5, cool: 0.025,
      ability: 'Bold pressure. Cools fast (2.5%/s).',
      strong: 'Tables without a Guard', weak: 'Comfort Guard, Ice, Over-Salt' },
    { id: 'creme_brulee', name: 'Crème Brûlée', type: 'dish', cost: 3, icon: '🍮', cuisine: 'FRENCH',
      flavor: 'rich', style: 'front', fresh: 500, dmg: 55, hit: 1.5, cook: 2.5, shell: true,
      ability: 'Caramel Shell: the first hit it takes is blocked.',
      strong: 'Fresh plates, Pop!', weak: 'Spicy plates' },
    { id: 'sushi_platter', name: 'Sushi Platter', type: 'dish', cost: 4, icon: '🍣', cuisine: 'ASIAN',
      flavor: 'fresh', style: 'front', fresh: 600, dmg: 130, hit: 2.0, cook: 3, cleanCut: 800,
      ability: 'Clean Cut: ×2 damage to plates above 800 Freshness (tank killer).',
      strong: 'Comfort tanks, Signatures', weak: 'Dim Sum, Rich plates' },
    { id: 'pumpkin_soup', name: 'Pumpkin Soup', type: 'dish', cost: 4, icon: '🎃', cuisine: 'HOME',
      flavor: 'rich', style: 'comfort', fresh: 1250, dmg: 35, hit: 1.6, cook: 3.5, cool: 0.0075,
      ability: 'Guard. Hearty: cools at half speed.',
      strong: 'Bold dishes, Fresh plates', weak: 'Sushi Platter, Spicy plates' },
    { id: 'baked_ziti', name: 'Baked Ziti', type: 'dish', cost: 4, icon: '🥘', cuisine: 'ITALIAN',
      flavor: 'rich', style: 'spread', fresh: 700, dmg: 50, hit: 1.6, cook: 4, crispyEdges: 1.3,
      ability: 'Crispy Edges: +30% damage to dishes that are still cooking.',
      strong: 'Platters, fresh drops', weak: 'Spicy plates, Sushi' },
    { id: 'hot_pot', name: 'Hot Pot', type: 'dish', cost: 5, icon: '🍲', cuisine: 'ASIAN',
      flavor: 'spicy', style: 'spread', fresh: 850, dmg: 60, hit: 1.8, cook: 4.5, simmer: true,
      ability: 'Simmer: its spread also Burns (30/s for 3 s).',
      strong: 'Platters, Rich tables', weak: 'Fresh plates across, Ice while it cooks' },
    { id: 'bbq_ribs', name: 'BBQ Ribs', type: 'dish', cost: 5, icon: '🍖', cuisine: 'AMERICAN',
      flavor: 'rich', style: 'bold', fresh: 800, dmg: 95, hit: 2.0, cook: 5, smoky: true,
      ability: 'Smoky: the first Ice on it is ignored.',
      strong: 'Tables without a Guard', weak: 'Comfort Guard, Flambé while it cooks' },

    // ───────────── Cooking Ingredients ─────────────
    { id: 'egg', name: 'Egg', type: 'ingredient', cost: 1, icon: '🥚', cuisine: 'HOME', target: 'own',
      ability: '+120 Freshness. Recipe: Plain Rice → Golden Fried Rice.', strong: 'Patching a plate, recipes', weak: '—' },
    { id: 'over_salt', name: 'Over-Salt', type: 'ingredient', cost: 1, icon: '🧂', cuisine: 'HOME', target: 'rival', sabotage: true,
      ability: 'Salted: output ×0.65 for 10 s. On a dish still cooking: for its whole life.', strong: 'Big hitters while they cook', weak: "Iron Will, Chef's Pride" },
    { id: 'ice_cubes', name: 'Ice Cubes', type: 'ingredient', cost: 2, icon: '🧊', cuisine: 'HOME', target: 'rival', sabotage: true,
      ability: 'Frozen 3 s: no attack, no cooking, no cooling.', strong: 'Delaying a Signature, stopping a Bold hit', weak: 'Smoky, Iron Will' },
    { id: 'chili_flakes', name: 'Chili Flakes', type: 'ingredient', cost: 2, icon: '🌶', cuisine: 'HOME', target: 'own',
      ability: 'Your dish turns Spicy and is Spiced (×1.2) for 12 s. Recipe: Tortilla → Spicy Taco.', strong: 'Flipping a flavor matchup', weak: 'Fresh plates afterwards' },
    { id: 'sugar_rush', name: 'Sugar Rush', type: 'ingredient', cost: 2, icon: '🍬', cuisine: 'HOME', target: 'own',
      ability: 'Cooking: −2.5 s. Plated: attacks 50% faster for 6 s.', strong: 'Rushing a Signature out of danger', weak: '—' },
    { id: 'warm_broth', name: 'Warm Broth', type: 'ingredient', cost: 2, icon: '🥣', cuisine: 'HOME', target: 'own',
      ability: '+300 Freshness, +100 to your other plates. Recipe: Fresh Noodles → Noodle Soup.', strong: 'Saving a plate, recipes', weak: '—' },
    { id: 'garlic', name: 'Garlic Cloud', type: 'ingredient', cost: 3, icon: '🧄', cuisine: 'HOME', target: 'rivalTable', sabotage: true,
      ability: 'All rival dishes attack and cook 40% slower for 6 s.', strong: 'A full rival table', weak: 'An empty table' },
    { id: 'flambe', name: 'Flambé', type: 'ingredient', cost: 4, icon: '🔥', cuisine: 'HOME', target: 'rivalStation', sabotage: true,
      ability: '320 to that plate. Empty Station: 100 to Confidence.', strong: 'Finishing a cooking dish, chip damage', weak: 'Layers, Caramel Shell' },
  ];

  const BY_ID = {};
  CARDS.forEach(c => { BY_ID[c.id] = c; });
  Object.values(RECIPES).forEach(c => { c.recipeResult = true; });

  const STARTER_DECK = ['dim_sum', 'plain_rice', 'egg', 'hot_wings', 'pumpkin_soup', 'sushi_platter', 'over_salt', 'family_omurice'];
  const RUN_START = [...STARTER_DECK, 'jalapeno_popper', 'warm_broth'];

  const RIVALS = {
    tony: {
      id: 'tony', name: 'Tony', title: 'street noodle cook', icon: '🍜', color: '#d0473d',
      deck: ['dim_sum', 'fresh_noodles', 'warm_broth', 'jalapeno_popper', 'garden_salad', 'sushi_platter', 'over_salt', 'dragon_ramen'],
      ai: { profile: 'greedy', reaction: 1.2, push: 6, mistake: 0.3 },
      specialty: 'ASIAN', weakness: 'FRENCH', hypeRate: 0.85,
      gimmick: 'Tutorial rival: Hype regen ×0.85, slow reactions.',
    },
    rosa: {
      id: 'rosa', name: 'Rosa', title: 'taco truck queen', icon: '🌯', color: '#e0761f',
      deck: ['tortilla', 'chili_flakes', 'jalapeno_popper', 'hot_wings', 'hot_pot', 'ice_cubes', 'over_salt', 'volcano_burrito'],
      ai: { profile: 'trickster', reaction: 0.9, push: 6, mistake: 0.18 },
      specialty: 'MEXICAN', weakness: 'ASIAN', hypeRate: 1.0, spellDiscountEvery: 20,
      gimmick: 'Every 20 s her next Ingredient costs 1 less.',
    },
    marco: {
      id: 'marco', name: 'Marco', title: 'pizza showman', icon: '🍕', color: '#c03a7a',
      deck: ['plain_rice', 'egg', 'baked_ziti', 'creme_brulee', 'sugar_rush', 'bbq_ribs', 'flambe', 'showtime_pizza'],
      ai: { profile: 'showman', reaction: 0.8, push: 9, mistake: 0.12 },
      specialty: 'ITALIAN', weakness: 'AMERICAN', hypeRate: 1.0, showtime: true,
      gimmick: 'Showtime: saves to 9 Hype, then plays two dishes back to back (a spotlight warns 2 s ahead).',
    },
    elodie: {
      id: 'elodie', name: 'Élodie', title: 'rival pâtissière (Elite)', icon: '🍰', color: '#7a5bd0',
      deck: ['baked_ziti', 'pumpkin_soup', 'creme_brulee', 'sushi_platter', 'ice_cubes', 'flambe', 'warm_broth', 'mille_feuille'],
      ai: { profile: 'patient', reaction: 0.65, push: 7, mistake: 0.06 },
      specialty: 'FRENCH', weakness: 'MEXICAN', hypeRate: 1.0, freshMult: 1.15, studiesAfter: 2,
      gimmick: 'Her plates +15% Freshness. After 2 Weakness-cuisine hits, the Weakness is Studied (off).',
    },
    bruno: {
      id: 'bruno', name: '"Iron" Bruno', title: 'butcher-turned-grill master (Boss)', icon: '🥩', color: '#8a2b22',
      deck: ['hot_wings', 'bbq_ribs', 'pumpkin_soup', 'dim_sum', 'flambe', 'sugar_rush', 'over_salt', 'iron_tomahawk'],
      ai: { profile: 'boss', reaction: 0.5, push: 7, mistake: 0.05 },
      specialty: 'AMERICAN', weakness: 'ITALIAN', weakness2: 'FRENCH', hypeRate: 1.0, confidence: 2800, phase2Rate: 1.4, grillFlare: 30,
      gimmick: '2800 Confidence. Phase 2 (≤ 50%): Hype ×1.4, Weakness → French. Grill Flare: 150 to a random plate of yours every 30 s.',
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

  function isDish(c) { return c.type === 'dish' || c.type === 'signature'; }
  function dps(c) { return c.dmg && c.hit ? c.dmg / c.hit : 0; }

  return { RULES, FLAVORS, STYLES, TARGETS, CUISINES, CARDS, BY_ID, RECIPES, STARTER_DECK, RUN_START, RIVALS,
    validateDeck, flavorMult, isDish, dps };
})();
