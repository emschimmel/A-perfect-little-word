import gameConfig from './config/game-config.json';

export const state = {
  games: [],
  sessionID: localStorage.getItem('aplw.sessionID') || '',
  activeGameID: localStorage.getItem('aplw.activeGameID') || '',
  snapshot: null,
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
  events: []
};

export { gameConfig };
