import './style.css';
import { api } from './api.js';
import { i18n } from './i18n.js';
import { createMap3D } from './map3d.js';
import gameConfig from './config/game-config.json';

const state = {
  games: [],
  sessionID: localStorage.getItem('aplw.sessionID') || '',
  activeGameID: localStorage.getItem('aplw.activeGameID') || '',
  snapshot: null,
  sceneObjects: [],
  language: localStorage.getItem('aplw.language') || (gameConfig?.global?.app?.language === 'dutch' ? 'nl' : 'en'),
  isPaused: true,
  speed: 1,
  heartbeatTimer: null,
  tickTimer: null,
  ticking: false,
  ws: null,
  wsWanted: false,
  wsBackoff: 1,
  wsReconnectTimer: null
};

const el = {
  games: document.getElementById('games'),
  status: document.getElementById('status'),
  active: document.getElementById('active-game'),
  close: document.getElementById('close-game'),
  refreshSnapshot: document.getElementById('refresh-snapshot'),
  advance1: document.getElementById('advance-1'),
  advance60: document.getElementById('advance-60'),
  advanceDay: document.getElementById('advance-day'),
  speed: document.getElementById('speed'),
  togglePause: document.getElementById('toggle-pause'),
  title: document.getElementById('snapshot-title'),
  meta: document.getElementById('snapshot-meta'),
  events: document.getElementById('events'),
  refreshEvents: document.getElementById('refresh-events'),
  newGameName: document.getElementById('new-game-name'),
  newGameDifficulty: document.getElementById('new-game-difficulty'),
  peopleBody: document.querySelector('#people-table tbody'),
  buildingsBody: document.querySelector('#buildings-table tbody'),
  housesBody: document.querySelector('#houses-table tbody'),
  overview: document.getElementById('overview'),
  eventsMain: document.getElementById('events-main'),
  refreshEventsMain: document.getElementById('refresh-events-main'),
  strictness: document.getElementById('strictness-select')
};

function t(key, fallback) {
  const value = i18n.t(key, state.language);
  return value === key ? (fallback ?? key) : value;
}

function setStatus(message, data) {
  const text = typeof message === 'string' ? message : JSON.stringify(message, null, 2);
  el.status.textContent = data ? `${text}\n${JSON.stringify(data, null, 2)}` : text;
}

function setupTabs() {
  const tabs = [...document.querySelectorAll('.tab[data-tab]')];
  const panels = [...document.querySelectorAll('.tab-panel[id]')];
  if (!tabs.length || !panels.length) return;
  for (const tab of tabs) {
    tab.addEventListener('click', (e) => {
      e.preventDefault();
      const target = tab.dataset.tab;
      for (const t of tabs) t.classList.toggle('active', t.dataset.tab === target);
      for (const p of panels) p.classList.toggle('active', p.id === `tab-${target}`);
      if (target === 'map') {
        requestAnimationFrame(() => resize());
      }
    });
  }
}

function esc(s) { return String(s ?? '').replaceAll('&','&amp;').replaceAll('<','&lt;').replaceAll('>','&gt;'); }

function renderOverview(snapshot) {
  if (!el.overview) return;
  const s = snapshot || {};
  const season = typeof s.season === 'string' ? s.season : (s.season?.season ?? '-');
  const queenMoney = s.queen?.moneyEarnedTotal != null && s.queen?.moneySpentTotal != null
    ? (s.queen.moneyEarnedTotal - s.queen.moneySpentTotal) : '-';
  const stats = [
    ['Dag', s.day ?? '-'],
    ['Tijd', (() => { const m=Math.floor((s.dayProgress ?? 0)*1440); return `${String(Math.floor(m/60)%24).padStart(2,'0')}:${String(m%60).padStart(2,'0')}`; })()],
    ['Seizoen', season],
    ['Bevolking', (s.workers || []).length],
    ['Gebouwen', (s.buildings || []).length],
    ['Huizen', (s.houses || []).length],
    ['Dieren', (s.animals || []).length],
    ['Muntstukken (koningin)', queenMoney],
    ['Voedsel (koningin)', s.queen?.food ?? '-'],
    ['Schema', s.schemaVersion ?? '-']
  ];
  el.overview.innerHTML = stats.map(([label,value]) => `<div class="stat"><div class="label">${esc(label)}</div><div class="value">${esc(value)}</div></div>`).join('');
}

function renderTables(snapshot) {
  const s = snapshot || {};
  const workers = s.workers || [];
  const buildings = s.buildings || [];
  const houses = s.houses || [];
  if (el.peopleBody) {
    const rows = workers.slice(0, 300).map((w) => {
      const age = (w.age === null || w.age === undefined) ? (w.highestSkillLevel ?? '') : w.age;
      const home = w.homeName || w.houseName || '';
      const task = w.activityText || w.activity || w.job || w.currentAction || '';
      return '<tr><td>' + esc(w.name || w.id) + '</td><td>' + esc(w.kind || '') + '</td><td>' + esc(age) + '</td><td>' + esc(task) + '</td><td>' + esc(home) + '</td></tr>';
    }).join('');
    el.peopleBody.innerHTML = rows || '<tr><td colspan="5" class="subtle">Geen bewoners.</td></tr>';
  }
  if (el.buildingsBody) {
    const rows = buildings.slice(0, 400).map((b) => {
      const posObj = b.gridPosition || b.position;
      const pos = posObj ? `${posObj.x},${posObj.y}` : '-';
      return '<tr><td>' + esc(b.name || b.id) + '</td><td>' + esc(b.type || '') + '</td><td>' + esc(b.level ?? '') + '</td><td>' + esc(pos) + '</td></tr>';
    }).join('');
    el.buildingsBody.innerHTML = rows || '<tr><td colspan="4" class="subtle">Geen gebouwen.</td></tr>';
  }
  if (el.housesBody) {
    const rows = houses.slice(0, 400).map((h) => {
      const posObj = h.gridPosition || h.position;
      const pos = posObj ? `${posObj.x},${posObj.y}` : '-';
      const residents = (h.residentIDs || h.residents || []).length;
      return '<tr><td>' + esc(h.name || h.id) + '</td><td>' + esc(h.level ?? '') + '</td><td>' + esc(residents) + '</td><td>' + esc(pos) + '</td></tr>';
    }).join('');
    el.housesBody.innerHTML = rows || '<tr><td colspan="4" class="subtle">Geen huizen.</td></tr>';
  }
  renderOverview(s);
}

function saveSession() {
  if (state.sessionID) localStorage.setItem('aplw.sessionID', state.sessionID);
  if (state.activeGameID) localStorage.setItem('aplw.activeGameID', state.activeGameID);
  else localStorage.removeItem('aplw.activeGameID');
}

function setActiveControls(enabled) {
  for (const node of [el.close, el.refreshSnapshot, el.advance1, el.advance60, el.advanceDay, el.speed, el.togglePause]) {
    node.disabled = !enabled;
  }
}

async function loadGames() {
  state.games = await api.listGames();
  renderGames();
}

function renderGames() {
  el.games.innerHTML = '';
  if (!state.games.length) {
    el.games.innerHTML = `<div class="subtle">${t('games.empty', 'Geen spellen gevonden.')}</div>`;
    return;
  }
  for (const game of state.games) {
    const card = document.createElement('div');
    card.className = 'game-card';
    const title = document.createElement('div');
    title.className = 'game-title';
    title.textContent = game.name;
    const meta = document.createElement('div');
    meta.className = 'subtle';
    meta.textContent = `${t('label.day', 'Dag')} ${game.day} · pop ${game.population} · ${game.season || '—'} · ${game.difficulty || ''}${game.isGameOver ? ' · game over' : ''}`;
    const lock = document.createElement('div');
    lock.className = game.locked ? 'locked' : 'subtle';
    lock.textContent = game.locked ? t('games.locked', 'Vergrendeld/bezet') : t('games.available', 'Beschikbaar');
    const actions = document.createElement('div');
    actions.className = 'row';

    const open = document.createElement('button');
    open.textContent = game.locked ? t('action.tryOpen', 'Probeer openen') : t('action.open', 'Openen');
    open.onclick = () => openGame(game.id);

    const rename = document.createElement('button');
    rename.className = 'secondary';
    rename.textContent = t('action.rename', 'Hernoemen');
    rename.disabled = game.locked;
    rename.onclick = () => renameGame(game);

    const del = document.createElement('button');
    del.className = 'danger';
    del.textContent = t('action.delete', 'Verwijderen');
    del.disabled = game.locked;
    del.onclick = () => deleteGame(game);

    actions.append(open, rename, del);
    card.append(title, meta, lock, actions);
    el.games.append(card);
  }
}

async function createGame() {
  const name = (el.newGameName.value || '').trim() || 'Nieuw spel';
  const difficulty = el.newGameDifficulty.value || gameConfig?.global?.app?.default_difficulty || 'laag';
  try {
    await api.createGame({ name, difficulty });
    el.newGameName.value = '';
    await loadGames();
    setStatus(t('status.created', 'Nieuw spel aangemaakt.'), { name, difficulty });
  } catch (err) {
    setStatus(`${t('status.createFailed', 'Aanmaken mislukt')}: ${err.message}`);
  }
}

async function renameGame(game) {
  const name = prompt(t('prompt.renameGame', 'Nieuwe naam:'), game.name);
  if (!name || name.trim() === game.name) return;
  try {
    await api.renameGame(game.id, name);
    await loadGames();
    setStatus(t('status.renamed', 'Spel hernoemd.'));
  } catch (err) {
    setStatus(`${t('status.renameFailed', 'Hernoemen mislukt')}: ${err.message}`);
  }
}

async function deleteGame(game) {
  if (!confirm(`${t('confirm.deleteGame', 'Spel verwijderen? Dit kan niet ongedaan worden.')} (${game.name})`)) return;
  try {
    await api.deleteGame(game.id);
    if (state.activeGameID === game.id) {
      clearActiveState();
    }
    await loadGames();
    setStatus(t('status.deleted', 'Spel verwijderd.'));
  } catch (err) {
    setStatus(`${t('status.deleteFailed', 'Verwijderen mislukt')}: ${err.message}`);
  }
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
  const msg = '<li class="subtle">Open een spel om events te zien.</li>';
  if (el.events) el.events.innerHTML = msg;
  if (el.eventsMain) el.eventsMain.innerHTML = msg;
  if (el.peopleBody) el.peopleBody.innerHTML = '<tr><td colspan="5" class="subtle">Geen spel geopend.</td></tr>';
  if (el.buildingsBody) el.buildingsBody.innerHTML = '<tr><td colspan="4" class="subtle">Geen spel geopend.</td></tr>';
  if (el.housesBody) el.housesBody.innerHTML = '<tr><td colspan="4" class="subtle">Geen spel geopend.</td></tr>';
  if (el.overview) el.overview.innerHTML = '';
  clearSnapshot();
}

function startHeartbeat() {
  stopHeartbeat();
  state.heartbeatTimer = setInterval(async () => {
    if (!state.activeGameID || !state.sessionID) return;
    try {
      if (state.ws && state.ws.readyState === WebSocket.OPEN) {
        state.ws.send(JSON.stringify({ type: 'heartbeat' }));
      } else {
        await api.heartbeat(state.activeGameID, state.sessionID);
      }
    } catch {
      // Timeout/lock loss will be surfaced on next explicit action.
    }
  }, 60000);
}

function stopHeartbeat() {
  if (state.heartbeatTimer) clearInterval(state.heartbeatTimer);
  state.heartbeatTimer = null;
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
  if (state.ws) {
    try { state.ws.close(); } catch {}
    state.ws = null;
  }
}

function scheduleWsReconnect() {
  if (!state.wsWanted || state.wsReconnectTimer || !state.activeGameID || !state.sessionID) return;
  const delay = Math.min(10000, 1000 * (state.wsBackoff || 1));
  state.wsBackoff = Math.min((state.wsBackoff || 1) * 2, 10);
  state.wsReconnectTimer = setTimeout(() => {
    state.wsReconnectTimer = null;
    connectSocket();
  }, delay);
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
  ws.onclose = () => {
    if (state.ws === ws) state.ws = null;
    if (state.wsWanted) scheduleWsReconnect();
  };
  ws.onerror = () => { try { ws.close(); } catch {} };
}

function applySnapshot(responseOrSnapshot, game = null) {
  const snapshot = responseOrSnapshot.snapshot ?? responseOrSnapshot;
  state.snapshot = snapshot;
  const name = game?.name || snapshot.villageName || 'Dorp';
  const minutes = Math.floor((snapshot.dayProgress ?? 0) * 24 * 60);
  const hh = String(Math.floor(minutes / 60) % 24).padStart(2, '0');
  const mm = String(minutes % 60).padStart(2, '0');
  if (state.activeGameID) el.active.textContent = `${name} (${t('label.day', 'Dag')} ${snapshot.day} ${hh}:${mm})`;
  el.title.textContent = name;
  el.meta.textContent = `${t('label.day', 'Dag')} ${snapshot.day} ${hh}:${mm} · inwoners ${snapshot.workers?.length ?? 0} · schema ${snapshot.schemaVersion ?? '-'}`;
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
  renderSnapshot(snapshot);
  renderTables(snapshot);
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
    if (!wsSend({ type: 'close' })) {
      await api.closeGame(state.activeGameID, state.sessionID);
    }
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
    if (wsSend({ type: 'advance', minutes })) {
      setStatus(`Simulatie +${minutes} min (WS).`);
      return;
    }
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

function stopTickLoop() {
  if (state.tickTimer) clearInterval(state.tickTimer);
  state.tickTimer = null;
}

function startTickLoop() {
  stopTickLoop();
  state.tickTimer = setInterval(async () => {
    if (state.ticking || state.isPaused || !state.activeGameID || !state.sessionID) return;
    state.ticking = true;
    try {
      const minutes = Math.max(1, Math.round(state.speed));
      if (wsSend({ type: 'advance', minutes })) {
        // snapshot arrives via WS message
      } else {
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

// --- 3D groundwork (3D is last, but basis is prepared) ---
const map3d = createMap3D(document.getElementById('scene'));

function clearSnapshot() {
  map3d.clear();
}

function renderSnapshot(snapshot) {
  map3d.renderSnapshot(snapshot);
}

function resize() {
  const wrap = document.getElementById('scene-wrap');
  map3d.resize(wrap.clientWidth, wrap.clientHeight);
}

function animate() {
  requestAnimationFrame(animate);
  map3d.frame();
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
  sound.value = stored;
  sound.onchange = () => {
    localStorage.setItem('aplw.sound', sound.value);
    setStatus('Geluidinstelling opgeslagen (browser).', { sound: sound.value });
  };
  const strict = document.getElementById('strictness-select');
  strict.onchange = async () => {
    if (!state.activeGameID || !state.sessionID) { setStatus('Open eerst een spel om strengheid te wijzigen.'); return; }
    try {
      if (!wsSend({ type: 'strictness', level: strict.value })) {
        const res = await fetch(`/api/games/${state.activeGameID}/strictness`, { method:'POST', headers:{'Content-Type':'application/json'}, body: JSON.stringify({ sessionID: state.sessionID, level: strict.value }) });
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


async function refreshEvents() {
  const targets = [el.events, el.eventsMain].filter(Boolean);
  if (!state.activeGameID || !state.sessionID) {
    for (const tEl of targets) tEl.innerHTML = '<li class="subtle">Open een spel om events te zien.</li>';
    return;
  }
  try {
    const res = await fetch(`/api/games/${state.activeGameID}/events?sessionID=${encodeURIComponent(state.sessionID)}&limit=30`);
    const page = await res.json();
    const events = page.events || [];
    for (const tEl of targets) tEl.innerHTML = '';
    if (!events.length) {
      for (const tEl of targets) tEl.innerHTML = '<li class="subtle">Geen events.</li>';
      return;
    }
    for (const tEl of targets) {
      for (const ev of events) {
        const li = document.createElement('li');
        const meta = document.createElement('div');
        meta.className = 'meta';
        meta.textContent = `Dag ${ev.day} ${String(Math.floor((ev.minuteOfDay||0)/60)).padStart(2,'0')}:${String((ev.minuteOfDay||0)%60).padStart(2,'0')} · ${ev.severity} · ${ev.type}`;
        const text = document.createElement('div');
        text.textContent = ev.text || '(geen tekst)';
        li.append(meta, text);
        tEl.append(li);
      }
    }
  } catch (err) {
    for (const tEl of targets) tEl.innerHTML = `<li class="subtle">Events laden mislukt: ${err.message}</li>`;
  }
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
  setStatus('Web basis geladen.', {
    language: state.language,
    availableLanguages: i18n.languages,
    configDefaultDifficulty: gameConfig?.global?.app?.default_difficulty ?? null,
    health
  });
  await loadGames();
  await tryRestoreSession();
}

window.addEventListener('resize', resize);
document.getElementById('refresh-games').onclick = () => loadGames().catch(err => setStatus(err.message));
document.getElementById('new-game').onclick = createGame;
document.getElementById('close-game').onclick = closeGame;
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
