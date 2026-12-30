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

  function asXY(obj) {
    const p = obj?.gridPosition ?? obj?.position ?? obj?.location ?? null;
    if (p && typeof p.x === 'number' && typeof p.y === 'number') return { x: p.x, y: p.y };
    return null;
  }

  function worldToScreen(wx, wy, cam) {
    const scale = Math.max(14, Math.min(28, width / 34));
    const dx = wx - (cam?.x || 0);
    const dy = wy - (cam?.y || 0);
    const cos = Math.cos(cam?.yaw || 0);
    const sin = Math.sin(cam?.yaw || 0);
    // rotate world opposite camera yaw, top-down
    const rx = dx * cos - dy * sin;
    const ry = dx * sin + dy * cos;
    return { x: width * 0.5 + rx * scale, y: height * 0.55 + ry * scale, scale };
  }

  function drawBackground(ctx, snapshot) {
    const season = snapshot?.season?.season || snapshot?.season || '';
    const winter = season === 'winter';
    ctx.fillStyle = winter ? '#dfeaf2' : '#cfe6b5';
    ctx.fillRect(0, 0, width, height);
    // subtle grid
    ctx.strokeStyle = 'rgba(255,255,255,0.25)';
    ctx.lineWidth = 1;
    for (let x = 0; x < width; x += 40) { ctx.beginPath(); ctx.moveTo(x, 0); ctx.lineTo(x, height); ctx.stroke(); }
    for (let y = 0; y < height; y += 40) { ctx.beginPath(); ctx.moveTo(0, y); ctx.lineTo(width, y); ctx.stroke(); }
  }

  function drawTile(ctx, x, y, size, fill, stroke) {
    ctx.fillStyle = fill;
    ctx.fillRect(x - size/2, y - size/2, size, size);
    if (stroke) { ctx.strokeStyle = stroke; ctx.strokeRect(x - size/2, y - size/2, size, size); }
  }

  function drawRoads(ctx, snapshot, cam) {
    const roads = [...(snapshot?.roads || []), ...(snapshot?.squareFootpaths || [])];
    for (const r of roads) {
      const p = asXY(r) || (typeof r.x === 'number' ? r : null);
      if (!p) continue;
      const s = worldToScreen(p.x, p.y, cam);
      if (s.x < -40 || s.y < -40 || s.x > width+40 || s.y > height+40) continue;
      drawTile(ctx, s.x, s.y, s.scale * 0.95, '#d8c9a8', 'rgba(120,100,70,0.15)');
    }
    for (const sq of (snapshot?.squareCells || [])) {
      const p = asXY(sq) || (typeof sq.x === 'number' ? sq : null);
      if (!p) continue;
      const s = worldToScreen(p.x, p.y, cam);
      if (s.x < -40 || s.y < -40 || s.x > width+40 || s.y > height+40) continue;
      drawTile(ctx, s.x, s.y, s.scale * 0.95, '#d9d2c4', 'rgba(120,100,70,0.12)');
    }
  }

  function label(ctx, text, x, y, color='#2b2f42') {
    if (!text) return;
    ctx.fillStyle = 'rgba(255,255,255,0.82)';
    ctx.font = '11px "Trebuchet MS", sans-serif';
    const w = Math.min(120, ctx.measureText(text).width + 8);
    ctx.fillRect(x - w/2, y - 18, w, 14);
    ctx.fillStyle = color;
    ctx.fillText(text, x - w/2 + 4, y - 7, w - 8);
  }

  function drawBuildings(ctx, snapshot, cam) {
    const items = [];
    for (const b of (snapshot?.buildings || [])) items.push({ kind: b.type || 'building', name: b.name, pos: asXY(b), raw: b });
    for (const h of (snapshot?.houses || [])) items.push({ kind: 'house', name: h.name, pos: asXY(h), raw: h });
    if (snapshot?.castle) items.push({ kind: 'castle', name: snapshot.castle.name, pos: asXY(snapshot.castle), raw: snapshot.castle });
    if (snapshot?.trainStation) items.push({ kind: 'station', name: 'Station', pos: asXY(snapshot.trainStation), raw: snapshot.trainStation });
    if (snapshot?.hotel) items.push({ kind: 'hotel', name: 'Hotel', pos: asXY(snapshot.hotel), raw: snapshot.hotel });
    // draw far to near (y)
    items.sort((a,b)=> (a.pos?.y ?? 0) - (b.pos?.y ?? 0));
    for (const it of items) {
      if (!it.pos) continue;
      const s = worldToScreen(it.pos.x, it.pos.y, cam);
      if (s.x < -60 || s.y < -60 || s.x > width+60 || s.y > height+60) continue;
      const sz = s.scale * 0.9;
      if (it.kind === 'house') {
        ctx.fillStyle = '#e8cfae'; ctx.fillRect(s.x - sz*0.45, s.y - sz*0.35, sz*0.9, sz*0.7);
        ctx.fillStyle = '#c86f5a'; ctx.beginPath(); ctx.moveTo(s.x - sz*0.55, s.y - sz*0.35); ctx.lineTo(s.x, s.y - sz*0.75); ctx.lineTo(s.x + sz*0.55, s.y - sz*0.35); ctx.closePath(); ctx.fill();
      } else if (it.kind === 'castle') {
        ctx.fillStyle = '#9aa0aa'; ctx.fillRect(s.x - sz*0.8, s.y - sz*0.6, sz*1.6, sz*1.0);
        ctx.fillStyle = '#7f8691'; ctx.fillRect(s.x - sz*0.95, s.y - sz*0.8, sz*0.35, sz*1.2); ctx.fillRect(s.x + sz*0.6, s.y - sz*0.8, sz*0.35, sz*1.2);
        ctx.fillStyle = '#6e7680'; ctx.beginPath(); ctx.moveTo(s.x-sz*0.25,s.y-sz*0.6); ctx.lineTo(s.x, s.y-sz*1.05); ctx.lineTo(s.x+sz*0.25,s.y-sz*0.6); ctx.closePath(); ctx.fill();
      } else if (it.kind === 'station') {
        ctx.fillStyle = '#c9b28a'; ctx.fillRect(s.x-sz*0.6,s.y-sz*0.35,sz*1.2,sz*0.7);
        ctx.fillStyle = '#7a5a3c'; ctx.fillRect(s.x-sz*0.65,s.y-sz*0.45,sz*1.3,sz*0.15);
      } else if (it.kind === 'hotel') {
        ctx.fillStyle = '#ead8b8'; ctx.fillRect(s.x-sz*0.55,s.y-sz*0.45,sz*1.1,sz*0.85);
        ctx.fillStyle = '#b07a5a'; ctx.fillRect(s.x-sz*0.6,s.y-sz*0.55,sz*1.2,sz*0.2);
      } else {
        ctx.fillStyle = '#d2c2a5'; ctx.fillRect(s.x - sz*0.5, s.y - sz*0.38, sz, sz*0.75);
        ctx.fillStyle = '#8a6a4a'; ctx.fillRect(s.x - sz*0.55, s.y - sz*0.48, sz*1.1, sz*0.18);
      }
      if (it.name) label(ctx, String(it.name), s.x, s.y - sz*0.55);
    }
  }

  function drawPlayer(ctx, cam) {
    const s = worldToScreen(cam?.x || 0, cam?.y || 0, cam);
    // shadow
    ctx.fillStyle = 'rgba(40,40,40,0.18)';
    ctx.beginPath(); ctx.ellipse(s.x, s.y + 8, 10, 4, 0, 0, Math.PI*2); ctx.fill();
    // body
    ctx.strokeStyle = '#2f5ea8'; ctx.lineWidth = 3;
    ctx.beginPath(); ctx.moveTo(s.x, s.y - 2); ctx.lineTo(s.x, s.y + 8); ctx.stroke();
    ctx.fillStyle = '#f2d2b3'; ctx.beginPath(); ctx.arc(s.x, s.y - 8, 5.5, 0, Math.PI*2); ctx.fill();
    ctx.fillStyle = '#3f63c8'; ctx.fillRect(s.x - 7, s.y - 2, 14, 10);
    // direction
    const a = (cam?.yaw || 0) - Math.PI/2;
    ctx.strokeStyle = '#3f63c8'; ctx.lineWidth = 2;
    ctx.beginPath(); ctx.moveTo(s.x, s.y + 2); ctx.lineTo(s.x + Math.cos(a)*14, s.y + Math.sin(a)*14); ctx.stroke();
  }

  function drawHud(ctx, snapshot) {
    const name = snapshot?.villageName || '';
    if (!name) return;
    ctx.fillStyle = 'rgba(255,255,255,0.9)';
    ctx.fillRect(10, 10, Math.min(width - 20, 260), 28);
    ctx.fillStyle = '#3a4a8f';
    ctx.font = '700 14px "Trebuchet MS", sans-serif';
    ctx.fillText(String(name), 18, 29);
  }

  function render(snapshot, camera = { x: 0, y: 0, yaw: 0 }) {
    const ctx = ctx2d();
    if (!ctx) return;
    ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
    ctx.clearRect(0, 0, width, height);
    drawBackground(ctx, snapshot);
    drawRoads(ctx, snapshot, camera);
    drawBuildings(ctx, snapshot, camera);
    drawPlayer(ctx, camera);
    drawHud(ctx, snapshot);
  }

  return { resize, render };
}
