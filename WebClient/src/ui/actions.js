import { api } from '../api.js';
import { state } from '../state.js';
import { t } from './format.js';

export function wsSend(payload) {
  if (state.ws && state.ws.readyState === WebSocket.OPEN) {
    state.ws.send(JSON.stringify(payload));
    return true;
  }
  return false;
}

export async function sendCommand(command) {
  if (!state.activeGameID || !state.sessionID) throw new Error(t('status.noActiveGame','No game open.'));
  if (wsSend({ type: 'command', command })) {
    return { via: 'ws' };
  }
  return api.command(state.activeGameID, state.sessionID, command);
}
