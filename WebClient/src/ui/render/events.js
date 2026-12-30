import { el } from '../dom.js';
import { esc, t } from '../format.js';
import { state } from '../../state.js';

const KIND_ICON = {
  gameOver:'🏁', villagerDeath:'🕯️', queenIntervention:'👑', starvationWarning:'🍞', starvationRecovery:'🍞',
  childAtRisk:'🧒', buildingCollapse:'🏚️', constructionAbandoned:'🏚️', homelessness:'🏠', move:'🏠',
  birth:'👶', pregnancyStarted:'🤰', adulthood:'🧑', adoption:'🤝', skillLevelUp:'📚', jobOrStudyAssignment:'📚',
  buildingCompleted:'🏗️', buildingUpgradeCompleted:'🏗️', marketOpened:'🛒', marketTrade:'🛒', feastStarted:'🎉',
  gatheringChest:'🪙', mouseFoodLoss:'🐭', mouseAppearsOrDies:'🐭', catCatchesMouse:'🐈', catAssignedOrRehomed:'🐈',
  buildingWorkStarted:'🛠️', coopLifecycle:'🐔', slippedOnIce:'🧊', immigrationArrival:'🧳', busInstructionFailed:'🚌', busJourneyFailed:'🚌'
};

const TYPE_KEY = {
  villagerDeath:'event.kind.death', queenIntervention:'event.kind.intervention', starvationWarning:'event.kind.hungerWarning',
  buildingCollapse:'event.kind.collapse', starvationRecovery:'event.kind.hungerRecovery', buildingCompleted:'event.kind.buildingDone',
  buildingUpgradeCompleted:'event.kind.upgradeDone', constructionAbandoned:'event.kind.abandoned', gatheringChest:'event.kind.chest',
  catCatchesMouse:'event.kind.catHunt', mouseAppearsOrDies:'event.kind.mouseLifecycle', buildingWorkStarted:'event.kind.workStarted',
  jobOrStudyAssignment:'event.kind.assignment', catAssignedOrRehomed:'event.kind.catAssignment', slippedOnIce:'event.kind.iceSlip',
  immigrationArrival:'event.kind.immigration', pregnancyStarted:'event.kind.pregnancy', busInstructionFailed:'event.kind.busOrderFailed',
  busJourneyFailed:'event.kind.busTripFailed'
};

function typeLabel(type) {
  return t(TYPE_KEY[type] || `event.kind.${type}`, type || '');
}

function fmtTime(minuteOfDay){
  const m = Math.max(0, Number(minuteOfDay || 0));
  return `${String(Math.floor(m/60)%24).padStart(2,'0')}:${String(m%60).padStart(2,'0')}`;
}

function effectiveSeverity(ev) {
  const ov = state.eventPrefs?.severity?.[ev.type];
  return ov || ev.severity || '';
}

export function isEventSubscribed(type) {
  return !state.eventPrefs?.disabled?.has(type);
}

function buildingTargetId(ev) {
  if (ev?.type !== 'buildingCompleted') return { id: null, missing: false };
  const ids = Array.isArray(ev?.subjectIDs) ? ev.subjectIDs.map((v) => Number(v)).filter(Number.isFinite) : [];
  const s = state.snapshot || {};
  for (const id of ids) {
    if ((s.houses || []).some((h) => Number(h.id) === id)) return { id, missing: false };
    if ((s.buildings || []).some((b) => Number(b.id) === id)) return { id, missing: false };
  }
  // Some servers may include explicit id fields; keep fallback.
  const raw = Number(ev?.buildingId ?? ev?.buildingID ?? ev?.houseId ?? ev?.houseID);
  if (Number.isFinite(raw)) {
    const exists = (s.houses || []).some((h) => Number(h.id) === raw) || (s.buildings || []).some((b) => Number(b.id) === raw);
    return { id: raw, missing: !exists };
  }
  return { id: null, missing: ids.length > 0 };
}

function eventGotoMarkup(ev) {
  const target = buildingTargetId(ev);
  if (target.id == null && !target.missing) return '';
  if (target.missing) return `<div class="subtle" style="margin-top:6px;">${esc(t('events.building.missing'))}</div>`;
  return `<div style="margin-top:6px;"><button class="secondary small-btn" data-action="event-goto-building" data-target-id="${esc(target.id)}" data-testid="events-goto-building">${esc(t('events.action.goBuilding', t('action.open')))}</button></div>`;
}

export function renderEvents(events, opts = {}) {
  const targets = [el.events, el.eventsMain].filter(Boolean);
  let list = [...(events || [])].filter((e) => isEventSubscribed(e.type));
  if (opts.severity) list = list.filter((e) => effectiveSeverity(e) === opts.severity);
  if (opts.type) list = list.filter((e) => String(e.type || '') === opts.type);
  syncEventTypeOptions(events || [], opts.type || '');
  const render = (tEl, asTable) => {
    tEl.innerHTML = '';
    if (!list.length) {
      tEl.innerHTML = asTable ? `<tr><td colspan="4" class="subtle">${esc(t('web.noEvents'))}</td></tr>` : `<li class="subtle">${esc(t('web.noEvents'))}</li>`;
      return;
    }
    for (const ev of list) {
      const time = fmtTime(ev.minuteOfDay);
      const icon = KIND_ICON[ev.type] || '•';
      const sev = effectiveSeverity(ev);
      const sevLabel = sev ? t(`events.severity.${sev}`, sev) : '-';
      const kindLabel = typeLabel(ev.type);
      if (asTable) {
        const tr = document.createElement('tr');
        tr.dataset.testid = 'events-row';
        const goto = eventGotoMarkup(ev);
        tr.innerHTML = `<td data-testid="events-col-day">${esc(ev.day ?? '-')}</td><td data-testid="events-col-time">${esc(time)}</td><td data-testid="events-col-severity">${esc(sevLabel)}</td><td data-testid="events-col-details"><div>${esc(icon)} <strong>${esc(kindLabel)}</strong></div><div>${esc(ev.text || t('web.noEvents'))}</div>${goto}</td>`;
        tEl.append(tr);
      } else {
        const li = document.createElement('li');
        const meta = document.createElement('div');
        meta.className = 'meta';
        meta.textContent = `${t('web.day')} ${ev.day ?? '-'} ${time} · ${sevLabel} · ${icon} ${kindLabel}`;
        const text = document.createElement('div');
        text.textContent = ev.text || t('web.noEvents');
        li.append(meta, text);
        tEl.append(li);
      }
    }
  };
  // sidebar keeps list, main uses table body if it's tbody
  for (const tEl of targets) render(tEl, tEl.tagName === 'TBODY');
  if (el.eventsLoadMore) {
    const hasMore = !!opts.hasMore && !opts.severity && !opts.type;
    el.eventsLoadMore.classList.toggle('hidden', !hasMore);
    el.eventsLoadMore.disabled = !!opts.loadingMore;
  }
}

function syncEventTypeOptions(events, selectedType) {
  const sel = document.getElementById('event-type');
  if (!sel) return;
  const types = [...new Set((events || []).map((e) => e?.type).filter(Boolean))].sort((a,b)=>typeLabel(a).localeCompare(typeLabel(b)));
  const wanted = ['', ...types];
  const existing = [...sel.options].map((o) => o.value);
  const same = existing.length === wanted.length && existing.every((v, i) => v === wanted[i]);
  if (!same) {
    sel.innerHTML = '';
    const all = document.createElement('option');
    all.value = '';
    all.dataset.i18n = 'web.all';
    all.textContent = t('web.all');
    sel.append(all);
    for (const type of types) {
      const opt = document.createElement('option');
      opt.value = type;
      opt.textContent = typeLabel(type);
      sel.append(opt);
    }
  } else {
    const all = sel.querySelector('option[value=""]');
    if (all) all.textContent = t('web.all');
    for (const opt of sel.options) {
      if (opt.value) opt.textContent = typeLabel(opt.value);
    }
  }
  sel.value = wanted.includes(selectedType) ? selectedType : '';
}
