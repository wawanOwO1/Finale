// Renders a canvas page's art to PNG without a browser, using the same drawing code.
// It runs the page's scripts in order (lib files + the inline one), with startViewer() stubbed,
// then calls draw(). Drawing may use fillStyle + fillRect and getImageData/putImageData. Usage:
//   node art/canvas/render.mjs art/canvas/title.html out.png [scale] [--value] [--screen=N] [--expr=JS] [--crop=x,y,w,h]
import { readFileSync, writeFileSync } from "node:fs";
import { deflateSync } from "node:zlib";
import { dirname, join } from "node:path";

const [, , htmlPath, outPath, scaleArg = "1", ...flags] = process.argv;
const scale = parseInt(scaleArg, 10);
const html = readFileSync(htmlPath, "utf8");
let script = "function startViewer() {}\n";
// Multi-screen pages read RENDER_SCREEN to pick the screen to draw.
const screenFlag = flags.find((f) => f.startsWith("--screen="));
if (screenFlag) script += `const RENDER_SCREEN = ${parseInt(screenFlag.slice(9), 10)};\n`;
for (const m of html.matchAll(/<script(?: src="([^"]+)")?>([\s\S]*?)<\/script>/g)) {
  if (m[1] && m[1].endsWith("viewer.js")) continue;
  script += (m[1] ? readFileSync(join(dirname(htmlPath), m[1]), "utf8") : m[2]) + "\n";
}

let W = 0, H = 0, buf;
const X = {
  getImageData() { return { data: new Uint8ClampedArray(buf) }; },
  putImageData(img) { buf.set(img.data); },
  fillStyle: "#000",
  fillRect(x, y, w, h) {
    // "#rrggbb", or "rgba(r,g,b,a)" which writes that alpha (export_moments.mjs: dim layers).
    let r, g, b, a = 255;
    const m = /^rgba\((\d+),\s*(\d+),\s*(\d+),\s*([\d.]+)\)$/.exec(this.fillStyle);
    if (m) { r = +m[1]; g = +m[2]; b = +m[3]; a = Math.round(+m[4] * 255); }
    else { const c = this.fillStyle.replace("#", ""); r = parseInt(c.slice(0, 2), 16); g = parseInt(c.slice(2, 4), 16); b = parseInt(c.slice(4, 6), 16); }
    for (let j = Math.max(0, y); j < Math.min(H, y + h); j++)
      for (let i = Math.max(0, x); i < Math.min(W, x + w); i++) {
        const o = (j * W + i) * 4;
        buf[o] = r; buf[o + 1] = g; buf[o + 2] = b; buf[o + 3] = a;
      }
  },
};
const document = {
  createElement: () => ({
    set width(v) { W = v; }, set height(v) { H = v; buf = new Uint8Array(W * H * 4); },
    getContext: () => X,
  }),
};
// --expr runs that JS after the page scripts instead of draw() (export_town.mjs: room-only art).
const exprFlag = flags.find((f) => f.startsWith("--expr="));
new Function("document", script + "\n" + (exprFlag ? exprFlag.slice(7) : "draw();"))(document);

if (flags.includes("--value"))
  for (let o = 0; o < buf.length; o += 4) {
    const l = Math.round(0.2126 * buf[o] + 0.7152 * buf[o + 1] + 0.0722 * buf[o + 2]);
    buf[o] = buf[o + 1] = buf[o + 2] = l;
  }

// --crop=x,y,w,h keeps only that box (export_ui.mjs: one widget per PNG, the rest stays transparent).
const cropFlag = flags.find((f) => f.startsWith("--crop="));
if (cropFlag) {
  const [cx, cy, cw, ch] = cropFlag.slice(7).split(",").map(Number), out = new Uint8Array(cw * ch * 4);
  for (let j = 0; j < ch; j++) out.set(buf.subarray(((cy + j) * W + cx) * 4, ((cy + j) * W + cx + cw) * 4), j * cw * 4);
  W = cw; H = ch; buf = out;
}

// Nearest upscale + PNG encode.
const OW = W * scale, OH = H * scale;
const raw = Buffer.alloc((OW * 4 + 1) * OH);
for (let y = 0; y < OH; y++) {
  raw[y * (OW * 4 + 1)] = 0;
  for (let x = 0; x < OW; x++) {
    const s = (Math.floor(y / scale) * W + Math.floor(x / scale)) * 4;
    buf.subarray(s, s + 4).forEach((v, k) => { raw[y * (OW * 4 + 1) + 1 + x * 4 + k] = v; });
  }
}
const crcTable = Array.from({ length: 256 }, (_, n) => { let c = n; for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1; return c >>> 0; });
const crc = (b) => { let c = 0xffffffff; for (const v of b) c = crcTable[(c ^ v) & 255] ^ (c >>> 8); return (c ^ 0xffffffff) >>> 0; };
const chunk = (type, data) => {
  const len = Buffer.alloc(4); len.writeUInt32BE(data.length);
  const td = Buffer.concat([Buffer.from(type), data]);
  const c = Buffer.alloc(4); c.writeUInt32BE(crc(td));
  return Buffer.concat([len, td, c]);
};
const ihdr = Buffer.alloc(13);
ihdr.writeUInt32BE(OW, 0); ihdr.writeUInt32BE(OH, 4); ihdr[8] = 8; ihdr[9] = 6;
writeFileSync(outPath, Buffer.concat([
  Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]),
  chunk("IHDR", ihdr), chunk("IDAT", deflateSync(raw)), chunk("IEND", Buffer.alloc(0)),
]));
console.log(`saved ${outPath} ${OW}x${OH}`);
