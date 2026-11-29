// Headless AI-vs-AI smoke test: node prototype/realtime/sim.mjs [runsPerRival]
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
const dir = fileURLToPath(new URL('.', import.meta.url));
globalThis.window = globalThis;
new Function(readFileSync(dir + 'cards.js', 'utf8'))();
new Function(readFileSync(dir + 'engine.js', 'utf8'))();
const K = globalThis.KC, E = globalThis.KCEngine;
const runs = +(process.argv[2] || 10);
const stations = +(process.argv[3] || 2);
for (const rid of Object.keys(K.RIVALS)) {
  const res = { win: 0, lose: 0, draw: 0, t: 0, ko: 0, cards: [0, 0], recipes: 0, sab: 0, conf: [0, 0] };
  for (let s = 1; s <= runs; s++) {
    const G = E.createDuel({ seed: s * 7919, rival: rid, deck: K.STARTER_DECK, playerAi: true, stations });
    let guard = 0;
    while (G.phase !== 'over' && guard++ < 60 * 400) { G.step(1 / 60); G.events.length = 0; }
    if (G.winner === 0) res.win++; else if (G.winner === 1) res.lose++; else res.draw++;
    if (G.reason === 'Confidence KO') res.ko++;
    res.t += G.t; res.recipes += G.sides[0].stats.recipes + G.sides[1].stats.recipes;
    res.sab += G.sides[0].stats.sabotage + G.sides[1].stats.sabotage;
    for (const i of [0, 1]) { res.cards[i] += G.sides[i].stats.cards; res.conf[i] += G.sides[i].conf / G.sides[i].confMax; }
  }
  console.log(`${rid.padEnd(7)} W${res.win} L${res.lose} D${res.draw} KO ${res.ko}/${runs} avg ${(res.t / runs).toFixed(0)}s cards ${(res.cards[0] / runs).toFixed(0)}/${(res.cards[1] / runs).toFixed(0)} conf% ${(res.conf[0] / runs * 100).toFixed(0)}/${(res.conf[1] / runs * 100).toFixed(0)} recipes ${(res.recipes / runs).toFixed(1)} sabotage ${(res.sab / runs).toFixed(1)}`);
}
