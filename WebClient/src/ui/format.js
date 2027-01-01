import { i18n } from '../i18n.js';
import { state } from '../state.js';

function formatVars(value, vars) {
  if (vars == null || typeof vars === 'string') return value;
  if (typeof vars === 'number') return String(value).replace(/%(?:ll)?d/, String(vars));
  if (typeof vars === 'object') return String(value).replace(/%\{(\w+)\}@/g, (_, k) => String(vars[k] ?? ''));
  return value;
}

export function t(key, vars = undefined) {
  const value = i18n.t(key, state.language);
  // Missing key => show raw key (no fallback), per user request.
  return formatVars(value, vars);
}

export const farmTypeKeys = {
  cows: 'farm.type.cows',
  chickens: 'farm.type.chickens',
  pigs: 'farm.type.pigs',
  goats: 'farm.type.goats',
  sheep: 'farm.type.sheep',
  grain: 'farm.type.grain',
  potatoes: 'farm.type.potatoes',
  corn: 'farm.type.corn',
};

export function farmTypeName(type) {
  return type == null ? t('detail.value.unavailable') : farmTypeKeys[type] ? t(farmTypeKeys[type]) : type;
}

export function buildingStatusName(status) {
  const keys = {
    idle: 'building.status.idle',
    active: 'building.status.active',
    upgrading: 'building.status.upgrading',
    underConstruction: 'building.status.building',
  };
  return status == null ? t('detail.value.unavailable') : keys[status] ? t(keys[status]) : status;
}

export function resourceAmountsText(items) {
  const keys = {
    wood: 'resource.wood', iron: 'resource.iron', stone: 'resource.stone',
    food: 'resource.food', luxury: 'resource.luxury',
  };
  return (items || []).map(({ resource, amount }) =>
    `${keys[resource] ? t(keys[resource]) : resource}: ${amount}`
  ).join(', ');
}

export function esc(s) {
  return String(s ?? '').replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;').replaceAll('"', '&quot;');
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
