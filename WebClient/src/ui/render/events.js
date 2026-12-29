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

export function renderEvents(events, opts = {}) {
  const targets = [el.events, el.eventsMain].filter(Boolean);
  let list = [...(events || [])].filter((e) => isEventSubscribed(e.type));
  if (opts.severity) list = list.filter((e) => effectiveSeverity(e) === opts.severity);
  if (opts.type) list = list.filter((e) => String(e.type || '').toLowerCase().includes(opts.type.toLowerCase()));
  const render = (tEl, asTable) => {
    tEl.innerHTML = '';
    if (!list.length) {
      tEl.innerHTML = asTable ? `<tr><td colspan="4" class="subtle">${esc(t('web.noEvents','No events.'))}</td></tr>` : `<li class="subtle">${esc(t('web.noEvents','No events.'))}</li>`;
      return;
    }
    for (const ev of list) {
      const time = fmtTime(ev.minuteOfDay);
      const icon = KIND_ICON[ev.type] || '•';
      const sev = effectiveSeverity(ev);
        if (asTable) {
        const tr = document.createElement('tr');
        tr.innerHTML = `<td>${esc(ev.day ?? '-')}</td><td>${esc(time)}</td><td>${esc(sev)}</td><td><div class="subtle">${esc(icon)} ${esc(ev.type ?? '')}</div><div>${esc(ev.text || t('web.noEvents','No events.'))}</div></td>`;
        tEl.append(tr);
      } else {
        const li = document.createElement('li');
        const meta = document.createElement('div');
        meta.className = 'meta';
        meta.textContent = `${t('web.day','Day')} ${ev.day ?? '-'} ${time} · ${sev} · ${icon} ${ev.type ?? ''}`;
        const text = document.createElement('div');
        text.textContent = ev.text || t('web.noEvents','No events.');
        li.append(meta, text);
        tEl.append(li);
      }
    }
  };
  // sidebar keeps list, main uses table body if it's tbody
  for (const tEl of targets) render(tEl, tEl.tagName === 'TBODY');
}
