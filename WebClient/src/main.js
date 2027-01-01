import './style.css';
import { api } from './api.js';
import { i18n } from './i18n.js';
import { createMap3D } from './map3d.js';
import { state, gameConfig } from './state.js';
import { el } from './ui/dom.js';
import { t, fmtTime, seasonName, esc } from './ui/format.js';
import { renderAll } from './ui/render/tables.js';
import { renderEvents, isEventSubscribed } from './ui/render/events.js';
import { renderDetails } from './ui/render/details.js';
import { sendCommand } from './ui/actions.js';

const ui = { notices: [], notifications: [], follow: null };

function setStatus(message, data) {
  const text = typeof message === 'string' ? message : JSON.stringify(message, null, 2);
  el.status.textContent = data ? `${text}\n${JSON.stringify(data, null, 2)}` : text;
  pushNotice(typeof message === 'string' ? message : t('status.updated'));
}

function pushNotice(text) {
  if (!text || !el.noticeBar || !el.noticeText) return;
  ui.notices.unshift({ id: Date.now() + Math.random(), text });
  ui.notices = ui.notices.slice(0, 3);
  el.noticeText.textContent = ui.notices[0].text;
  el.noticeBar.classList.remove('hidden');
}

function dismissNotice() {
  ui.notices.shift();
  if (!el.noticeBar || !el.noticeText) return;
  if (ui.notices.length === 0) {
    el.noticeBar.classList.add('hidden');
    el.noticeText.textContent = '';
  } else {
    el.noticeText.textContent = ui.notices[0].text;
  }
}

function pushNotification(text, severity = 'normal') {
  if (!el.notifications || !text) return;
  const item = { id: Date.now() + Math.random(), text, severity };
  ui.notifications.unshift(item);
  ui.notifications = ui.notifications.slice(0, 4);
  renderNotifications();
  setTimeout(() => {
    ui.notifications = ui.notifications.filter((n) => n.id !== item.id);
    renderNotifications();
  }, 2000);
}

function renderNotifications() {
  if (!el.notifications) return;
  el.notifications.innerHTML = '';
  ui.notifications.forEach((n) => {
    const row = document.createElement('div');
    row.className = `notification ${n.severity}`;
    row.dataset.testid = 'notification-item';
    const text = document.createElement('span');
    text.textContent = n.text;
    const closeWrap = document.createElement('span');
    closeWrap.innerHTML = `<button class="secondary small-btn" data-testid="notification-dismiss" aria-label="${esc(t('action.dismissNotice'))}">${esc(t('web.symbolDismiss'))}</button>`;
    const close = closeWrap.firstElementChild;
    close.onclick = () => { ui.notifications = ui.notifications.filter((x) => x.id !== n.id); renderNotifications(); };
    row.append(text, close);
    el.notifications.append(row);
  });
}

function saveSession() {
  if (state.sessionID) localStorage.setItem('aplw.sessionID', state.sessionID);
  else localStorage.removeItem('aplw.sessionID');
  if (state.activeGameID) localStorage.setItem('aplw.activeGameID', state.activeGameID);
  else localStorage.removeItem('aplw.activeGameID');
}

function setActiveControls(enabled) {
  for (const node of [el.close, el.refreshSnapshot, el.advance1, el.advance60, el.advanceDay, el.speed, el.togglePause]) {
    node.disabled = !enabled;
  }
}

function updateTabMenuLabel() {
  const active = document.querySelector('.tab[data-tab].active [data-i18n]');
  const label = document.getElementById('menu-toggle-label');
  if (label) label.textContent = `☰ ${active?.textContent?.trim() || t('nav.map')}`;
}

function setupTabs() {
  const tabs = [...document.querySelectorAll('.tab[data-tab]')];
  const panels = [...document.querySelectorAll('.tab-panel[id]')];
  const menu = document.getElementById('menu');
  const toggle = document.getElementById('menu-toggle');
  if (toggle && menu) {
    toggle.onclick = () => {
      const open = menu.classList.toggle('open');
      toggle.setAttribute('aria-expanded', open ? 'true' : 'false');
    };
  }
  if (!tabs.length || !panels.length) { updateTabMenuLabel(); return; }
  const activate = (target) => {
    for (const tEl of tabs) tEl.classList.toggle('active', tEl.dataset.tab === target);
    for (const p of panels) {
      const on = p.id === `tab-${target}`;
      p.classList.toggle('active', on);
      p.classList.toggle('hidden', !on);
    }
    updateTabMenuLabel();
    if (menu && toggle && window.matchMedia('(max-width: 979px)').matches) {
      menu.classList.remove('open');
      toggle.setAttribute('aria-expanded', 'false');
    }
    if (target === 'map') requestAnimationFrame(() => { resize(); });
    if (target !== 'map' && walkMode) exitWalkMode();
  };
  for (const tab of tabs) {
    tab.addEventListener('click', (e) => {
      e.preventDefault();
      activate(tab.dataset.tab);
    });
  }
  const active = tabs.find((t) => t.classList.contains('active'))?.dataset.tab || tabs[0]?.dataset.tab;
  if (active) activate(active);
  updateTabMenuLabel();
}

function renderGames() {
  el.games.innerHTML = '';
  if (!state.games.length) {
    el.games.innerHTML = `<div class="subtle">${t('status.noGames')}</div>`;
    return;
  }
  for (const game of state.games) {
    const node = document.createElement('div');
    node.className = 'game';
    node.setAttribute('data-testid', "game-select");
    const name = document.createElement('div');
    name.className = 'game-name';
    name.textContent = game.name;
    const meta = document.createElement('div');
    meta.className = 'game-meta';
    meta.setAttribute('data-testid', "game-lock-state");
    const locked = game.locked ? ` · ${t('web.locked')}` : '';
    const over = game.isGameOver ? ` · ${t('event.kind.gameOver')}` : '';
    meta.textContent = `${t('label.day')} ${game.day} · ${game.population} ${t('nav.workers').toLowerCase()} · ${game.difficulty}${locked}${over}`;
    const actions = document.createElement('div');
    actions.className = 'game-actions';

    const openBtn = document.createElement('button');
    openBtn.className = 'secondary';
    openBtn.setAttribute('data-testid', "game-continue");
    openBtn.textContent = game.isGameOver ? t('games.action.viewVillage') : t('games.action.continue', t('action.open'));
    openBtn.onclick = () => openGame(game.id);

    const recoverBtn = document.createElement('button');
    recoverBtn.className = 'secondary';
    recoverBtn.setAttribute('data-testid', "game-recover");
    recoverBtn.textContent = t('games.action.recover');
    recoverBtn.hidden = !game.needsRecovery;
    recoverBtn.onclick = () => openGame(game.id);

    const renameBtn = document.createElement('button');
    renameBtn.className = 'secondary';
    renameBtn.setAttribute('data-testid', "game-rename");
    renameBtn.textContent = t('action.rename');
    renameBtn.onclick = () => renameGame(game);

    const deleteBtn = document.createElement('button');
    deleteBtn.className = 'danger';
    deleteBtn.setAttribute('data-testid', "game-delete");
    deleteBtn.textContent = t('action.delete');
    deleteBtn.onclick = () => deleteGame(game);

    actions.append(openBtn, recoverBtn, renameBtn, deleteBtn);
    node.append(name, meta, actions);
    el.games.append(node);
  }
}

async function loadGames() {
  state.games = await api.listGames();
  renderGames();
}

async function createGame() {
  const name = (el.newGameName.value || '').trim();
  const difficulty = el.newGameDifficulty.value || gameConfig?.global?.app?.default_difficulty || 'laag';
  try {
    const game = await api.createGame({ name: name || undefined, difficulty });
    el.newGameName.value = '';
    await loadGames();
    setStatus(t('status.created'), game);
  } catch (err) {
    setStatus(`${t('status.createFailed')}: ${err.message}`);
  }
}

async function renameGame(game) {
  const next = prompt(t('prompt.renameGame'), game.name);
  if (next === null) return;
  const name = next.trim();
  if (!name) return;
  try {
    await api.renameGame(game.id, name);
    await loadGames();
    setStatus(t('status.renamed'), { id: game.id, name });
  } catch (err) {
    setStatus(`${t('status.renameFailed')}: ${err.message}`);
  }
}

async function deleteGame(game) {
  if (!confirm(`${t('confirm.deleteGame')} (${game.name})`)) return;
  try {
    await api.deleteGame(game.id);
    if (state.activeGameID === game.id) clearActiveState();
    await loadGames();
    setStatus(t('status.deleted'));
  } catch (err) {
    setStatus(`${t('status.deleteFailed')}: ${err.message}`);
  }
}

function stopHeartbeat() {
  if (state.heartbeatTimer) clearInterval(state.heartbeatTimer);
  state.heartbeatTimer = null;
}
function stopTickLoop() {
  if (state.tickTimer) clearInterval(state.tickTimer);
  state.tickTimer = null;
}

function wsSend(payload) {
  if (state.ws && state.ws.readyState === WebSocket.OPEN) {
    state.ws.send(JSON.stringify(payload));
    return true;
  }
  return false;
}

function closeSocket() {
  state.wsWanted = false;
  if (state.wsReconnectTimer) { clearTimeout(state.wsReconnectTimer); state.wsReconnectTimer = null; }
  if (state.ws) { try { state.ws.close(); } catch {} state.ws = null; }
}

function scheduleWsReconnect() {
  if (!state.wsWanted || state.wsReconnectTimer || !state.activeGameID || !state.sessionID) return;
  const delay = Math.min(10000, 1000 * (state.wsBackoff || 1));
  state.wsBackoff = Math.min((state.wsBackoff || 1) * 2, 10);
  state.wsReconnectTimer = setTimeout(() => { state.wsReconnectTimer = null; connectSocket(); }, delay);
}

function connectSocket() {
  if (state.ws && (state.ws.readyState === WebSocket.OPEN || state.ws.readyState === WebSocket.CONNECTING)) return;
  if (!state.activeGameID || !state.sessionID) return;
  state.wsWanted = true;
  const proto = location.protocol === 'https:' ? 'wss' : 'ws';
  const ws = new WebSocket(`${proto}://${location.host}/ws?gameID=${encodeURIComponent(state.activeGameID)}&sessionID=${encodeURIComponent(state.sessionID)}`);
  state.ws = ws;
  ws.onopen = () => { state.wsBackoff = 1; };
  ws.onmessage = (event) => {
    try {
      const msg = JSON.parse(event.data);
      if (msg.snapshot) applySnapshot(msg);
      else if (msg.error) setStatus(`${t('web.wsError')}: ${msg.error}`);
    } catch {}
  };
  ws.onclose = () => { if (state.ws === ws) state.ws = null; if (state.wsWanted) scheduleWsReconnect(); };
  ws.onerror = () => { try { ws.close(); } catch {} };
}

function applySnapshot(responseOrSnapshot, game = null) {
  const snapshot = responseOrSnapshot.snapshot ?? responseOrSnapshot;
  if (responseOrSnapshot.snapshot) state.fairPresentation = responseOrSnapshot.fairPresentation ?? null;
  state.snapshot = snapshot;
  const name = game?.name || snapshot.villageName || t('web.villageFallback');
  const time = fmtTime(snapshot.dayProgress);
  if (state.activeGameID) el.active.textContent = `${name} (${t('label.day')} ${snapshot.day} ${time})`;
  el.title.textContent = name;
  el.meta.textContent = `${t('label.day')} ${snapshot.day} ${time} · ${seasonName(snapshot.season)} · ${t('nav.workers')}: ${snapshot.workers?.length ?? 0} · ${t('web.schema')} ${snapshot.schemaVersion ?? '-'}`;
  if (typeof snapshot.isPaused === 'boolean') {
    state.isPaused = snapshot.isPaused;
    el.togglePause.textContent = state.isPaused ? t('label.resume') : t('label.pause');
  }
  if (typeof snapshot.speed === 'number' && Number.isFinite(snapshot.speed)) {
    state.speed = snapshot.speed;
    if (el.speed) el.speed.value = String(snapshot.speed);
  }
  const strict = snapshot.queen?.strictness;
  if (strict && el.strictness) el.strictness.value = strict;
  if (el.generalRisk && typeof snapshot.generalRiskLevel === 'number') el.generalRisk.value = String(snapshot.generalRiskLevel);
  if (el.settingsGeneralRisk && typeof snapshot.generalRiskLevel === 'number') el.settingsGeneralRisk.value = String(snapshot.generalRiskLevel);
  if (el.topbarMultiplayer) el.topbarMultiplayer.textContent = state.activeGameID ? t('settings.multi.indicator') : t('web.multiplayerUnavailableShort');
  if (snapshot.isGameOver) {
    el.meta.textContent = `${el.meta.textContent} · ${t('event.kind.gameOver')}`;
  }
  map3d.renderSnapshot(snapshot, state.selection);
  renderAll(snapshot, state.workerFilter);
  renderDetails(snapshot, state.selection);
  syncSelectionHighlight();
  updateFollow();
}

function clearActiveState() {
  stopHeartbeat();
  stopTickLoop();
  closeSocket();
  state.activeGameID = '';
  state.snapshot = null;
  state.fairPresentation = null;
  state.selection = null;
  ui.follow = null;
  if (walkMode) exitWalkMode();
  saveSession();
  setActiveControls(false);
  el.active.textContent = t('status.noActiveGame');
  el.title.textContent = t('web.villageOverview');
  el.meta.textContent = t('web.openToLoadSnapshot');
  if (el.topbarMultiplayer) el.topbarMultiplayer.textContent = t('web.multiplayerUnavailableShort');
  map3d.clear();
  renderAll({}, state.workerFilter);
  renderDetails(null, null);
  renderEvents([]);
  const msg = `<li class="subtle">${t('web.openToSeeEvents')}</li>`;
  if (el.events) el.events.innerHTML = msg;
  if (el.eventsMain) el.eventsMain.innerHTML = msg;
  updateFollow();
}

function startHeartbeat() {
  stopHeartbeat();
  state.heartbeatTimer = setInterval(async () => {
    if (!state.activeGameID || !state.sessionID) return;
    try {
      if (!wsSend({ type: 'heartbeat' })) await api.heartbeat(state.activeGameID, state.sessionID);
    } catch {}
  }, 60000);
}

function startTickLoop() {
  stopTickLoop();
  state.tickTimer = setInterval(async () => {
    if (state.ticking || state.isPaused || !state.activeGameID || !state.sessionID) return;
    state.ticking = true;
    try {
      const minutes = Math.max(1, Math.round(state.speed));
      if (!wsSend({ type: 'advance', minutes })) {
        const response = await api.advance(state.activeGameID, state.sessionID, minutes);
        applySnapshot(response);
      }
    } catch (err) {
      setStatus(`${t('web.status.simFailed')}: ${err.message}`);
      state.isPaused = true;
      el.togglePause.textContent = t('label.resume');
    } finally {
      state.ticking = false;
    }
  }, 1000);
}

async function openGame(id) {
  try {
    const response = await api.openGame(id, { sessionID: state.sessionID || undefined });
    state.sessionID = response.sessionID;
    state.activeGameID = response.game.id;
    saveSession();
    setActiveControls(true);
    applySnapshot(response, response.game);
    startHeartbeat();
    startTickLoop();
    connectSocket();
    await loadGames();
    await refreshEvents();
    setStatus(t('status.opened'), { sessionID: state.sessionID, gameID: state.activeGameID });
  } catch (err) {
    setStatus(`${t('status.openFailed')}: ${err.message}`);
    await loadGames();
  }
}

async function refreshSnapshot() {
  if (!state.activeGameID || !state.sessionID) return;
  try {
    const response = await api.snapshot(state.activeGameID, state.sessionID);
    applySnapshot(response);
    setStatus(t('web.status.snapshotRefreshed'));
  } catch (err) {
    setStatus(`${t('web.status.refreshFailed')}: ${err.message}`);
  }
}

async function closeGame() {
  if (!state.activeGameID || !state.sessionID) return;
  try {
    if (!wsSend({ type: 'close' })) await api.closeGame(state.activeGameID, state.sessionID);
    setStatus(t('status.closed'));
  } catch (err) {
    setStatus(`${t('status.closeFailed')}: ${err.message}`);
  }
  clearActiveState();
  await loadGames();
}

async function advance(minutes) {
  if (!state.activeGameID || !state.sessionID) return;
  try {
    if (wsSend({ type: 'advance', minutes })) { setStatus(t('web.simMinutesWs').replace('%d', String(minutes))); return; }
    const response = await api.advance(state.activeGameID, state.sessionID, minutes);
    applySnapshot(response);
    setStatus(t('web.simMinutes').replace('%d', String(minutes)));
  } catch (err) {
    setStatus(`${t('status.actionFailed')}: ${err.message}`);
  }
}

async function pushSettings() {
  if (!state.activeGameID || !state.sessionID) return;
  try {
    if (wsSend({ type: 'settings', isPaused: state.isPaused, speed: state.speed })) return;
    const response = await api.settings(state.activeGameID, state.sessionID, { isPaused: state.isPaused, speed: state.speed });
    applySnapshot(response);
  } catch (err) {
    setStatus(`${t('web.status.settingsFailed')}: ${err.message}`);
  }
}

async function refreshEvents(opts = {}) {
  if (!state.activeGameID || !state.sessionID) {
    state.events = [];
    state.eventsCursor = null;
    renderEvents([]);
    const msg = `<li class="subtle">${t('web.openToSeeEvents')}</li>`;
    if (el.events) el.events.innerHTML = msg;
    if (el.eventsMain) el.eventsMain.innerHTML = msg;
    return;
  }
  const append = !!opts.append;
  try {
    const params = { limit: 100 };
    if (append && state.eventsCursor) {
      params.cursorDay = state.eventsCursor.day;
      params.cursorMinuteOfDay = state.eventsCursor.minuteOfDay;
      params.cursorID = state.eventsCursor.id;
    }
    const page = await api.events(state.activeGameID, state.sessionID, params);
    const incoming = Array.isArray(page?.events) ? page.events : [];
    state.events = append ? [...state.events, ...incoming] : incoming;
    state.eventsCursor = (page?.nextCursorID != null)
      ? { day: page.nextCursorDay, minuteOfDay: page.nextCursorMinuteOfDay, id: page.nextCursorID }
      : null;
    renderEvents(state.events, {
      severity: el.eventSeverity?.value || '',
      type: el.eventType?.value?.trim() || '',
      hasMore: !!state.eventsCursor,
      loadingMore: false
    });
  } catch (err) {
    const msg = `<li class="subtle">${t('web.status.eventsFailed')} ${err.message}</li>`;
    if (!append) {
      if (el.events) el.events.innerHTML = msg;
      if (el.eventsMain) el.eventsMain.innerHTML = msg;
    } else {
      setStatus(`${t('web.status.eventsFailed')} ${err.message}`);
    }
    if (el.eventsLoadMore) el.eventsLoadMore.disabled = false;
  }
}

const map3d = createMap3D(document.getElementById('scene'));
map3d.setOnCameraChange(() => {
  if (el.mapZoom) {
    const next = String(Math.round(map3d.getZoomDistance()));
    if (el.mapZoom.value !== next) el.mapZoom.value = next;
  }
  if (el.mapStreetView) el.mapStreetView.checked = map3d.isStreetView();
});


function focusSelection() {
  if (!state.selection || !state.snapshot) return false;
  const sel = state.selection;
  const s = state.snapshot;
  const lists = { worker: s.workers, building: s.buildings, house: s.houses, animal: s.animals, gatherable: s.gatherables, meadow: s.meadows, coop: (s.coops||[]).map(c=>({id:c.buildingID ?? c.id, position:c.position, gridPosition:c.gridPosition, location:c.location})) };
  let obj = (lists[sel.kind] || []).find((x) => String(x.id) === String(sel.id));
  if (sel.kind === 'castle') obj = s.castle;
  if (sel.kind === 'station') obj = s.trainStation;
  if (sel.kind === 'bus') obj = s.busService;
  if (sel.kind === 'hotel') obj = s.hotel;
  const p = obj?.gridPosition ?? obj?.position ?? obj?.location;
  if (p && typeof p.x === 'number' && typeof p.y === 'number') {
    map3d.focusOn(p.x, p.y);
    return true;
  }
  return false;
}

function updateFollow() {
  if (!el.mapFollowBanner || !el.mapFollowText) return;
  const follow = ui.follow;
  if (!follow || !state.snapshot) {
    el.mapFollowBanner.classList.add('hidden');
    el.mapFollowText.textContent = '';
    return;
  }
  const lists = { worker: state.snapshot.workers || [], queen: [] };
  const queenStop = document.getElementById('map-follow-queen-stop');
  if (follow.kind === 'worker') {
    const w = lists.worker.find((x) => String(x.id) === String(follow.id));
    const p = w?.gridPosition ?? w?.position;
    if (p && typeof p.x === 'number') map3d.focusOn(p.x, p.y);
    el.mapFollowText.textContent = `${t('follow.label')}: ${w?.name || follow.id}`;
    el.mapFollowBanner.classList.remove('hidden');
    el.mapFollowBanner.setAttribute('data-testid','map-following-worker');
    if (el.mapFollowStop) { el.mapFollowStop.classList.remove('hidden'); el.mapFollowStop.setAttribute('data-testid','map-follow-worker-stop'); }
    if (queenStop) queenStop.classList.add('hidden');
    return;
  }
  if (follow.kind === 'queen') {
    const p = state.snapshot.castle?.position;
    if (p && typeof p.x === 'number') map3d.focusOn(p.x, p.y);
    el.mapFollowText.textContent = `${t('follow.label')}: ${state.snapshot.queen?.name || t('building.type.castle')}`;
    el.mapFollowBanner.classList.remove('hidden');
    el.mapFollowBanner.setAttribute('data-testid','map-following-queen');
    if (el.mapFollowStop) el.mapFollowStop.classList.add('hidden');
    if (queenStop) { queenStop.classList.remove('hidden'); queenStop.onclick = () => { ui.follow = null; updateFollow(); }; }
    return;
  }
  el.mapFollowBanner.classList.add('hidden');
}
function clearSelection() {
  state.selection = null;
  if (el.mapSelectionBadge) { el.mapSelectionBadge.classList.add('hidden'); el.mapSelectionBadge.textContent = ''; }
  renderDetails(state.snapshot, null);
  syncSelectionHighlight();
  requestAnimationFrame(() => map3d.renderSnapshot(state.snapshot || {}, state.selection));
}

function selectEntity(kind, id, name = '') {
  if (!kind || id == null) { clearSelection(); return; }
  state.selection = { kind, id };
  renderDetails(state.snapshot, state.selection);
  syncSelectionHighlight();
  requestAnimationFrame(() => map3d.renderSnapshot(state.snapshot || {}, state.selection));
  if (name) pushNotice(`${t(`web.kind.${kind}`, kind)}: ${name.startsWith('building.type.') || name.startsWith('nav.') ? t(name) : name}`);
}

map3d.setOnPick((hit) => {
  if (!hit?.kind || hit.id == null) {
    clearSelection();
    return;
  }
  selectEntity(hit.kind, hit.id, hit.label || '');
});
let walkMode = false;
const walkKeys = new Set();
let walkLastTs = 0;


function walkNearbyEntity() {
  if (!walkMode || !state.snapshot) return null;
  const t = map3d.controlsTarget;
  if (!t) return null;
  const toW = (p) => ({ x: (Number(p?.x) || 0) * 2, z: (Number(p?.y) || 0) * 2 });
  const candidates = [];
  const add = (kind, id, name, pos) => {
    if (!pos) return;
    const w = toW(pos);
    const d = Math.hypot(w.x - t.x, w.z - t.z);
    candidates.push({ kind, id, name, d });
  };
  for (const b of (state.snapshot.buildings || [])) add('building', b.id, b.name || `building.type.${b.type||'unknown'}`, b.gridPosition ?? b.position);
  for (const h of (state.snapshot.houses || [])) add('house', h.id, h.name || 'nav.houses', h.gridPosition ?? h.position);
  for (const c of (state.snapshot.coops || [])) add('coop', c.buildingID ?? c.id, c.name || 'building.type.coop', c.gridPosition ?? c.position);
  for (const m of (state.snapshot.meadows || [])) add('meadow', m.id, m.name || 'web.meadow', m.gridPosition ?? m.position);
  if (state.snapshot.castle?.position) add('castle', state.snapshot.castle.id ?? 1, state.snapshot.castle.name || 'building.type.castle', state.snapshot.castle.position);
  if (state.snapshot.trainStation?.position) add('station', state.snapshot.trainStation.id ?? 'station', 'web.station', state.snapshot.trainStation.position);
  if (state.snapshot.hotel?.position) add('hotel', 'hotel', 'web.hotel', state.snapshot.hotel.position);
  if (state.snapshot.busService?.position) add('bus', 1, 'web.bus', state.snapshot.busService.position);
  candidates.sort((a,b)=>a.d-b.d);
  return candidates[0] || null;
}

function updateWalkHud() {
  if (!el.walkHud) return;
  if (!walkMode) { el.walkHud.classList.add('hidden'); el.walkHud.textContent = ''; return; }
  el.walkHud.classList.remove('hidden');
  const near = walkNearbyEntity();
  if (!near || near.d > 10) {
    el.walkHud.textContent = `${t('map.walkAround')} — WASD/Arrows: ${t('map.pan', 'move')} · Q/E: ${t('map.rotate')} · Esc: ${t('action.close')}`;
    return;
  }
  const name = near.name.startsWith('building.type.') || near.name.startsWith('nav.') ? t(near.name) : near.name;
  el.walkHud.textContent = `${name} (${near.d.toFixed(1)}m) — Enter: ${t('action.open')} · Esc: ${t('action.close')}`;
}

function syncWalkAvatar() {
  if (!walkMode) { map3d.setWalkAvatar({ enabled: false }); updateWalkHud(); return; }
  const dist = Math.max(2.5, Math.min(6, map3d.getZoomDistance() * 0.18));
  const t = map3d.controlsTarget;
  const cam = map3d.getCameraPosition?.();
  let dx = 0, dz = 1;
  if (cam && t) { dx = t.x - cam.x; dz = t.z - cam.z; const len=Math.hypot(dx,dz)||1; dx/=len; dz/=len; }
  const x = (t?.x ?? 0) - dx * dist;
  const z = (t?.z ?? 0) - dz * dist;
  const yaw = Math.atan2(dx, dz);
  map3d.setWalkAvatar({ enabled: true, x, z, yaw });
  updateWalkHud();
}

function setWalkMode(on) {
  walkMode = !!on;
  document.body.classList.toggle('walk-mode', walkMode);
  if (el.mapWalkAround) {
    el.mapWalkAround.setAttribute('aria-pressed', walkMode ? 'true' : 'false');
    el.mapWalkAround.classList.toggle('active', walkMode);
    el.mapWalkAround.classList.toggle('hidden', walkMode);
  }
  if (el.walkBackToMap) el.walkBackToMap.classList.toggle('hidden', !walkMode);
  if (walkMode) {
    walkKeys.clear();
    walkLastTs = 0;
    if (state.selection) focusSelection();
    else if (state.snapshot?.castle?.position) map3d.focusOn(state.snapshot.castle.position.x, state.snapshot.castle.position.y);
    map3d.setStreetView(true);
    syncWalkAvatar();
    map3d.renderSnapshot(state.snapshot || {}, state.selection);
    requestAnimationFrame(() => { resize(); map3d.frame(); });
  } else {
    map3d.setWalkAvatar({ enabled: false });
    map3d.setStreetView(false);
    requestAnimationFrame(() => resize());
  }
}
function enterWalkMode() {
  const mapTab = document.querySelector('.tab[data-tab="map"]');
  if (mapTab && !mapTab.classList.contains('active')) mapTab.click();
  setWalkMode(true);
}
function exitWalkMode() { setWalkMode(false); }
function toggleWalkMode() { if (walkMode) exitWalkMode(); else enterWalkMode(); }

function isWalkInputTarget(target) {
  const tag = (target?.tagName || '').toLowerCase();
  return tag === 'input' || tag === 'textarea' || tag === 'select' || !!target?.isContentEditable;
}
function isWalkBlocked() {
  if (!walkMode) return true;
  const modal = el.settingsPanel || document.getElementById('settings-modal');
  if (modal && modal.style.display !== 'none') return true;
  return false;
}
function updateWalk(ts) {
  if (!walkMode || isWalkBlocked()) { walkLastTs = ts; return; }
  if (!walkLastTs) walkLastTs = ts;
  const dt = Math.min(0.05, Math.max(0, (ts - walkLastTs) / 1000));
  walkLastTs = ts;
  let forward = 0;
  let strafe = 0;
  if (walkKeys.has('w') || walkKeys.has('arrowup')) forward += 1;
  if (walkKeys.has('s') || walkKeys.has('arrowdown')) forward -= 1;
  if (walkKeys.has('a')) strafe -= 1;
  if (walkKeys.has('d')) strafe += 1;
  if (walkKeys.has('q') || walkKeys.has('arrowleft')) { map3d.rotateBy(1.8 * dt); }
  if (walkKeys.has('e') || walkKeys.has('arrowright')) { map3d.rotateBy(-1.8 * dt); }
  const speed = 10 * dt;
  if (forward !== 0 || strafe !== 0) map3d.moveBy(forward * speed, strafe * speed);
  syncWalkAvatar();
}

function resize() {
  const wrap = document.getElementById('scene-wrap');
  if (wrap) map3d.resize(wrap.clientWidth, wrap.clientHeight);
}
function animate(ts = 0) {
  requestAnimationFrame(animate);
  if (walkMode) updateWalk(ts);
  map3d.frame();
}

function selectionLabel(sel) {
  if (!sel || !state.snapshot) return '';
  const s = state.snapshot;
  const lists = { worker: s.workers || [], building: s.buildings || [], house: s.houses || [], animal: s.animals || [], gatherable: s.gatherables || [], meadow: s.meadows || [], coop: (s.coops||[]).map(c=>({id:c.buildingID ?? c.id, name:c.name})) };
  let obj = (lists[sel.kind] || []).find((x) => String(x.id) === String(sel.id));
  if (sel.kind === 'castle') obj = s.castle;
  if (sel.kind === 'station') obj = s.trainStation ? { id: s.trainStation.id, name: t('web.station') } : null;
  if (sel.kind === 'bus') obj = s.busService ? { id: 1, name: t('web.bus') } : null;
  if (sel.kind === 'hotel') obj = s.hotel ? { id: 'hotel', name: t('hotel.name') } : null;
  return obj?.name || obj?.kind || String(sel.id);
}

function updateSelectionBadge() {
  if (!el.mapSelectionBadge) return;
  const sel = state.selection;
  if (!sel) {
    el.mapSelectionBadge.classList.add('hidden');
    el.mapSelectionBadge.textContent = '';
    return;
  }
  const kindLabel = t(`web.kind.${sel.kind}`, sel.kind);
  el.mapSelectionBadge.textContent = `${t('web.selectionKind')}: ${kindLabel} · ${selectionLabel(sel)}`;
  el.mapSelectionBadge.classList.remove('hidden');
}

function syncSelectionHighlight() {
  document.querySelectorAll('tr[data-kind][data-id]').forEach((tr) => {
    const on = state.selection && tr.dataset.kind === state.selection.kind && String(tr.dataset.id) === String(state.selection.id);
    tr.classList.toggle('selected', !!on);
  });
  updateSelectionBadge();
}

function selectFromRow(target) {
  const tr = target?.closest?.('tr[data-kind][data-id]');
  if (!tr) return;
  state.selection = { kind: tr.dataset.kind, id: tr.dataset.id };
  renderDetails(state.snapshot, state.selection);
  syncSelectionHighlight();
  requestAnimationFrame(() => map3d.renderSnapshot(state.snapshot || {}, state.selection));
}

function closeFairEditor(form) {
  form.reset();
  form.hidden = true;
  const trigger = form.closest('.fair-edit')?.querySelector('.fair-edit-trigger');
  if (trigger) trigger.hidden = false;
}

async function saveFairEditor(form) {
  const input = form.querySelector('input');
  const kind = form.dataset.fairKind;
  const type = form.dataset.fairEditor;
  const value = input?.value.trim();
  if (!kind || !value) {
    setStatus(t(type === 'price' ? 'fair.price.invalid' : 'rename.error.invalid'));
    return;
  }
  let command;
  if (type === 'price') {
    const price = Number(value);
    const min = state.fairPresentation?.souvenirPriceMinimum;
    const max = state.fairPresentation?.souvenirPriceMaximum;
    if (!Number.isSafeInteger(price) ||
        (Number.isSafeInteger(min) && price < min) || (Number.isSafeInteger(max) && price > max)) {
      setStatus(t('fair.price.invalid'));
      return;
    }
    command = { type: 'setFairSouvenirPrice', kind, price };
  } else if (type === 'attraction') {
    command = { type: 'renameFairAttraction', kind, name: value };
  } else if (type === 'stall') {
    command = { type: 'renameFairStall', kind, name: value };
  } else {
    setStatus(t('status.actionFailed'));
    return;
  }
  const submit = form.querySelector('button[type="submit"]');
  if (submit) submit.disabled = true;
  try {
    if (!state.activeGameID || !state.sessionID) throw new Error(t('status.noActiveGame'));
    const gameID = state.activeGameID;
    const sessionID = state.sessionID;
    const response = await api.command(gameID, sessionID, command);
    if (state.activeGameID !== gameID || state.sessionID !== sessionID) return;
    closeFairEditor(form);
    if (response?.snapshot) applySnapshot(response);
    setStatus(t('status.updated'));
  } catch (error) {
    setStatus(`${t(type === 'price' ? 'fair.price.saveFailed' : 'status.actionFailed')}: ${error.message}`);
  } finally {
    if (submit) submit.disabled = false;
  }
}

async function runCommand(command, okMessage, errorKey = 'status.actionFailed') {
  try {
    const res = await sendCommand(command);
    if (res?.snapshot) applySnapshot(res);
    if (okMessage) setStatus(okMessage);
  } catch (err) {
    setStatus(`${t(errorKey)}: ${err.message}`);
  }
}

function wireTableSelection() {
  for (const body of [el.peopleBody, el.buildingsBody, el.housesBody, el.farmsBody, el.meadowsBody, el.coopsBody]) {
    if (!body) continue;
    body.addEventListener('click', (e) => selectFromRow(e.target));
  }
}

function wireDetailsActions() {
  if (!el.details) return;
  el.details.addEventListener('click', async (e) => {
    const btn = e.target?.closest?.('button');
    if (!btn || !state.selection || !state.snapshot) return;
    const sel = state.selection;
    try {
      if (btn.id === 'rename-worker-btn') {
        const name = document.getElementById('rename-worker-name')?.value?.trim();
        if (!name) return;
        await runCommand({ type: 'renameWorker', id: Number(sel.id), name }, t('status.renamed'));
      } else if (btn.id === 'rename-building-btn') {
        const name = document.getElementById('rename-building-name')?.value?.trim();
        if (!name) return;
        const building = state.snapshot.buildings?.find((b) => String(b.id) === String(sel.id));
        const isFarm = building?.type === 'farmPlants' || building?.type === 'farmAnimals';
        await runCommand({ type: 'renameBuilding', id: Number(sel.id), name },
          t(isFarm ? 'web.farm.updated' : 'status.renamed'), isFarm ? 'web.farm.failed' : 'status.actionFailed');
      } else if (btn.id === 'apply-appearance-btn') {
        const targetID = sel.kind === 'castle' ? Number(state.snapshot?.castle?.id) : Number(sel.id);
        if (!Number.isFinite(targetID)) return;
        const wall = document.getElementById('appearance-wall')?.value;
        const roof = document.getElementById('appearance-roof')?.value ?? null;
        const layoutRaw = document.getElementById('appearance-layout')?.value;
        const skinRaw = document.getElementById('appearance-skin')?.value;
        const payload = { type: 'setBuildingAppearance', id: targetID, wall, roof, layout: layoutRaw == null ? null : Number(layoutRaw) };
        if (skinRaw != null) payload.houseSkin = Number(skinRaw);
        const building = state.snapshot.buildings?.find((b) => String(b.id) === String(sel.id));
        const isFarm = building?.type === 'farmPlants' || building?.type === 'farmAnimals';
        await runCommand(payload, t(isFarm ? 'web.farm.updated' : 'status.updated'),
          isFarm ? 'web.farm.failed' : 'status.actionFailed');
      } else if (btn.id === 'house-risk-btn') {
        const level = Number(document.getElementById('house-risk-select')?.value ?? 0);
        await runCommand({ type: 'setHouseRisk', houseID: Number(sel.id), level }, t('status.strictnessUpdated'));
      } else if (btn.id === 'open-bridge-btn') {
        await runCommand({ type: 'openCastleBridge' }, t('status.updated'));
      } else if (btn.id === 'add-cat-btn' && sel.kind === 'house') {
        await runCommand({ type: 'addCat', houseID: Number(sel.id) }, t('status.updated'));
      } else if (btn.id === 'set-farm-type-btn' && sel.kind === 'building') {
        const farmType = document.getElementById('farm-type-select')?.value;
        if (farmType) await runCommand({ type: 'setFarmType', id: Number(sel.id), farmType }, t('web.farm.updated'), 'web.farm.failed');
      } else if (btn.id === 'focus-selection-btn') {
        if (sel.kind === 'worker') {
          ui.follow = { kind: 'worker', id: sel.id };
          updateFollow();
        }
        focusSelection();
        const tab = document.querySelector('.tab[data-tab="map"]');
        tab?.click();
      } else if (btn.id === 'add-coop-animal-btn') {
        const coopID = Number(btn.dataset.coopId);
        const kind = document.getElementById('add-coop-animal-kind')?.value || 'hen';
        const motherRaw = document.getElementById('add-coop-mother-id')?.value?.trim();
        const motherID = motherRaw ? Number(motherRaw) : null;
        await runCommand({ type: 'addCoopAnimal', coopID, kind, motherID }, t('web.coop.updated'), 'web.coop.failed');
      }
    } catch (err) {
      setStatus(`${t('status.actionFailed')}: ${err.message}`);
    }
  });
}

const EVENT_TYPES = ['gameOver','villagerDeath','queenIntervention','starvationWarning','childAtRisk','buildingCollapse','homelessness','birth','adulthood','adoption','move','starvationRecovery','skillLevelUp','buildingCompleted','buildingUpgradeCompleted','constructionAbandoned','marketOpened','gatheringChest','mouseFoodLoss','catCatchesMouse','mouseAppearsOrDies','buildingWorkStarted','marketTrade','jobOrStudyAssignment','catAssignedOrRehomed','coopLifecycle','slippedOnIce','immigrationArrival','pregnancyStarted','busInstructionFailed','busJourneyFailed','feastStarted'];
const EVENT_TYPE_KEY = {
  villagerDeath: 'event.kind.death',
  queenIntervention: 'event.kind.intervention',
  starvationWarning: 'event.kind.hungerWarning',
  buildingCollapse: 'event.kind.collapse',
  starvationRecovery: 'event.kind.hungerRecovery',
  buildingCompleted: 'event.kind.buildingDone',
  buildingUpgradeCompleted: 'event.kind.upgradeDone',
  constructionAbandoned: 'event.kind.abandoned',
  gatheringChest: 'event.kind.chest',
  catCatchesMouse: 'event.kind.catHunt',
  mouseAppearsOrDies: 'event.kind.mouseLifecycle',
  buildingWorkStarted: 'event.kind.workStarted',
  jobOrStudyAssignment: 'event.kind.assignment',
  catAssignedOrRehomed: 'event.kind.catAssignment',
  slippedOnIce: 'event.kind.iceSlip',
  immigrationArrival: 'event.kind.immigration',
  pregnancyStarted: 'event.kind.pregnancy',
  busInstructionFailed: 'event.kind.busOrderFailed',
  busJourneyFailed: 'event.kind.busTripFailed'
};
function eventTypeLabel(type) {
  return t(EVENT_TYPE_KEY[type] || `event.kind.${type}`, type);
}

function renderEventTypeFilter() {
  if (!el.eventType) return;
  const current = el.eventType.value || '';
  el.eventType.innerHTML = '';
  const all = document.createElement('option');
  all.value = '';
  all.id = 'opt-type-all';
  all.textContent = t('web.all');
  el.eventType.append(all);
  for (const type of EVENT_TYPES) {
    const opt = document.createElement('option');
    opt.value = type;
    opt.textContent = eventTypeLabel(type);
    el.eventType.append(opt);
  }
  el.eventType.value = current;
}

function saveEventPrefs() {
  localStorage.setItem('aplw.eventDisabled', JSON.stringify([...(state.eventPrefs.disabled || [])]));
  localStorage.setItem('aplw.eventSeverity', JSON.stringify(state.eventPrefs.severity || {}));
}

function renderEventPrefs() {
  const root = document.getElementById('event-prefs');
  if (!root) return;
  root.innerHTML = '';
  for (const type of EVENT_TYPES) {
    const row = document.createElement('div');
    row.className = 'event-pref-row';
    const cb = document.createElement('input');
    cb.type = 'checkbox';
    cb.checked = isEventSubscribed(type);
    cb.onchange = () => {
      if (cb.checked) state.eventPrefs.disabled.delete(type); else state.eventPrefs.disabled.add(type);
      saveEventPrefs();
      renderEvents(state.events || [], { severity: el.eventSeverity?.value || '', type: el.eventType?.value?.trim() || '', hasMore: !!state.eventsCursor });
    };
    const label = document.createElement('label');
    label.className = 'subtle';
    label.style.display = 'flex';
    label.style.gap = '6px';
    label.style.alignItems = 'center';
    const name = document.createElement('span');
    name.textContent = eventTypeLabel(type);
    name.style.flex = '1';
    label.append(cb, name);
    const sel = document.createElement('select');
    sel.dataset.testid = 'settings-event-severity';
    sel.style.width = 'auto';
    sel.style.marginTop = '0';
    const opts = [['', t('events.severity.default')], ['low','low'], ['normal','normal'], ['high','high'], ['critical','critical']];
    for (const [v, txt] of opts) {
      const o = document.createElement('option'); o.value = v; o.textContent = txt; sel.append(o);
    }
    sel.value = state.eventPrefs.severity[type] || '';
    sel.onchange = () => {
      if (sel.value) state.eventPrefs.severity[type] = sel.value; else delete state.eventPrefs.severity[type];
      saveEventPrefs();
      renderEvents(state.events || [], { severity: el.eventSeverity?.value || '', type: el.eventType?.value?.trim() || '', hasMore: !!state.eventsCursor });
    };
    row.append(label, sel);
    root.append(row);
  }
}

function wireControls() {
  if (el.mapReset) el.mapReset.onclick = () => { map3d.resetCamera(); if (el.mapZoom) el.mapZoom.value = String(Math.round(map3d.getZoomDistance())); };
  if (el.mapFocus) el.mapFocus.onclick = () => {
    if (!focusSelection()) setStatus(t('web.noSelection', t('status.noActiveGame')));
  };
  if (el.mapRotateLeft) el.mapRotateLeft.onclick = () => map3d.rotateBy(0.22);
  if (el.mapRotateRight) el.mapRotateRight.onclick = () => map3d.rotateBy(-0.22);
  if (el.mapZoom) {
    el.mapZoom.value = String(Math.round(map3d.getZoomDistance()));
    el.mapZoom.oninput = () => map3d.setZoomDistance(Number(el.mapZoom.value));
  }
  if (el.mapStreetView) el.mapStreetView.onchange = () => map3d.setStreetView(!!el.mapStreetView.checked);
  if (el.mapFollowStop) el.mapFollowStop.onclick = () => { ui.follow = null; updateFollow(); };
  const queenStop = document.getElementById('map-follow-queen-stop');
  if (queenStop) queenStop.onclick = () => { ui.follow = null; updateFollow(); };
  if (el.detailClose) el.detailClose.onclick = () => { clearSelection(); };
  if (el.mapClose) el.mapClose.onclick = () => { ui.follow = null; clearSelection(); updateFollow(); };
  if (el.focusQueen) el.focusQueen.onclick = () => {
    state.selection = { kind: 'castle', id: state.snapshot?.castle?.id ?? 1 };
    ui.follow = { kind: 'queen', id: state.snapshot?.castle?.id ?? 1 };
    renderDetails(state.snapshot, state.selection); syncSelectionHighlight(); focusSelection(); updateFollow();
  };
  if (el.focusJester) el.focusJester.onclick = () => { state.selection = { kind: 'castle', id: state.snapshot?.castle?.id ?? 1 }; renderDetails(state.snapshot, state.selection); syncSelectionHighlight(); focusSelection(); pushNotice(t('action.findJester')); };
  if (el.noticeDismiss) el.noticeDismiss.onclick = dismissNotice;
  if (el.notificationsDismissAll) {
    el.notificationsDismissAll.textContent = t('web.symbolDismiss');
    el.notificationsDismissAll.onclick = () => { ui.notifications = []; renderNotifications(); };
  }
  const settingsModal = () => el.settingsPanel || document.getElementById('settings-modal');
  if (el.settingsOpen) el.settingsOpen.onclick = (e) => { e.preventDefault(); e.stopPropagation(); const m = settingsModal(); if (m) m.style.display = 'flex'; };
  if (el.settingsClose) el.settingsClose.onclick = (e) => { e.preventDefault(); e.stopPropagation(); const m = settingsModal(); if (m) m.style.display = 'none'; };
  const sm = settingsModal();
  if (sm) sm.addEventListener('click', (e) => { if (e.target === sm) sm.style.display = 'none'; });
  if (el.mapWalkAround) el.mapWalkAround.onclick = () => toggleWalkMode();
  if (el.walkBackToMap) el.walkBackToMap.onclick = () => exitWalkMode();
  if (el.applyGeneralRisk) el.applyGeneralRisk.onclick = () => runCommand({ type: 'setGeneralRisk', level: Number(el.generalRisk?.value ?? 0) }, t('status.updated'));
  if (el.settingsGeneralRisk) el.settingsGeneralRisk.onchange = () => runCommand({ type: 'setGeneralRisk', level: Number(el.settingsGeneralRisk.value) }, t('status.updated'));
  if (el.hideDeadWorkers) el.hideDeadWorkers.onchange = () => { state.workerFilter.hideDead = !!el.hideDeadWorkers.checked; renderAll(state.snapshot || {}, state.workerFilter); renderDetails(state.snapshot, state.selection); syncSelectionHighlight(); };
  if (el.workerSort) el.workerSort.onchange = () => { state.workerFilter.sort = el.workerSort.value || ''; renderAll(state.snapshot || {}, state.workerFilter); renderDetails(state.snapshot, state.selection); syncSelectionHighlight(); };
  if (el.toggleImmigration) el.toggleImmigration.onclick = () => runCommand({ type: 'setImmigrationEnabled', enabled: !(state.snapshot?.immigrationEnabled ?? true) }, t('status.updated'));
  if (el.toggleScavenger) el.toggleScavenger.onclick = () => runCommand({ type: 'setScavengerHuntEnabled', enabled: !(state.snapshot?.scavengerHuntEnabled ?? true) }, t('status.updated'));
  if (el.openBridge) el.openBridge.onclick = () => runCommand({ type: 'openCastleBridge' }, t('status.updated'));
  if (el.renameVillageBtn) el.renameVillageBtn.onclick = () => { const name = el.renameVillage?.value?.trim(); if (name) runCommand({ type: 'renameVillage', name }, t('status.renamed')); };
  if (el.renameQueenBtn) el.renameQueenBtn.onclick = () => { const name = el.renameQueen?.value?.trim(); if (name) runCommand({ type: 'renameQueen', name }, t('status.renamed')); };
  if (el.eventSeverity) el.eventSeverity.onchange = () => renderEvents(state.events || [], { severity: el.eventSeverity.value || '', type: el.eventType?.value?.trim() || '', hasMore: !!state.eventsCursor });
  if (el.eventType) el.eventType.oninput = () => renderEvents(state.events || [], { severity: el.eventSeverity?.value || '', type: el.eventType.value?.trim() || '', hasMore: !!state.eventsCursor });
  if (el.eventsLoadMore) el.eventsLoadMore.onclick = () => { el.eventsLoadMore.disabled = true; refreshEvents({ append: true }); };
  if (el.refreshEvents) el.refreshEvents.onclick = () => refreshEvents();
  if (el.refreshEventsMain) el.refreshEventsMain.onclick = () => refreshEvents();
  if (el.addCoop) el.addCoop.onclick = () => runCommand({ type: 'addCoop' }, t('web.coop.updated'), 'web.coop.failed');
  document.addEventListener('submit', (e) => {
    const form = e.target?.closest?.('form[data-fair-editor]');
    if (!form) return;
    e.preventDefault();
    void saveFairEditor(form);
  });
  document.addEventListener('keydown', (e) => {
    if (e.key !== 'Escape') return;
    const form = e.target?.closest?.('form[data-fair-editor]');
    if (form) { e.preventDefault(); closeFairEditor(form); }
  });
  document.addEventListener('click', async (e) => {
    const activeFairEditor = el.fairPanel?.querySelector('.fair-editor:not([hidden])');
    if (activeFairEditor && !activeFairEditor.closest('.fair-edit')?.contains(e.target)) {
      closeFairEditor(activeFairEditor);
    }
    const btn = e.target?.closest?.('button[data-action]');
    if (!btn) return;
    const action = btn.dataset.action;
    if (action === 'edit-fair') {
      const form = btn.closest('.fair-edit')?.querySelector('form[data-fair-editor]');
      if (form) {
        btn.hidden = true;
        form.hidden = false;
        form.querySelector('input')?.focus();
        form.querySelector('input')?.select();
      }
      return;
    }
    if (action === 'cancel-fair-edit') {
      const form = btn.closest('form[data-fair-editor]');
      if (form) closeFairEditor(form);
      return;
    }
    if (action === 'remove-coop') {
      const coopID = Number(btn.dataset.coopId);
      if (!Number.isFinite(coopID)) return;
      if (!confirm(t('web.coop.confirmCoop'))) return;
      await runCommand({ type: 'removeCoop', coopID }, t('web.coop.updated'), 'web.coop.failed');
    }
    if (action === 'event-goto-building') {
      const targetID = Number(btn.dataset.targetId ?? btn.dataset.buildingId ?? btn.dataset.houseId);
      if (!Number.isFinite(targetID)) return;
      const s = state.snapshot || {};
      if ((s.houses || []).some((h) => Number(h.id) === targetID)) state.selection = { kind: 'house', id: targetID };
      else if ((s.buildings || []).some((b) => Number(b.id) === targetID)) state.selection = { kind: 'building', id: targetID };
      else { setStatus(t('events.building.missing', t('web.noDetails'))); return; }
      renderDetails(state.snapshot, state.selection);
      syncSelectionHighlight();
      requestAnimationFrame(() => map3d.renderSnapshot(state.snapshot || {}, state.selection));
      focusSelection();
      return;
    }
    if (action === 'rename-cat') {
      const catID = Number(btn.dataset.catId);
      const input = document.querySelector(`input.cat-name-input[data-cat-id="${CSS.escape(String(catID))}"]`);
      const name = input?.value?.trim();
      if (!Number.isFinite(catID) || !name) return;
      await runCommand({ type: 'renameCat', catID, name }, t('status.catRenamed'));
    }
    if (action === 'remove-cat') {
      const catID = Number(btn.dataset.catId);
      if (!Number.isFinite(catID)) return;
      if (!confirm(t('web.deleteCatConfirm'))) return;
      await runCommand({ type: 'removeCat', catID }, t('status.catRemoved'));
    }
    if (action === 'rename-coop-animal') {
      const coopID = Number(btn.dataset.coopId);
      const animalID = Number(btn.dataset.animalId);
      const input = document.querySelector(`input.coop-animal-name-input[data-coop-animal-id="${CSS.escape(String(animalID))}"]`);
      const name = input?.value?.trim();
      if (!Number.isFinite(coopID) || !Number.isFinite(animalID) || !name) return;
      await runCommand({ type: 'renameCoopAnimal', coopID, animalID, name }, t('web.coop.updated'), 'web.coop.failed');
    }
    if (action === 'add-coop-hen' || action === 'add-coop-rooster') {
      const coopID = Number(btn.dataset.coopId);
      if (!Number.isFinite(coopID)) return;
      const kind = action === 'add-coop-hen' ? 'hen' : 'rooster';
      await runCommand({ type: 'addCoopAnimal', coopID, kind, motherID: null }, t('web.coop.updated'), 'web.coop.failed');
    }
    if (action === 'rename-horse') {
      const horseID = Number(btn.dataset.horseId);
      const input = document.querySelector(`input.horse-name-input[data-horse-id="${CSS.escape(String(horseID))}"]`);
      const name = input?.value?.trim();
      if (!Number.isFinite(horseID) || !name) return;
      await runCommand({ type: 'renameMeadowHorse', id: horseID, name }, t('web.meadow.updated'), 'web.meadow.failed');
    }
    if (action === 'remove-coop-animal') {
      const coopID = Number(btn.dataset.coopId);
      const animalID = Number(btn.dataset.animalId);
      if (!Number.isFinite(coopID) || !Number.isFinite(animalID)) return;
      if (!confirm(t('web.coop.confirmAnimal'))) return;
      await runCommand({ type: 'removeCoopAnimal', coopID, animalID }, t('web.coop.updated'), 'web.coop.failed');
    }
  });
}

function applyLanguageToStaticUI() {
  const set = (id, key, fb) => { const n = document.getElementById(id); if (n) n.textContent = t(key, fb); };
  const setPh = (id, key) => { const n = document.getElementById(id); if (n) n.placeholder = t(key); };
  document.querySelectorAll('[data-i18n]').forEach((n) => { const k = n.getAttribute('data-i18n'); if (k) n.textContent = t(k); });
  document.querySelectorAll('[data-i18n-placeholder]').forEach((n) => { const k = n.getAttribute('data-i18n-placeholder'); if (k) n.setAttribute('placeholder', t(k)); });
  document.querySelectorAll('[data-i18n-aria-label]').forEach((n) => { const k = n.getAttribute('data-i18n-aria-label'); if (k) n.setAttribute('aria-label', t(k)); });
  updateTabMenuLabel();
  set('hdr-server','web.server');
  set('hdr-subtitle','web.subtitle');
  set('lbl-new-game','label.newGame');
  set('lbl-difficulty','label.difficulty');
  set('new-game','action.createGame');
  setPh('new-game-name','label.name');
  set('hdr-active','label.activeGame');
  if (el.active && !state.activeGameID) el.active.textContent = t('status.noActiveGame');
  set('close-game','label.saveAndClose');
  set('refresh-snapshot','label.refreshSnapshot');
  set('lbl-speed','controls.speed.label');
  set('toggle-pause', state.isPaused ? 'label.resume':'label.pause');
  set('settings-open','settings.toolbar.label');
  set('hdr-settings','label.settingsBrowser');
  set('settings-close','action.close');
  set('lbl-language','settings.language');
  set('lbl-sound','label.sound');
  const sound = document.getElementById('sound-select');
  if (sound) { const on=sound.querySelector('option[value="on"]'); const off=sound.querySelector('option[value="off"]'); if(on) on.textContent=t('label.on'); if(off) off.textContent=t('label.off'); }
  set('lbl-strictness','label.strictness');
  const strict = document.getElementById('strictness-select');
  if (strict) {
    const labels = {friendly:'strictness.friendly',lessEasy:'strictness.lessEasy',medium:'strictness.medium',moreStrict:'strictness.moreStrict',strict:'strictness.strict',veryStrict:'strictness.veryStrict',extremelyStrict:'strictness.extremelyStrict'};
    for (const opt of strict.options) opt.textContent = t(labels[opt.value] || opt.value);
  }
  set('lbl-settings-hint','label.settingsBrowser');
  set('lbl-settings-general-risk','settings.risk.general');
  set('lbl-settings-hunt','hunt.setting.title');
  set('lbl-settings-style','settings.visualStyle');
  const styleSel = document.getElementById('settings-style'); if (styleSel?.options[0]) styleSel.options[0].textContent = t('events.severity.default');
  set('lbl-settings-multiplayer','web.multiplayerUnavailable');
  set('settings-multiplayer-open','settings.multi.open');
  set('settings-multiplayer-disconnect','settings.multi.disconnect');
  set('settings-multiplayer-retry','settings.multi.retry');
  set('settings-multiplayer-close','action.close');
  set('settings-multiplayer-cancel','action.cancel');
  set('lbl-settings-risk-household','settings.risk.household');
  const rh = document.getElementById('settings-risk-household'); if (rh?.options[0]) rh.options[0].textContent = t('settings.risk.household');
  set('settings-local-dialogue-enabled','label.on');
  set('settings-local-dialogue-model','chat.settings.model');
  set('settings-local-dialogue-program','chat.settings.model');
  set('settings-local-dialogue-disable','label.off');
  const localDlg = document.querySelector('#settings-modal summary'); if (localDlg) localDlg.textContent = t('web.localDialogueMacOnly');
  set('hdr-events-side','label.events');
  set('refresh-events','action.refresh'); set('refresh-events-main','action.refresh');
  set('hdr-event-settings','web.eventNotifications');
  set('hdr-status','label.status');
  if (el.status && (el.status.textContent === 'Ready.' || el.status.textContent === t('web.status.ready'))) el.status.textContent = t('status.ready');
  set('lbl-mapview','nav.map');
  set('map-reset','label.resetCamera');
  set('map-focus','action.open');
  set('map-close','map.close');
  set('toggle-walk','map.walkAround');
  set('lbl-map-zoom','map.zoom');
  const sv=document.getElementById('lbl-street-view'); if(sv) sv.textContent = t('map.walkAround');
  const overlay=document.getElementById('overlay'); if(overlay) overlay.textContent=t('label.touchHint');
  set('map-state-loading','storage.loadingGames');
  set('map-follow-stop','action.stop');
  set('lbl-notifications','notifications.title');
  set('notice-dismiss','action.close');
  set('hdr-details','map.detail');
  set('detail-close','action.close');
  if (el.details && !(el.details.textContent || '').trim()) el.details.textContent = t('web.noDetails');
  set('refresh-games','action.refresh');
  set('lbl-general-risk','settings.risk.general'); set('apply-general-risk','action.saveName');
  set('lbl-hide-dead','workers.hideDeceased'); set('lbl-sort','table.sort.workplace');
  set('opt-sort-default','web.sort.default'); set('opt-sort-workplace','table.sort.workplace');
  set('opt-sort-home','table.sort.house'); set('opt-sort-name','action.rename');
  const th=(id,key,fb)=>set(id,key,fb);
  th('th-w-name','action.rename','Name'); th('th-w-sex','visitor.profile.sex','Sex'); th('th-w-age','resident.card.age','Age'); th('th-w-activity','resident.card.activity','Activity'); th('th-w-home','resident.detail.home','Home'); th('th-w-workplace','resident.detail.workplace','Workplace'); th('th-w-skills','resident.card.skills','Skills');
  th('th-h-name','action.rename','Name'); th('th-h-level','house.card.level','Level'); th('th-h-residents','house.card.residents','Residents'); th('th-h-cats','house.card.cats','Cats'); th('th-h-budget','house.card.budget','Budget'); th('th-h-risk','house.card.riskSetting','Risk'); th('th-h-stock','house.card.stock','Stock');
  th('th-e-day','events.table.day','Day'); th('th-e-time','events.table.time','Time'); th('th-e-severity','events.table.severity','Severity'); th('th-e-details','events.table.details','Details');
  set('open-bridge','action.openBridge'); set('toggle-immigration','settings.immigration'); set('toggle-scavenger','settings.scavengerHunt');
  setPh('rename-village','web.villageName'); setPh('rename-queen','web.queenName');
  set('rename-village-btn','web.renameVillage'); set('rename-queen-btn','web.renameQueen');
  set('focus-queen','action.findQueen'); set('focus-jester','action.findJester');
  set('lbl-severity','events.table.severity'); set('lbl-type','label.difficulty');
  set('opt-sev-all','events.filter.allSeverity');
  renderEventTypeFilter();
  document.title = t('web.title');
}

function setupLanguage() {
  const select = document.getElementById('language-select');
  const langs = i18n.languages.length ? i18n.languages : ['en'];
  select.innerHTML = '';
  for (const lang of langs) {
    const option = document.createElement('option');
    option.value = lang;
    option.textContent = lang;
    select.append(option);
  }
  if (!langs.includes(state.language)) state.language = i18n.defaultLanguage;
  select.value = state.language;
  applyLanguageToStaticUI();
  select.onchange = () => {
    state.language = select.value;
    localStorage.setItem('aplw.language', state.language);
    if (el.mapWalkAround) { el.mapWalkAround.setAttribute('aria-pressed', 'false'); el.mapWalkAround.classList.remove('hidden'); }
  if (el.walkBackToMap) el.walkBackToMap.classList.add('hidden');
  document.documentElement.lang = state.language;
    applyLanguageToStaticUI();
    renderEventPrefs();
    renderGames();
    if (state.snapshot) applySnapshot(state.snapshot);
    renderEvents(state.events || [], { severity: el.eventSeverity?.value || '', type: el.eventType?.value?.trim() || '' });
    setStatus(t('status.languageUpdated'), { language: state.language });
  };
}

function setupNewGameForm() {
  const select = el.newGameDifficulty;
  const difficulties = Object.keys(gameConfig?.difficulties || {}).filter((k) => k !== 'default');
  const fallback = gameConfig?.global?.app?.default_difficulty || difficulties[0] || 'laag';
  select.innerHTML = '';
  for (const key of (difficulties.length ? difficulties : [fallback])) {
    const option = document.createElement('option');
    option.value = key;
    option.textContent = t(`difficulty.${key}`, key);
    select.append(option);
  }
  select.value = difficulties.includes(fallback) ? fallback : (difficulties[0] || fallback);
}

function setupLocalSettings() {
  const sound = document.getElementById('sound-select');
  const stored = localStorage.getItem('aplw.sound') || 'on';
  if (sound) { sound.value = stored; sound.onchange = () => { localStorage.setItem('aplw.sound', sound.value); setStatus(t('web.status.soundSaved'), { sound: sound.value }); }; }
  const strict = document.getElementById('strictness-select');
  if (strict) strict.onchange = async () => {
    if (!state.activeGameID || !state.sessionID) { setStatus(t('web.status.openFirstStrictness')); return; }
    try {
      if (!wsSend({ type: 'strictness', level: strict.value })) {
        const res = await fetch(`/api/games/${state.activeGameID}/strictness`, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({ sessionID: state.sessionID, level: strict.value }) });
        const msg = await res.json();
        if (!res.ok) throw new Error(msg.error || 'strictness failed');
        if (msg.snapshot) applySnapshot(msg);
      }
      setStatus(t('status.strictnessUpdated'), { level: strict.value });
    } catch (err) {
      setStatus(`${t('web.status.strictnessFailed')}: ${err.message}`);
    }
  };
}

async function tryRestoreSession() {
  if (!state.activeGameID || !state.sessionID) return;
  try {
    const response = await api.openGame(state.activeGameID, { sessionID: state.sessionID });
    state.sessionID = response.sessionID;
    state.activeGameID = response.game.id;
    saveSession();
    setActiveControls(true);
    applySnapshot(response, response.game);
    startHeartbeat();
    startTickLoop();
    connectSocket();
    await refreshEvents();
    setStatus(t('web.status.sessionRestored'), { gameID: state.activeGameID });
  } catch {
    clearActiveState();
  }
}

async function boot() {
  setupTabs();
  setupLanguage();
  setupLocalSettings();
  setupNewGameForm();
  wireTableSelection();
  wireDetailsActions();
  wireControls();
  renderEventPrefs();
  if (el.mapWalkAround) { el.mapWalkAround.setAttribute('aria-pressed', 'false'); el.mapWalkAround.classList.remove('hidden'); }
  if (el.walkBackToMap) el.walkBackToMap.classList.add('hidden');
  document.documentElement.lang = state.language;
  const health = await api.health().catch(() => null);
  setStatus(t('web.status.loaded'), { language: state.language, availableLanguages: i18n.languages, configDefaultDifficulty: gameConfig?.global?.app?.default_difficulty ?? null, health });
  await loadGames();
  await tryRestoreSession();
}

window.addEventListener('resize', () => { resize(); });

window.addEventListener('keydown', (e) => {
  if (isWalkInputTarget(e.target)) return;
  if (e.key === 'Escape' && walkMode) { e.preventDefault(); exitWalkMode(); return; }
  if (e.key === 'Enter' && walkMode && !isWalkInputTarget(e.target)) {
    const near = walkNearbyEntity();
    if (near && near.d <= 10) { e.preventDefault(); selectEntity(near.kind, near.id, near.name); }
  }
  if (!walkMode || isWalkBlocked()) return;
  const key = String(e.key || '').toLowerCase();
  if (['w','a','s','d','q','e','arrowup','arrowdown','arrowleft','arrowright'].includes(key)) {
    walkKeys.add(key);
    e.preventDefault();
  }
});
window.addEventListener('keyup', (e) => { walkKeys.delete(String(e.key || '').toLowerCase()); });
window.addEventListener('blur', () => { walkKeys.clear(); walkLastTs = 0; });

document.getElementById('refresh-games').onclick = () => loadGames().catch(err => setStatus(err.message));
document.getElementById('new-game').onclick = createGame;
el.close.onclick = closeGame;
el.refreshEvents.onclick = () => refreshEvents();
if (el.refreshEventsMain) el.refreshEventsMain.onclick = () => refreshEvents();
el.refreshSnapshot.onclick = () => refreshSnapshot().catch(err => setStatus(err.message));
el.advance1.onclick = () => advance(1);
el.advance60.onclick = () => advance(60);
el.advanceDay.onclick = () => advance(1440);
el.speed.onchange = () => {
  state.speed = Number(el.speed.value);
  document.querySelectorAll('.btn.speed[data-speed]').forEach(b=>b.classList.toggle('active', Number(b.dataset.speed) === state.speed));
  pushSettings();
};
document.querySelectorAll('.btn.speed[data-speed]').forEach((btn) => {
  btn.onclick = () => {
    state.speed = Number(btn.dataset.speed);
    if (el.speed) el.speed.value = String(state.speed);
    document.querySelectorAll('.btn.speed[data-speed]').forEach(b=>b.classList.toggle('active', b===btn));
    pushSettings();
  };
});
el.togglePause.onclick = () => { state.isPaused = !state.isPaused; el.togglePause.textContent = state.isPaused ? t('label.resume') : t('label.pause'); pushSettings(); };



resize();
animate();
boot().catch(err => setStatus(`${t('status.actionFailed')}: ${err.message}`));
