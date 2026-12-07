// Headless AI-vs-AI smoke test: node docs/archive/prototype_realtime/sim.mjs [runsPerRival] [stations] [showdown|rush]
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
const dir = fileURLToPath(new URL('.', import.meta.url));
globalThis.window = globalThis;
for (const f of ['cards.js', 'engine.js', 'rush.js']) new Function(readFileSync(dir + f, 'utf8'))();
const K = globalThis.KC;
const runs = +(process.argv[2] || 10);
const mode = process.argv[4] || 'showdown';
const stations = +(process.argv[3] || (mode === 'rush' ? 3 : 2));
const make = mode === 'rush' ? globalThis.KR.createDuel : globalThis.KCEngine.createDuel;
console.log(`mode ${mode}, ${stations} stations, ${runs} runs per rival (player = AI with the starter deck)`);
for (const rid of Object.keys(K.RIVALS)) {
  const res = { win: 0, lose: 0, draw: 0, t: 0, ko: 0, cards: [0, 0], conf: [0, 0], extra: [0, 0] };
  for (let s = 1; s <= runs; s++) {
    const G = make({ seed: s * 7919, rival: rid, deck: K.STARTER_DECK, playerAi: true, stations });
    let guard = 0;
    while (G.phase !== 'over' && guard++ < 60 * 400) { G.step(1 / 60); G.events.length = 0; }
    if (G.winner === 0) res.win++; else if (G.winner === 1) res.lose++; else res.draw++;
    if (G.reason === 'Confidence KO') res.ko++;
    res.t += G.t;
    for (const i of [0, 1]) {
      const st = G.sides[i].stats;
      res.cards[i] += st.cards; res.conf[i] += G.sides[i].conf / G.sides[i].confMax;
      res.extra[i] += mode === 'rush' ? st.spoiled : st.sabotage;
    }
  }
  const f = (a, k = 1) => a.map(x => (x / runs * k).toFixed(0)).join('/');
  console.log(`${rid.padEnd(7)} W${res.win} L${res.lose} D${res.draw} KO ${res.ko}/${runs} avg ${(res.t / runs).toFixed(0)}s cards ${f(res.cards)} conf% ${f(res.conf, 100)} ${mode === 'rush' ? 'spoiled' : 'sabotage'} ${f(res.extra)}`);
}
