// Viewer for a canvas page: integer-scaled view, value check, HUD area overlay, PNG export.
// The page calls startViewer(draw, "name") after defining draw().
function startViewer(draw, name) {
  const view = document.getElementById("view");
  const V = view.getContext("2d");
  let mode = "art", hud = false;
  function render() {
    draw();
    const img = X.getImageData(0, 0, W, H);
    if (mode === "value") {
      const d = img.data;
      for (let i = 0; i < d.length; i += 4) {
        const l = 0.2126 * d[i] + 0.7152 * d[i + 1] + 0.0722 * d[i + 2];
        d[i] = d[i + 1] = d[i + 2] = l;
      }
    }
    const s = Math.max(1, Math.floor(Math.min((innerWidth - 32) / W, (innerHeight - 70) / H)));
    view.width = W * s; view.height = H * s;
    const tmp = document.createElement("canvas"); tmp.width = W; tmp.height = H;
    tmp.getContext("2d").putImageData(img, 0, 0);
    V.imageSmoothingEnabled = false;
    V.drawImage(tmp, 0, 0, W * s, H * s);
    if (hud) {
      // A page may define hudOverlay(ctx, scale) to show its HUD layout; default = the town chips strip.
      if (typeof hudOverlay === "function") hudOverlay(V, s);
      else { V.fillStyle = "rgba(240,226,200,0.18)"; V.fillRect(0, 0, W * s, 14 * s); }
    }
  }
  const bArt = document.getElementById("bArt"), bValue = document.getElementById("bValue");
  const setMode = (m) => { mode = m; bArt.classList.toggle("on", m === "art"); bValue.classList.toggle("on", m === "value"); render(); };
  bArt.onclick = () => setMode("art");
  bValue.onclick = () => setMode("value");
  document.getElementById("bHud").onclick = (e) => { hud = !hud; e.target.classList.toggle("on", hud); render(); };
  document.getElementById("bPng").onclick = () => {
    draw();
    const a = document.createElement("a");
    a.download = (typeof name === "function" ? name() : name) + ".png"; a.href = src.toDataURL("image/png"); a.click();
  };
  addEventListener("resize", render);
  render();
}
