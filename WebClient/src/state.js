import { parse as parseYAML } from 'yaml';
import gameConfigRaw from './config/game-config.yml?raw';

const gameConfig = parseYAML(gameConfigRaw);

function loadJSON(key, fallback) {
  try { const v = JSON.parse(localStorage.getItem(key) || 'null'); return v ?? fallback; } catch { return fallback; }
}

const defaultEventDisabled = [];
const defaultEventSeverity = {};

export const state = {
  games: [],
  sessionID: localStorage.getItem('aplw.sessionID') || '',
  activeGameID: localStorage.getItem('aplw.activeGameID') || '',
  snapshot: null,
  fairPresentation: null,
  visitorInventory: null,
  foodItemPoints: {},
  craftedItemKinds: {},
  language: localStorage.getItem('aplw.language') || (gameConfig?.global?.app?.language === 'dutch' ? 'nl' : 'en'),
  isPaused: true,
  speed: 1,
  heartbeatTimer: null,
  tickTimer: null,
  ticking: false,
  ws: null,
  wsWanted: false,
  wsBackoff: 1,
  wsReconnectTimer: null,
  selection: null,
  workerFilter: { hideDead: false, sort: '' },
  events: [],
  eventsCursor: null,
  eventPrefs: {
    disabled: new Set(loadJSON('aplw.eventDisabled', defaultEventDisabled)),
    severity: loadJSON('aplw.eventSeverity', defaultEventSeverity)
  }
};

export { gameConfig };
