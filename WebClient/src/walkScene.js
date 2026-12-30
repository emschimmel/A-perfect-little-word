export function createWalkScene(canvas) {
  let width = 320;
  let height = 180;
  let dpr = 1;

  function ctx2d() { return canvas ? canvas.getContext('2d') : null; }

  function resize(w, h, nextDpr = 1) {
    width = Math.max(320, Math.floor(w || 320));
    height = Math.max(240, Math.floor(h || 240));
    dpr = Math.min(2, nextDpr || 1);
    if (!canvas) return { width, height, dpr };
    canvas.width = Math.floor(width * dpr);
    canvas.height = Math.floor(height * dpr);
    canvas.style.height = `${height}px`;
    const ctx = ctx2d();
    if (ctx) ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
    return { width, height, dpr };
  }

  function render(snapshot) {
    const ctx = ctx2d();
    if (!ctx) return;
    ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
    ctx.clearRect(0, 0, width, height);
    const g = ctx.createLinearGradient(0, 0, 0, height);
    g.addColorStop(0, '#dceefb');
    g.addColorStop(0.6, '#eef7e8');
    g.addColorStop(1, '#cfe0b8');
    ctx.fillStyle = g;
    ctx.fillRect(0, 0, width, height);

    ctx.fillStyle = '#6f8a63';
    ctx.fillRect(0, height * 0.62, width, height * 0.38);

    const name = snapshot?.villageName ? String(snapshot.villageName) : '';
    ctx.fillStyle = 'rgba(255,255,255,0.92)';
    ctx.strokeStyle = 'rgba(90,100,130,0.18)';
    const boxW = Math.min(width - 40, 360);
    const boxH = 54;
    const x = (width - boxW) / 2;
    const y = height * 0.42 - boxH / 2;
    ctx.fillRect(x, y, boxW, boxH);
    ctx.strokeRect(x, y, boxW, boxH);
    ctx.fillStyle = '#3a4a8f';
    ctx.font = '700 18px "Trebuchet MS", sans-serif';
    ctx.textAlign = 'center';
    ctx.fillText(name || 'Walk', width / 2, y + 33);
    ctx.textAlign = 'start';
  }

  return { resize, render };
}
