import { i18n } from '../i18n.js';
import { state } from '../state.js';

// Mirrors the Mac format placeholders: %@, %lld/%ld/%d (sequential or %1$@ positional) and %%.
function formatVars(value, vars) {
  if (vars === undefined) return value;
  const text = String(value);
  if (vars !== null && typeof vars === 'object' && !Array.isArray(vars)) {
    return text.replace(/%\{(\w+)\}@/g, (_, k) => String(vars[k] ?? ''));
  }
  const args = Array.isArray(vars) ? vars : [vars];
  let next = 0;
  return text.replace(/%(?:(\d+)\$)?(@|lld|ld|d|%)/g, (match, pos, spec) => {
    if (spec === '%') return '%';
    const index = pos ? Number(pos) - 1 : next++;
    return index < args.length ? String(args[index] ?? '') : match;
  });
}

export function t(key, vars = undefined) {
  const value = i18n.t(key, state.language);
  // Missing key => show raw key (no fallback), per user request.
  return formatVars(value, vars);
}

export function fmtNum(value) {
  if (value == null || !Number.isFinite(Number(value))) return t('detail.value.unavailable');
  return new Intl.NumberFormat(state.language).format(Number(value));
}

export function fmtDecimal(value, digits = 2) {
  return new Intl.NumberFormat(state.language, { minimumFractionDigits: digits, maximumFractionDigits: digits }).format(Number(value) || 0);
}

export function fmtPercent(value, digits = 1) {
  return new Intl.NumberFormat(state.language, { style: 'percent', minimumFractionDigits: digits, maximumFractionDigits: digits }).format(Number(value) || 0);
}

export const activityKeys = {
  gatheringWood: 'activity.gather.wood', gatheringIron: 'activity.gather.iron', gatheringStone: 'activity.gather.stone',
  craftingWood: 'activity.craft.wood', craftingIron: 'activity.craft.iron', craftingStone: 'activity.craft.stone',
  building: 'resident.activity.build', upgrading: 'activity.upgrading', studying: 'activity.studying',
  teaching: 'activity.teaching', playing: 'activity.playing', trading: 'activity.trading', hunting: 'activity.hunting',
  farming: 'activity.farming', gatheringPlants: 'activity.gather.plants', collectingEggs: 'activity.collectEggs',
  buyingFood: 'activity.buyFood', sleeping: 'activity.sleeping', idle: 'activity.idle', dead: 'resident.activity.dead',
  restaurant: 'activity.restaurant',
};
export const activityName = (a) => (a == null ? t('detail.value.unavailable') : activityKeys[a] ? t(activityKeys[a]) : a);

export const skillKeys = {
  woodWorking: 'skill.work.wood', ironWorking: 'skill.work.iron', stoneWorking: 'skill.work.stone',
  buildingEfficiency: 'skill.building', woodGathering: 'skill.gather.wood', ironGathering: 'skill.gather.iron',
  stoneGathering: 'skill.gather.stone', hunting: 'skill.hunting', farming: 'skill.farming', trading: 'skill.trading',
  teaching: 'skill.teaching', cooking: 'skill.cooking',
};
export const skillIcons = {
  woodWorking: '🪚', ironWorking: '⚒️', stoneWorking: '🧱', buildingEfficiency: '🏢', woodGathering: '🪓',
  ironGathering: '⛏️', stoneGathering: '🪨', hunting: '🏹', farming: '🌾', trading: '🤝', teaching: '📖', cooking: '🍴',
};
export const skillName = (s) => (skillKeys[s] ? t(skillKeys[s]) : s ?? '');

export const buildingTypeKeys = {
  main: 'building.type.castle', house: 'building.type.house', school: 'building.type.school', forge: 'building.type.forge',
  stoneMasonry: 'building.type.masonry', woodWorker: 'building.type.woodworker', farmPlants: 'building.type.plantFarm',
  farmAnimals: 'building.type.animalFarm', chickenCoop: 'building.type.coop', woodGathererOffice: 'building.type.woodOffice',
  ironGathererOffice: 'building.type.ironOffice', stoneGathererOffice: 'building.type.stoneOffice',
  huntingOffice: 'building.type.huntOffice', market: 'building.type.market', restaurant: 'building.type.restaurant',
};
export const buildingIcons = {
  main: '🏛️', house: '🏠', school: '📚', forge: '🔨', stoneMasonry: '🧱', woodWorker: '🛠️', farmPlants: '🌿',
  farmAnimals: '🐾', chickenCoop: '🏠', woodGathererOffice: '🌲', ironGathererOffice: '⚙️', stoneGathererOffice: '⛰️',
  huntingOffice: '🎯', market: '🏪', restaurant: '🍽️',
};
export const buildingTypeName = (type) => (buildingTypeKeys[type] ? t(buildingTypeKeys[type]) : type ?? '');

export const resourceKeys = {
  food: 'resource.food', wood: 'resource.wood', iron: 'resource.iron', stone: 'resource.stone', luxury: 'resource.luxury',
};
export const resourceIcons = { food: '🍎', wood: '🪵', iron: '⚙️', stone: '🪨', luxury: '💎' };

export const strictnessLevels = ['friendly', 'lessEasy', 'medium', 'moreStrict', 'strict', 'veryStrict', 'extremelyStrict'];
const strictnessSuffix = { friendly: 'friendly', lessEasy: 'lessEasy', medium: 'medium', moreStrict: 'more', strict: 'strict', veryStrict: 'very', extremelyStrict: 'extreme' };
export const strictnessName = (level) => (strictnessSuffix[level] ? t(`strictness.level.${strictnessSuffix[level]}`) : level ?? '');
export const strictnessInfo = (level) => (strictnessSuffix[level]
  ? t(`strictness.info.${strictnessSuffix[level]}`) + (level === 'friendly' ? '' : t('strictness.info.inherits'))
  : '');
export const strictnessShortInfo = (level) => (strictnessSuffix[level] ? t(`strictness.info.${strictnessSuffix[level]}`) : '');

export const castleRoomKeys = {
  throneRoom: 'castle.room.throne', kitchen: 'castle.room.kitchen', diningHall: 'castle.room.dining',
  balcony: 'castle.room.balcony', dungeon: 'castle.room.dungeon', treasury: 'castle.room.treasury',
  bedroom: 'castle.room.bedroom', staffQuarters: 'castle.room.staff',
};
const queenActivityKeys = {
  Travelling: 'castle.queen.travelling', Visiting: 'castle.queen.visiting', 'At market': 'castle.queen.atMarket',
  Sleeping: 'castle.queen.sleeping', Eating: 'castle.queen.eating', 'At home': 'castle.queen.atHome',
  'Sitting on the throne': 'castle.queen.onThrone',
};
export const queenActivityName = (text) => (queenActivityKeys[text] ? t(queenActivityKeys[text]) : text ?? '');

export const severityStyle = {
  low: { icon: 'ⓘ', cls: 'sev-low' },
  normal: { icon: '✓', cls: 'sev-normal' },
  high: { icon: '⚠', cls: 'sev-high' },
  critical: { icon: '⛔', cls: 'sev-critical' },
};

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
  const key = typeof season === 'string' ? season : season?.season;
  return key ? t(`season.${key}`) : t('detail.value.unavailable');
}

export function posText(obj) {
  const p = obj?.gridPosition ?? obj?.position ?? obj?.location ?? null;
  if (!p) return '-';
  if (typeof p.x === 'number' && typeof p.y === 'number') return `${p.x},${p.y}`;
  return '-';
}
