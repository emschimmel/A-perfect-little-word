import './style.css';
import { api } from './api.js';
import { i18n } from './i18n.js';
import { createMap3D } from './map3d.js';
import { state, gameConfig } from './state.js';
import { el } from './ui/dom.js';
import { t, fmtTime, seasonName } from './ui/format.js';
import { renderAll } from './ui/render/tables.js';
import { renderEvents, isEventSubscribed } from './ui/render/events.js';
import { renderDetails } from './ui/render/details.js';
import { sendCommand } from './ui/actions.js';

const ui = { notices: [], notifications: [], follow: null };

function setStatus(message, data) {
  const text = typeof message === 'string' ? message : JSON.stringify(message, null, 2);
  el.status.textContent = data ? `${text}\n${JSON.stringify(data, null, 2)}` : text;
  pushNotice(typeof message === 'string' ? message : t('status.updated','Updated'));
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
    const close = document.createElement('button');
    close.className = 'secondary small-btn';
    close.setAttribute('data-testid', 'notification-dismiss');
    close.setAttribute('aria-label', t('action.dismissNotice', 'Dismiss'));
    close.textContent = '×';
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

function setupTabs() {
  const tabs = [...document.querySelectorAll('.tab[data-tab]')];
  const panels = [...document.querySelectorAll('.tab-panel[id]')];
  const menu = document.getElementById('menu');
  const toggle = document.getElementById('menu-toggle');
  const label = document.getElementById('menu-toggle-label');
  const setLabel = () => {
    const active = tabs.find((t) => t.classList.contains('active'));
    if (label) label.textContent = `☰ ${active?.textContent?.trim() || t('tab.map','Map')}`;
  };
  if (toggle && menu) {
    toggle.onclick = () => {
      const open = menu.classList.toggle('open');
      toggle.setAttribute('aria-expanded', open ? 'true' : 'false');
    };
  }
  if (!tabs.length || !panels.length) { setLabel(); return; }
  for (const tab of tabs) {
    tab.addEventListener('click', (e) => {
      e.preventDefault();
      const target = tab.dataset.tab;
      for (const tEl of tabs) tEl.classList.toggle('active', tEl.dataset.tab === target);
      for (const p of panels) p.classList.toggle('active', p.id === `tab-${target}`);
      setLabel();
      if (menu && toggle && window.matchMedia('(max-width: 979px)').matches) {
        menu.classList.remove('open');
        toggle.setAttribute('aria-expanded', 'false');
      }
      if (target === 'map') requestAnimationFrame(() => resize());
    });
  }
  setLabel();
}

function renderGames() {
  el.games.innerHTML = '';
  if (!state.games.length) {
    el.games.innerHTML = `<div class="subtle">${t('status.noGames', 'No games yet.')}</div>`;
    return;
  }
  for (const game of state.games) {
    const node = document.createElement('div');
    node.className = 'game';
    node.dataset.testid = 'game-select';
    const name = document.createElement('div');
    name.className = 'game-name';
    name.textContent = game.name;
    const meta = document.createElement('div');
    meta.className = 'game-meta';
    meta.dataset.testid = 'game-lock-state';
    const locked = game.locked ? ` · ${t('web.locked','locked')}` : '';
    const over = game.isGameOver ? ` · ${t('event.kind.gameOver','Game over')}` : '';
    meta.textContent = `${t('label.day', 'Day')} ${game.day} · ${game.population} ${t('tab.workers','workers').toLowerCase()} · ${game.difficulty}${locked}${over}`;
    const actions = document.createElement('div');
    actions.className = 'game-actions';

    const openBtn = document.createElement('button');
    openBtn.className = 'secondary';
    openBtn.dataset.testid = 'game-continue';
    openBtn.textContent = game.isGameOver ? t('games.action.viewVillage','View village') : t('action.open','Open');
    openBtn.onclick = () => openGame(game.id);

    const renameBtn = document.createElement('button');
    renameBtn.className = 'secondary';
    renameBtn.dataset.testid = 'game-rename';
    renameBtn.textContent = t('action.rename','Rename');
    renameBtn.onclick = () => renameGame(game);

    const deleteBtn = document.createElement('button');
    deleteBtn.className = 'danger';
    deleteBtn.dataset.testid = 'game-delete';
    deleteBtn.textContent = t('action.delete','Delete');
    deleteBtn.onclick = () => deleteGame(game);

    actions.append(openBtn, renameBtn, deleteBtn);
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
    setStatus(t('status.created', 'Game created.'), game);
  } catch (err) {
    setStatus(`${t('status.createFailed', 'Aanmaken mislukt')}: ${err.message}`);
  }
}

async function renameGame(game) {
  const next = prompt(t('prompt.renameGame', 'New game name:'), game.name);
  if (next === null) return;
  const name = next.trim();
  if (!name) return;
  try {
    await api.renameGame(game.id, name);
    await loadGames();
    setStatus(t('status.renamed', 'Spel hernoemd.'), { id: game.id, name });
  } catch (err) {
    setStatus(`${t('status.renameFailed', 'Rename failed')}: ${err.message}`);
  }
}

async function deleteGame(game) {
  if (!confirm(`${t('confirm.deleteGame', 'Delete game? This cannot be undone.')} (${game.name})`)) return;
  try {
    await api.deleteGame(game.id);
    if (state.activeGameID === game.id) clearActiveState();
    await loadGames();
    setStatus(t('status.deleted', 'Spel verwijderd.'));
  } catch (err) {
    setStatus(`${t('status.deleteFailed', 'Delete failed')}: ${err.message}`);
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
      else if (msg.error) setStatus(`${t('web.wsError', 'WS')}: ${msg.error}`);
    } catch {}
  };
  ws.onclose = () => { if (state.ws === ws) state.ws = null; if (state.wsWanted) scheduleWsReconnect(); };
  ws.onerror = () => { try { ws.close(); } catch {} };
}

function applySnapshot(responseOrSnapshot, game = null) {
  const snapshot = responseOrSnapshot.snapshot ?? responseOrSnapshot;
  state.snapshot = snapshot;
  const name = game?.name || snapshot.villageName || t('web.villageFallback','Village');
  const time = fmtTime(snapshot.dayProgress);
  if (state.activeGameID) el.active.textContent = `${name} (${t('label.day', 'Day')} ${snapshot.day} ${time})`;
  el.title.textContent = name;
  el.meta.textContent = `${t('label.day', 'Day')} ${snapshot.day} ${time} · ${seasonName(snapshot.season)} · ${t('tab.workers','workers')}: ${snapshot.workers?.length ?? 0} · ${t('web.schema', 'Schema')} ${snapshot.schemaVersion ?? '-'}`;
  if (typeof snapshot.isPaused === 'boolean') {
    state.isPaused = snapshot.isPaused;
    el.togglePause.textContent = state.isPaused ? t('label.resume','Resume') : t('label.pause','Pause');
  }
  if (typeof snapshot.speed === 'number' && Number.isFinite(snapshot.speed)) {
    state.speed = snapshot.speed;
    if (el.speed) el.speed.value = String(snapshot.speed);
  }
  const strict = snapshot.queen?.strictness;
  if (strict && el.strictness) el.strictness.value = strict;
  if (el.generalRisk && typeof snapshot.generalRiskLevel === 'number') el.generalRisk.value = String(snapshot.generalRiskLevel);
  if (el.settingsGeneralRisk && typeof snapshot.generalRiskLevel === 'number') el.settingsGeneralRisk.value = String(snapshot.generalRiskLevel);
  if (el.topbarMultiplayer) el.topbarMultiplayer.textContent = state.activeGameID ? t('settings.multi.indicator','LAN') : t('web.multiplayerUnavailableShort','LAN session lock');
  if (snapshot.isGameOver) {
    el.meta.textContent = `${el.meta.textContent} · ${t('event.kind.gameOver','Game over')}`;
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
  state.selection = null;
  ui.follow = null;
  saveSession();
  setActiveControls(false);
  el.active.textContent = t('status.noActiveGame', 'No game open.');
  el.title.textContent = t('web.villageOverview', 'Village overview');
  el.meta.textContent = t('web.openToLoadSnapshot', 'Open a game to load a snapshot.');
  if (el.topbarMultiplayer) el.topbarMultiplayer.textContent = t('web.multiplayerUnavailableShort','LAN session lock');
  map3d.clear();
  renderAll({}, state.workerFilter);
  renderDetails(null, null);
  renderEvents([]);
  const msg = `<li class="subtle">${t('web.openToSeeEvents','Open a game to see events.')}</li>`;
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
      setStatus(`${t('web.status.simFailed','Simulation failed')}: ${err.message}`);
      state.isPaused = true;
      el.togglePause.textContent = t('label.resume','Resume');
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
    setStatus(t('status.opened', 'Game opened. Snapshot loaded.'), { sessionID: state.sessionID, gameID: state.activeGameID });
  } catch (err) {
    setStatus(`${t('status.openFailed', 'Open failed')}: ${err.message}`);
    await loadGames();
  }
}

async function refreshSnapshot() {
  if (!state.activeGameID || !state.sessionID) return;
  try {
    const response = await api.snapshot(state.activeGameID, state.sessionID);
    applySnapshot(response);
    setStatus(t('web.status.snapshotRefreshed','Snapshot ververst.'));
  } catch (err) {
    setStatus(`${t('web.status.refreshFailed','Refresh failed')}: ${err.message}`);
  }
}

async function closeGame() {
  if (!state.activeGameID || !state.sessionID) return;
  try {
    if (!wsSend({ type: 'close' })) await api.closeGame(state.activeGameID, state.sessionID);
    setStatus(t('status.closed', 'Game saved and closed.'));
  } catch (err) {
    setStatus(`${t('status.closeFailed', 'Close failed')}: ${err.message}`);
  }
  clearActiveState();
  await loadGames();
}

async function advance(minutes) {
  if (!state.activeGameID || !state.sessionID) return;
  try {
    if (wsSend({ type: 'advance', minutes })) { setStatus(`${t('label.simulation','Simulatie')} +${minutes} min (WS).`); return; }
    const response = await api.advance(state.activeGameID, state.sessionID, minutes);
    applySnapshot(response);
    setStatus(`${t('label.simulation','Simulatie')} +${minutes} min.`);
  } catch (err) {
    setStatus(`${t('status.actionFailed','Action failed')}: ${err.message}`);
  }
}

async function pushSettings() {
  if (!state.activeGameID || !state.sessionID) return;
  try {
    if (wsSend({ type: 'settings', isPaused: state.isPaused, speed: state.speed })) return;
    const response = await api.settings(state.activeGameID, state.sessionID, { isPaused: state.isPaused, speed: state.speed });
    applySnapshot(response);
  } catch (err) {
    setStatus(`${t('web.status.settingsFailed','Settings failed')}: ${err.message}`);
  }
}

async function refreshEvents() {
  if (!state.activeGameID || !state.sessionID) {
    renderEvents([]);
    const msg = `<li class="subtle">${t('web.openToSeeEvents','Open a game to see events.')}</li>`;
    if (el.events) el.events.innerHTML = msg;
    if (el.eventsMain) el.eventsMain.innerHTML = msg;
    return;
  }
  try {
    const res = await fetch(`/api/games/${state.activeGameID}/events?sessionID=${encodeURIComponent(state.sessionID)}&limit=100`);
    const page = await res.json();
    state.events = page.events || [];
    renderEvents(state.events, { severity: el.eventSeverity?.value || '', type: el.eventType?.value?.trim() || '' });
  } catch (err) {
    const msg = `<li class="subtle">${t('web.status.eventsFailed','Failed to load events.')} ${err.message}</li>`;
    if (el.events) el.events.innerHTML = msg;
    if (el.eventsMain) el.eventsMain.innerHTML = msg;
  }
}

const map3d = createMap3D(document.getElementById('scene'));

function focusSelection() {
  if (!state.selection || !state.snapshot) return;
  const sel = state.selection;
  const s = state.snapshot;
  const lists = { worker: s.workers, building: s.buildings, house: s.houses, animal: s.animals, gatherable: s.gatherables, meadow: s.meadows, coop: (s.coops||[]).map(c=>({id:c.buildingID ?? c.id, position:c.position, gridPosition:c.gridPosition, location:c.location})) };
  let obj = (lists[sel.kind] || []).find((x) => String(x.id) === String(sel.id));
  if (sel.kind === 'castle') obj = s.castle;
  if (sel.kind === 'station') obj = s.trainStation;
  if (sel.kind === 'bus') obj = s.busService;
  if (sel.kind === 'hotel') obj = s.hotel;
  const p = obj?.gridPosition ?? obj?.position ?? obj?.location;
  if (p && typeof p.x === 'number' && typeof p.y === 'number') map3d.focusOn(p.x, p.y);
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
  if (follow.kind === 'worker') {
    const w = lists.worker.find((x) => String(x.id) === String(follow.id));
    const p = w?.gridPosition ?? w?.position;
    if (p && typeof p.x === 'number') map3d.focusOn(p.x, p.y);
    el.mapFollowText.textContent = `${t('follow.label','Following')}: ${w?.name || follow.id}`;
    el.mapFollowBanner.classList.remove('hidden');
    el.mapFollowBanner.dataset.testid = 'map-following-worker';
    if (el.mapFollowStop) el.mapFollowStop.dataset.testid = 'map-follow-worker-stop';
    return;
  }
  if (follow.kind === 'queen') {
    const p = state.snapshot.castle?.position;
    if (p && typeof p.x === 'number') map3d.focusOn(p.x, p.y);
    el.mapFollowText.textContent = `${t('follow.label','Following')}: ${state.snapshot.queen?.name || t('building.type.castle','Castle')}`;
    el.mapFollowBanner.classList.remove('hidden');
    el.mapFollowBanner.dataset.testid = 'map-following-queen';
    if (el.mapFollowStop) el.mapFollowStop.dataset.testid = 'map-follow-queen-stop';
    return;
  }
  el.mapFollowBanner.classList.add('hidden');
}
map3d.setOnPick((hit) => {
  if (!hit?.kind || hit.id == null) return;
  state.selection = { kind: hit.kind, id: hit.id };
  renderDetails(state.snapshot, state.selection);
  syncSelectionHighlight();
  if (el.mapSelectionBadge) {
    const kindLabel = t(`web.kind.${hit.kind}`, hit.kind);
    el.mapSelectionBadge.textContent = `${t('web.selectionKind', 'Selection')}: ${kindLabel} · ${hit.label || hit.id}`;
    el.mapSelectionBadge.classList.remove('hidden');
  }
  const tab = document.querySelector('.tab[data-tab="map"]');
  if (tab) tab.classList.add('active');
});
function resize() { const wrap = document.getElementById('scene-wrap'); map3d.resize(wrap.clientWidth, wrap.clientHeight); }
function animate() { requestAnimationFrame(animate); map3d.frame(); }

function syncSelectionHighlight() {
  document.querySelectorAll('tr[data-kind][data-id]').forEach((tr) => {
    const on = state.selection && tr.dataset.kind === state.selection.kind && String(tr.dataset.id) === String(state.selection.id);
    tr.classList.toggle('selected', !!on);
  });
}

function selectFromRow(target) {
  const tr = target?.closest?.('tr[data-kind][data-id]');
  if (!tr) return;
  state.selection = { kind: tr.dataset.kind, id: tr.dataset.id };
  renderDetails(state.snapshot, state.selection);
  syncSelectionHighlight();
}

async function runCommand(command, okMessage) {
  try {
    const res = await sendCommand(command);
    if (res?.snapshot) applySnapshot(res);
    if (okMessage) setStatus(okMessage);
  } catch (err) {
    setStatus(`${t('status.actionFailed','Action failed')}: ${err.message}`);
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
        await runCommand({ type: 'renameWorker', id: Number(sel.id), name }, t('status.renamed','Renamed.'));
      } else if (btn.id === 'rename-building-btn') {
        const name = document.getElementById('rename-building-name')?.value?.trim();
        if (!name) return;
        await runCommand({ type: 'renameBuilding', id: Number(sel.id), name }, t('status.renamed','Renamed.'));
      } else if (btn.id === 'apply-appearance-btn') {
        const targetID = sel.kind === 'castle' ? Number(state.snapshot?.castle?.id) : Number(sel.id);
        if (!Number.isFinite(targetID)) return;
        const wall = document.getElementById('appearance-wall')?.value;
        const roof = document.getElementById('appearance-roof')?.value ?? null;
        const layoutRaw = document.getElementById('appearance-layout')?.value;
        const skinRaw = document.getElementById('appearance-skin')?.value;
        const payload = { type: 'setBuildingAppearance', id: targetID, wall, roof, layout: layoutRaw == null ? null : Number(layoutRaw) };
        if (skinRaw != null) payload.houseSkin = Number(skinRaw);
        await runCommand(payload, t('status.updated','Updated.'));
      } else if (btn.id === 'house-risk-btn') {
        const level = Number(document.getElementById('house-risk-select')?.value ?? 0);
        await runCommand({ type: 'setHouseRisk', houseID: Number(sel.id), level }, t('status.strictnessUpdated','Updated.'));
      } else if (btn.id === 'open-bridge-btn') {
        await runCommand({ type: 'openCastleBridge' }, t('status.updated','Updated.'));
      } else if (btn.id === 'add-cat-btn' && sel.kind === 'house') {
        await runCommand({ type: 'addCat', houseID: Number(sel.id) }, t('status.updated','Updated.'));
      } else if (btn.id === 'set-farm-type-btn' && sel.kind === 'building') {
        const farmType = document.getElementById('farm-type-select')?.value;
        if (farmType) await runCommand({ type: 'setFarmType', buildingID: Number(sel.id), farmType }, t('status.updated','Updated.'));
      } else if (btn.id === 'focus-selection-btn') {
        focusSelection();
        const tab = document.querySelector('.tab[data-tab="map"]');
        tab?.click();
      } else if (btn.id === 'add-coop-animal-btn') {
        const coopID = Number(btn.dataset.coopId);
        const kind = document.getElementById('add-coop-animal-kind')?.value || 'hen';
        const motherRaw = document.getElementById('add-coop-mother-id')?.value?.trim();
        const motherID = motherRaw ? Number(motherRaw) : null;
        await runCommand({ type: 'addCoopAnimal', coopID, kind, motherID }, t('status.updated','Updated.'));
      }
    } catch (err) {
      setStatus(`${t('status.actionFailed','Action failed')}: ${err.message}`);
    }
  });
}

const EVENT_TYPES = ['gameOver','villagerDeath','queenIntervention','starvationWarning','childAtRisk','buildingCollapse','homelessness','birth','adulthood','adoption','move','starvationRecovery','skillLevelUp','buildingCompleted','buildingUpgradeCompleted','constructionAbandoned','marketOpened','gatheringChest','mouseFoodLoss','catCatchesMouse','mouseAppearsOrDies','buildingWorkStarted','marketTrade','jobOrStudyAssignment','catAssignedOrRehomed','coopLifecycle','slippedOnIce','immigrationArrival','pregnancyStarted','busInstructionFailed','busJourneyFailed','feastStarted'];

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
      renderEvents(state.events || [], { severity: el.eventSeverity?.value || '', type: el.eventType?.value?.trim() || '' });
    };
    const label = document.createElement('label');
    label.className = 'subtle';
    label.style.display = 'flex';
    label.style.gap = '6px';
    label.style.alignItems = 'center';
    const name = document.createElement('span');
    name.textContent = t(`event.kind.${type}`, type);
    name.style.flex = '1';
    label.append(cb, name);
    const sel = document.createElement('select');
    sel.dataset.testid = 'settings-event-severity';
    sel.style.width = 'auto';
    sel.style.marginTop = '0';
    const opts = [['', t('events.severity.default','Default')], ['low','low'], ['normal','normal'], ['high','high'], ['critical','critical']];
    for (const [v, txt] of opts) {
      const o = document.createElement('option'); o.value = v; o.textContent = txt; sel.append(o);
    }
    sel.value = state.eventPrefs.severity[type] || '';
    sel.onchange = () => {
      if (sel.value) state.eventPrefs.severity[type] = sel.value; else delete state.eventPrefs.severity[type];
      saveEventPrefs();
      renderEvents(state.events || [], { severity: el.eventSeverity?.value || '', type: el.eventType?.value?.trim() || '' });
    };
    row.append(label, sel);
    root.append(row);
  }
}

function wireControls() {
  if (el.mapReset) el.mapReset.onclick = () => { map3d.resetCamera(); if (el.mapZoom) el.mapZoom.value = String(Math.round(map3d.getZoomDistance())); };
  if (el.mapFocus) el.mapFocus.onclick = () => focusSelection();
  if (el.mapRotateLeft) el.mapRotateLeft.onclick = () => map3d.rotateBy(0.22);
  if (el.mapRotateRight) el.mapRotateRight.onclick = () => map3d.rotateBy(-0.22);
  if (el.mapZoom) {
    el.mapZoom.value = String(Math.round(map3d.getZoomDistance()));
    el.mapZoom.oninput = () => map3d.setZoomDistance(Number(el.mapZoom.value));
  }
  if (el.mapStreetView) el.mapStreetView.onchange = () => map3d.setStreetView(!!el.mapStreetView.checked);
  if (el.mapFollowStop) el.mapFollowStop.onclick = () => { ui.follow = null; updateFollow(); };
  if (el.detailClose) el.detailClose.onclick = () => { state.selection = null; if (el.mapSelectionBadge) { el.mapSelectionBadge.classList.add('hidden'); el.mapSelectionBadge.textContent=''; } renderDetails(state.snapshot, null); syncSelectionHighlight(); };
  if (el.mapClose) el.mapClose.onclick = () => { state.selection = null; ui.follow = null; if (el.mapSelectionBadge) { el.mapSelectionBadge.classList.add('hidden'); el.mapSelectionBadge.textContent=''; } renderDetails(state.snapshot, null); syncSelectionHighlight(); updateFollow(); };
  if (el.focusQueen) el.focusQueen.onclick = () => { state.selection = { kind: 'castle', id: state.snapshot?.castle?.id ?? 1 }; renderDetails(state.snapshot, state.selection); syncSelectionHighlight(); focusSelection(); };
  if (el.focusJester) el.focusJester.onclick = () => { state.selection = { kind: 'castle', id: state.snapshot?.castle?.id ?? 1 }; renderDetails(state.snapshot, state.selection); syncSelectionHighlight(); focusSelection(); pushNotice(t('action.findJester','Go to the jester')); };
  if (el.noticeDismiss) el.noticeDismiss.onclick = dismissNotice;
  if (el.notificationsDismissAll) el.notificationsDismissAll.onclick = () => { ui.notifications = []; renderNotifications(); };
  if (el.settingsOpen) el.settingsOpen.onclick = () => el.settingsPanel?.scrollIntoView({ behavior: 'smooth', block: 'start' });
  if (el.settingsClose) el.settingsClose.onclick = () => document.getElementById('topbar')?.scrollIntoView({ behavior: 'smooth', block: 'start' });
  const walkBtn = document.getElementById('toggle-walk');
  if (walkBtn) { walkBtn.disabled = false; walkBtn.onclick = () => setStatus(t('web.walkNotAvailable','Walk mode is not available in the web frontend (Mac/SceneKit-only). Use the map and tables instead.')); }
  if (el.applyGeneralRisk) el.applyGeneralRisk.onclick = () => runCommand({ type: 'setGeneralRisk', level: Number(el.generalRisk?.value ?? 0) }, t('status.updated','Updated.'));
  if (el.settingsGeneralRisk) el.settingsGeneralRisk.onchange = () => runCommand({ type: 'setGeneralRisk', level: Number(el.settingsGeneralRisk.value) }, t('status.updated','Updated.'));
  if (el.hideDeadWorkers) el.hideDeadWorkers.onchange = () => { state.workerFilter.hideDead = !!el.hideDeadWorkers.checked; renderAll(state.snapshot || {}, state.workerFilter); renderDetails(state.snapshot, state.selection); syncSelectionHighlight(); };
  if (el.workerSort) el.workerSort.onchange = () => { state.workerFilter.sort = el.workerSort.value || ''; renderAll(state.snapshot || {}, state.workerFilter); renderDetails(state.snapshot, state.selection); syncSelectionHighlight(); };
  if (el.toggleImmigration) el.toggleImmigration.onclick = () => runCommand({ type: 'setImmigrationEnabled', enabled: !(state.snapshot?.immigrationEnabled ?? true) }, t('status.updated','Updated.'));
  if (el.toggleScavenger) el.toggleScavenger.onclick = () => runCommand({ type: 'setScavengerHuntEnabled', enabled: !(state.snapshot?.scavengerHuntEnabled ?? true) }, t('status.updated','Updated.'));
  if (el.openBridge) el.openBridge.onclick = () => runCommand({ type: 'openCastleBridge' }, t('status.updated','Updated.'));
  if (el.renameVillageBtn) el.renameVillageBtn.onclick = () => { const name = el.renameVillage?.value?.trim(); if (name) runCommand({ type: 'renameVillage', name }, t('status.renamed','Renamed.')); };
  if (el.renameQueenBtn) el.renameQueenBtn.onclick = () => { const name = el.renameQueen?.value?.trim(); if (name) runCommand({ type: 'renameQueen', name }, t('status.renamed','Renamed.')); };
  if (el.eventSeverity) el.eventSeverity.onchange = () => renderEvents(state.events || [], { severity: el.eventSeverity.value || '', type: el.eventType?.value?.trim() || '' });
  if (el.eventType) el.eventType.oninput = () => renderEvents(state.events || [], { severity: el.eventSeverity?.value || '', type: el.eventType.value?.trim() || '' });
  if (el.addCoop) el.addCoop.onclick = () => runCommand({ type: 'addCoop' }, t('status.updated','Updated.'));
  document.addEventListener('click', async (e) => {
    const btn = e.target?.closest?.('button[data-action]');
    if (!btn) return;
    const action = btn.dataset.action;
    if (action === 'remove-coop') {
      const coopID = Number(btn.dataset.coopId);
      if (!Number.isFinite(coopID)) return;
      if (!confirm(t('web.deleteConfirm','Delete? This cannot be undone.'))) return;
      await runCommand({ type: 'removeCoop', coopID }, t('status.deleted','Deleted.'));
    }
    if (action === 'save-fair-price') {
      const kind = btn.dataset.fairKind;
      const input = document.querySelector(`input[data-fair-kind="${CSS.escape(kind)}"]`);
      const price = Number(input?.value);
      if (!kind || !Number.isFinite(price)) return;
      await runCommand({ type: 'setFairSouvenirPrice', kind, price }, t('status.updated','Updated.'));
    }
    if (action === 'save-fair-attraction') {
      const attraction = btn.dataset.fairAttraction;
      const input = document.querySelector(`input[data-fair-attraction="${CSS.escape(attraction)}"]`);
      const name = input?.value?.trim();
      if (!attraction || !name) return;
      await runCommand({ type: 'renameFairAttraction', kind: attraction, name }, t('status.updated','Updated.'));
    }
    if (action === 'rename-cat') {
      const catID = Number(btn.dataset.catId);
      const input = document.querySelector(`input.cat-name-input[data-cat-id="${CSS.escape(String(catID))}"]`);
      const name = input?.value?.trim();
      if (!Number.isFinite(catID) || !name) return;
      await runCommand({ type: 'renameCat', catID, name }, t('status.catRenamed','Katnaam bijgewerkt.'));
    }
    if (action === 'remove-cat') {
      const catID = Number(btn.dataset.catId);
      if (!Number.isFinite(catID)) return;
      if (!confirm(t('web.deleteCatConfirm','Remove cat?'))) return;
      await runCommand({ type: 'removeCat', catID }, t('status.catRemoved','Kat verwijderd.'));
    }
    if (action === 'rename-coop-animal') {
      const coopID = Number(btn.dataset.coopId);
      const animalID = Number(btn.dataset.animalId);
      const input = document.querySelector(`input.coop-animal-name-input[data-coop-animal-id="${CSS.escape(String(animalID))}"]`);
      const name = input?.value?.trim();
      if (!Number.isFinite(coopID) || !Number.isFinite(animalID) || !name) return;
      await runCommand({ type: 'renameCoopAnimal', coopID, animalID, name }, t('status.animalRenamed','Diernaam bijgewerkt.'));
    }
    if (action === 'add-coop-hen' || action === 'add-coop-rooster') {
      const coopID = Number(btn.dataset.coopId);
      if (!Number.isFinite(coopID)) return;
      const kind = action === 'add-coop-hen' ? 'hen' : 'rooster';
      await runCommand({ type: 'addCoopAnimal', coopID, kind, motherID: null }, t('status.updated','Updated.'));
    }
    if (action === 'rename-horse') {
      const horseID = Number(btn.dataset.horseId);
      const input = document.querySelector(`input.horse-name-input[data-horse-id="${CSS.escape(String(horseID))}"]`);
      const name = input?.value?.trim();
      if (!Number.isFinite(horseID) || !name) return;
      await runCommand({ type: 'renameMeadowHorse', id: horseID, name }, t('status.renamed','Renamed.'));
    }
    if (action === 'remove-coop-animal') {
      const coopID = Number(btn.dataset.coopId);
      const animalID = Number(btn.dataset.animalId);
      if (!Number.isFinite(coopID) || !Number.isFinite(animalID)) return;
      if (!confirm(t('web.deleteConfirm','Delete? This cannot be undone.'))) return;
      await runCommand({ type: 'removeCoopAnimal', coopID, animalID }, t('status.animalRemoved','Dier verwijderd.'));
    }
  });
}

function applyLanguageToStaticUI() {
  const set = (id, key, fallback) => { const n = document.getElementById(id); if (n) n.textContent = t(key, fallback ?? n.textContent); };
  const setPh = (id, key, fallback) => { const n = document.getElementById(id); if (n) n.placeholder = t(key, fallback ?? n.placeholder); };
  document.querySelectorAll('[data-i18n]').forEach((n) => { const k = n.getAttribute('data-i18n'); if (k) n.textContent = t(k, n.textContent); });
  document.querySelectorAll('[data-i18n-placeholder]').forEach((n) => { const k = n.getAttribute('data-i18n-placeholder'); if (k) n.setAttribute('placeholder', t(k, n.getAttribute('placeholder') || '')); });
  document.querySelectorAll('[data-i18n-aria-label]').forEach((n) => { const k = n.getAttribute('data-i18n-aria-label'); if (k) n.setAttribute('aria-label', t(k, n.getAttribute('aria-label') || '')); });
  set('hdr-server','web.server','LAN Server');
  set('hdr-subtitle','web.subtitle');
  set('lbl-new-game','label.newGame','New game');
  set('lbl-difficulty','label.difficulty','Difficulty');
  set('new-game','action.createGame','Create new game');
  setPh('new-game-name','label.name','Name');
  set('hdr-active','label.activeGame','Active game');
  if (el.active && !state.activeGameID) el.active.textContent = t('status.noActiveGame', 'No game open.');
  set('close-game','label.saveAndClose','Save & close');
  set('refresh-snapshot','label.refreshSnapshot','Refresh snapshot');
  set('lbl-speed','label.speed','Speed');
  set('toggle-pause', state.isPaused ? 'label.resume':'label.pause', state.isPaused ? 'Resume':'Pause');
  set('settings-open','settings.toolbar.label','Settings');
  set('hdr-settings','label.settingsBrowser','Settings (browser)');
  set('settings-close','action.close','Close');
  set('lbl-language','settings.language','Language');
  set('lbl-sound','label.sound','Sound');
  const sound = document.getElementById('sound-select');
  if (sound) { const on=sound.querySelector('option[value="on"]'); const off=sound.querySelector('option[value="off"]'); if(on) on.textContent=t('label.on','On'); if(off) off.textContent=t('label.off','Off'); }
  set('lbl-strictness','label.strictness','Queen strictness (game)');
  const strict = document.getElementById('strictness-select');
  if (strict) {
    const labels = {friendly:'strictness.friendly',lessEasy:'strictness.lessEasy',medium:'strictness.medium',moreStrict:'strictness.moreStrict',strict:'strictness.strict',veryStrict:'strictness.veryStrict',extremelyStrict:'strictness.extremelyStrict'};
    for (const opt of strict.options) opt.textContent = t(labels[opt.value] || opt.value, opt.textContent);
  }
  set('lbl-settings-hint','label.settingsHint');
  set('lbl-settings-general-risk','web.generalRisk','General risk');
  set('lbl-settings-hunt','hunt.setting.title','Enable scavenger hunt');
  set('lbl-settings-style','settings.visualStyle','Visual style');
  const styleSel = document.getElementById('settings-style'); if (styleSel?.options[0]) styleSel.options[0].textContent = t('events.severity.default','Default');
  set('lbl-settings-multiplayer','settings.multi.permission','Find and connect to other villages on your local network.');
  set('settings-multiplayer-open','settings.multi.open','Open to LAN');
  set('settings-multiplayer-disconnect','settings.multi.disconnect','Disconnect');
  set('settings-multiplayer-retry','settings.multi.retry','Retry');
  set('settings-multiplayer-close','action.close','Close');
  set('settings-multiplayer-cancel','action.cancel','Cancel');
  set('lbl-settings-risk-household','settings.risk.household','Household risk');
  const rh = document.getElementById('settings-risk-household'); if (rh?.options[0]) rh.options[0].textContent = t('settings.risk.household','Household risk');
  set('settings-local-dialogue-enabled','label.on','On');
  set('settings-local-dialogue-model','chat.settings.model','Choose model');
  set('settings-local-dialogue-program','chat.settings.model','Choose model');
  set('settings-local-dialogue-disable','label.off','Off');
  const localDlg = document.querySelector('#settings-panel summary'); if (localDlg) localDlg.textContent = t('settings.localAi','Optional: use an AI model on this Mac');
  set('hdr-events-side','label.events','Events'); set('hdr-events-main','label.events','Events');
  set('refresh-events','action.refresh','Refresh'); set('refresh-events-main','action.refresh','Refresh');
  set('hdr-event-settings','web.eventNotifications','Event notifications');
  set('hdr-status','label.status','Status');
  if (el.status && (el.status.textContent === 'Ready.' || el.status.textContent === 'Web basis geladen.')) el.status.textContent = t('status.ready','Ready.');
  set('tabbtn-map','tab.map','Map'); set('tabbtn-workers','tab.workers','Workers'); set('tabbtn-houses','tab.houses','Houses');
  set('tabbtn-buildings','tab.buildings','Buildings'); set('tabbtn-farms','tab.farms','Farms'); set('tabbtn-coops','tab.coops','Chicken coops');
  set('tabbtn-main','tab.castle','Castle'); set('tabbtn-fair','tab.fair','Fair'); set('tabbtn-events','tab.events','Events');
  set('lbl-mapview','label.mapView');
  set('map-reset','label.resetCamera','Reset camera');
  set('map-focus','label.focusSelection','Focus selection');
  set('map-close','map.close','Close');
  set('toggle-walk','label.walkModeSoon','Walk mode (coming soon)');
  set('lbl-map-zoom','map.zoom','Zoom');
  set('lbl-street-view','label.streetView','Street view');
  const overlay=document.getElementById('overlay'); if(overlay) overlay.textContent=t('label.touchHint', overlay.textContent);
  set('map-state-loading','storage.loadingGames','Loading games…');
  set('map-follow-stop','action.stop','Stop');
  set('lbl-notifications','notifications.title','Notifications');
  set('notice-dismiss','action.close','Close');
  set('hdr-details','label.detailsActions','Details / actions');
  set('detail-close','action.close','Close');
  if (el.details && (el.details.textContent || '').includes('Click a row')) el.details.textContent = t('web.noDetails','Click a row or map object for details/actions.');
  set('refresh-games','action.refresh','Refresh');
  set('hdr-workers','tab.workers','Workers'); set('hdr-houses','tab.houses','Houses'); set('hdr-buildings','tab.buildings','Buildings');
  set('hdr-farms','tab.farms','Farms'); set('hdr-meadows','web.meadows','Meadows'); set('hdr-coops','tab.coops','Chicken coops');
  set('hdr-castle','tab.castle','Castle'); set('hdr-fair','tab.fair','Fair');
  set('lbl-general-risk','web.generalRisk','General risk'); set('apply-general-risk','web.setRisk','Set risk');
  set('lbl-hide-dead','web.hideDead','Hide deceased persons'); set('lbl-sort','web.sort','Sort');
  set('opt-sort-default','web.sort.default','Default'); set('opt-sort-workplace','web.sort.workplace','Workplace');
  set('opt-sort-home','web.sort.home','House'); set('opt-sort-name','web.sort.name','Name');
  const th=(id,key,fb)=>set(id,key,fb);
  th('th-w-name','web.name','Name'); th('th-w-sex','web.sex','Sex'); th('th-w-age','web.age','Age'); th('th-w-activity','web.activity','Activity'); th('th-w-home','web.home','Home'); th('th-w-workplace','web.workplace','Workplace'); th('th-w-skills','web.skills','Skills');
  th('th-h-name','web.name','Name'); th('th-h-level','web.level','Level'); th('th-h-residents','web.residents','Residents'); th('th-h-cats','web.cats','Cats'); th('th-h-budget','web.budget','Budget'); th('th-h-risk','web.risk','Risk'); th('th-h-stock','web.stock','Stock');
  th('th-b-name','web.name','Name'); th('th-b-type','web.type','Type'); th('th-b-level','web.level','Level'); th('th-b-workers','tab.workers','Workers'); th('th-b-status','web.status','Status'); th('th-b-today','web.today','Today'); th('th-b-info','web.info','Info');
  th('th-f-name','web.name','Name'); th('th-f-type','web.type','Type'); th('th-f-level','web.level','Level'); th('th-f-status','web.status','Status'); th('th-f-production','web.production','Production'); th('th-f-stock','web.stock','Stock');
  th('th-m-name','web.name','Name'); th('th-m-horses','web.horses','Horses'); th('th-m-names','web.name','Name'); th('th-m-position','web.position','Position');
  th('th-c-name','tab.coops','Chicken coop'); th('th-c-animals','web.animals','Animals'); th('th-c-eggs','web.eggs','Eggs'); th('th-c-food','web.food','Food'); th('th-c-actions','web.actions','Actions');
  th('th-e-day','web.day','Day'); th('th-e-time','web.time','Time'); th('th-e-severity','web.severity','Severity'); th('th-e-details','web.details','Details');
  set('open-bridge','web.openBridge','Open castle bridge'); set('toggle-immigration','web.immigrationToggle','Toggle immigration'); set('toggle-scavenger','web.scavengerToggle','Toggle scavenger hunt');
  setPh('rename-village','web.villageName','Village name'); setPh('rename-queen','web.queenName','Queen name');
  set('rename-village-btn','web.renameVillage','Rename village'); set('rename-queen-btn','web.renameQueen','Rename queen');
  set('focus-queen','action.findQueen','Go to the queen'); set('focus-jester','action.findJester','Go to the jester');
  set('add-coop','web.newCoop','+ New chicken coop');
  set('lbl-severity','web.severity','Severity'); set('lbl-type','web.type','Type');
  set('opt-sev-all','web.all','All'); set('opt-type-all','web.all','All');
  document.title = t('web.title','A Perfect Little World (LAN)');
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
    document.documentElement.lang = state.language;
    applyLanguageToStaticUI();
    renderEventPrefs();
    renderGames();
    if (state.snapshot) applySnapshot(state.snapshot);
    renderEvents(state.events || [], { severity: el.eventSeverity?.value || '', type: el.eventType?.value?.trim() || '' });
    setStatus(t('status.languageUpdated','Language updated (browser setting).'), { language: state.language });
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
    option.textContent = key;
    select.append(option);
  }
  select.value = difficulties.includes(fallback) ? fallback : (difficulties[0] || fallback);
}

function setupLocalSettings() {
  const sound = document.getElementById('sound-select');
  const stored = localStorage.getItem('aplw.sound') || 'on';
  if (sound) { sound.value = stored; sound.onchange = () => { localStorage.setItem('aplw.sound', sound.value); setStatus(t('web.status.soundSaved','Sound setting saved (browser).'), { sound: sound.value }); }; }
  const strict = document.getElementById('strictness-select');
  if (strict) strict.onchange = async () => {
    if (!state.activeGameID || !state.sessionID) { setStatus(t('web.status.openFirstStrictness','Open a game first to change strictness.')); return; }
    try {
      if (!wsSend({ type: 'strictness', level: strict.value })) {
        const res = await fetch(`/api/games/${state.activeGameID}/strictness`, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({ sessionID: state.sessionID, level: strict.value }) });
        const msg = await res.json();
        if (!res.ok) throw new Error(msg.error || 'strictness failed');
        if (msg.snapshot) applySnapshot(msg);
      }
      setStatus(t('status.strictnessUpdated','Strengheid bijgewerkt.'), { level: strict.value });
    } catch (err) {
      setStatus(`${t('web.status.strictnessFailed','Strengheid mislukt')}: ${err.message}`);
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
    setStatus(t('web.status.sessionRestored','Session restored.'), { gameID: state.activeGameID });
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
  document.documentElement.lang = state.language;
  const health = await api.health().catch(() => null);
  setStatus(t('web.status.loaded','Web basis geladen.'), { language: state.language, availableLanguages: i18n.languages, configDefaultDifficulty: gameConfig?.global?.app?.default_difficulty ?? null, health });
  await loadGames();
  await tryRestoreSession();
}

window.addEventListener('resize', resize);
document.getElementById('refresh-games').onclick = () => loadGames().catch(err => setStatus(err.message));
document.getElementById('new-game').onclick = createGame;
el.close.onclick = closeGame;
el.refreshEvents.onclick = () => refreshEvents();
if (el.refreshEventsMain) el.refreshEventsMain.onclick = () => refreshEvents();
el.refreshSnapshot.onclick = () => refreshSnapshot().catch(err => setStatus(err.message));
el.advance1.onclick = () => advance(1);
el.advance60.onclick = () => advance(60);
el.advanceDay.onclick = () => advance(1440);
el.speed.onchange = () => { state.speed = Number(el.speed.value); pushSettings(); };
el.togglePause.onclick = () => { state.isPaused = !state.isPaused; el.togglePause.textContent = state.isPaused ? t('label.resume','Resume') : t('label.pause','Pause'); pushSettings(); };

resize();
animate();
boot().catch(err => setStatus(`${t('status.actionFailed','Action failed')}: ${err.message}`));
