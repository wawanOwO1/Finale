// Cuts the trailer: reads the recorded shots (<raw>/<shot>.avi + .log with MARK lines), lays the
// captions and the battle song over them and writes the MP4. Every length is in beats of the song
// (128 BPM), so every cut lands on the beat. Edit CUTS to change the trailer; the shots need no new
// recording for that. Run through make_trailer.sh, or: node cut.mjs <raw dir> <captions dir> <song> <out.mp4>
import { execFileSync } from 'node:child_process';
import { readFileSync, existsSync } from 'node:fs';

const [raw, caps, song, out] = process.argv.slice(2);
const BEAT = 60 / 128, FPS = 60;
// Bars start at 0.1 s in the song; a bar is 4 beats.
const bar = (n) => 0.1 + n * 4 * BEAT;

const marks = {};
const at = (shot, mark) => {
  marks[shot] ??= Object.fromEntries([...readFileSync(`${raw}/${shot}.log`, 'utf8').matchAll(/MARK (\S+) ([\d.]+)/g)]
    .map((m) => [m[1], +m[2]]));
  if (!(mark in marks[shot])) throw new Error(`no mark ${mark} in ${shot}`);
  return marks[shot][mark];
};

// [shot, mark, seconds from the mark, beats long, options]
// cap: caption file; y: its top edge; vol: sound level of the shot; fadeIn/fadeOut: seconds from/to black.
const LOW = 830, TOP = 205;
const CUTS = [
  // The hook: the hit lands on beat 5.
  ['serve', 'hit_enemy_492', -5 * BEAT, 7, { vol: 0.9 }],
  ['vs', 'vs_bruno', 0.12, 3, {}],
  ['signature', 'cutin', -0.02, 2, { vol: 0.7 }],
  ['cards', 'card_duel', 0, 4, {}],
  // The duel.
  ['stack', 'drag_bread1', -0.1, 6, { cap: 'stack', y: TOP }],
  ['stack', 'drag_bread1', -0.1 + 6 * BEAT, 2, { cap: 'chain', y: TOP }],
  ['serve', 'serve', 1.2, 9, { cap: 'multiply', y: LOW }],
  ['cards', 'card_greedy', 0, 4, {}],
  ['burn', 'burn', 0.05, 5, {}],
  ['burn', 'burn', 0.05 + 5 * BEAT, 4, { cap: 'burn', y: LOW }],
  // What is in it.
  ['vs', 'vs_rosa', 0.12, 2, { cap: 'rivals', y: LOW, hold: true }],
  ['vs', 'vs_marco', 0.12, 2, { cap: 'rivals', y: LOW, still: true }],
  ['vs', 'vs_elodie', 0.12, 2, { cap: 'rivals', y: LOW, still: true }],
  ['flow', 'flow', 0.1, 3, { cap: 'flow', y: LOW }],
  ['market', 'buy', 0, 5, { cap: 'deck', y: LOW }],
  ['town', 'books', 0.3, 3, { cap: 'books', y: LOW }],
  ['town', 'kitchens', 0.2, 3, { cap: 'kitchens', y: LOW }],
  ['town', 'bracket', 0.3, 3, { cap: 'season', y: LOW }],
  ['town', 'ante', 0.3, 3, { cap: 'gauntlet', y: LOW }],
  // The climax.
  ['cards', 'card_serve', 0, 4, {}],
  ['signature', 'cutin', -3 * BEAT, 11, { fadeOut: 0.25 }],
  // FINALE.
  ['cards', 'finale', -2 * BEAT, 24, { fadeOut: 0.8, fadeIn: 0.01 }],
];

const inputs = [], vf = [], labels = [];
let beats = 0;
const frames = (b) => Math.round(b * BEAT * FPS);
const input = (...a) => inputs.push(...a) && inputs.filter((x) => x === '-i').length - 1;
const starts = [];
for (const [shot, mark, off, len, o] of CUTS) {
  const n = frames(beats + len) - frames(beats), dur = n / FPS;
  const ss = Math.max(0, Math.round((at(shot, mark) + off) * FPS) / FPS);
  const i = input('-ss', ss.toFixed(4), '-t', (dur + 0.2).toFixed(4), '-i', `${raw}/${shot}.avi`);
  const k = labels.length;
  let chain = `[${i}:v]fps=${FPS},scale=1920:1080:flags=neighbor,setsar=1,trim=end_frame=${n},setpts=PTS-STARTPTS`;
  if (o.cap) {
    const file = `${caps}/cap_${o.cap}.png`;
    if (!existsSync(file)) throw new Error(file);
    const c = input('-loop', '1', '-framerate', String(FPS), '-t', dur.toFixed(4), '-i', file);
    // In from the left in 0.15 s, out to the right in the last 0.12 s.
    const slideIn = o.still ? '0' : `if(lt(t,0.15),-1920*pow(1-t/0.15,3),0)`;
    const slideOut = o.hold || o.still ? '0' : `if(gt(t,${(dur - 0.12).toFixed(3)}),1920*pow((t-${(dur - 0.12).toFixed(3)})/0.12,2),0)`;
    chain += `[b${k}];[b${k}][${c}:v]overlay=x='${slideIn}+${slideOut}':y=${o.y}:eval=frame:shortest=0:eof_action=repeat,trim=end_frame=${n}`;
  }
  if (o.fadeIn) chain += `,fade=t=in:d=${o.fadeIn}`;
  if (o.fadeOut) chain += `,fade=t=out:st=${(dur - o.fadeOut).toFixed(3)}:d=${o.fadeOut}`;
  vf.push(`${chain},format=yuv420p[v${k}]`);
  vf.push(`[${i}:a]aresample=48000,aformat=channel_layouts=stereo,atrim=end=${dur.toFixed(5)},asetpts=PTS-STARTPTS,` +
    `volume=${o.vol ?? 0.85},afade=t=in:d=0.01,afade=t=out:st=${(dur - 0.03).toFixed(4)}:d=0.03,apad=whole_dur=${dur.toFixed(5)},atrim=end=${dur.toFixed(5)}[a${k}]`);
  labels.push(`[v${k}][a${k}]`);
  starts.push([beats, (frames(beats) / FPS).toFixed(2), shot, mark, o.cap ?? '']);
  beats += len;
}
const total = frames(beats) / FPS;
const first = CUTS.length - 1; // FINALE
const climaxBeat = starts[first - 2][0], finaleBeat = starts[first][0];

// Music: three pieces of the battle song, each from a bar line. The climax takes a loud part; the song stops
// dead for the black frame before FINALE, then its own last bars end the trailer.
const piece = (from, startBeat, endBeat, name, fadeOut = 0.02) => {
  const len = (endBeat - startBeat) * BEAT;
  const i = input('-i', song);
  vf.push(`[${i}:a]aresample=48000,aformat=channel_layouts=stereo,atrim=${from.toFixed(4)}:${(from + len).toFixed(4)},asetpts=PTS-STARTPTS,afade=t=in:d=0.008,afade=t=out:st=${(len - fadeOut).toFixed(4)}:d=${fadeOut},` +
    `adelay=${Math.round(startBeat * BEAT * 1000)}:all=1[${name}]`);
};
piece(bar(20), 0, climaxBeat, 'm0');
piece(bar(45), climaxBeat, finaleBeat, 'm1', 0.3);
// The logo slams 3 beats after the mark (2 beats of black first); the last 19 beats are the song's ending.
piece(bar(72), finaleBeat + 5, beats, 'm2', 0.4);

vf.push(`${labels.join('')}concat=n=${CUTS.length}:v=1:a=1[v][sfx0]`);
// TRAILER_STEM=<file.wav>: also write the game sound alone (no song), to check what the shots bring in.
const stem = process.env.TRAILER_STEM;
vf.push(stem ? '[sfx0]asplit=2[sfx][stem]' : '[sfx0]anull[sfx]');
vf.push(`[m0][m1][m2]amix=inputs=3:normalize=0,volume=0.62[mus]`);
vf.push(`[mus][sfx]amix=inputs=2:normalize=0:duration=longest,loudnorm=I=-15:TP=-1.5:LRA=11,aresample=48000,atrim=end=${total.toFixed(4)}[a]`);
for (const s of starts) console.log(`beat ${String(s[0]).padStart(3)}  ${s[1].padStart(6)} s  ${s[2]} ${s[3]}  ${s[4]}`);
console.log(`total ${beats} beats, ${total.toFixed(2)} s`);
execFileSync('ffmpeg', ['-y', '-v', 'error', ...inputs, '-filter_complex', vf.join(';'), '-map', '[v]', '-map', '[a]',
  '-c:v', 'libx264', '-preset', 'slow', '-crf', '17', '-pix_fmt', 'yuv420p', '-color_range', 'tv', '-c:a', 'aac', '-b:a', '256k', '-movflags', '+faststart', out,
  ...(stem ? ['-map', '[stem]', stem] : [])],
  { stdio: 'inherit' });
