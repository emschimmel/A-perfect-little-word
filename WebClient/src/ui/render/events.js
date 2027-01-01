import { el } from '../dom.js';
import { buildingTypeKeys, esc, severityStyle, skillKeys, t } from '../format.js';
import { state } from '../../state.js';

const KIND_ICON = {
  gameOver:'🏁', villagerDeath:'🕯️', queenIntervention:'👑', starvationWarning:'🍞', starvationRecovery:'🍞',
  childAtRisk:'🧒', buildingCollapse:'🏚️', constructionAbandoned:'🏚️', homelessness:'🏠', move:'🏠',
  birth:'👶', pregnancyStarted:'🤰', adulthood:'🧑', adoption:'🤝', skillLevelUp:'📚', jobOrStudyAssignment:'📚',
  buildingCompleted:'🏗️', buildingUpgradeCompleted:'🏗️', marketOpened:'🛒', marketTrade:'🛒', feastStarted:'🎉',
  gatheringChest:'🪙', mouseFoodLoss:'🐭', mouseAppearsOrDies:'🐭', catCatchesMouse:'🐈', catAssignedOrRehomed:'🐈',
  buildingWorkStarted:'🛠️', coopLifecycle:'🐔', slippedOnIce:'🧊', immigrationArrival:'🧳', busInstructionFailed:'🚌', busJourneyFailed:'🚌'
};

export const EVENT_KIND_KEYS = {
  gameOver:'event.kind.gameOver', villagerDeath:'event.kind.death', queenIntervention:'event.kind.intervention',
  starvationWarning:'event.kind.hungerWarning', childAtRisk:'event.kind.childAtRisk', buildingCollapse:'event.kind.collapse',
  homelessness:'event.kind.homelessness', birth:'event.kind.birth', adulthood:'event.kind.adulthood', adoption:'event.kind.adoption',
  move:'event.kind.move', starvationRecovery:'event.kind.hungerRecovery', skillLevelUp:'event.kind.skillLevelUp',
  buildingCompleted:'event.kind.buildingDone', buildingUpgradeCompleted:'event.kind.upgradeDone',
  constructionAbandoned:'event.kind.abandoned', marketOpened:'event.kind.marketOpened', gatheringChest:'event.kind.chest',
  mouseFoodLoss:'event.kind.mouseFoodLoss', catCatchesMouse:'event.kind.catHunt', mouseAppearsOrDies:'event.kind.mouseLifecycle',
  buildingWorkStarted:'event.kind.workStarted', marketTrade:'event.kind.marketTrade', jobOrStudyAssignment:'event.kind.assignment',
  catAssignedOrRehomed:'event.kind.catAssignment', coopLifecycle:'event.kind.coopLifecycle', slippedOnIce:'event.kind.iceSlip',
  immigrationArrival:'event.kind.immigration', pregnancyStarted:'event.kind.pregnancy', busInstructionFailed:'event.kind.busOrderFailed',
  busJourneyFailed:'event.kind.busTripFailed', feastStarted:'event.kind.feastStarted',
};
export const EVENT_KINDS = Object.keys(EVENT_KIND_KEYS);

export function typeLabel(type) {
  return EVENT_KIND_KEYS[type] ? t(EVENT_KIND_KEYS[type]) : (type || '');
}

const FACT_KEYS = {
  delayMinutes: 'event.fact.delay',
};
const FACT_NAMES = ['animal','amount','building','cat','egg','house','level','mother','mouse','price','quantity','residents',
  'temperature','workplace','x','y','locationX','locationY','targetLevel','stallCount','missedMeals','buildingType','subject',
  'recipient','buyer','seller','fee','activity','cause','action','item','skill','from','to'];
for (const name of FACT_NAMES) FACT_KEYS[name] = `event.fact.${name}`;

const VALUE_KEYS = {
  action: { added:'event.action.added', removed:'event.action.removed', appeared:'event.action.appeared', starved:'event.action.starved',
    laid:'event.action.laid', hatched:'event.action.hatched', incubated:'event.action.incubated', collected:'event.action.collected',
    death:'event.action.death', relocation:'event.action.relocation', forcedBirth:'event.action.forcedBirth',
    protectFamilyTransfer:'event.action.familyMoved', study:'event.action.study' },
  cause: { 'no adult':'event.cause.noAdult', parentless:'event.cause.parentless', starvation:'event.cause.starvation',
    'queen intervention':'event.cause.queen' },
  activity: Object.fromEntries(['wood','iron','stone','hunting','plant','farm','craftWood','craftIron','craftStone','teacher','student',
    'builder','market','errand','restaurant'].map((k) => [k, `event.job.${k}`])),
  item: { fence:'event.item.fence', grindingStone:'event.item.grindingStone', grinding_stone:'event.item.grindingStone',
    gun:'event.item.gun', pickaxe:'event.item.pickaxe', pencil:'event.item.pencil', shovel:'event.item.shovel' },
  skill: skillKeys,
  buildingType: buildingTypeKeys,
};
const TYPED_FACTS = new Set(['cause','skill','activity','action','item','buildingType']);

function currentBuildingType(id, s) {
  if (id == null) return null;
  if ((s.houses || []).some((h) => String(h.id) === String(id))) return 'house';
  if (s.castle && String(s.castle.id) === String(id)) return 'main';
  return (s.buildings || []).find((b) => String(b.id) === String(id))?.type ?? null;
}

// Mirrors EventPresentation.summary on the Mac.
export function eventSummary(ev, snapshot = state.snapshot || {}) {
  const facts = Array.isArray(ev?.facts) ? ev.facts : [];
  if (!facts.length) return ev?.text || '';
  const number = new Intl.NumberFormat(state.language);
  const parts = facts.map((fact) => {
    const label = t(FACT_KEYS[fact.key] || fact.key);
    const values = [];
    if (fact.text != null) {
      const queen = fact.key === 'buyer' && fact.entityID == null && fact.text === 'queen';
      const key = queen ? 'event.buyer.queen' : VALUE_KEYS[fact.key]?.[fact.text];
      values.push(TYPED_FACTS.has(fact.key) || queen ? (key ? t(key) : fact.text) : fact.text);
    }
    if (fact.number != null) values.push(number.format(fact.number));
    if (!values.length && fact.entityID != null) values.push(`#${fact.entityID}`);
    return values.length ? `${label}: ${values.join(' · ')}` : label;
  });
  const kind = eventKind(ev);
  if ((kind === 'buildingCompleted' || kind === 'buildingCollapse') && !facts.some((f) => f.key === 'buildingType')) {
    const type = currentBuildingType(facts.find((f) => f.key === 'building')?.entityID, snapshot);
    parts.push(type ? `${t('event.building.current')}: ${t(buildingTypeKeys[type] || type)}` : t('event.building.unknown'));
  }
  return parts.join(' · ');
}

function eventKind(ev) { return ev?.type ?? ev?.kind ?? ''; }

function fmtTime(minuteOfDay){
  const m = Math.max(0, Number(minuteOfDay || 0));
  return `${String(Math.floor(m/60)%24).padStart(2,'0')}:${String(m%60).padStart(2,'0')}`;
}

export function effectiveSeverity(ev) {
  const ov = state.eventPrefs?.severity?.[eventKind(ev)];
  return ov || ev.severity || 'normal';
}

export function isEventSubscribed(type) {
  return !state.eventPrefs?.disabled?.has(type);
}

function eventGotoMarkup(ev) {
  if (eventKind(ev) !== 'buildingCompleted') return '';
  const s = state.snapshot || {};
  const id = (ev.facts || []).find((f) => f.key === 'building')?.entityID ?? (ev.subjectIDs || [])[0];
  if (id == null) return '';
  let kind = null;
  if ((s.houses || []).some((h) => String(h.id) === String(id))) kind = 'house';
  else if ((s.buildings || []).some((b) => String(b.id) === String(id) && b.status !== 'underConstruction')) kind = 'building';
  if (!kind) return `<div class="subtle">${esc(t('events.building.missing'))}</div>`;
  return `<button class="link-btn" data-action="event-goto-building" data-target-kind="${kind}" data-target-id="${esc(id)}" data-testid="events-goto-building">${esc(t('events.action.goBuilding'))}</button>`;
}

export function severityBadge(sev) {
  const style = severityStyle[sev] || severityStyle.normal;
  return `<span class="sev-badge ${style.cls}">${style.icon} ${esc(t(`event.severity.${sev}`))}</span>`;
}

export function renderEvents(events, opts = {}) {
  const body = el.eventsMain?.tBodies?.[0] || el.eventsMain;
  if (!body) return;
  let list = [...(events || [])].filter((e) => isEventSubscribed(eventKind(e)));
  if (opts.severity) list = list.filter((e) => effectiveSeverity(e) === opts.severity);
  if (opts.type) list = list.filter((e) => eventKind(e) === opts.type);
  list.sort((a, b) => (b.day - a.day) || (b.minuteOfDay - a.minuteOfDay) || (b.id - a.id));
  syncEventTypeOptions(opts.type || '');
  if (!list.length) {
    const key = opts.hasMore ? 'events.moreResultsHint' : 'ui.events.empty';
    body.innerHTML = `<tr><td colspan="4" class="subtle">${esc(t(key))}</td></tr>`;
  } else {
    body.innerHTML = list.map((ev) => {
      const kind = eventKind(ev);
      return `<tr data-testid="events-row">
        <td data-testid="events-col-day">${esc(ev.day ?? '')}</td>
        <td data-testid="events-col-time" class="mono">${esc(fmtTime(ev.minuteOfDay))}</td>
        <td data-testid="events-col-severity">${severityBadge(effectiveSeverity(ev))}</td>
        <td data-testid="events-col-details"><div class="event-kind">${esc(KIND_ICON[kind] || '•')} <strong>${esc(typeLabel(kind))}</strong></div>
          <div>${esc(eventSummary(ev))}</div>${eventGotoMarkup(ev)}</td></tr>`;
    }).join('');
  }
  if (el.eventsLoadMore) {
    el.eventsLoadMore.classList.toggle('hidden', !opts.hasMore);
    el.eventsLoadMore.disabled = !!opts.loadingMore;
  }
}

function syncEventTypeOptions(selectedType) {
  const sel = document.getElementById('event-type');
  if (!sel) return;
  const wanted = ['', ...EVENT_KINDS];
  sel.innerHTML = [`<option value="">${esc(t('events.filter.allKinds'))}</option>`,
    ...EVENT_KINDS.map((k) => `<option value="${k}">${esc(typeLabel(k))}</option>`)].join('');
  sel.value = wanted.includes(selectedType) ? selectedType : '';
}
