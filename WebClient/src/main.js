import './style.css';
import { api } from './api.js';
import { i18n } from './i18n.js';
import { createMap3D } from './map3d.js';
import { state, gameConfig } from './state.js';
import { el } from './ui/dom.js';
import { t, fmtTime, seasonName, esc, buildingTypeName, skillName, strictnessLevels, strictnessName, strictnessInfo } from './ui/format.js';
import { renderAll } from './ui/render/tables.js';
import { renderEvents, isEventSubscribed, EVENT_KINDS, typeLabel, eventSummary, effectiveSeverity } from './ui/render/events.js';
import { renderDetails } from './ui/render/details.js';
import { expandedBirth, expandedSkills } from './ui/render/cards.js';
import { sendCommand } from './ui/actions.js';

const ui = { notices: [], notifications: [], follow: null, settingsSection: 'games' };
const SEASON_ICONS = { spring: '🌱', summer: '☀️', autumn: '🍂', winter: '❄️' };
const WEATHER_ICONS = { sunny: '☀️', rain: '🌧️', snow: '🌨️', storm: '⛈️', heatwave: '🔥' };
const SEVERITIES = ['low', 'normal', 'high', 'critical'];

function setStatus(message) {
  if (!message) return;
  if (el.status) el.status.textContent = message;
  pushNotice(message);
}

function reportError(err) {
  setStatus(t('web.error.action', err?.message ?? String(err)));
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
  const root = document.getElementById('notifications');
  if (root) root.style.display = ui.notifications.length ? '' : 'none';
  el.notifications.innerHTML = '';
  ui.notifications.forEach((n) => {
    const row = document.createElement('div');
    row.className = `notification sev-${n.severity}`;
    row.dataset.testid = 'notification-item';
    const text = document.createElement('span');
    text.textContent = n.text;
    const close = document.createElement('button');
    close.className = 'icon-btn';
    close.dataset.testid = 'notification-dismiss';
    close.setAttribute('aria-label', t('notifications.dismissOne'));
    close.textContent = '✕';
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
  for (const node of [el.speed, el.togglePause, ...document.querySelectorAll('.btn.speed[data-speed]')]) {
    if (node) node.disabled = !enabled;
  }
}

function activateTab(target) {
  const tabs = [...document.querySelectorAll('.tab[data-tab]')];
  const panels = [...document.querySelectorAll('.tab-panel[id]')];
  for (const tEl of tabs) tEl.classList.toggle('active', tEl.dataset.tab === target);
  for (const p of panels) {
    const on = p.id === `tab-${target}`;
    p.classList.toggle('active', on);
    p.classList.toggle('hidden', !on);
  }
  if (target === 'map') requestAnimationFrame(() => { resize(); });
  if (target !== 'map' && walkMode) exitWalkMode();
}

function setupTabs() {
  for (const tab of document.querySelectorAll('.tab[data-tab]')) {
    tab.addEventListener('click', (e) => { e.preventDefault(); activateTab(tab.dataset.tab); });
  }
  activateTab(document.querySelector('.tab.active[data-tab]')?.dataset.tab || 'map');
}

// MARK: settings modal

function openSettings(section) {
  if (section) ui.settingsSection = section;
  if (el.settingsPanel) el.settingsPanel.style.display = 'flex';
  renderSettingsSection();
}

function closeSettings() {
  if (!state.activeGameID) return;
  if (el.settingsPanel) el.settingsPanel.style.display = 'none';
}

function renderSettingsSection() {
  document.querySelectorAll('[data-settings-section]').forEach((b) => b.classList.toggle('selected', b.dataset.settingsSection === ui.settingsSection));
  document.querySelectorAll('.settings-content [data-section]').forEach((s) => { s.hidden = s.dataset.section !== ui.settingsSection; });
  const close = el.settingsClose;
  if (close) close.disabled = !state.activeGameID;
}

function localDate(value) {
  const date = value ? new Date(value) : null;
  if (!date || Number.isNaN(date.getTime())) return t('detail.value.unavailable');
  return date.toLocaleString(state.language, { day: 'numeric', month: 'short', year: 'numeric', hour: '2-digit', minute: '2-digit' });
}

function renderGames() {
  if (!el.games) return;
  el.games.innerHTML = '';
  if (!state.games.length) {
    el.games.innerHTML = `<div class="subtle">${esc(t('games.list.empty'))}</div>`;
    return;
  }
  for (const game of state.games) {
    const active = game.id === state.activeGameID;
    const node = document.createElement('div');
    node.className = `game${active ? ' active' : ''}`;
    node.dataset.testid = 'game-select';
    const status = t(game.isGameOver ? 'games.status.finished' : 'games.status.inProgress');
    const difficulty = t(`difficulty.${game.difficulty}`);
    node.innerHTML = `<div class="game-info">
        <div><strong class="game-name">${esc(game.name)}</strong>${active ? ` <span class="subtle small">${esc(t('games.list.active'))}</span>` : ''}${game.locked && !active ? ' <span title="LAN">🔒</span>' : ''}</div>
        <div class="subtle small" data-testid="game-lock-state">${esc(t('games.summary.day'))} ${game.day} · ${esc(t('games.summary.population'))}: ${game.population} · ${esc(seasonName(game.season))} · ${esc(status)} · ${esc(t('games.summary.difficulty'))}: ${esc(difficulty)}</div>
        <div class="subtle small">${esc(t('games.summary.created'))}: ${esc(localDate(game.createdAt))} · ${esc(t('games.summary.lastPlayed'))}: ${esc(localDate(game.lastPlayedAt))}</div>
      </div>
      <div class="game-actions">
        <button class="btn" data-game-action="open" data-testid="game-continue">${esc(t(game.isGameOver ? 'games.action.viewVillage' : 'games.action.continue'))}</button>
        <button class="btn" data-game-action="rename" data-testid="game-rename">${esc(t('action.rename'))}</button>
        <button class="btn" data-game-action="delete" data-testid="game-delete">${esc(t('action.delete'))}</button>
      </div>`;
    node.querySelector('[data-game-action="open"]').onclick = () => openGame(game.id);
    node.querySelector('[data-game-action="rename"]').onclick = () => renameGame(game);
    node.querySelector('[data-game-action="delete"]').onclick = () => deleteGame(game);
    el.games.append(node);
  }
}

async function loadGames() {
  state.games = await api.listGames();
  renderGames();
}

async function createGame(difficulty) {
  if (state.activeGameID && !confirm(`${t('games.new.confirm')}\n${t('games.new.saveCurrent')}`)) return;
  try {
    const game = await api.createGame({ difficulty });
    await loadGames();
    if (game?.id) await openGame(game.id);
  } catch (err) {
    setStatus(`${t('storage.createGameError')}: ${err.message}`);
  }
}

async function renameGame(game) {
  const next = prompt(t('village.rename.input'), game.name);
  const name = next?.trim();
  if (!name) return;
  try {
    await api.renameGame(game.id, name);
    await loadGames();
  } catch (err) {
    reportError(err);
  }
}

async function deleteGame(game) {
  if (!confirm(`${t('games.delete.confirm')}\n${game.name}`)) return;
  try {
    if (state.activeGameID === game.id) await closeGame();
    await api.deleteGame(game.id);
    await loadGames();
  } catch (err) {
    setStatus(`${t('storage.deleteGameError')}: ${err.message}`);
  }
}

function setupNewGameMenu() {
  const select = el.newGameDifficulty;
  if (!select) return;
  const difficulties = Object.keys(gameConfig?.difficulties || {}).filter((k) => k !== 'default');
  select.innerHTML = `<option value="">${esc(t('games.new.menu'))}</option>` +
    (difficulties.length ? difficulties : ['laag', 'middel', 'hoog']).map((d) => `<option value="${esc(d)}">${esc(t(`difficulty.${d}`))}</option>`).join('');
  select.value = '';
  select.onchange = () => {
    const difficulty = select.value;
    select.value = '';
    if (difficulty) void createGame(difficulty);
  };
}

function renderGameSettings() {
  const s = state.snapshot;
  if (!s) return;
  if (el.settingsImmigration) el.settingsImmigration.checked = s.immigrationEnabled !== false;
  if (el.settingsHunt) el.settingsHunt.checked = !!s.scavengerHuntEnabled;
  const next = document.getElementById('immigration-next');
  if (next) {
    const nextDay = s.immigrationNextArrivalDay;
    if (s.immigrationEnabled !== false && nextDay != null && nextDay >= s.day && s.day > 0) {
      const difference = nextDay - s.day;
      const remainingHours = Math.ceil((1 - Math.min(1, Math.max(0, s.dayProgress ?? 0))) * 24);
      const days = difference === 0 ? 0 : difference - (remainingHours === 24 ? 0 : 1);
      const hours = difference === 0 || remainingHours === 24 ? 0 : remainingHours;
      next.textContent = t('immigration.nextArrival', [days, hours]);
      next.hidden = false;
    } else {
      next.textContent = '';
      next.hidden = true;
    }
  }
  const level = s.queen?.strictness ?? 'friendly';
  const label = document.getElementById('strictness-label');
  if (label) label.textContent = `${t('settings.strictness.label')}: ${strictnessName(level)}`;
  if (el.strictnessSlider && document.activeElement !== el.strictnessSlider) el.strictnessSlider.value = String(Math.max(0, strictnessLevels.indexOf(level)));
  const info = document.getElementById('strictness-info');
  if (info) info.textContent = strictnessInfo(level);
  const general = s.generalRiskLevel ?? 0;
  if (el.settingsGeneralRisk && document.activeElement !== el.settingsGeneralRisk) el.settingsGeneralRisk.value = String(general);
  const generalInfo = document.getElementById('general-risk-info');
  if (generalInfo) generalInfo.textContent = t('risk.village.explanation', [Math.round((general / 6) * 100)]);
  if (el.houseRisks && !el.houseRisks.contains(document.activeElement)) {
    el.houseRisks.innerHTML = (s.houses || []).map((h) => `<div class="stack-tight">
        <label for="settings-house-risk-${h.id}">${esc(t('settings.risk.household'))}: ${esc(h.name)}</label>
        <input type="range" id="settings-house-risk-${h.id}" class="wide-slider" min="0" max="6" step="1" value="${Number(h.riskLevel) || 0}" data-action="house-risk" data-house-id="${h.id}">
        <p class="subtle small">${esc(t('risk.house.explanation', [Math.round(((Number(h.riskLevel) || 0) / 6) * 100)]))}</p>
      </div>`).join('');
  }
}

function saveEventPrefs() {
  localStorage.setItem('aplw.eventDisabled', JSON.stringify([...(state.eventPrefs.disabled || [])]));
  localStorage.setItem('aplw.eventSeverity', JSON.stringify(state.eventPrefs.severity || {}));
}

function rerenderEvents() {
  renderEvents(state.events || [], { severity: el.eventSeverity?.value || '', type: el.eventType?.value || '', hasMore: !!state.eventsCursor });
}

function renderEventPrefs() {
  const root = document.getElementById('event-prefs');
  if (!root) return;
  root.innerHTML = EVENT_KINDS.map((type) => `<div class="event-pref-row">
      <label class="check-label"><input type="checkbox" data-event-pref="${type}" ${isEventSubscribed(type) ? 'checked' : ''}> ${esc(typeLabel(type))}</label>
      <select data-event-severity="${type}" data-testid="settings-event-severity" aria-label="${esc(t('settings.event.severity'))}">
        <option value="">${esc(t('events.severity.default'))}</option>
        ${SEVERITIES.map((sev) => `<option value="${sev}" ${state.eventPrefs.severity[type] === sev ? 'selected' : ''}>${esc(t(`event.severity.${sev}`))}</option>`).join('')}
      </select>
    </div>`).join('');
}

function wireSettings() {
  document.querySelectorAll('[data-settings-section]').forEach((b) => {
    b.onclick = () => { ui.settingsSection = b.dataset.settingsSection; renderSettingsSection(); };
  });
  if (el.settingsOpen) el.settingsOpen.onclick = () => openSettings();
  if (el.settingsClose) el.settingsClose.onclick = () => closeSettings();
  el.settingsPanel?.addEventListener('click', (e) => { if (e.target === el.settingsPanel) closeSettings(); });
  document.addEventListener('keydown', (e) => {
    if (e.key === 'Escape' && el.settingsPanel?.style.display !== 'none') closeSettings();
  });
  const sound = document.getElementById('sound-toggle');
  if (sound) {
    sound.checked = (localStorage.getItem('aplw.sound') || 'on') === 'on';
    sound.onchange = () => localStorage.setItem('aplw.sound', sound.checked ? 'on' : 'off');
  }
  if (el.settingsHunt) el.settingsHunt.onchange = () => runCommand({ type: 'setScavengerHuntEnabled', enabled: el.settingsHunt.checked });
  if (el.settingsImmigration) el.settingsImmigration.onchange = () => runCommand({ type: 'setImmigrationEnabled', enabled: el.settingsImmigration.checked });
  if (el.strictnessSlider) el.strictnessSlider.onchange = () => setStrictness(strictnessLevels[Number(el.strictnessSlider.value)] ?? 'friendly');
  if (el.settingsGeneralRisk) el.settingsGeneralRisk.onchange = () => runCommand({ type: 'setGeneralRisk', level: Number(el.settingsGeneralRisk.value) });
  const prefs = document.getElementById('event-prefs');
  prefs?.addEventListener('change', (e) => {
    const cb = e.target.closest('[data-event-pref]');
    const sel = e.target.closest('[data-event-severity]');
    if (cb) {
      if (cb.checked) state.eventPrefs.disabled.delete(cb.dataset.eventPref); else state.eventPrefs.disabled.add(cb.dataset.eventPref);
    } else if (sel) {
      if (sel.value) state.eventPrefs.severity[sel.dataset.eventSeverity] = sel.value; else delete state.eventPrefs.severity[sel.dataset.eventSeverity];
    } else return;
    saveEventPrefs();
    rerenderEvents();
  });
}

async function setStrictness(level) {
  if (!state.activeGameID || !state.sessionID) return;
  try {
    if (!wsSend({ type: 'strictness', level })) {
      const res = await fetch(`/api/games/${state.activeGameID}/strictness`, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({ sessionID: state.sessionID, level }) });
      const msg = await res.json();
      if (!res.ok) throw new Error(msg.error || res.statusText);
      if (msg.snapshot) applySnapshot(msg);
    }
  } catch (err) {
    reportError(err);
  }
}

// MARK: session / socket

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
      else if (msg.error) setStatus(t('web.error.action', msg.error));
    } catch {}
  };
  ws.onclose = () => { if (state.ws === ws) state.ws = null; if (state.wsWanted) scheduleWsReconnect(); };
  ws.onerror = () => { try { ws.close(); } catch {} };
}

// MARK: top bar

function capitalized(text) {
  return text ? text.charAt(0).toLocaleUpperCase(state.language) + text.slice(1) : text;
}

function renderTopBar(s) {
  if (!s) {
    if (el.villageName && !el.villageName.querySelector('input')) el.villageName.textContent = '—';
    if (el.topSubtitle) el.topSubtitle.textContent = t('web.game.none');
    for (const node of [el.topSeason, el.topSeasonIcon, el.topWeather, el.topWeatherIcon, el.topTemp]) if (node) node.textContent = '';
    if (el.topClock) el.topClock.textContent = '--:--';
    return;
  }
  if (el.villageName && !el.villageName.querySelector('input')) {
    el.villageName.textContent = s.villageName ?? '—';
    el.villageName.dataset.rename = 'village';
    el.villageName.tabIndex = 0;
    el.villageName.title = t('action.rename');
  }
  if (el.topSubtitle) el.topSubtitle.textContent = `${t('clock.day.label')} ${s.day} · ${capitalized(t('simulation.mode.live'))}${s.isGameOver ? ` · ${t('games.status.finished')}` : ''}`;
  const season = s.season || {};
  if (el.topSeasonIcon) el.topSeasonIcon.textContent = SEASON_ICONS[season.season] || '';
  if (el.topSeason) el.topSeason.textContent = `${seasonName(season.season)} · ${t('season.day.label')} ${season.dayInSeason ?? '—'}`;
  if (el.topWeatherIcon) el.topWeatherIcon.textContent = WEATHER_ICONS[season.weather] || '';
  if (el.topWeather) el.topWeather.textContent = season.weather ? t(`weather.${season.weather}`) : '';
  if (el.topTemp) el.topTemp.textContent = season.temperatureCelsius != null ? `${season.temperatureCelsius} °C` : '';
  if (el.topClock) el.topClock.textContent = fmtTime(s.dayProgress);
  renderSpeed();
}

function renderSpeed() {
  if (el.togglePause) {
    el.togglePause.textContent = state.isPaused ? '▶' : '⏸';
    const label = t(state.isPaused ? 'action.resume' : 'action.pause');
    el.togglePause.title = label;
    el.togglePause.setAttribute('aria-label', label);
  }
  if (el.speed && document.activeElement !== el.speed) el.speed.value = String(state.speed);
  if (el.speedValue) el.speedValue.textContent = `${Math.round(state.speed)}×`;
  document.querySelectorAll('.btn.speed[data-speed]').forEach((b) => b.classList.toggle('active', Number(b.dataset.speed) === state.speed));
}

function applySnapshot(responseOrSnapshot) {
  const snapshot = responseOrSnapshot.snapshot ?? responseOrSnapshot;
  if (responseOrSnapshot.snapshot) {
    state.fairPresentation = responseOrSnapshot.fairPresentation ?? state.fairPresentation;
    state.visitorInventory = responseOrSnapshot.visitorInventory ?? null;
    state.foodItemPoints = responseOrSnapshot.foodItemPoints ?? {};
    state.craftedItemKinds = responseOrSnapshot.craftedItemKinds ?? {};
  }
  const newspaperButton = document.getElementById('map-newspaper');
  const huntButton = document.getElementById('map-hunt');
  if (newspaperButton) newspaperButton.hidden = !snapshot.newspaper;
  if (huntButton) huntButton.hidden = !snapshot.scavengerHuntEnabled;
  state.snapshot = snapshot;
  // The web session owns pause/speed; the engine snapshot values do not reflect it.
  const clock = responseOrSnapshot?.snapshot ? responseOrSnapshot : null;
  if (typeof clock?.isPaused === 'boolean') state.isPaused = clock.isPaused;
  if (typeof clock?.speed === 'number' && Number.isFinite(clock.speed)) state.speed = clock.speed;
  renderTopBar(snapshot);
  renderGameSettings();
  map3d.renderSnapshot(snapshot, state.selection);
  renderAll(snapshot);
  renderDetails(snapshot, state.selection);
  syncSelectionHighlight();
  updateFollow();
  maybeRefreshEvents();
}

let lastEventsFetch = 0;
const knownEventIDs = new Set();
let eventsPrimed = false;
function maybeRefreshEvents() {
  const now = Date.now();
  if (now - lastEventsFetch < 5000) return;
  lastEventsFetch = now;
  void refreshEvents();
}

function notifyNewEvents(events) {
  for (const ev of events) {
    if (knownEventIDs.has(ev.id)) continue;
    knownEventIDs.add(ev.id);
    if (!eventsPrimed) continue;
    const kind = ev.kind ?? ev.type;
    if (!isEventSubscribed(kind)) continue;
    pushNotification(`${typeLabel(kind)} — ${eventSummary(ev)}`, effectiveSeverity(ev));
  }
  eventsPrimed = true;
}

function clearActiveState() {
  stopHeartbeat();
  stopTickLoop();
  closeSocket();
  state.activeGameID = '';
  document.getElementById('web-feature-modal')?.close();
  state.snapshot = null;
  state.fairPresentation = null;
  state.visitorInventory = null;
  state.foodItemPoints = {};
  state.craftedItemKinds = {};
  state.selection = null;
  state.events = [];
  state.eventsCursor = null;
  knownEventIDs.clear();
  eventsPrimed = false;
  ui.follow = null;
  if (walkMode) exitWalkMode();
  saveSession();
  setActiveControls(false);
  renderTopBar(null);
  map3d.clear();
  renderAll({});
  renderDetails(null, null);
  renderEvents([]);
  updateFollow();
  openSettings('games');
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
      setStatus(t('simulation.stopped', err.message));
      state.isPaused = true;
      renderSpeed();
    } finally {
      state.ticking = false;
    }
  }, 1000);
}

async function openGame(id) {
  try {
    if (state.activeGameID && state.activeGameID !== id) await closeGame({ reopenSettings: false });
    const response = await api.openGame(id, { sessionID: state.sessionID || undefined });
    state.sessionID = response.sessionID;
    state.activeGameID = response.game.id;
    saveSession();
    setActiveControls(true);
    knownEventIDs.clear();
    eventsPrimed = false;
    lastEventsFetch = 0;
    applySnapshot(response);
    startHeartbeat();
    startTickLoop();
    connectSocket();
    await loadGames();
    renderSettingsSection();
    closeSettings();
  } catch (err) {
    setStatus(`${t('storage.loadGameFailed')}: ${err.message}`);
    await loadGames().catch(() => {});
  }
}

async function closeGame({ reopenSettings = true } = {}) {
  if (!state.activeGameID || !state.sessionID) return;
  try {
    if (!wsSend({ type: 'close' })) await api.closeGame(state.activeGameID, state.sessionID);
  } catch (err) {
    reportError(err);
  }
  if (reopenSettings) clearActiveState();
  else {
    stopHeartbeat(); stopTickLoop(); closeSocket();
    state.activeGameID = '';
    saveSession();
  }
}

async function pushSettings() {
  renderSpeed();
  if (!state.activeGameID || !state.sessionID) return;
  try {
    if (wsSend({ type: 'settings', isPaused: state.isPaused, speed: state.speed })) return;
    const response = await api.settings(state.activeGameID, state.sessionID, { isPaused: state.isPaused, speed: state.speed });
    applySnapshot(response);
  } catch (err) {
    reportError(err);
  }
}

let eventsLoading = false;
async function refreshEvents(opts = {}) {
  if (!state.activeGameID || !state.sessionID) {
    state.events = [];
    state.eventsCursor = null;
    renderEvents([]);
    return;
  }
  const append = !!opts.append;
  if (eventsLoading && !append) return;
  eventsLoading = true;
  try {
    const params = { limit: 100 };
    if (append && state.eventsCursor) {
      params.cursorDay = state.eventsCursor.day;
      params.cursorMinuteOfDay = state.eventsCursor.minuteOfDay;
      params.cursorID = state.eventsCursor.id;
    }
    const page = await api.events(state.activeGameID, state.sessionID, params);
    const incoming = Array.isArray(page?.events) ? page.events : [];
    if (!append) notifyNewEvents(incoming);
    state.events = append ? [...state.events, ...incoming] : incoming;
    state.eventsCursor = (page?.nextCursorID != null)
      ? { day: page.nextCursorDay, minuteOfDay: page.nextCursorMinuteOfDay, id: page.nextCursorID }
      : null;
    rerenderEvents();
  } catch (err) {
    setStatus(`${t('storage.eventsLoadError')}: ${err.message}`);
  } finally {
    eventsLoading = false;
    if (el.eventsLoadMore) el.eventsLoadMore.disabled = false;
  }
}

const map3d = createMap3D(document.getElementById('scene'));
map3d.setOnCameraChange(() => {
  if (el.mapZoom) {
    const next = String(Math.round(map3d.getZoomDistance()));
    if (el.mapZoom.value !== next) el.mapZoom.value = next;
  }
  syncStreetViewControl();
});

function syncStreetViewControl() {
  const on = map3d.isStreetView();
  if (el.mapStreetView) {
    el.mapStreetView.checked = on;
    el.mapStreetView.closest('.toggle-btn')?.classList.toggle('selected', on);
  }
  const hint = document.getElementById('map-hint');
  if (hint) {
    hint.dataset.i18n = on ? 'map.hint.rotatePan' : 'map.hint.panZoom';
    hint.textContent = t(hint.dataset.i18n);
  }
}


function focusSelection() {
  if (!state.selection || !state.snapshot) return false;
  const sel = state.selection;
  const s = state.snapshot;
  const lists = { worker: s.workers, building: s.buildings, house: s.houses, animal: s.animals, gatherable: s.gatherables, meadow: s.meadows, coop: (s.coops || []).map((c) => (s.buildings || []).find((b) => String(b.id) === String(c.buildingID ?? c.id))).filter(Boolean) };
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
    el.mapFollowText.textContent = `${t('follow.label')}: ${state.snapshot.queen?.name || buildingTypeName('castle')}`;
    el.mapFollowBanner.classList.remove('hidden');
    el.mapFollowBanner.setAttribute('data-testid','map-following-queen');
    if (el.mapFollowStop) el.mapFollowStop.classList.add('hidden');
    if (queenStop) { queenStop.classList.remove('hidden'); queenStop.onclick = () => { ui.follow = null; updateFollow(); }; }
    return;
  }
  el.mapFollowBanner.classList.add('hidden');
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
  const target = map3d.controlsTarget;
  if (!target) return null;
  const toW = (p) => ({ x: (Number(p?.x) || 0) * 2, z: (Number(p?.y) || 0) * 2 });
  const candidates = [];
  const add = (kind, id, name, pos) => {
    if (!pos) return;
    const w = toW(pos);
    const d = Math.hypot(w.x - target.x, w.z - target.z);
    candidates.push({ kind, id, name, d });
  };
  for (const b of (state.snapshot.buildings || [])) add('building', b.id, b.name || buildingTypeName(b.type), b.gridPosition ?? b.position);
  for (const h of (state.snapshot.houses || [])) add('house', h.id, h.name || t('nav.houses'), h.gridPosition ?? h.position);
  for (const c of (state.snapshot.coops || [])) add('coop', c.buildingID ?? c.id, c.name || buildingTypeName('chickenCoop'), c.gridPosition ?? c.position);
  for (const m of (state.snapshot.meadows || [])) add('meadow', m.id, m.name || t('meadow.detail.title'), m.gridPosition ?? m.position);
  if (state.snapshot.castle?.position) add('castle', state.snapshot.castle.id ?? 1, state.snapshot.castle.name || buildingTypeName('castle'), state.snapshot.castle.position);
  if (state.snapshot.trainStation?.position) add('station', state.snapshot.trainStation.id ?? 'station', t('station.train.name'), state.snapshot.trainStation.position);
  if (state.snapshot.hotel?.position) add('hotel', 'hotel', t('hotel.name'), state.snapshot.hotel.position);
  if (state.snapshot.busService?.position) add('bus', 1, t('bus.route.station'), state.snapshot.busService.position);
  candidates.sort((a,b)=>a.d-b.d);
  return candidates[0] || null;
}

function updateWalkHud() {
  if (!el.walkHud) return;
  if (!walkMode) { el.walkHud.classList.add('hidden'); el.walkHud.textContent = ''; return; }
  el.walkHud.classList.remove('hidden');
  const near = walkNearbyEntity();
  if (!near || near.d > 10) {
    el.walkHud.textContent = `${t('map.walkAround')} — WASD · Q/E · Esc: ${t('action.close')}`;
    return;
  }
  const name = near.name;
  el.walkHud.textContent = `${name} (${near.d.toFixed(1)}m) — Enter: ${t('detail.fallback.title')} · Esc: ${t('action.close')}`;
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
    return;
  }
  const submit = form.querySelector('button[type="submit"]');
  if (submit) submit.disabled = true;
  try {
    if (!state.activeGameID || !state.sessionID) throw new Error(t('web.game.none'));
    const gameID = state.activeGameID;
    const sessionID = state.sessionID;
    const response = await api.command(gameID, sessionID, command);
    if (state.activeGameID !== gameID || state.sessionID !== sessionID) return;
    closeFairEditor(form);
    if (response?.snapshot) applySnapshot(response);
  } catch (error) {
    setStatus(type === 'price' ? `${t('fair.price.saveFailed')}: ${error.message}` : t('web.error.action', error.message));
  } finally {
    if (submit) submit.disabled = false;
  }
}

function clearSelection() {
  state.selection = null;
  renderDetails(state.snapshot, null);
  syncSelectionHighlight();
  requestAnimationFrame(() => map3d.renderSnapshot(state.snapshot || {}, state.selection));
}

function selectEntity(kind, id) {
  if (!kind || id == null) { clearSelection(); return; }
  state.selection = { kind, id };
  renderDetails(state.snapshot, state.selection);
  syncSelectionHighlight();
  requestAnimationFrame(() => map3d.renderSnapshot(state.snapshot || {}, state.selection));
}

function selectionLabel(sel) {
  if (!sel || !state.snapshot) return '';
  const s = state.snapshot;
  const lists = { worker: s.workers || [], building: s.buildings || [], house: s.houses || [], animal: s.animals || [], gatherable: s.gatherables || [], meadow: s.meadows || [], coop: (s.coops || []).map((c) => (s.buildings || []).find((b) => String(b.id) === String(c.buildingID ?? c.id))).filter(Boolean) };
  let obj = (lists[sel.kind] || []).find((x) => String(x.id) === String(sel.id));
  if (sel.kind === 'castle') obj = s.castle;
  if (sel.kind === 'station') obj = s.trainStation ? { name: t('station.train.name') } : null;
  if (sel.kind === 'bus') obj = s.busService ? { name: t('bus.route.station') } : null;
  if (sel.kind === 'hotel') obj = s.hotel ? { name: t('hotel.name') } : null;
  if (sel.kind === 'building' && obj && !obj.name) return buildingTypeName(obj.type);
  return obj?.name || String(sel.id);
}

function updateSelectionBadge() {
  if (!el.mapSelectionBadge) return;
  const sel = state.selection;
  if (!sel) {
    el.mapSelectionBadge.classList.add('hidden');
    el.mapSelectionBadge.textContent = '';
    return;
  }
  el.mapSelectionBadge.textContent = selectionLabel(sel);
  el.mapSelectionBadge.classList.remove('hidden');
}

function syncSelectionHighlight() {
  document.querySelectorAll('.card[data-kind][data-id]').forEach((node) => {
    const on = state.selection && node.dataset.kind === state.selection.kind && String(node.dataset.id) === String(state.selection.id);
    node.classList.toggle('selected', !!on);
  });
  updateSelectionBadge();
}

map3d.setOnPick((hit) => {
  if (!hit?.kind || hit.id == null) { clearSelection(); return; }
  selectEntity(hit.kind, hit.id);
});

async function runCommand(command) {
  try {
    const res = await sendCommand(command);
    if (res?.snapshot) applySnapshot(res);
    return true;
  } catch (err) {
    reportError(err);
    return false;
  }
}

function rerenderCards() {
  if (!state.snapshot) return;
  renderAll(state.snapshot);
  syncSelectionHighlight();
}

function showOnMap(kind, id, follow = null) {
  selectEntity(kind, id);
  ui.follow = follow;
  activateTab('map');
  focusSelection();
  updateFollow();
}

// MARK: inline rename

function renameCommand(node, name) {
  const id = Number(node.dataset.id);
  switch (node.dataset.rename) {
    case 'village': return { type: 'renameVillage', name };
    case 'queen': return { type: 'renameQueen', name };
    case 'worker': return { type: 'renameWorker', id, name };
    case 'house':
    case 'building': return { type: 'renameBuilding', id, name };
    case 'cat': return { type: 'renameCat', id, name };
    case 'horse': return { type: 'renameMeadowHorse', id, name };
    case 'coop-animal': return { type: 'renameCoopAnimal', coopID: Number(node.dataset.coopId), animalID: id, name };
    default: return null;
  }
}

function beginRename(node) {
  if (!state.activeGameID || node.querySelector('input')) return;
  const original = node.textContent.trim();
  const input = document.createElement('input');
  input.type = 'text';
  input.className = 'rename-input';
  input.value = original;
  input.maxLength = 40;
  input.setAttribute('aria-label', t('rename.input.name'));
  node.textContent = '';
  node.append(input);
  input.focus();
  input.select();
  let done = false;
  const finish = async (save) => {
    if (done) return;
    done = true;
    const name = input.value.trim();
    node.textContent = original;
    if (!save || name === original) return;
    if (!name) { setStatus(t('rename.error.invalid')); return; }
    const command = renameCommand(node, name);
    if (!command) return;
    node.textContent = name;
    if (!(await runCommand(command))) node.textContent = original;
  };
  input.addEventListener('keydown', (e) => {
    e.stopPropagation();
    if (e.key === 'Enter') { e.preventDefault(); void finish(true); }
    if (e.key === 'Escape') { e.preventDefault(); void finish(false); }
  });
  input.addEventListener('blur', () => { void finish(true); });
  input.addEventListener('click', (e) => e.stopPropagation());
}

// MARK: card + document actions

async function handleAction(btn) {
  const action = btn.dataset.action;
  const s = state.snapshot || {};
  switch (action) {
    case 'edit-fair': {
      const form = btn.closest('.fair-edit')?.querySelector('form[data-fair-editor]');
      if (form) {
        btn.hidden = true;
        form.hidden = false;
        form.querySelector('input')?.focus();
        form.querySelector('input')?.select();
      }
      return;
    }
    case 'cancel-fair-edit': {
      const form = btn.closest('form[data-fair-editor]');
      if (form) closeFairEditor(form);
      return;
    }
    case 'house-storage':
      showStorage(Number(btn.dataset.houseId), btn.dataset.storage);
      return;
    case 'queen-focus':
      await runCommand({ type: 'setQueenFocus', focus: btn.dataset.focus });
      return;
    case 'open-entity': {
      const kind = btn.dataset.kind;
      const id = kind === 'castle' ? (s.castle?.id ?? 1) : btn.dataset.id;
      showOnMap(kind, id, kind === 'worker' ? { kind: 'worker', id } : null);
      return;
    }
    case 'find-queen': {
      const id = s.castle?.id ?? 1;
      showOnMap('castle', id, { kind: 'queen', id });
      return;
    }
    case 'find-jester':
      showOnMap('castle', s.castle?.id ?? 1);
      return;
    case 'toggle-skills': {
      const id = String(btn.dataset.id);
      if (expandedSkills.has(id)) expandedSkills.delete(id); else expandedSkills.add(id);
      rerenderCards();
      return;
    }
    case 'add-cat':
      await runCommand({ type: 'addCat', houseID: Number(btn.dataset.houseId) });
      return;
    case 'remove-cat':
      if (!confirm(`${t('cat.confirmRemove.title', btn.dataset.catName || '')}\n${t('cat.remove.warning')}`)) return;
      await runCommand({ type: 'removeCat', id: Number(btn.dataset.catId) });
      return;
    case 'remove-coop':
      if (!confirm(t('coop.remove.help'))) return;
      await runCommand({ type: 'removeCoop', coopID: Number(btn.dataset.coopId) });
      return;
    case 'remove-coop-animal':
      if (!confirm(t('ui.removeAnimal.confirm', btn.dataset.animalName || ''))) return;
      await runCommand({ type: 'removeCoopAnimal', coopID: Number(btn.dataset.coopId), animalID: Number(btn.dataset.animalId) });
      return;
    case 'add-coop-rooster':
    case 'add-coop-hen':
      await runCommand({ type: 'addCoopAnimal', coopID: Number(btn.dataset.coopId), kind: action === 'add-coop-hen' ? 'hen' : 'rooster', motherID: null });
      return;
    case 'apply-appearance': {
      const sel = state.selection;
      if (!sel) return;
      const id = sel.kind === 'castle' ? Number(s.castle?.id) : Number(sel.id);
      if (!Number.isFinite(id)) return;
      const layoutRaw = document.getElementById('appearance-layout')?.value;
      const skinRaw = document.getElementById('appearance-skin')?.value;
      const payload = {
        type: 'setBuildingAppearance', id,
        wall: document.getElementById('appearance-wall')?.value,
        roof: document.getElementById('appearance-roof')?.value ?? null,
        layout: layoutRaw == null ? null : Number(layoutRaw)
      };
      if (skinRaw != null) payload.houseSkin = Number(skinRaw);
      await runCommand(payload);
      return;
    }
    case 'event-goto-building': {
      const kind = btn.dataset.targetKind;
      const id = btn.dataset.targetId;
      if (!kind || id == null) return;
      showOnMap(kind, id);
      return;
    }
    default:
  }
}

async function runConfirmedCommand(command) {
  const gameID = state.activeGameID, sessionID = state.sessionID;
  try {
    const response = await api.command(gameID, sessionID, command);
    if (gameID !== state.activeGameID || sessionID !== state.sessionID) return false;
    if (response?.snapshot) applySnapshot(response);
    return true;
  } catch (error) { reportError(error); return false; }
}

function openWebModal(title, body) {
  document.getElementById('web-feature-modal')?.remove();
  const dialog = document.createElement('dialog');
  dialog.id = 'web-feature-modal';
  dialog.className = 'web-modal';
  dialog.innerHTML = `<div class="row-head"><strong>${esc(title)}</strong><span class="spacer"></span><button class="icon-btn" data-modal-close aria-label="${esc(t('action.close'))}">×</button></div><div>${body}</div>`;
  document.body.append(dialog);
  dialog.querySelector('[data-modal-close]').onclick = () => dialog.close();
  dialog.addEventListener('close', () => dialog.remove(), { once: true });
  dialog.showModal();
  return dialog;
}

function itemName(item) {
  return item.foodKind ? t(`food.kind.${item.foodKind}`) : item.craftedSubtype ? t(`news.item.${item.craftedSubtype}`) : t(`walk.item.${item.kind}`);
}

function showStorage(houseID, storage) {
  const house = state.snapshot?.houses?.find((h) => h.id === houseID);
  const stock = house?.visitorHouseStock;
  if (!stock) return;
  const bag = state.visitorInventory ?? [];
  const food = storage === 'fridge';
  const entries = new Map();
  const add = (kind, foodKind, craftedSubtype, amount, carried = false) => {
    const key = `${kind}|${foodKind ?? ''}|${craftedSubtype ?? ''}`;
    if (!entries.has(key)) entries.set(key, { kind, foodKind, craftedSubtype, home: 0, bag: 0 });
    const row = entries.get(key);
    if (carried) row.bag += amount; else row.home += amount;
  };
  if (food) {
    for (const item of stock.foodInventory?.amounts ?? []) {
      const points = state.foodItemPoints[item.kind];
      if (points) add('food', item.kind, null, Math.floor(item.quantity / points));
    }
  } else {
    for (const item of stock.amounts ?? []) {
      if (item.kind !== 'food' && !(stock.craftedAmounts && Object.values(state.craftedItemKinds).includes(item.kind))) add(item.kind, null, null, item.quantity);
    }
    for (const item of stock.craftedAmounts ?? []) {
      const kind = state.craftedItemKinds[item.subtype];
      if (kind) add(kind, null, item.subtype, item.quantity);
    }
  }
  for (const item of bag) if ((item.kind === 'food') === food) add(item.kind, item.kind === 'food' ? (item.foodKind ?? 'bread') : null, item.craftedSubtype, 1, true);
  const rows = [...entries.values()].filter((row) => row.home || row.bag);
  const content = `<p>${esc(house.name)}</p><p>${esc(t('walk.storage.house'))} / ${esc(t('visitor.storage.bagTitle'))}</p>
    ${state.visitorInventory == null ? `<p>${esc(t('visitor.bag.legacyBuyInfo'))}</p><button class="btn" data-create-bag>${esc(t('visitor.bag.create'))}</button>` : ''}
    ${food && !stock.foodInventory ? `<p>${esc(t('detail.value.unavailable'))}</p>` : ''}
    ${!rows.length ? `<p>${esc(t('walk.storage.empty'))}</p>` : rows.map((row, i) => `<div class="storage-row"><span>${esc(itemName(row))}: ${row.home} / ${row.bag}</span><input type="number" min="1" step="1" value="1" aria-label="${esc(t('walk.quantity.label'))}"><button class="btn" data-transfer="take" data-index="${i}" ${!row.home || state.visitorInventory == null ? 'disabled' : ''}>${esc(t('walk.storage.take'))}</button><button class="btn" data-transfer="deposit" data-index="${i}" ${!row.bag ? 'disabled' : ''}>${esc(t('walk.storage.deposit'))}</button></div>`).join('')}
    ${!food && stock.unidentifiedGoods ? `<p>${esc(t('walk.storage.unidentified'))}: ${stock.unidentifiedGoods}</p>` : ''}`;
  const dialog = openWebModal(food ? t('walk.storage.fridge') : t('walk.storage.chest'), content);
  dialog.querySelector('[data-create-bag]')?.addEventListener('click', async () => {
    if (await runConfirmedCommand({ type: 'initializeVisitorInventory' })) showStorage(houseID, storage);
  });
  dialog.querySelectorAll('[data-transfer]').forEach((button) => button.addEventListener('click', async () => {
    const row = rows[Number(button.dataset.index)];
    const quantity = Number(button.parentElement.querySelector('input').value);
    const take = button.dataset.transfer === 'take';
    if (!Number.isSafeInteger(quantity) || quantity < 1 || quantity > (take ? row.home : row.bag)) { reportError(new Error(t('walk.quantity.invalid'))); return; }
    dialog.querySelectorAll('button, input').forEach((control) => { control.disabled = true; });
    const ok = await runConfirmedCommand({ type: take ? 'visitorTakeHouseStock' : 'visitorDepositHouseStock', houseID, kind: row.kind, quantity, foodKind: row.foodKind, craftedSubtype: row.craftedSubtype });
    if (ok) showStorage(houseID, storage); else if (dialog.isConnected) showStorage(houseID, storage);
  }));
}

function showBackpack() {
  const bag = state.visitorInventory;
  const items = new Map();
  for (const item of bag ?? []) { const name = itemName(item); items.set(name, (items.get(name) ?? 0) + 1); }
  const dialog = openWebModal(t('visitor.storage.bagTitle'), bag == null
    ? `<p>${esc(t('visitor.bag.legacyBuyInfo'))}</p><button class="btn" data-create-bag>${esc(t('visitor.bag.create'))}</button>`
    : items.size ? [...items].map(([name, count]) => `<p>${esc(name)}: ${count}</p>`).join('') : `<p>${esc(t('inventory.empty'))}</p>`);
  dialog.querySelector('[data-create-bag]')?.addEventListener('click', async () => { if (await runConfirmedCommand({ type: 'initializeVisitorInventory' })) showBackpack(); });
}

function showNewspaper() {
  const s = state.snapshot, issue = s?.newspaper;
  if (!issue) return;
  const stories = issue.storyEvents ?? (issue.storyEvent ? [issue.storyEvent] : []);
  let body = stories.length ? stories.map((event) => `<p><strong>${esc(typeLabel(event.kind))}</strong><br>${esc(eventSummary(event, s))}</p>`).join('') : `<p>${esc(t('news.empty'))}</p>`;
  body += `<h3>${esc(t('news.adverts'))}</h3>`;
  if (issue.hasFairAdvertisement) body += `<p>${esc(t('news.fairAd'))}</p>`;
  if (issue.upcomingFeastDay != null) body += `<p>${esc(t('news.feastAd', issue.upcomingFeastDay))}</p>`;
  for (const r of issue.restaurantAdvertisements ?? []) body += `<p>${esc(t('news.restaurantAd', r.restaurantName))}</p>`;
  if (issue.advertisements) {
    if (!issue.advertisements.length) body += `<p>${esc(t('news.adsEmpty'))}</p>`;
    for (const ad of issue.advertisements) {
      const product = ad.subtype ? t(`news.item.${ad.subtype}`) : t(`walk.item.${ad.product}`);
      body += `<p>${esc(t(ad.isQueen ? 'news.queenOffer' : ad.kind === 'offer' ? 'news.productOffer' : 'news.productRequest', [ad.isQueen ? s.queen.name : ad.houseName, ad.amount, product]))}</p>`;
    }
  } else if (issue.foodAdvertisements) {
    if (!issue.foodAdvertisements.length) body += `<p>${esc(t('news.adsEmpty'))}</p>`;
    for (const ad of issue.foodAdvertisements) body += `<p>${esc(t(ad.kind === 'offer' ? 'news.foodOffer' : 'news.foodRequest', [ad.houseName, ad.amount]))}</p>`;
  } else body += `<p>${esc(t('news.adsUnknown'))}</p>`;
  openWebModal(t('news.title', s.villageName ?? ''), body);
}

function showHunt() {
  const s = state.snapshot, hunt = s?.scavengerHunt;
  if (!s?.scavengerHuntEnabled) return;
  let body = `<p>${esc(t('hunt.openCount', hunt?.quests?.filter((q) => !q.isCompleted).length ?? 0))}</p>`;
  if (hunt?.quests?.length) body += hunt.quests.map((q) => {
    let label = t(q.displayKey);
    if (q.kind === 'collect' && q.itemKind) label = t('hunt.quest.collect', t(`walk.item.${q.itemKind}`));
    else if (q.kind === 'doAction') {
      const person = s.workers?.find((w) => w.id === q.targetID)?.name ?? `#${q.targetID}`;
      if (['call', 'goHome'].includes(q.targetKey)) label = t(q.targetKey === 'call' ? 'hunt.quest.call' : 'hunt.quest.goHome', person);
      else if (q.targetKey === 'gift' && q.itemKind) label = t(q.displayKey, [t(`walk.item.${q.itemKind}`), person]);
      else if (q.targetKey === 'animal') label = t('hunt.quest.namedAnimal', s.animals?.find((a) => a.id === q.targetID)?.name ?? s.coops?.flatMap((c) => c.animals ?? []).find((a) => a.id === q.targetID)?.name ?? `#${q.targetID}`);
      else if (q.targetKey?.startsWith('work:')) {
        const [, task, workplace, skill] = q.targetKey.split(':');
        const building = s.buildings?.find((b) => String(b.id) === workplace);
        label = `${t('hunt.quest.order', person)}: ${t(`walk.workTask.${task}`)}${building ? ` · ${building.name ?? buildingTypeName(building.type)}` : ''}${skill ? ` · ${skillName(skill)}` : ''}`;
      } else if (q.targetKey?.startsWith('farmAnimal:')) {
        const index = Number(q.targetKey.split(':')[2]);
        const building = s.buildings?.find((b) => b.id === q.targetID);
        label = t('hunt.quest.farmAnimalAt', [index + 1, building?.name ?? `#${q.targetID}`]);
      }
    }
    return `<p>${q.isCompleted ? '✅' : '⬜'} ${esc(label)}</p>`;
  }).join('');
  else body += `<p>${esc(t(hunt?.generationBlockers?.length ? 'hunt.generation.error' : 'hunt.nextSunrise'))}</p>`;
  openWebModal(t('hunt.panel.title'), body);
}

function wireDocument() {
  document.addEventListener('submit', (e) => {
    const form = e.target?.closest?.('form[data-fair-editor]');
    if (!form) return;
    e.preventDefault();
    void saveFairEditor(form);
  });
  document.addEventListener('keydown', (e) => {
    if (e.key === 'Escape') {
      const form = e.target?.closest?.('form[data-fair-editor]');
      if (form) { e.preventDefault(); closeFairEditor(form); }
      return;
    }
    if (e.key === 'Enter' && e.target?.matches?.('.editable-name[data-rename]')) {
      e.preventDefault();
      beginRename(e.target);
    }
  });
  document.addEventListener('click', (e) => {
    const activeFairEditor = el.fairPanel?.querySelector('.fair-editor:not([hidden])');
    if (activeFairEditor && !activeFairEditor.closest('.fair-edit')?.contains(e.target)) closeFairEditor(activeFairEditor);
    const rename = e.target?.closest?.('.editable-name[data-rename]');
    if (rename) { beginRename(rename); return; }
    const sort = e.target?.closest?.('[data-worker-sort]');
    if (sort) {
      const value = sort.dataset.workerSort;
      state.workerFilter.sort = state.workerFilter.sort === value ? '' : value;
      rerenderCards();
      return;
    }
    const btn = e.target?.closest?.('[data-action]');
    if (btn && (btn.tagName === 'BUTTON' || btn.tagName === 'A')) void handleAction(btn);
  });
  document.addEventListener('focusout', (e) => {
    if (e.target?.matches?.('[data-action="castle-strictness"]')) rerenderCards();
  });
  document.addEventListener('change', (e) => {
    const node = e.target;
    const action = node?.dataset?.action;
    if (action === 'fair-product') void runCommand({ type: 'setFairFoodStallProduct', side: node.dataset.side, product: node.value });
    else if (action === 'castle-strictness') void setStrictness(strictnessLevels[Number(node.value)] ?? 'friendly');
    else if (action === 'house-risk' || (action === 'farm-type' && node.value)) {
      const value = node.value;
      const command = action === 'house-risk'
        ? { type: 'setHouseRisk', houseID: Number(node.dataset.houseId), level: Number(value) }
        : { type: 'setFarmType', id: Number(node.dataset.id), farmType: value };
      void runCommand(command);
      rerenderCards();
      renderDetails(state.snapshot, state.selection);
      renderGameSettings();
    }
    else if (action === 'add-coop-chick' && node.value) {
      const motherID = Number(node.value);
      node.value = '';
      void runCommand({ type: 'addCoopAnimal', coopID: Number(node.dataset.coopId), kind: 'chick', motherID });
    }
  });
  document.addEventListener('toggle', (e) => {
    const details = e.target;
    if (!details?.matches?.('details.birth[data-house-id]')) return;
    const id = String(details.dataset.houseId);
    if (details.open) expandedBirth.add(id); else expandedBirth.delete(id);
  }, true);
}

function wireControls() {
  document.getElementById('map-backpack')?.addEventListener('click', showBackpack);
  document.getElementById('map-newspaper')?.addEventListener('click', showNewspaper);
  document.getElementById('map-hunt')?.addEventListener('click', showHunt);
  if (el.mapReset) el.mapReset.onclick = () => { ui.follow = null; updateFollow(); map3d.resetCamera(); map3d.setStreetView(false); syncStreetViewControl(); if (el.mapZoom) el.mapZoom.value = String(Math.round(map3d.getZoomDistance())); };
  if (el.mapStreetView) el.mapStreetView.onchange = () => { map3d.setStreetView(!!el.mapStreetView.checked); syncStreetViewControl(); };
  if (el.mapFocus) el.mapFocus.onclick = () => { focusSelection(); };
  if (el.mapRotateLeft) el.mapRotateLeft.onclick = () => map3d.rotateBy(Math.PI / 5);
  if (el.mapRotateRight) el.mapRotateRight.onclick = () => map3d.rotateBy(-Math.PI / 5);
  if (el.mapZoom) {
    el.mapZoom.value = String(Math.round(map3d.getZoomDistance()));
    el.mapZoom.oninput = () => map3d.setZoomDistance(Number(el.mapZoom.value));
  }
  if (el.mapStreetView) el.mapStreetView.onchange = () => map3d.setStreetView(!!el.mapStreetView.checked);
  if (el.mapFollowStop) el.mapFollowStop.onclick = () => { ui.follow = null; updateFollow(); };
  const queenStop = document.getElementById('map-follow-queen-stop');
  if (queenStop) queenStop.onclick = () => { ui.follow = null; updateFollow(); };
  if (el.detailClose) el.detailClose.onclick = () => clearSelection();
  if (el.mapClose) el.mapClose.onclick = () => { ui.follow = null; clearSelection(); updateFollow(); };
  if (el.noticeDismiss) el.noticeDismiss.onclick = dismissNotice;
  if (el.notificationsDismissAll) el.notificationsDismissAll.onclick = () => { ui.notifications = []; renderNotifications(); };
  if (el.mapWalkAround) el.mapWalkAround.onclick = () => toggleWalkMode();
  if (el.walkBackToMap) el.walkBackToMap.onclick = () => exitWalkMode();
  if (el.generalRisk) el.generalRisk.onchange = () => runCommand({ type: 'setGeneralRisk', level: Number(el.generalRisk.value) });
  if (el.hideDeadWorkers) el.hideDeadWorkers.onchange = () => { state.workerFilter.hideDead = !!el.hideDeadWorkers.checked; rerenderCards(); };
  if (el.addCoop) el.addCoop.onclick = () => runCommand({ type: 'addCoop' });
  if (el.eventSeverity) el.eventSeverity.onchange = () => rerenderEvents();
  if (el.eventType) el.eventType.onchange = () => rerenderEvents();
  if (el.eventsLoadMore) el.eventsLoadMore.onclick = () => { el.eventsLoadMore.disabled = true; void refreshEvents({ append: true }); };
  if (el.speed) {
    el.speed.oninput = () => { if (el.speedValue) el.speedValue.textContent = `${el.speed.value}×`; };
    el.speed.onchange = () => { state.speed = Number(el.speed.value); void pushSettings(); };
  }
  document.querySelectorAll('.btn.speed[data-speed]').forEach((btn) => {
    btn.onclick = () => { state.speed = Number(btn.dataset.speed); void pushSettings(); };
  });
  if (el.togglePause) el.togglePause.onclick = () => { state.isPaused = !state.isPaused; void pushSettings(); };
}

function applyLanguageToStaticUI() {
  document.querySelectorAll('[data-i18n]').forEach((n) => { const k = n.getAttribute('data-i18n'); if (k) n.textContent = t(k); });
  document.querySelectorAll('[data-i18n-placeholder]').forEach((n) => { const k = n.getAttribute('data-i18n-placeholder'); if (k) n.setAttribute('placeholder', t(k)); });
  document.querySelectorAll('[data-i18n-aria-label]').forEach((n) => { const k = n.getAttribute('data-i18n-aria-label'); if (k) n.setAttribute('aria-label', t(k)); });
  document.querySelectorAll('[data-i18n-title]').forEach((n) => { const k = n.getAttribute('data-i18n-title'); if (k) n.setAttribute('title', t(k)); });
  document.documentElement.lang = state.language;
}

function refreshLanguage() {
  applyLanguageToStaticUI();
  setupNewGameMenu();
  renderEventPrefs();
  renderGames();
  renderSpeed();
  if (state.snapshot) applySnapshot(state.snapshot);
  else renderTopBar(null);
  rerenderEvents();
}

function setupLanguage() {
  const select = document.getElementById('language-select');
  const langs = i18n.languages.length ? i18n.languages : ['en'];
  if (!langs.includes(state.language)) state.language = i18n.defaultLanguage;
  if (select) {
    select.innerHTML = langs.map((lang) => `<option value="${esc(lang)}">${esc(i18n.t('language.name', lang))}</option>`).join('');
    select.value = state.language;
    select.onchange = () => {
      state.language = select.value;
      localStorage.setItem('aplw.language', state.language);
      refreshLanguage();
    };
  }
  applyLanguageToStaticUI();
}

async function tryRestoreSession() {
  if (!state.activeGameID || !state.sessionID) return false;
  try {
    const response = await api.openGame(state.activeGameID, { sessionID: state.sessionID });
    state.sessionID = response.sessionID;
    state.activeGameID = response.game.id;
    saveSession();
    setActiveControls(true);
    applySnapshot(response);
    startHeartbeat();
    startTickLoop();
    connectSocket();
    return true;
  } catch {
    state.activeGameID = '';
    saveSession();
    return false;
  }
}

async function boot() {
  setupTabs();
  setupLanguage();
  setupNewGameMenu();
  wireSettings();
  wireDocument();
  wireControls();
  renderEventPrefs();
  renderSpeed();
  setActiveControls(false);
  renderTopBar(null);
  renderNotifications();
  if (el.mapWalkAround) { el.mapWalkAround.setAttribute('aria-pressed', 'false'); el.mapWalkAround.classList.remove('hidden'); }
  if (el.walkBackToMap) el.walkBackToMap.classList.add('hidden');
  await loadGames().catch((err) => setStatus(`${t('storage.loadGamesFailed')}: ${err.message}`));
  if (!(await tryRestoreSession())) openSettings('games');
}

window.addEventListener('resize', () => { resize(); });

window.addEventListener('keydown', (e) => {
  if (isWalkInputTarget(e.target)) return;
  if (e.key === 'Escape' && walkMode) { e.preventDefault(); exitWalkMode(); return; }
  if (e.key === 'Enter' && walkMode) {
    const near = walkNearbyEntity();
    if (near && near.d <= 10) { e.preventDefault(); selectEntity(near.kind, near.id); }
  }
  if (!walkMode || isWalkBlocked()) return;
  const key = String(e.key || '').toLowerCase();
  if (['w', 'a', 's', 'd', 'q', 'e', 'arrowup', 'arrowdown', 'arrowleft', 'arrowright'].includes(key)) {
    walkKeys.add(key);
    e.preventDefault();
  }
});
window.addEventListener('keyup', (e) => { walkKeys.delete(String(e.key || '').toLowerCase()); });
window.addEventListener('blur', () => { walkKeys.clear(); walkLastTs = 0; });

resize();
animate();
boot().catch((err) => reportError(err));
