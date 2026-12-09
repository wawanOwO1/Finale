// Exports the approved 5 px canvas font (FONT in lib/pixel.js) as a BMFont for Godot:
//   godot/assets/fonts/pixel5.fnt + pixel5.png
// Caps-only font: lowercase maps to the capital glyphs. A few extra glyphs the game text needs
// (brackets, quotes, arrows, dashes, ★ ♥) live here, so the canvas pages stay unchanged.
// Usage (from the repo root): node art/canvas/export_font.mjs
import { readFileSync, writeFileSync, mkdirSync } from "node:fs";
import { deflateSync } from "node:zlib";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const here = dirname(fileURLToPath(import.meta.url));
const src = readFileSync(join(here, "lib/pixel.js"), "utf8");
const block = src.slice(src.indexOf("const FONT = {"), src.indexOf("};", src.indexOf("const FONT = {")) + 2);
const FONT = new Function(block + "\nreturn FONT;")();

const EXTRA = {
  "(": [".#", "#.", "#.", "#.", ".#"], ")": ["#.", ".#", ".#", ".#", "#."],
  "[": ["##", "#.", "#.", "#.", "##"], "]": ["##", ".#", ".#", ".#", "##"],
  '"': ["#.#", "#.#", "...", "...", "..."], ";": [".", "#", ".", "#", "#"],
  "#": [".#.#.", "#####", ".#.#.", "#####", ".#.#."], "&": [".#..", "#.#.", ".#..", "#.#.", ".#.#"],
  "*": ["...", "#.#", ".#.", "#.#", "..."], "<": ["..#", ".#.", "#..", ".#.", "..#"], ">": ["#..", ".#.", "..#", ".#.", "#.."],
  "_": ["....", "....", "....", "....", "####"], "@": [".##.", "#..#", "#.##", "#...", ".###"],
  "$": [".###", "#.#.", ".##.", ".#.#", "###."], "^": [".#.", "#.#", "...", "...", "..."],
  "~": ["....", ".#.#", "#.#.", "....", "...."], "|": ["#", "#", "#", "#", "#"],
  "→": ["..#.", "...#", "####", "...#", "..#."], "←": [".#..", "#...", "####", "#...", ".#.."],
  "↑": [".#.", "###", ".#.", ".#.", ".#."], "↓": [".#.", ".#.", ".#.", "###", ".#."],
  "—": ["....", "....", "####", "....", "...."], "–": ["...", "...", "###", "...", "..."],
  "…": [".....", ".....", ".....", ".....", "#.#.#"], "•": ["..", "..", "##", "##", ".."],
  "★": ["..#..", "#####", ".###.", ".#.#.", "#...#"], "♥": [".#.#.", "#####", "#####", ".###.", "..#.."],
  "♦": ["..#..", ".###.", "#####", ".###.", "..#.."], "’": ["#", "#", ".", ".", "."], "‘": ["#", "#", ".", ".", "."],
  "−": ["...", "...", "###", "...", "..."], "≈": ["....", ".#.#", "#.#.", ".#.#", "#.#."], "≤": ["..#", ".#.", "#..", ".##", "###"],
  "◆": ["..#..", ".###.", "#####", ".###.", "..#.."], "●": [".##.", "####", "####", ".##.", "...."], "○": [".##.", "#..#", "#..#", ".##.", "...."],
  "²": ["##.", ".#.", "##.", "...", "..."], "✓": ["...#", "...#", "#.#.", "#.#.", ".#.."], "✗": ["#..#", ".##.", ".##.", "#..#", "...."], "“": ["#.#", "#.#", "...", "...", "..."], "”": ["#.#", "#.#", "...", "...", "..."],
};
const glyphs = Object.assign({}, FONT, EXTRA);
// Accented capitals reuse the plain letter (5 rows leave no room for an accent).
const ALIAS = { "É": "E", "È": "E", "Ê": "E", "Ë": "E", "À": "A", "Á": "A", "Â": "A", "Ç": "C", "Ô": "O", "Ö": "O", "Ü": "U", "Ñ": "N", "Í": "I", "Ó": "O", "Ú": "U" };

// Character list: every glyph, lowercase as caps, accents as aliases.
const chars = [];
for (const ch of Object.keys(glyphs)) chars.push([ch, glyphs[ch]]);
for (const ch of Object.keys(FONT)) if (/[A-Z]/.test(ch)) chars.push([ch.toLowerCase(), FONT[ch]]);
for (const [a, b] of Object.entries(ALIAS)) { chars.push([a, glyphs[b]]); chars.push([a.toLowerCase(), glyphs[b]]); }

// Atlas: one row per 32 glyphs, 1 px gap. White on transparent (labels tint it).
const CELL_H = 5, GAP = 1, PER_ROW = 32;
const rows = Math.ceil(chars.length / PER_ROW);
const AW = 256, AH = rows * (CELL_H + GAP) + GAP;
const px = new Uint8Array(AW * AH * 4);
const out = [];
let x = GAP, y = GAP, n = 0;
for (const [ch, g] of chars) {
  const w = g[0].length;
  if (n > 0 && n % PER_ROW === 0) { x = GAP; y += CELL_H + GAP; }
  for (let j = 0; j < 5; j++) for (let i = 0; i < w; i++) if (g[j][i] === "#") {
    const o = ((y + j) * AW + x + i) * 4; px[o] = px[o + 1] = px[o + 2] = px[o + 3] = 255;
  }
  out.push(`char id=${ch.codePointAt(0)} x=${x} y=${y} width=${w} height=5 xoffset=0 yoffset=1 xadvance=${w + 1} page=0 chnl=15`);
  x += w + GAP; n++;
}
// Space: 3 px advance, as on the canvas pages.
out.push(`char id=32 x=0 y=0 width=0 height=0 xoffset=0 yoffset=0 xadvance=3 page=0 chnl=15`);

const fnt = [
  `info face="Pixel5" size=5 bold=0 italic=0 charset="" unicode=1 stretchH=100 smooth=0 aa=1 padding=0,0,0,0 spacing=1,1 outline=0`,
  `common lineHeight=8 base=6 scaleW=${AW} scaleH=${AH} pages=1 packed=0 alphaChnl=0 redChnl=4 greenChnl=4 blueChnl=4`,
  `page id=0 file="pixel5.png"`,
  `chars count=${out.length}`,
  ...out,
].join("\n") + "\n";

// PNG encode (RGBA, no filter).
const raw = Buffer.alloc((AW * 4 + 1) * AH);
for (let j = 0; j < AH; j++) { raw[j * (AW * 4 + 1)] = 0; Buffer.from(px.buffer, j * AW * 4, AW * 4).copy(raw, j * (AW * 4 + 1) + 1); }
const crcT = Array.from({ length: 256 }, (_, k) => { let c = k; for (let i = 0; i < 8; i++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1; return c >>> 0; });
const crc = (b) => { let c = 0xffffffff; for (const v of b) c = crcT[(c ^ v) & 255] ^ (c >>> 8); return (c ^ 0xffffffff) >>> 0; };
const chunk = (t, d) => { const len = Buffer.alloc(4); len.writeUInt32BE(d.length); const td = Buffer.concat([Buffer.from(t), d]); const c = Buffer.alloc(4); c.writeUInt32BE(crc(td)); return Buffer.concat([len, td, c]); };
const ihdr = Buffer.alloc(13); ihdr.writeUInt32BE(AW, 0); ihdr.writeUInt32BE(AH, 4); ihdr[8] = 8; ihdr[9] = 6;
const png = Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk("IHDR", ihdr), chunk("IDAT", deflateSync(raw)), chunk("IEND", Buffer.alloc(0))]);

const dst = join(here, "../../godot/assets/fonts");
mkdirSync(dst, { recursive: true });
writeFileSync(join(dst, "pixel5.png"), png);
writeFileSync(join(dst, "pixel5.fnt"), fnt);
// The same glyphs as rows of "#" for PixelText (big beveled canvas text drawn in Godot).
writeFileSync(join(dst, "pixel5_glyphs.json"), JSON.stringify(glyphs));
console.log(`pixel5: ${out.length} glyphs, atlas ${AW}x${AH}`);
