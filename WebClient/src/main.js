import './style.css';
import { api } from './api.js';
import { i18n } from './i18n.js';
import { createMap3D } from './map3d.js';
import { state, gameConfig } from './state.js';
import { el } from './ui/dom.js';
import { t, fmtTime, seasonName } from './ui/format.js';
import { renderAll } from './ui/render/tables.js';
import { renderEvents } from './ui/render/events.js';

function setStatus(message, data) {
  const text = typeof message === 'string' ? message : JSON.stringify(message, null, 2);
  el.status.textContent = data ? `${text}\n${JSON.stringify(data, null, 2)}` : text;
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
  if (!tabs.length || !panels.length) return;
  for (const tab of tabs) {
    tab.addEventListener('click', (e) => {
      e.preventDefault();
      const target = tab.dataset.tab;
      for (const tEl of tabs) tEl.classList.toggle('active', tEl.dataset.tab === target);
      for (const p of panels) p.classList.toggle('active', p.id === `tab-${target}`);
      if (target === 'map') requestAnimationFrame(() => resize());
    });
  }
}

function renderGames() {
  el.games.innerHTML = '';
  if (!state.games.length) {
    el.games.innerHTML = `<div class="subtle">${t('status.noGames', 'Nog geen spellen.')}</div>`;
    return;
  }
  for (const game of state.games) {
    const node = document.createElement('div');
    node.className = 'game';
    const name = document.createElement('div');
    name.className = 'game-name';
    name.textContent = game.name;
    const meta = document.createElement('div');
    meta.className = 'game-meta';
    meta.textContent = `${t('label.day', 'Dag')} ${game.day} · ${game.population} inwoners · ${game.difficulty}${game.locked ? ' · vergrendeld' : ''}`;
    const actions = document.createElement('div');
    actions.className = 'game-actions';

    const openBtn = document.createElement('button');
    openBtn.className = 'secondary';
    openBtn.textContent = 'Openen';
    openBtn.onclick = () => openGame(game.id);

    const renameBtn = document.createElement('button');
    renameBtn.className = 'secondary';
    renameBtn.textContent = 'Hernoemen';
    renameBtn.onclick = () => renameGame(game);

    const deleteBtn = document.createElement('button');
    deleteBtn.className = 'danger';
    deleteBtn.textContent = 'Verwijderen';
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
    setStatus(t('status.created', 'Spel aangemaakt.'), game);
  } catch (err) {
    setStatus(`${t('status.createFailed', 'Aanmaken mislukt')}: ${err.message}`);
  }
}

async function renameGame(game) {
  const next = prompt(t('prompt.renameGame', 'Nieuwe naam voor spel:'), game.name);
  if (next === null) return;
  const name = next.trim();
  if (!name) return;
  try {
    await api.renameGame(game.id, name);
    await loadGames();
    setStatus(t('status.renamed', 'Spel hernoemd.'), { id: game.id, name });
  } catch (err) {
    setStatus(`${t('status.renameFailed', 'Hernoemen mislukt')}: ${err.message}`);
  }
}

async function deleteGame(game) {
  if (!confirm(`${t('confirm.deleteGame', 'Spel verwijderen? Dit kan niet ongedaan worden.')} (${game.name})`)) return;
  try {
    await api.deleteGame(game.id);
    if (state.activeGameID === game.id) clearActiveState();
    await loadGames();
    setStatus(t('status.deleted', 'Spel verwijderd.'));
  } catch (err) {
    setStatus(`${t('status.deleteFailed', 'Verwijderen mislukt')}: ${err.message}`);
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
      else if (msg.error) setStatus(`WS: ${msg.error}`);
    } catch {}
  };
  ws.onclose = () => { if (state.ws === ws) state.ws = null; if (state.wsWanted) scheduleWsReconnect(); };
  ws.onerror = () => { try { ws.close(); } catch {} };
}

function applySnapshot(responseOrSnapshot, game = null) {
  const snapshot = responseOrSnapshot.snapshot ?? responseOrSnapshot;
  state.snapshot = snapshot;
  const name = game?.name || snapshot.villageName || 'Dorp';
  const time = fmtTime(snapshot.dayProgress);
  if (state.activeGameID) el.active.textContent = `${name} (${t('label.day', 'Dag')} ${snapshot.day} ${time})`;
  el.title.textContent = name;
  el.meta.textContent = `${t('label.day', 'Dag')} ${snapshot.day} ${time} · ${seasonName(snapshot.season)} · inwoners ${snapshot.workers?.length ?? 0} · schema ${snapshot.schemaVersion ?? '-'}`;
  if (typeof snapshot.isPaused === 'boolean') {
    state.isPaused = snapshot.isPaused;
    el.togglePause.textContent = state.isPaused ? 'Hervat' : 'Pauze';
  }
  if (typeof snapshot.speed === 'number' && Number.isFinite(snapshot.speed)) {
    state.speed = snapshot.speed;
    if (el.speed) el.speed.value = String(snapshot.speed);
  }
  const strict = snapshot.queen?.strictness;
  if (strict && el.strictness) el.strictness.value = strict;
  map3d.renderSnapshot(snapshot);
  renderAll(snapshot);
}

function clearActiveState() {
  stopHeartbeat();
  stopTickLoop();
  closeSocket();
  state.activeGameID = '';
  state.snapshot = null;
  saveSession();
  setActiveControls(false);
  el.active.textContent = t('status.noActiveGame', 'Geen spel geopend.');
  el.title.textContent = 'Dorpsoverzicht';
  el.meta.textContent = 'Open een spel om een snapshot te laden.';
  map3d.clear();
  renderAll({});
  renderEvents([]);
  const msg = '<li class="subtle">Open een spel om events te zien.</li>';
  if (el.events) el.events.innerHTML = msg;
  if (el.eventsMain) el.eventsMain.innerHTML = msg;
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
      setStatus(`Live tick mislukt: ${err.message}`);
      state.isPaused = true;
      el.togglePause.textContent = 'Hervat';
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
    setStatus(t('status.opened', 'Spel geopend. Snapshot geladen.'), { sessionID: state.sessionID, gameID: state.activeGameID });
  } catch (err) {
    setStatus(`${t('status.openFailed', 'Openen mislukt')}: ${err.message}`);
    await loadGames();
  }
}

async function refreshSnapshot() {
  if (!state.activeGameID || !state.sessionID) return;
  try {
    const response = await api.snapshot(state.activeGameID, state.sessionID);
    applySnapshot(response);
    setStatus('Snapshot ververst.');
  } catch (err) {
    setStatus(`Snapshot mislukt: ${err.message}`);
  }
}

async function closeGame() {
  if (!state.activeGameID || !state.sessionID) return;
  try {
    if (!wsSend({ type: 'close' })) await api.closeGame(state.activeGameID, state.sessionID);
    setStatus(t('status.closed', 'Spel opgeslagen en gesloten.'));
  } catch (err) {
    setStatus(`${t('status.closeFailed', 'Sluiten mislukt')}: ${err.message}`);
  }
  clearActiveState();
  await loadGames();
}

async function advance(minutes) {
  if (!state.activeGameID || !state.sessionID) return;
  try {
    if (wsSend({ type: 'advance', minutes })) { setStatus(`Simulatie +${minutes} min (WS).`); return; }
    const response = await api.advance(state.activeGameID, state.sessionID, minutes);
    applySnapshot(response);
    setStatus(`Simulatie +${minutes} min.`);
  } catch (err) {
    setStatus(`Advance mislukt: ${err.message}`);
  }
}

async function pushSettings() {
  if (!state.activeGameID || !state.sessionID) return;
  try {
    if (wsSend({ type: 'settings', isPaused: state.isPaused, speed: state.speed })) return;
    const response = await api.settings(state.activeGameID, state.sessionID, { isPaused: state.isPaused, speed: state.speed });
    applySnapshot(response);
  } catch (err) {
    setStatus(`Instellingen mislukt: ${err.message}`);
  }
}

async function refreshEvents() {
  if (!state.activeGameID || !state.sessionID) {
    renderEvents([]);
    const msg = '<li class="subtle">Open een spel om events te zien.</li>';
    if (el.events) el.events.innerHTML = msg;
    if (el.eventsMain) el.eventsMain.innerHTML = msg;
    return;
  }
  try {
    const res = await fetch(`/api/games/${state.activeGameID}/events?sessionID=${encodeURIComponent(state.sessionID)}&limit=50`);
    const page = await res.json();
    renderEvents(page.events || []);
  } catch (err) {
    const msg = `<li class="subtle">Events laden mislukt: ${err.message}</li>`;
    if (el.events) el.events.innerHTML = msg;
    if (el.eventsMain) el.eventsMain.innerHTML = msg;
  }
}

const map3d = createMap3D(document.getElementById('scene'));
function resize() { const wrap = document.getElementById('scene-wrap'); map3d.resize(wrap.clientWidth, wrap.clientHeight); }
function animate() { requestAnimationFrame(animate); map3d.frame(); }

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
  select.onchange = () => {
    state.language = select.value;
    localStorage.setItem('aplw.language', state.language);
    document.documentElement.lang = state.language;
    renderGames();
    setStatus('Taal bijgewerkt (browserinstelling).', { language: state.language });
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
  if (sound) { sound.value = stored; sound.onchange = () => { localStorage.setItem('aplw.sound', sound.value); setStatus('Geluidinstelling opgeslagen (browser).', { sound: sound.value }); }; }
  const strict = document.getElementById('strictness-select');
  if (strict) strict.onchange = async () => {
    if (!state.activeGameID || !state.sessionID) { setStatus('Open eerst een spel om strengheid te wijzigen.'); return; }
    try {
      if (!wsSend({ type: 'strictness', level: strict.value })) {
        const res = await fetch(`/api/games/${state.activeGameID}/strictness`, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({ sessionID: state.sessionID, level: strict.value }) });
        const msg = await res.json();
        if (!res.ok) throw new Error(msg.error || 'strictness failed');
        if (msg.snapshot) applySnapshot(msg);
      }
      setStatus('Strengheid bijgewerkt.', { level: strict.value });
    } catch (err) {
      setStatus(`Strengheid mislukt: ${err.message}`);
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
    setStatus('Sessie hersteld.', { gameID: state.activeGameID });
  } catch {
    clearActiveState();
  }
}

async function boot() {
  setupTabs();
  setupLanguage();
  setupLocalSettings();
  setupNewGameForm();
  document.documentElement.lang = state.language;
  const health = await api.health().catch(() => null);
  setStatus('Web basis geladen.', { language: state.language, availableLanguages: i18n.languages, configDefaultDifficulty: gameConfig?.global?.app?.default_difficulty ?? null, health });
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
el.togglePause.onclick = () => { state.isPaused = !state.isPaused; el.togglePause.textContent = state.isPaused ? 'Hervat' : 'Pauze'; pushSettings(); };

resize();
animate();
boot().catch(err => setStatus(`Init mislukt: ${err.message}`));
