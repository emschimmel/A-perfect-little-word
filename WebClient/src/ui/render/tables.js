import { el } from '../dom.js';
import { buildingStatusName, esc, farmTypeName, fmtTime, posText, resourceAmountsText, seasonName, t } from '../format.js';
import { state } from '../../state.js';

function row(cells, colspan, empty) {
  return cells.length ? cells.join('') : `<tr><td colspan="${colspan}" class="subtle">${esc(empty)}</td></tr>`;
}
function invText(inv) { return (inv || []).map((i) => `${i.resource}:${i.amount}`).join(', '); }
function prodText(items) { return (items || []).map((i) => `${i.resource}:${i.amount}`).join(', '); }

export function renderOverview(snapshot) {
  // Swift has no "overview" tab; keep no-op.
  void snapshot;
}

export function renderWorkers(snapshot, opts = {}) {
  if (!el.peopleBody) return;
  const s = snapshot || {};
  const buildings = new Map((s.buildings||[]).map((b)=>[b.id,b]));
  const houses = new Map((s.houses||[]).map((h)=>[h.id,h]));
  const workplaceName = (w) => {
    if (w.workplaceName) return w.workplaceName;
    const id = w.workplaceID ?? w.workBuildingID;
    if (id == null) return '';
    if (s.castle?.id === id) return s.castle?.name || t('building.type.castle');
    if (houses.has(id)) return houses.get(id).name || `${t('building.type.house')} ${id}`;
    const b = buildings.get(id);
    return b?.name || b?.type || String(id);
  };
  let workers = [...(s.workers || [])];
  if (opts.hideDead) workers = workers.filter((w) => !w.isDead);
  if (opts.sort === 'home') {
    workers.sort((a,b)=>String(a.homeName||'').localeCompare(String(b.homeName||'')) || String(a.name||'').localeCompare(String(b.name||'')));
  } else if (opts.sort === 'name') {
    workers.sort((a,b)=>String(a.name||'').localeCompare(String(b.name||'')));
  } else if (opts.sort === 'workplace') {
    const key = (w) => {
      const id = w.workplaceID ?? w.workBuildingID;
      if (id == null) return 'zzzz';
      if (s.castle?.id === id) return 'main';
      if (houses.has(id)) return 'house';
      const b = buildings.get(id);
      return b?.type || 'zzzz';
    };
    workers.sort((a,b)=>key(a).localeCompare(key(b)) || String(a.name||'').localeCompare(String(b.name||'')));
  }
  const moodMark = (m) => m === 'happy' ? '🙂' : m === 'angry' ? '☹️' : m === 'neutral' ? '😐' : '';
  const rows = workers.slice(0, 1200).map((w) => {
    const age = (w.age === null || w.age === undefined) ? (w.highestSkillLevel ?? '') : w.age;
    const home = w.homeName || w.houseName || '';
    let task = w.activityText || w.activity || '';
    if (w.isPregnant) task = `${task} (${t('web.pregnant').toLowerCase()})`;
    if (w.isDead) task = `${t('web.deceased')}${w.deathTime ? ` ${t('web.day').toLowerCase()} ${w.deathTime.day}` : ''}`;
    const skills = (w.skills || []).map((sk) => `${sk.skill}:${sk.level}`).join(', ');
    const wp = workplaceName(w);
    const sex = w.sex || '';
    const mood = moodMark(w.mood);
    const name = `${mood ? `${mood} ` : ''}${w.name || w.id}`;
    return `<tr data-kind="worker" data-id="${esc(w.id)}"><td>${esc(name)}</td><td>${esc(sex)}</td><td>${esc(age)}</td><td>${esc(task)}</td><td>${esc(home)}</td><td>${esc(wp)}</td><td>${esc(skills)}</td></tr>`;
  });
  el.peopleBody.innerHTML = row(rows, 7, t('web.noWorkers'));
}

export function renderHouses(snapshot) {
  if (!el.housesBody) return;
  const rows = (snapshot?.houses || []).slice(0, 1200).map((h) => {
    const residents = (h.residentNames || []).join(', ') || (h.residentIDs || []).length;
    const cats = (h.catNames || []).join(', ');
    const stock = invText(h.inventory);
    const collected = prodText(h.collectedToday);
    const extra = `${t('web.today').toLowerCase()}:${collected || '-'} ${t('web.daysOccupied').toLowerCase()}:${h.occupiedDays ?? '-'}d`;
    return `<tr data-kind="house" data-id="${esc(h.id)}"><td>${esc(h.name || h.id)}</td><td>${esc(h.level ?? '')}</td><td>${esc(residents)}</td><td>${esc(cats || '-')}</td><td>${esc(h.householdBudget ?? '')}</td><td>${esc((h.effectiveRisk ?? h.riskLevel ?? '-') + (h.riskLevel != null ? ` (${t('web.risk').toLowerCase()}:${h.riskLevel})` : ''))}</td><td>${esc((stock || '-') + ' | ' + extra)}</td></tr>`;
  });
  el.housesBody.innerHTML = row(rows, 7, t('web.noHouses'));
}

export function renderBuildings(snapshot) {
  if (!el.buildingsBody) return;
  const buildings = (snapshot?.buildings || []).filter((b) => b.type !== 'chickenCoop' && b.type !== 'farmPlants' && b.type !== 'farmAnimals');
  const rows = buildings.slice(0, 1200).map((b) => {
    const workers = (b.assignedWorkerIDs || []).length;
    const today = prodText(b.producedToday);
    const info = invText(b.inventory) || (b.farmType ? `${t('web.farmPrefix')}:${b.farmType}` : '-');
    return `<tr data-kind="building" data-id="${esc(b.id)}"><td>${esc(b.name || b.id)}</td><td>${esc(b.type || '')}</td><td>${esc(b.level ?? '')}</td><td>${esc(workers)}</td><td>${esc(b.status || '')}</td><td>${esc(today || '-')}</td><td>${esc(info)}</td></tr>`;
  });
  // include hotel row if present (Swift shows hotel)
  if (snapshot?.hotel) {
    rows.push(`<tr data-kind="hotel" data-id="hotel"><td>${esc(t('hotel.name'))}</td><td>${esc(t('hotel.name'))}</td><td>-</td><td>-</td><td>-</td><td>-</td><td>${esc(posText(snapshot.hotel))}</td></tr>`);
  }
  el.buildingsBody.innerHTML = row(rows, 7, t('web.noBuildings'));
}

export function renderFarms(snapshot) {
  if (!el.farmsBody) return;
  const farms = (snapshot?.buildings || []).filter((b) => b.type === 'farmPlants' || b.type === 'farmAnimals');
  const rows = farms.slice(0, 1200).map((b) => {
    const prod = resourceAmountsText(b.producedToday);
    const stock = resourceAmountsText(b.inventory) || (b.farmStock != null ? String(b.farmStock) : '-');
    return `<tr data-kind="building" data-id="${esc(b.id)}"><td>${esc(b.name || b.id)}</td><td>${esc(farmTypeName(b.farmType))}</td><td>${esc(b.level ?? '')}</td><td>${esc(buildingStatusName(b.status))}</td><td>${esc(prod || '-')}</td><td>${esc(stock)}</td></tr>`;
  });
  el.farmsBody.innerHTML = row(rows, 6, t('farms.list.empty'));
  if (el.meadowsBody) {
    const mrows = (snapshot?.meadows || []).map((m) => `<tr data-kind="meadow" data-id="${esc(m.id)}"><td>${esc(m.name || m.id)}</td><td>${esc((m.horseNames||[]).length)}</td><td>${esc((m.horseNames||[]).join(', ') || '-')}</td><td>${esc(posText(m))}</td></tr>`);
    el.meadowsBody.innerHTML = row(mrows, 4, t('meadow.list.empty'));
  }
}

export function renderCoops(snapshot) {
  if (!el.coopsBody) return;
  const rows = (snapshot?.coops || []).map((c) => {
    const animals = c.animals || [];
    const roosters = animals.filter((a)=>a.kind==='rooster' || a.isRooster).length;
    const hens = animals.filter((a)=>a.kind==='hen' || (!a.isRooster && !a.isChick && a.kind!=='rooster' && a.kind!=='chick')).length;
    const chicks = animals.filter((a)=>a.kind==='chick' || a.isChick).length;
    const eggs = `${t('coop.eggs.laidToday')}: ${c.eggsLaidToday ?? '-'} / ${t('coop.eggs.uncollected')}:${c.eggsUncollected ?? 0} / ${t('coop.eggs.incubating')}:${c.eggsIncubating ?? 0}`;
    const names = animals.map((a)=>a.name).filter(Boolean).join(', ');
    return `<tr data-kind="coop" data-id="${esc(c.buildingID ?? c.id)}"><td>${esc(c.name || c.buildingID || c.id)}</td><td>${esc(`${t('coop.count.rooster')}:${roosters} ${t('coop.count.hen')}:${hens} ${t('coop.count.chick')}:${chicks}`)}<div class="subtle">${esc(names)}</div></td><td>${esc(eggs)}</td><td>${esc(c.foodStock ?? '-')}</td><td><button class="secondary small-btn" data-action="remove-coop" data-coop-id="${esc(c.buildingID ?? c.id)}">${esc(t('action.remove'))}</button></td></tr>`;
  });
  el.coopsBody.innerHTML = row(rows, 5, t('coops.list.empty'));
}

export function renderMarkets(snapshot) {
  // Markets are not a separate Swift tab; details are shown in buildings/castle context.
  void snapshot;
}

export function renderCastle(snapshot) {
  if (!el.castlePanel) return;
  const s = snapshot || {};
  const c = s.castle || {};
  const q = s.queen || {};
  const moodMark = q.mood === 'happy' ? '🙂' : q.mood === 'angry' ? '☹️' : q.mood === 'neutral' ? '😐' : '';
  const moodLabel = q.mood ? t(`ui.mood.${q.mood}`, q.mood) : '-';
  const cards = [
    [t('building.type.castle'), c.name || '-'],
    [t('web.level'), c.level ?? '-'],
    [t('web.queenRoom'), c.queenRoom || '-'],
    [t('web.bridge'), c.bridge || '-'],
    [t('castle.queen.label'), q.name || '-'],
    [t('web.mood'), moodMark ? `${moodMark} ${moodLabel}` : '-'],
    [t('web.activity'), c.queenActivityText || '-'],
    [t('web.queenFood'), q.food ?? '-'],
    [t('web.spent'), q.moneySpentTotal ?? '-'],
    [t('web.earned'), q.moneyEarnedTotal ?? '-'],
    [t('web.spentToday'), q.spentToday ?? '-'],
    [t('web.generalRisk'), s.generalRiskLevel ?? '-'],
    [t('settings.immigration'), s.immigrationEnabled ? t('web.on') : t('web.off')],
    [t('settings.scavengerHunt'), s.scavengerHuntEnabled ? t('web.on') : t('web.off')],
    [t('web.school'), s.school ? `${s.school.isInSession ? t('web.openYes') : t('web.openNo')} ${t('web.pupils')}:${(s.school.pupilIDs||[]).length}` : '-'],
    [t('web.bus'), s.busService ? `${t('web.passengers')}:${(s.busService.passengerIDs||[]).length} ${t('web.waiting')}:${s.busService.waitingMinutes ?? 0}` : '-'],
    [t('web.train'), s.trainStation ? `${t('web.position')}:${posText(s.trainStation)}` : '-'],
    [t('hotel.name'), s.hotel ? `${t('hotel.remote.guests')}:${(s.hotel.remoteGuests||[]).length}` : '-']
  ];
  el.castlePanel.innerHTML = cards.map(([label,value]) => `<div class="stat"><div class="label">${esc(label)}</div><div class="value small">${esc(value)}</div></div>`).join('');
}

const fairSouvenirs = {
  balloon: { key: 'fair.item.balloon', icon: '🎈' },
  cuddlyToy: { key: 'fair.item.toy', icon: '🧸' },
  partyHat: { key: 'fair.item.hat', icon: '🥳' },
};
const fairAttractions = {
  rollerCoaster: { key: 'fair.ride.coaster', icon: '🎢' },
  carousel: { key: 'fair.ride.carousel', icon: '🎠' },
};
const fairSides = { west: 'fair.stall.red', east: 'fair.stall.teal' };

function fairValue(value) {
  return value == null ? t('fair.stats.countUnknown') : String(value);
}

function fairEdit(type, kind, value, label, disabled) {
  const isPrice = type === 'price';
  const min = state.fairPresentation?.souvenirPriceMinimum;
  const max = state.fairPresentation?.souvenirPriceMaximum;
  const priceBounds = `${Number.isSafeInteger(min) ? `min="${min}"` : ''} ${Number.isSafeInteger(max) ? `max="${max}"` : ''}`;
  const inputClass = isPrice ? 'fair-price-input' : type === 'attraction' ? 'fair-attraction-input' : 'fair-stall-input';
  const dataKey = isPrice ? 'fair-kind' : type === 'attraction' ? 'fair-attraction' : 'fair-stall';
  const testID = isPrice ? 'data-testid="fair-price-edit"' : type === 'attraction'
    ? 'data-testid="fair-attraction-rename"' : 'data-testid="fair-stall-rename"';
  return `<span class="fair-edit">
    <button type="button" class="fair-edit-trigger" ${testID} data-action="edit-fair" aria-label="${esc(label)}: ${esc(value)}" ${disabled ? 'disabled' : ''}>${esc(value)}</button>
    <form class="fair-editor" data-fair-editor="${esc(type)}" data-fair-kind="${esc(kind)}" hidden>
      <input class="${inputClass}" data-${dataKey}="${esc(kind)}" type="${isPrice ? 'number' : 'text'}"
        ${isPrice ? `${priceBounds} step="1"` : ''} value="${esc(value)}" aria-label="${esc(label)}" required>
      <button type="submit" class="secondary small-btn">${esc(t('web.save'))}</button>
      <button type="button" class="secondary small-btn" data-testid="fair-cancel" data-action="cancel-fair-edit" aria-label="${esc(t('action.cancel'))}">×</button>
    </form>
  </span>`;
}

function fairStat(label, value, indent = false) {
  return `<div class="fair-stat${indent ? ' fair-stat-indented' : ''}"><span>${esc(label)}</span><span>${esc(fairValue(value))}</span></div>`;
}

function fairStallStaff(stall, workers) {
  if (!stall) return t('fair.stats.countUnknown');
  if (!stall.isStaffed) return t('workplace.card.noWorkers');
  if (!stall.staffing) return t('fair.stats.countUnknown');
  if (stall.staffing.residentID == null) return t('fair.stall.replacement');
  const worker = workers.find((item) => item.id === stall.staffing.residentID);
  return worker?.name ?? `${t('fair.stats.countUnknown')} (#${stall.staffing.residentID})`;
}

export function renderFair(snapshot) {
  if (!el.fairPanel) return;
  const fair = snapshot?.fair;
  if (fair && el.fairPanel.dataset.fairGameId === state.activeGameID &&
      el.fairPanel.querySelector('.fair-editor:not([hidden])')) return;
  el.fairPanel.dataset.fairGameId = state.activeGameID;
  if (!fair) { el.fairPanel.innerHTML = `<div class="subtle">${esc(t('web.noFairData'))}</div>`; return; }
  const metadata = state.fairPresentation;
  const noFairYet = metadata?.beforeFirstFair === true;
  const unknownOrZero = noFairYet ? 0 : null;
  const disabled = snapshot.isGameOver === true;
  const currentLabel = fair.isFairWeek || (fair.editionStartDays?.length === 0)
    ? 'fair.item.thisFair' : 'fair.item.lastFair';
  const visitorLabel = fair.isFairWeek || (fair.editionStartDays?.length === 0)
    ? 'fair.visit.thisFair' : 'fair.visit.lastFair';
  const days = metadata?.daysUntilFair;
  const countdown = days == null ? fairValue(null) : days === 0 ? t('fair.next.thisWeek')
    : t(days === 1 ? 'fair.next.oneDay' : 'fair.next.days', days);
  const sales = fair.souvenirSales;
  const prices = fair.souvenirPrices;
  const priceRows = prices ? Object.entries(prices)
    .sort(([a], [b]) => a < b ? -1 : a > b ? 1 : 0)
    .map(([kind, price]) => {
      const info = fairSouvenirs[kind];
      const name = info ? t(info.key) : kind;
      const edition = sales?.edition?.[kind] ?? unknownOrZero;
      const total = sales?.allTimeKnown ? sales[kind] : unknownOrZero;
      return `<div class="fair-price-row">
        <span>${info ? `<span aria-hidden="true">${info.icon}</span> ` : ''}${esc(name)}</span>
        ${fairEdit('price', kind, price, name, disabled)}
        <span class="fair-number">${esc(fairValue(edition))}</span>
        <span class="fair-number">${esc(fairValue(total))}</span>
      </div>`;
    }).join('') : `<div class="subtle">${esc(fairValue(null))}</div>`;
  const statistics = fair.statistics;
  const stalls = fair.foodStalls;
  const stallIDs = [...new Set([...(stalls ?? []).map((s) => s.stallID),
    ...(statistics?.foodStalls ?? []).map((s) => s.stallID)])].sort((a, b) => a - b);
  const planned = Array.isArray(stalls) && stalls.length === 0 && fair.stallNames != null;
  const stallRows = [
    ...(planned ? Object.keys(fairSides).map((side) => {
      const name = fair.stallNames[side] || t(fairSides[side]);
      return `<div class="fair-card" data-testid="fair-stall-${esc(side)}"><div class="fair-card-title">${fairEdit('stall', side, name, name, disabled)}</div>
        <div>🍴 ${esc(t('fair.stall.planned'))}</div></div>`;
    }) : []),
    ...stallIDs.map((id) => {
      const stall = stalls?.find((item) => item.stallID === id);
      const name = stall?.side && fair.stallNames ? (fair.stallNames[stall.side] || t(fairSides[stall.side]))
        : t('fair.stats.stall', id);
      const title = stall?.side && fair.stallNames ? fairEdit('stall', stall.side, name, name, disabled) : esc(name);
      const total = statistics?.foodSalesAvailable && Array.isArray(statistics.editions) && statistics.editions.every((edition) =>
        edition.foodStalls.some((item) => item.stallID === id))
        ? statistics.foodStalls.find((item) => item.stallID === id)?.totalSales : null;
      const editions = (statistics?.editions ?? []).map((edition) =>
        fairStat(t('fair.stats.edition', edition.startDay), edition.foodStalls.find((item) => item.stallID === id)?.sales)).join('');
      return `<div class="fair-card" data-testid="fair-stall-${esc(stall?.side ?? id)}"><div class="fair-card-title">${title}</div><div class="fair-stall-columns">
        <div>🍴 ${esc(t('fair.stall.type'))}</div>
        <div><div class="subtle">${esc(t('nav.workers'))}</div>${esc(fairStallStaff(stall, snapshot.workers ?? []))}</div>
        <div><div>${esc(t('fair.stall.portions'))}</div>${fairStat(t('fair.stats.total'), total)}${editions}</div>
      </div></div>`;
    }),
  ].join('') || `<div class="subtle">${esc(t(stalls == null ? 'fair.stats.countUnknown' : 'fair.stall.notYet'))}</div>`;
  const attractionRows = Object.entries(fairAttractions).map(([kind, info]) => {
    const type = t(info.key);
    const name = fair.attractionNames?.[kind] || type;
    const total = statistics?.attractions?.find((item) => item.attraction === kind)?.totalVisits;
    const editions = [...(statistics?.editions ?? [])].reverse();
    const latest = editions[0]?.startDay;
    let rows = editions.map((edition) => {
      const isCurrent = fair.isFairWeek && edition.startDay === fair.editionStartDays?.at(-1);
      const label = isCurrent ? t('fair.stats.current') : !fair.isFairWeek && edition.startDay === latest
        ? t('fair.stats.last') : t('fair.stats.edition', edition.startDay);
      return fairStat(label, edition.attractions.find((item) => item.attraction === kind)?.visits);
    });
    if (fair.isFairWeek && !editions.some((edition) => edition.startDay === fair.editionStartDays?.at(-1))) {
      rows.unshift(fairStat(t('fair.stats.current'), null));
    } else if (!fair.isFairWeek && editions.length === 0) {
      rows = [fairStat(t('fair.stats.last'), unknownOrZero)];
    }
    return `<div class="fair-card" data-testid="fair-attraction-${esc(kind)}"><div class="fair-ride-grid">
      <div class="fair-card-title">${fairEdit('attraction', kind, name, type, disabled)}</div>
      <div>${esc(t('fair.stats.visits'))}</div>
      <div><span aria-hidden="true">${info.icon}</span> ${esc(type)}</div>
      <div>${fairStat(t('fair.stats.total'), total)}${rows.join('')}</div>
    </div></div>`;
  }).join('');
  el.fairPanel.innerHTML = `
    <div class="fair-card fair-wallet" data-testid="fair-wallet"><span>🏛 ${esc(t('fair.tab.wallet'))}</span>
      <span>${esc(fair.wallet == null ? fairValue(null) : t('queen.card.coins', fair.wallet))}</span><span>${esc(countdown)}</span></div>
    <div class="fair-overview">
      <div class="fair-card fair-prices" data-testid="fair-souvenirs"><div class="fair-price-row fair-price-heading">
        <strong>${esc(t('fair.tab.prices'))}</strong><span>${esc(t('fair.item.price'))}</span>
        <span class="fair-number">${esc(t(currentLabel))}</span><span class="fair-number">${esc(t('fair.item.totalSold'))}</span>
      </div>${priceRows}</div>
      <div class="fair-card" data-testid="fair-visitors"><strong>${esc(t('fair.visitors.title'))}</strong>
        <div>👥 ${esc(t('fair.visitors.count'))}</div>
        ${fairStat(t(visitorLabel), unknownOrZero, true)}${fairStat(t('fair.visit.total'), unknownOrZero, true)}
        ${fairStat(`💵 ${t('fair.entry.price')}`, metadata?.admissionPrice)}
      </div>
    </div>
    <h3>${esc(t('fair.stalls.title'))}</h3>${stallRows}
    <h3>${esc(t('fair.tab.rides'))}</h3>${attractionRows}`;
}

export function renderAll(snapshot, opts = {}) {
  renderWorkers(snapshot, opts);
  renderHouses(snapshot);
  renderBuildings(snapshot);
  renderFarms(snapshot);
  renderCoops(snapshot);
  renderMarkets(snapshot);
  renderCastle(snapshot);
  renderFair(snapshot);
}
