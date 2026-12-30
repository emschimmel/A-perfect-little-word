import { i18n } from '../i18n.js';
import { state } from '../state.js';

const FALLBACK = {
  'web.server': 'Server',
  'web.subtitle': 'LAN host for A Perfect Little World',
  'status.noActiveGame': 'No active game open.',
  'status.noGames': 'No games yet.',
  'status.ready': 'Ready.',
  'status.created': 'Game created.',
  'status.createFailed': 'Create failed',
  'status.renamed': 'Renamed.',
  'status.renameFailed': 'Rename failed',
  'status.deleted': 'Deleted.',
  'status.deleteFailed': 'Delete failed',
  'status.opened': 'Game opened.',
  'status.openFailed': 'Open failed',
  'status.closed': 'Game closed.',
  'status.closeFailed': 'Close failed',
  'status.updated': 'Updated.',
  'status.actionFailed': 'Action failed',
  'status.strictnessUpdated': 'Strictness updated.',
  'status.languageUpdated': 'Language updated.',
  'web.status.loaded': 'Loaded.',
  'web.status.ready': 'Ready.',
  'web.status.sessionRestored': 'Session restored.',
  'web.status.openFirstStrictness': 'Open a game first.',
  'web.status.simFailed': 'Simulation failed',
  'web.status.settingsFailed': 'Settings failed',
  'web.status.refreshFailed': 'Refresh failed',
  'web.status.snapshotRefreshed': 'Snapshot refreshed.',
  'web.status.eventsFailed': 'Events failed:',
  'web.status.soundSaved': 'Sound setting saved.',
  'web.status.strictnessFailed': 'Strictness failed',
  'web.status.simMinutes': 'Simulated %d minute(s).',
  'web.simMinutesWs': 'Sent simulation command (%d min).',
  'web.openToSeeEvents': 'Open a game to see events.',
  'web.noDetails': 'Select an item on the map or in a table to see details.',
  'web.walkNotAvailable': 'Walk mode is not available in the web frontend yet.',
  'web.multiplayerUnavailableShort': 'LAN web session',
  'label.mapView': 'Map view',
  'label.streetView': 'Street view',
  'label.resetCamera': 'Reset camera',
  'label.focusSelection': 'Focus selection',
  'label.walkModeSoon': 'Walk mode',
  'label.touchHint': 'Drag to orbit, pinch/scroll to zoom, tap to select.',
  'label.refreshSnapshot': 'Refresh snapshot',
  'label.saveAndClose': 'Save and close',
  'label.activeGame': 'Active game',
  'label.settingsBrowser': 'Settings (browser/local)',
  'label.settingsHint': 'Language and sound are stored per browser/device. Strictness is game setting.',
  'label.detailsActions': 'Details and actions',
  'label.pause': 'Pause',
  'label.resume': 'Resume',
  'label.speed': 'Speed',
  'label.newGame': 'New game',
  'label.difficulty': 'Difficulty',
  'label.sound': 'Sound',
  'label.on': 'On',
  'label.off': 'Off',
  'label.events': 'Events',
  'label.status': 'Status',
  'web.plus1Min': '+1 min',
  'web.plus1Hour': '+1 hour',
  'web.plus1Day': '+1 day',
  'web.refreshEvents': 'Refresh events',
  'web.eventNotifications': 'Event notifications',
  'web.all': 'All',
  'web.severity': 'Severity',
  'web.type': 'Type',
  'web.day': 'Day',
  'web.time': 'Time',
  'web.details': 'Details',
  'web.name': 'Name',
  'web.sex': 'Sex',
  'web.age': 'Age',
  'web.activity': 'Activity',
  'web.home': 'Home',
  'web.workplace': 'Workplace',
  'web.skills': 'Skills',
  'web.level': 'Level',
  'web.residents': 'Residents',
  'web.cats': 'Cats',
  'web.budget': 'Budget',
  'web.risk': 'Risk',
  'web.stock': 'Stock',
  'web.status': 'Status',
  'web.today': 'Today',
  'web.info': 'Info',
  'web.production': 'Production',
  'web.horses': 'Horses',
  'web.position': 'Position',
  'web.eggs': 'Eggs',
  'web.food': 'Food',
  'web.animals': 'Animals',
  'web.actions': 'Actions',
  'web.openBridge': 'Open bridge',
  'web.immigrationToggle': 'Toggle immigration',
  'web.scavengerToggle': 'Toggle scavenger hunt',
  'web.villageName': 'Village name',
  'web.queenName': 'Queen name',
  'web.renameVillage': 'Rename village',
  'web.renameQueen': 'Rename queen',
  'web.newCoop': '+ New chicken coop',
  'web.generalRisk': 'General risk',
  'web.setRisk': 'Set risk',
  'web.hideDead': 'Hide deceased',
  'web.sort': 'Sort',
  'web.sort.default': 'Default',
  'web.sort.workplace': 'Workplace',
  'web.sort.home': 'Home',
  'web.sort.name': 'Name',
  'web.locked': 'locked',
  'web.schema': 'Schema',
  'web.villageFallback': 'Village',
  'web.villageOverview': 'Village overview',
  'web.openToLoadSnapshot': 'Open a game to load a snapshot.',
  'web.noFairData': 'No fair data.',
  'web.meadows': 'Meadows',
  'web.meadow': 'Meadow',
  'web.hotel': 'Hotel',
  'web.station': 'Station',
  'web.bus': 'Bus',
  'web.resource': 'Resource',
  'web.selectionKind': 'Selection',
  'web.kind.worker': 'Worker',
  'web.kind.building': 'Building',
  'web.kind.house': 'House',
  'web.kind.animal': 'Animal',
  'web.kind.gatherable': 'Resource',
  'web.kind.meadow': 'Meadow',
  'web.kind.coop': 'Coop',
  'web.kind.castle': 'Castle',
  'web.kind.station': 'Station',
  'web.kind.bus': 'Bus',
  'web.kind.hotel': 'Hotel',
  'web.symbolDismiss': '×',
  'storage.loadingGames': 'Loading…',
  'prompt.renameGame': 'New name for this game:',
  'confirm.deleteGame': 'Delete this game?'
};

function humanizeKey(key) {
  const part = String(key || '').split('.').pop() || String(key || '');
  const spaced = part
    .replace(/([a-z0-9])([A-Z])/g, '$1 $2')
    .replace(/[_-]+/g, ' ')
    .trim();
  return spaced ? spaced.charAt(0).toUpperCase() + spaced.slice(1) : String(key || '');
}

export function t(key, vars = undefined) {
  const isFallbackStr = typeof vars === 'string';
  const fallback = isFallbackStr ? vars : undefined;
  const raw = i18n.t(key, state.language, fallback ?? (Object.prototype.hasOwnProperty.call(FALLBACK, key) ? FALLBACK[key] : undefined));
  let value = raw;
  if (value === key) {
    if (isFallbackStr) value = fallback;
    else if (Object.prototype.hasOwnProperty.call(FALLBACK, key)) value = FALLBACK[key];
    else value = humanizeKey(key);
  }
  if (vars == null || isFallbackStr) return value;
  if (typeof vars === 'number') return String(value).replace('%d', String(vars));
  if (typeof vars === 'object') return String(value).replace(/%\{(\w+)\}@/g, (_, k) => String(vars[k] ?? ''));
  return value;
}

export function esc(s) {
  return String(s ?? '').replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;');
}

export function fmtTime(dayProgress) {
  const m = Math.floor((dayProgress ?? 0) * 1440);
  const hh = String(Math.floor(m / 60) % 24).padStart(2, '0');
  const mm = String(m % 60).padStart(2, '0');
  return `${hh}:${mm}`;
}

export function seasonName(season) {
  if (!season) return '-';
  return typeof season === 'string' ? season : (season.season ?? '-');
}

export function posText(obj) {
  const p = obj?.gridPosition ?? obj?.position ?? obj?.location ?? null;
  if (!p) return '-';
  if (typeof p.x === 'number' && typeof p.y === 'number') return `${p.x},${p.y}`;
  return '-';
}
