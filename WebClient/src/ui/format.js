import { i18n } from '../i18n.js';
import { state } from '../state.js';

function formatVars(value, vars) {
  if (vars == null || typeof vars === 'string') return value;
  if (typeof vars === 'number') return String(value).replace('%d', String(vars));
  if (typeof vars === 'object') return String(value).replace(/%\{(\w+)\}@/g, (_, k) => String(vars[k] ?? ''));
  return value;
}

export function t(key, vars = undefined) {
  const value = i18n.t(key, state.language);
  // Missing key => show raw key (no fallback), per user request.
  return formatVars(value, vars);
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
