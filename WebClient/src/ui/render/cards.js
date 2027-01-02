// Card layouts mirroring App/…/VillageTables.swift. Presentation only: all values come from the snapshot.
import { el } from '../dom.js';
import { state } from '../../state.js';
import {
  activityName, buildingIcons, buildingStatusName, buildingTypeName, castleRoomKeys, esc, farmTypeKeys, farmTypeName,
  fmtDecimal, fmtNum, fmtPercent, queenActivityName, resourceIcons, resourceKeys, skillIcons, skillName, strictnessName, strictnessInfo, strictnessShortInfo, strictnessLevels, t,
} from '../format.js';

const OPEN_ICON = '↗';
const TRASH_ICON = '🗑';
const FARM_ICONS = { cows: '🐄', chickens: '🐔', pigs: '🐖', goats: '🐐', sheep: '🐑', grain: '🌾', potatoes: '🥔', corn: '🌽' };
const FARM_OUTPUT_ICONS = { cows: '🥛', chickens: '🍗', pigs: '🥩', goats: '🧀', sheep: '🥩', grain: '🍞', potatoes: '🥔', corn: '🌽' };
const MOOD_ICONS = { happy: '🙂', neutral: '😐', angry: '☹️' };
const STATUS_CLASS = { active: 'badge-green', idle: 'badge-orange', upgrading: 'badge-blue', underConstruction: 'badge-purple' };

export const expandedSkills = new Set();
export const expandedBirth = new Set();

const unavailable = () => t('detail.value.unavailable');
const line = (label, value) => `<div>${esc(label)}: ${esc(value)}</div>`;
const caption = (text) => `<div class="card-caption">${esc(text)}</div>`;

function openButton(kind, id, help) {
  return `<button class="icon-btn" data-action="open-entity" data-kind="${esc(kind)}" data-id="${esc(id)}" title="${esc(help)}" aria-label="${esc(help)}">${OPEN_ICON}</button>`;
}

function editableName(kind, id, name, extra = '') {
  return `<span class="editable-name" tabindex="0" role="button" data-rename="${esc(kind)}" data-id="${esc(id)}" ${extra} title="${esc(t('action.rename'))}">${esc(name)}</span>`;
}

export function residentIcon(person) {
  if (!person) return '<span class="res-icon">👤</span>';
  const age = person.age ?? person.highestSkillLevel ?? 0;
  if (person.kind === 'child' && age < 5) return '<span class="res-icon">👶</span>';
  const female = person.sex === 'female';
  const face = person.kind === 'child' ? (female ? '👧' : '👦') : (female ? '👩' : '👨');
  return `<span class="res-icon">${face}<span class="${female ? 'sex-f' : 'sex-m'}">${female ? '♀' : '♂'}</span></span>`;
}

export function statusBadge(status) {
  if (!status) return `<span class="subtle">${esc(unavailable())}</span>`;
  return `<span class="badge ${STATUS_CLASS[status] || ''}">${esc(buildingStatusName(status))}</span>`;
}

export function productionText(amounts) {
  if (!Array.isArray(amounts)) return unavailable();
  if (!amounts.length) return '0';
  return amounts.map((a) => `${resourceKeys[a.resource] ? t(resourceKeys[a.resource]) : a.resource}: ${a.amount}`).join(', ');
}

export function buildingDuration(b, s) {
  if (b.type === 'main' || b.type === 'chickenCoop') return { kind: 'na' };
  if (b.hasWorkedToday === true) return { kind: 'active', days: b.consecutiveActiveDays, today: true };
  if (b.consecutiveIdleDays != null && b.consecutiveActiveDays != null) {
    if (b.consecutiveIdleDays > 0) return { kind: 'idle', days: b.consecutiveIdleDays };
    if (b.consecutiveActiveDays > 0) return { kind: 'active', days: b.consecutiveActiveDays, today: false };
    return { kind: 'idle', days: 0 };
  }
  const market = (s.markets || []).find((m) => String(m.buildingID) === String(b.id));
  if (market?.unusedDays != null && b.hasWorkedToday == null) return { kind: 'idle', days: market.unusedDays };
  return { kind: 'unavailable' };
}

export function houseDuration(h) {
  if (!(h.residentIDs || []).length) return h.emptyDays != null ? { kind: 'empty', days: h.emptyDays } : { kind: 'unavailable' };
  return h.occupiedDays != null ? { kind: 'occupied', days: h.occupiedDays } : { kind: 'unavailable' };
}

export function durationText(d, includeToday = true) {
  switch (d.kind) {
    case 'empty': return t('duration.empty.value', String(d.days));
    case 'occupied': return t('duration.occupied.value', String(d.days));
    case 'idle': return t('duration.idle.value', String(d.days));
    case 'active': return t(d.today && includeToday ? 'duration.active.today' : 'duration.active.value', d.days != null ? String(d.days) : unavailable());
    case 'na': return t('building.duration.na');
    default: return unavailable();
  }
}

function workplaceText(w, s) {
  const b = (s.buildings || []).find((x) => String(x.id) === String(w.workplaceID));
  if (!b) return w.workplaceName ?? null;
  const type = buildingTypeName(b.type);
  const name = w.workplaceName ?? b.name;
  return !name || name === type ? type : `${name} (${type})`;
}

function isStudying(w, s) {
  const school = s.school;
  if (!school || (school.teacherIDs || []).some((id) => String(id) === String(w.id))) return false;
  if ((school.pupilIDs || []).some((id) => String(id) === String(w.id))) return true;
  return String(w.workplaceID) === String(school.buildingID) && w.age != null;
}

function homeText(w, s) {
  return w.homeName ?? (s.houses || []).find((h) => String(h.id) === String(w.homeID))?.name ?? null;
}

function riskSlider(action, value, attrs, testid) {
  return `<input type="range" class="risk-slider" min="0" max="6" step="1" value="${Number(value) || 0}" data-action="${action}" ${attrs} data-testid="${testid}" aria-label="${esc(t('house.card.riskSetting'))}">`;
}

// MARK: workers

function sortedWorkers(s) {
  let workers = [...(s.workers || [])];
  if (state.workerFilter.hideDead) workers = workers.filter((w) => !w.isDead);
  const sort = state.workerFilter.sort;
  if (!sort) return workers;
  const houses = new Map((s.houses || []).map((h) => [String(h.id), h.name]));
  const buildings = new Map((s.buildings || []).map((b) => [String(b.id), b.type]));
  const key = (w) => {
    if (sort === 'home') {
      const name = (w.homeID != null ? houses.get(String(w.homeID)) : null) ?? w.homeName;
      return name ? { label: name, type: '' } : null;
    }
    if (w.workplaceID == null) return null;
    const id = String(w.workplaceID);
    const type = s.castle && String(s.castle.id) === id ? 'main' : houses.has(id) ? 'house' : buildings.get(id);
    return type ? { label: buildingTypeName(type), type } : null;
  };
  const keys = new Map(workers.map((w) => [w.id, key(w)]));
  const collator = new Intl.Collator(state.language, { sensitivity: 'base', numeric: true });
  return workers.sort((a, b) => {
    const ka = keys.get(a.id), kb = keys.get(b.id);
    if (ka && kb) {
      const c = collator.compare(ka.label, kb.label);
      if (c) return c;
      if (ka.type !== kb.type) return ka.type < kb.type ? -1 : 1;
      return a.id - b.id;
    }
    if (ka) return -1;
    if (kb) return 1;
    return a.id - b.id;
  });
}

function skillRow(skill, worker) {
  const progress = (worker.skillProgress || []).find((p) => p.skill === skill.skill);
  let bar = '';
  if (progress) {
    const fraction = progress.nextLevelXP ? Math.max(0, Math.min(1, progress.currentXP / progress.nextLevelXP)) : 1;
    const help = progress.nextLevelXP ? `${Math.round(progress.currentXP)} / ${progress.nextLevelXP} XP` : `${skill.level}`;
    bar = `<div class="skill-bar" title="${esc(help)}"><div style="width:${(fraction * 100).toFixed(1)}%"></div></div>`;
  }
  return `<div class="skill-row"><span class="skill-line"><span class="skill-icon">${skillIcons[skill.skill] || '•'}</span>${esc(skillName(skill.skill))} <span class="subtle mono">${skill.level}</span></span>${bar}</div>`;
}

function workerCard(w, s) {
  const female = w.sex === 'female';
  const sexLabel = `<span class="${female ? 'sex-f' : 'sex-m'}">${esc(t(female ? 'person.sex.female' : 'person.sex.male'))}</span>`;
  const mood = w.mood ? `<span class="mood" title="${esc(t(`ui.mood.${w.mood}`))}">${MOOD_ICONS[w.mood] || ''}</span>` : '';
  const follow = w.isDead ? '' : openButton('worker', w.id, t('ui.goToNamed', w.name));
  const name = w.isDead ? `<strong>${esc(w.name)}</strong>` : `<strong>${editableName('worker', w.id, w.name)}</strong>`;
  const death = w.isDead
    ? line(t('resident.death.label'), w.deathTime
      ? `${t('resident.death.day')} ${w.deathTime.day}, ${String(Math.floor(w.deathTime.minuteOfDay / 60)).padStart(2, '0')}:${String(w.deathTime.minuteOfDay % 60).padStart(2, '0')}`
      : t('resident.death.noTime'))
    : '';
  const skills = w.skills || [];
  const expanded = expandedSkills.has(w.id);
  const shown = expanded ? skills : skills.slice(0, 3);
  const more = skills.length > 3
    ? `<button class="btn small" data-action="toggle-skills" data-id="${w.id}">${esc(expanded ? t('resident.skills.fewer') : `+${skills.length - 3} ${t('resident.skills.more')}`)}</button>`
    : '';
  return `<div class="card" data-kind="worker" data-id="${w.id}" data-testid="workers-open-detail">
    <div class="grid3">
      <div class="stack">
        <div class="row-head">${residentIcon(w)} ${sexLabel} ${name} ${mood}<span class="spacer"></span>${follow}</div>
        ${line(t('resident.card.age'), t(w.kind === 'child' ? 'person.kind.child' : 'person.kind.adult'))}
        ${line(t('resident.card.activity'), activityName(w.activity))}
        ${w.isRidingBus ? `<div class="subtle">🚌 ${esc(t('bus.resident.aboard'))}</div>` : ''}
        ${death}
        ${w.studyingSkill ? line(t('resident.study.target'), skillName(w.studyingSkill)) : ''}
      </div>
      <div class="stack">
        ${caption(t('resident.card.skills'))}
        ${skills.length ? '' : `<div class="subtle">${esc(t('resident.skills.empty'))}</div>`}
        ${shown.map((sk) => skillRow(sk, w)).join('')}
        ${more}
      </div>
      <div class="stack">
        ${line(t('resident.home.label'), homeText(w, s) ?? t('resident.home.none'))}
        ${line(t(isStudying(w, s) ? 'resident.school.label' : 'resident.workplace.label'), workplaceText(w, s) ?? t('resident.work.none'))}
      </div>
    </div>
  </div>`;
}

function renderWorkers(s) {
  if (!el.workersCards) return;
  const risk = document.getElementById('general-risk');
  if (risk && document.activeElement !== risk) risk.value = String(s.generalRiskLevel ?? 0);
  document.querySelectorAll('[data-worker-sort]').forEach((b) => b.classList.toggle('selected', b.dataset.workerSort === state.workerFilter.sort));
  el.workersCards.innerHTML = sortedWorkers(s).map((w) => workerCard(w, s)).join('');
}

// MARK: houses

function birthCompactBlocker(blocker, h, c) {
  switch (blocker) {
    case 'noAdultWoman': return t('house.birth.noWomen');
    case 'allWomenPregnant': return t('house.birth.allPregnant');
    case 'noSpace': return t('ui.birth.spaceShort', [(h.residentIDs || []).length, h.capacity]);
    case 'noPartner': return t('house.birth.noPartner');
    case 'relatedPartner': return t('house.birth.related');
    case 'insufficientFood': return t('ui.birth.foodShort', [c.foodAvailable, c.foodRequired]);
    case 'queenChildLimit': return t('ui.birth.childLimit', [c.children]);
    case 'queenChildSafety': return t('house.birth.safety');
    default: return blocker;
  }
}

function birthBlocker(blocker, c, strictness) {
  switch (blocker) {
    case 'noAdultWoman': return t('birth.check.adultWoman');
    case 'allWomenPregnant': return t('birth.check.allPregnant');
    case 'noSpace': return t('ui.birth.noFreeSlot', [c.freeSlots]);
    case 'noPartner': return t('birth.check.adultMan');
    case 'relatedPartner': return t('ui.birth.related');
    case 'insufficientFood': return t('ui.birth.notEnoughFood', [c.foodAvailable, c.foodRequired]);
    case 'queenChildLimit': return t('ui.birth.queenBlocks', [c.children, strictnessName(strictness)]);
    case 'queenChildSafety': return t('birth.check.queenBlocks');
    default: return blocker;
  }
}

function birthSummary(h) {
  const c = h.birthConsideration;
  if (!c) return t('house.birth.unknown');
  const scenario = (c.scenarios || [])[0];
  if (!scenario) return t('house.birth.noAssessment');
  const blockers = scenario.blockers || [];
  if (!blockers.length) return scenario.chance == null ? t('house.birth.noChance') : t('ui.birth.chancePerWoman', fmtPercent(scenario.chance));
  const more = blockers.length > 2 ? ` +${blockers.length - 2}` : '';
  return blockers.slice(0, 2).map((b) => birthCompactBlocker(b, h, c)).join(' · ') + more;
}

function birthDetails(h) {
  const c = h.birthConsideration;
  if (!c) return `<div class="subtle">${esc(t('snapshot.status.unknown'))}</div>`;
  const scenarios = (c.scenarios || []).map((sc) => {
    const blockers = sc.blockers || [];
    const body = blockers.length
      ? blockers.map((b) => `<div>• ${esc(birthBlocker(b, c, sc.strictness))}</div>`).join('')
      : `<div>${esc(sc.chance == null ? t('birth.chance.unavailable') : t('ui.birth.conditionsPass', fmtPercent(sc.chance)))}</div>`;
    return `<div class="stack-tight"><strong>${esc(t('ui.birth.queenStrictness', strictnessName(sc.strictness)))}</strong>${body}</div>`;
  }).join('');
  return `<div class="stack-tight birth-details">
    <strong>${esc(t('house.birth.current'))}</strong>
    <div>${esc(t('ui.birth.space', [(h.residentIDs || []).length, h.capacity, c.freeSlots]))}</div>
    <div>${esc(t('ui.birth.adults', [String(c.adultWomen), t(c.hasAdultMale ? 'answer.yes' : 'answer.no')]))}</div>
    <div>${esc(t('ui.birth.food', [c.foodAvailable, c.foodRequired]))}</div>
    ${(c.scenarios || []).length ? scenarios : `<div class="subtle">${esc(t('birth.check.unavailable'))}</div>`}
    <div class="subtle">${esc(t('birth.current.hint'))}</div>
  </div>`;
}

function houseCats(h, s) {
  const cats = (s.animals || []).filter((a) => a.kind === 'cat' && String(a.homeID) === String(h.id));
  if (!cats.length) {
    if ((h.catNames || []).length) return h.catNames.map((n) => `<div>• ${esc(n)}</div>`).join('');
    return `<div class="subtle">${esc(h.catCount === 0 || h.catCount == null ? t('house.cats.empty') : unavailable())}</div>`;
  }
  return cats.map((c) => {
    const name = c.name || '—';
    return `<div class="row-head">🐱 ${editableName('cat', c.id, name)}<span class="spacer"></span>
      <button class="icon-btn" data-action="remove-cat" data-cat-id="${c.id}" data-cat-name="${esc(name)}" title="${esc(t('cat.remove.help', name))}" aria-label="${esc(t('cat.remove.help', name))}">${TRASH_ICON}</button></div>`;
  }).join('');
}

function riskShares(formula, influence = null) {
  if (!influence && (!formula || formula.scale <= 0)) return null;
  const weights = influence
    ? [influence.village, influence.household, influence.queen]
    : [formula.generalWeight, formula.householdWeight, formula.queenWeight];
  const scale = influence ? 1 : formula.scale;
  if (weights.some((weight) => !Number.isFinite(weight) || weight < 0) ||
      Math.abs(weights.reduce((sum, weight) => sum + weight, 0) - scale) > 1e-9) return null;
  const exact = weights.map((weight) => weight * 100 / scale);
  const rounded = exact.map(Math.floor);
  const order = [0, 1, 2].sort((a, b) => (exact[b] - rounded[b]) - (exact[a] - rounded[a]) || a - b);
  const remaining = 100 - rounded.reduce((sum, value) => sum + value, 0);
  if (remaining < 0 || remaining > weights.length) return null;
  for (const index of order.slice(0, remaining)) rounded[index]++;
  return { village: rounded[0], household: rounded[1], queen: rounded[2] };
}

function riskBar(shares) {
  return `<span class="risk-bar"><span class="village" style="width:${shares.village}%"></span><span class="household" style="width:${shares.household}%"></span><span class="queen" style="width:${shares.queen}%"></span></span>`;
}

const riskDot = (kind) => `<span class="risk-dot ${kind}"></span>`;

function riskFormula(formula, influence) {
  const shares = riskShares(formula, influence);
  if (!shares) return '';
  const row = (kind, key) => `<div class="row-head small">${riskDot(kind)}${esc(t(key))}<span class="spacer"></span><span class="mono">${shares[kind]}%</span></div>`;
  return `<div class="risk-breakdown" data-testid="risk-formula-line">
    ${row('village', 'risk.formula.village')}
    ${row('household', 'risk.formula.household')}
    ${row('queen', 'risk.formula.queen')}
    ${riskBar(shares)}
  </div>`;
}

function riskTable(s) {
  if (!s.riskFormula && !(s.houses || []).some((house) => house.riskInfluence)) return `<div class="subtle">${esc(unavailable())}</div>`;
  const rows = (s.houses || []).map((house) => {
    const shares = riskShares(s.riskFormula, house.riskInfluence);
    if (!shares) return `<tr><td>${esc(house.name)}</td><td colspan="4">${esc(unavailable())}</td></tr>`;
    return `<tr><td>${esc(house.name)}</td>
    <td class="mono">${shares.village}%</td><td class="mono">${shares.household}%</td>
    <td class="mono">${shares.queen}%</td><td>${riskBar(shares)}</td></tr>`;
  }).join('');
  return `<table class="risk-table" data-testid="risk-formula-table"><thead><tr>
    <th>${esc(t('risk.formula.house'))}</th><th>${riskDot('village')}${esc(t('risk.formula.village'))}</th>
    <th>${riskDot('household')}${esc(t('risk.formula.household'))}</th><th>${riskDot('queen')}${esc(t('risk.formula.queen'))}</th>
    <th>${esc(t('risk.formula.bar'))}</th></tr></thead><tbody>${rows}</tbody></table>`;
}

function houseCard(h, s) {
  const residents = (h.residentIDs || []).map((id, i) => {
    const p = (s.workers || []).find((w) => String(w.id) === String(id));
    const name = p?.name ?? (h.residentNames || [])[i] ?? '—';
    const pregnant = p?.isPregnant ? `<span class="subtle small">${esc(t('resident.pregnancy.status'))}</span>` : '';
    const follow = p && !p.isDead ? openButton('worker', id, t('ui.goToNamed', p.name)) : '';
    const editable = p && !p.isDead ? editableName('worker', id, name) : esc(name);
    return `<div class="row-head">${residentIcon(p)} ${editable} ${pregnant}<span class="spacer"></span>${follow}</div>`;
  }).join('');
  const stock = (h.inventory || []).map((i) => `<div class="row-head"><span>${resourceIcons[i.resource] || ''}</span> ${esc(resourceKeys[i.resource] ? t(resourceKeys[i.resource]) : i.resource)}<span class="spacer"></span><span class="mono">${i.amount}</span></div>`).join('');
  const catCount = h.catCount ?? (s.animals || []).filter((a) => a.kind === 'cat' && String(a.homeID) === String(h.id)).length;
  const open = expandedBirth.has(h.id);
  return `<div class="card" data-kind="house" data-id="${h.id}">
    <div class="row-head card-title"><strong>${editableName('house', h.id, h.name)}</strong><span class="spacer"></span>${openButton('house', h.id, t('action.openHouse'))}</div>
    <div class="grid4">
      <div class="stack">
        ${caption(t('house.card.residents'))}
        ${residents || `<div class="subtle">${esc(t('house.card.noResidents'))}</div>`}
        ${line(t('house.card.capacity'), `${(h.residentIDs || []).length} / ${h.capacity}`)}
      </div>
      <div class="stack">
        ${caption(t('house.card.stock'))}
        ${stock || `<div class="subtle">${esc(t('inventory.empty'))}</div>`}
      </div>
      <div class="stack">
        ${caption(t('house.card.cats'))}
        ${houseCats(h, s)}
      </div>
      <div class="stack">
        ${line(t('house.card.level'), h.level)}
        ${line(t('house.card.budget'), fmtNum(h.householdBudget))}
        ${line(t('house.card.duration'), durationText(houseDuration(h)))}
        ${caption(t('house.card.riskSetting'))}
        ${riskSlider('house-risk', h.riskLevel, `data-house-id="${h.id}"`, 'house-risk')}
        ${caption(t('risk.formula.title'))}
        ${riskFormula(s.riskFormula, h.riskInfluence)}
      </div>
      <div></div>
      <div class="row-head wrap"><button class="btn" data-testid="house-storage" data-action="house-storage" data-house-id="${h.id}" data-storage="chest" ${!h.visitorHouseStock ? 'disabled' : ''}><span class="btn-icon">🧰</span> ${esc(t('walk.storage.chest'))}</button>
        <button class="btn" data-testid="house-storage" data-action="house-storage" data-house-id="${h.id}" data-storage="fridge" ${!h.visitorHouseStock ? 'disabled' : ''}><span class="btn-icon">❄️</span> ${esc(t('walk.storage.fridge'))}</button></div>
      <div class="row-head"><span class="subtle small">${catCount} / 5</span>
        <button class="btn" data-action="add-cat" data-house-id="${h.id}" data-testid="house-add-cat" title="${esc(t('cat.add.freeHint'))}" ${catCount >= 5 ? 'disabled' : ''}>🐈‍⬛ ${esc(t('action.addCat'))}</button></div>
      <div></div>
    </div>
    <div class="grid2 house-foot">
      <div title="${esc(t('house.output.dailyHint'))}">📦 ${esc(t('house.output.today'))}: ${esc(productionText(h.collectedToday))}</div>
    </div>
    <details class="birth" data-house-id="${h.id}" ${open ? 'open' : ''}>
      <summary><span>🧑‍🍼</span> <strong>${esc(t('house.birth.title'))}</strong> <span class="subtle">${esc(birthSummary(h))}</span></summary>
      ${birthDetails(h)}
    </details>
  </div>`;
}

function renderHouses(s) {
  if (!el.housesCards) return;
  const houses = [...(s.houses || [])].sort((a, b) => (a.level === b.level ? String(a.name).localeCompare(String(b.name)) : b.level - a.level));
  el.housesCards.innerHTML = houses.map((h) => houseCard(h, s)).join('') || `<div class="subtle">${esc(t('house.card.noResidents'))}</div>`;
}

// MARK: buildings

function buildingCard(b, s) {
  const name = b.name ?? buildingTypeName(b.type);
  const workers = (b.assignedWorkerIDs || []).map((id) => {
    const w = (s.workers || []).find((x) => String(x.id) === String(id));
    if (!w) return `<div class="subtle">${esc(unavailable())} (#${esc(id)})</div>`;
    const follow = w.isDead ? '' : openButton('worker', id, t('ui.goToNamed', w.name));
    return `<div class="row-head">${residentIcon(w)} ${esc(w.name)}<span class="spacer"></span>${follow}</div>`;
  }).join('');
  return `<div class="card" data-kind="building" data-id="${b.id}">
    <div class="grid3">
      <div class="stack">
        <strong>${editableName('building', b.id, name)}</strong>
        <div class="row-head"><span>${buildingIcons[b.type] || '🏢'}</span> ${esc(buildingTypeName(b.type))}</div>
        ${line(t('workplace.card.level'), b.level)}
        ${line(t('nav.workers'), `${(b.assignedWorkerIDs || []).length} / ${b.workerCapacity ?? '—'}`)}
        <div class="subtle small">${esc(t('workplace.capacity.help'))}</div>
      </div>
      <div class="stack">
        ${caption(t('building.workers.assigned'))}
        ${workers || `<div class="subtle">${esc(t('workplace.card.noWorkers'))}</div>`}
      </div>
      <div class="stack">
        <div class="row-head">${statusBadge(b.status)}<span class="spacer"></span>${openButton('building', b.id, t('action.openBuilding'))}</div>
        ${line(t('workplace.output.today'), productionText(b.producedToday))}
        ${line(t('workplace.card.duration'), durationText(buildingDuration(b, s), false))}
      </div>
    </div>
  </div>`;
}

function renderBuildings(s) {
  if (!el.buildingsCards) return;
  const rows = (s.buildings || []).filter((b) => b.type !== 'chickenCoop');
  const hotel = s.hotel ? `<div class="card"><div class="row-head"><strong>🛏️ ${esc(t('hotel.name'))}</strong><span class="spacer"></span>${openButton('hotel', 'hotel', t('action.openBuilding'))}</div></div>` : '';
  el.buildingsCards.innerHTML = rows.map((b) => buildingCard(b, s)).join('') + hotel;
}

// MARK: farms and meadows

function farmCard(f) {
  const worked = f.hasWorkedToday;
  const care = worked == null ? unavailable() : t(worked ? 'farm.care.doneToday' : 'farm.care.pendingToday');
  const options = [
    ...(f.farmType == null || !Object.hasOwn(farmTypeKeys, f.farmType) ? [`<option value="" selected>${esc(farmTypeName(f.farmType))}</option>`] : []),
    ...Object.entries(farmTypeKeys).map(([type, key]) => `<option value="${type}" ${f.farmType === type ? 'selected' : ''}>${esc(t(key))}</option>`),
  ].join('');
  const stock = f.farmStock == null ? unavailable() : `${f.farmStock} ${t('resource.food')}`;
  return `<div class="card" data-kind="building" data-id="${f.id}">
    <div class="grid3">
      <div class="row-head"><span>${FARM_ICONS[f.farmType] || '🌱'}</span> <strong>${editableName('building', f.id, f.name ?? buildingTypeName(f.type))}</strong></div>
      <div></div>
      <div class="row-head"><span class="stack-tight"><span class="badge ${worked ? 'badge-green' : 'badge-grey'}" title="${esc(t('farms.work.hint'))}">${esc(care)}</span>
        ${f.status === 'upgrading' || f.status === 'underConstruction' ? statusBadge(f.status) : ''}</span><span class="spacer"></span>${openButton('building', f.id, t('action.openBuilding'))}</div>
      <div class="stack">
        <label class="row-head">${esc(t('farm.type.fieldLabel'))}: <select data-action="farm-type" data-id="${f.id}" data-testid="farm-type">${options}</select></label>
        ${line(t('farm.card.level'), f.level)}
      </div>
      <div class="stack">
        <div>${FARM_OUTPUT_ICONS[f.farmType] || '🍽️'} ${esc(t('farm.card.output'))}: ${esc(productionText(f.producedToday))}</div>
        <div>🛖 ${esc(t('farm.card.stock'))}: ${esc(stock)}</div>
      </div>
      <div class="stack">${line(t('farm.card.idleDays'), f.consecutiveIdleDays ?? unavailable())}</div>
    </div>
  </div>`;
}

function renderFarms(s) {
  if (!el.farmsCards) return;
  const farms = (s.buildings || []).filter((b) => b.type === 'farmPlants' || b.type === 'farmAnimals');
  const meadows = s.meadows || [];
  el.farmsCards.innerHTML = `
    <h3>${esc(t('table.title.farms'))}</h3>
    ${farms.length ? farms.map(farmCard).join('') : `<div class="subtle">${esc(t('farms.list.empty'))}</div>`}
    <h3>${esc(t('meadow.list.title'))}</h3>
    ${meadows.length ? meadows.map((m) => `<div class="card" data-kind="meadow" data-id="${m.id}">
      <div class="row-head"><span>🐎</span> <strong>${editableName('building', m.id, m.name)}</strong><span class="spacer"></span>${openButton('meadow', m.id, t('action.openBuilding'))}</div>
      ${(m.horseIDs || []).length ? `<div class="chips">${(m.horseIDs || []).map((id, i) => `<span class="chip meadow-horse">🐎 ${editableName('horse', id, (m.horseNames || [])[i] ?? '—')}</span>`).join('')}</div>` : ''}
    </div>`).join('') : `<div class="subtle">${esc(t('meadow.list.empty'))}</div>`}`;
}

// MARK: coops

function coopAnimal(coopID, a) {
  const icon = a.isChick ? '🐤' : a.isRooster ? '🐓<span class="sex-m">♂</span>' : '🐔<span class="sex-f">♀</span>';
  const states = [];
  if (!a.isRooster && !a.isChick) {
    if (a.isBroody) states.push(t('coop.hen.broodyState'));
    if (a.nestBox != null) states.push(t('detail.nestBox', [a.nestBox + 1]));
    if (a.broodyEggCount > 0) states.push(t('detail.incubatingEggs', [a.broodyEggCount]));
    if (a.isLaying === true) states.push(t('detail.layingEgg'));
  }
  const mother = a.isChick ? `<div class="subtle small">${esc(t('coop.chick.mother'))}: ${esc(a.motherName ?? '—')}</div>` : '';
  const name = a.id != null
    ? editableName('coop-animal', a.id, a.name, `data-coop-id="${coopID}"`)
    : esc(a.name);
  const remove = a.id != null
    ? `<button class="icon-btn" data-action="remove-coop-animal" data-coop-id="${coopID}" data-animal-id="${a.id}" data-animal-name="${esc(a.name)}" title="${esc(t('ui.removeAnimal.action', a.name))}" aria-label="${esc(t('ui.removeAnimal.action', a.name))}">${TRASH_ICON}</button>`
    : '';
  return `<div class="row-head top"><span class="res-icon">${icon}</span><span class="stack-tight">${name}${mother}${states.map((x) => `<span class="subtle small">${esc(x)}</span>`).join('')}</span><span class="spacer"></span>${remove}</div>`;
}

function coopGroup(coopID, animals, empty) {
  return `<div class="stack">${animals.length ? animals.map((a) => coopAnimal(coopID, a)).join('') : `<div class="subtle">${esc(t(empty))}</div>`}</div>`;
}

export function coopCard(coop, s, first, inDetail = false) {
  const id = coop.buildingID ?? coop.id;
  const b = (s.buildings || []).find((x) => String(x.id) === String(id));
  const animals = coop.animals || [];
  const roosters = animals.filter((a) => a.isRooster && !a.isChick);
  const hens = animals.filter((a) => !a.isRooster && !a.isChick);
  const chicks = animals.filter((a) => a.isChick);
  const broody = animals.some((a) => a.isBroody);
  const laying = animals.some((a) => a.isLaying === true);
  let badge;
  if (broody || laying) {
    badge = `${broody ? `<span class="badge badge-orange">${esc(t('coop.hen.broodyBadge'))}</span>` : ''}${laying ? `<span class="laying">${esc(t('coop.hen.laying'))}</span>` : ''}`;
  } else if (b && (b.status === 'upgrading' || b.status === 'underConstruction')) {
    badge = statusBadge(b.status);
  } else {
    badge = `<span class="badge badge-grey">${esc(t('coop.hen.notBroody'))}</span>`;
  }
  const mothers = hens.filter((h) => h.id != null);
  const remove = first ? '' : `<button class="icon-btn" data-action="remove-coop" data-coop-id="${id}" title="${esc(t('coop.remove.help'))}" aria-label="${esc(t('action.removeCoop'))}" data-testid="coop-delete">${TRASH_ICON}</button>`;
  return `<div class="card" data-kind="coop" data-id="${id}">
    <div class="coop-grid">
      <strong>${editableName('building', id, b?.name ?? t('building.type.coop'))}</strong>
      <div class="stack-tight">${badge}</div>
      <div></div><div></div>
      <div class="row-head"><span class="spacer"></span>${remove}${inDetail ? '' : openButton('coop', id, t('action.openBuilding'))}</div>
      <div class="stack">
        <div title="${esc(t('coop.count.rooster'))}">🐓<span class="sex-m">♂</span> ${roosters.length}</div>
        <div title="${esc(t('coop.count.hen'))}">🐔<span class="sex-f">♀</span> ${hens.length}</div>
        <div title="${esc(t('coop.count.chick'))}">🐤 ${chicks.length}</div>
      </div>
      <div class="stack">
        <div>🥚 ${esc(t('coop.eggs.laidToday'))}: ${esc(coop.eggsLaidToday ?? unavailable())}</div>
        <div>🧺 ${esc(t('coop.eggs.uncollected'))}: ${esc(coop.eggsUncollected ?? 0)}</div>
        <div>🐣 ${esc(t('coop.eggs.incubating'))}: ${esc(coop.eggsIncubating ?? unavailable())}</div>
        ${inDetail ? `<div>${esc(t('resource.food'))}: ${esc(coop.foodStock ?? unavailable())}</div>` : ''}
        ${broody ? `<div>${esc(t('coop.hatch.daysLeft'))}: ${esc(coop.broodyDaysLeft ?? 0)}</div>` : ''}
      </div>
      ${coopGroup(id, roosters, 'coop.rooster.empty')}
      ${coopGroup(id, hens, 'coop.hens.empty')}
      ${coopGroup(id, chicks, 'coop.chicks.empty')}
    </div>
    <div class="row-head coop-add">
      <button class="btn" data-action="add-coop-rooster" data-coop-id="${id}" data-testid="coop-add-rooster" ${roosters.length ? 'disabled' : ''}>🐓<span class="sex-m">♂</span> ${esc(t('action.addRooster'))}</button>
      <button class="btn" data-action="add-coop-hen" data-coop-id="${id}" data-testid="coop-add-hen">🐔<span class="sex-f">♀</span> ${esc(t('action.addHen'))}</button>
      <label class="coop-add-label${mothers.length ? '' : ' subtle'}" for="coop-add-chick-${inDetail ? 'detail-' : ''}${id}">🐤 ${esc(t('action.addChick'))}:</label>
      <select id="coop-add-chick-${inDetail ? 'detail-' : ''}${id}" data-action="add-coop-chick" data-coop-id="${id}" data-testid="coop-add-chick" title="${esc(t('coop.chick.motherHint'))}" ${mothers.length ? '' : 'disabled'}>
        <option value="">${esc(t('coop.chick.pickMother'))}</option>
        ${mothers.map((m) => {
          const dup = mothers.filter((x) => x.name === m.name).length > 1;
          return `<option value="${m.id}">${esc(t('coop.add.mother'))}: ${esc(dup ? `${m.name} (#${m.id})` : m.name)}</option>`;
        }).join('')}
      </select>
    </div>
  </div>`;
}

function renderCoops(s) {
  if (!el.coopsCards) return;
  const coops = s.coops || [];
  el.coopsCards.innerHTML = coops.length
    ? coops.map((c, i) => coopCard(c, s, i === 0)).join('')
    : `<div class="subtle">${esc(t('coops.list.empty'))}</div>`;
}

// MARK: castle

function renderCastle(s) {
  if (!el.castleCards || document.activeElement?.matches('[data-action="castle-strictness"]')) return;
  const q = s.queen || {};
  const c = s.castle || {};
  const jester = c.jester;
  const coins = (n) => t('queen.card.coins', [fmtNum(n ?? 0)]);
  const mood = s.queenGoodMood === true ? `<span class="mood" title="${esc(t('queen.mood.good'))}">😊</span>` : '';
  el.castleCards.innerHTML = `
    <div class="grid2">
      <div class="card"><div class="row-head top"><span class="stack-tight"><span>👑 ${editableName('queen', 'queen', q.name || t('castle.queen.label'))}</span>
        <span class="subtle">${esc(queenActivityName(c.queenActivityText))}</span></span><span class="spacer"></span>${mood}
        <button class="icon-btn" data-action="find-queen" title="${esc(t('action.findQueen'))}" aria-label="${esc(t('action.findQueen'))}" data-testid="castle-go-queen">${OPEN_ICON}</button></div></div>
      ${jester ? `<div class="card"><div class="row-head top"><span class="stack-tight"><span>🎭 ${esc(t('queen.card.jester'))}</span>
        <span class="subtle">${esc(castleRoomKeys[jester.room] ? t(castleRoomKeys[jester.room]) : jester.room)}</span></span><span class="spacer"></span>
        <button class="icon-btn" data-action="find-jester" title="${esc(t('action.findJester'))}" aria-label="${esc(t('action.findJester'))}" data-testid="castle-go-jester">${OPEN_ICON}</button></div></div>` : ''}
    </div>
    <div class="card">
      <div class="row-head"><strong>${editableName('building', c.id, c.name || t('building.type.castle'))}</strong><span class="spacer"></span>${openButton('castle', c.id, t('action.openCastle'))}</div>
      <div class="grid3">
        ${line(t('castle.card.level'), c.level ?? unavailable())}
        ${line(t('queen.money.spent'), coins(q.moneySpentTotal))}
        ${line(t('queen.money.earned'), coins(q.moneyEarnedTotal))}
        ${line(t('queen.money.spentToday'), coins(q.spentToday))}
        ${line(t('queen.card.food'), q.food ?? unavailable())}
      </div>
    </div>
    <div class="card stack"><strong>${esc(t('queen.focus.title'))}</strong>
      <label class="strictness-compact" title="${esc(strictnessInfo(q.strictness))}"><span>${esc(t('settings.strictness.label'))}</span>
        <input type="range" min="0" max="6" step="1" value="${Math.max(0, strictnessLevels.indexOf(q.strictness))}" data-testid="castle-strictness" data-action="castle-strictness" aria-label="${esc(t('settings.strictness.label'))}" ${s.isGameOver ? 'disabled' : ''}>
        <span class="subtle small">${esc(strictnessName(q.strictness))}: ${esc(strictnessShortInfo(q.strictness))}</span></label>
      <div class="queen-focus">
      ${[['none','queen.focus.none','⚪'],['moreResidents','queen.focus.residents','👨‍👩‍👧'],['buildFarms','queen.focus.farms','🌾'],['learnMore','queen.focus.learning','📚']].map(([value,key,icon]) => `<button class="btn ${q.focus === value ? 'focus-selected' : ''}" aria-pressed="${q.focus === value}" data-testid="castle-focus" data-action="queen-focus" data-focus="${value}" ${s.isGameOver ? 'disabled' : ''}>${icon} ${esc(t(key))}</button>`).join('')}</div></div>
    <div class="card stack"><strong>${esc(t('risk.formula.title'))}</strong>${riskTable(s)}</div>`;
}

export function renderCards(s) {
  renderWorkers(s);
  renderHouses(s);
  renderBuildings(s);
  renderFarms(s);
  renderCoops(s);
  renderCastle(s);
}
