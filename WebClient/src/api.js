const API_BASE = '';

async function request(path, options = {}) {
  const res = await fetch(`${API_BASE}${path}`, {
    headers: { 'Content-Type': 'application/json', ...(options.headers || {}) },
    ...options
  });
  const text = await res.text();
  let data = null;
  try { data = text ? JSON.parse(text) : null; } catch { data = text; }
  if (!res.ok) {
    const msg = data?.error || `HTTP ${res.status}`;
    const error = new Error(msg);
    error.status = res.status;
    error.data = data;
    throw error;
  }
  return data;
}

export const api = {
  health: () => request('/api/health'),
  listGames: () => request('/api/games'),
  createGame: (payload) => request('/api/games', { method: 'POST', body: JSON.stringify(payload) }),
  openGame: (id, payload) => request(`/api/games/${id}/open`, { method: 'POST', body: JSON.stringify(payload) }),
  snapshot: (id, sessionID) => request(`/api/games/${id}/snapshot?sessionID=${encodeURIComponent(sessionID)}`),
  closeGame: (id, sessionID) => request(`/api/games/${id}/close`, { method: 'POST', body: JSON.stringify({ sessionID }) }),
  heartbeat: (id, sessionID) => request(`/api/games/${id}/heartbeat`, { method: 'POST', body: JSON.stringify({ sessionID }) }),
  advance: (id, sessionID, minutes) => request(`/api/games/${id}/advance`, { method: 'POST', body: JSON.stringify({ sessionID, minutes }) }),
  settings: (id, sessionID, payload) => request(`/api/games/${id}/settings`, { method: 'POST', body: JSON.stringify({ sessionID, ...payload }) }),
  events: (id, sessionID, params = {}) => {
    const q = new URLSearchParams({ sessionID, limit: String(params.limit ?? 100) });
    if (params.cursorDay != null) q.set('cursorDay', String(params.cursorDay));
    if (params.cursorMinuteOfDay != null) q.set('cursorMinuteOfDay', String(params.cursorMinuteOfDay));
    if (params.cursorID != null) q.set('cursorID', String(params.cursorID));
    return request(`/api/games/${id}/events?${q.toString()}`);
  },
  renameGame: (id, name) => request(`/api/games/${id}/rename`, { method: 'POST', body: JSON.stringify({ name }) }),
  deleteGame: (id) => request(`/api/games/${id}`, { method: 'DELETE' }),
  command: (id, sessionID, command) => request(`/api/games/${id}/command`, { method: 'POST', body: JSON.stringify({ sessionID, command }) })
};
