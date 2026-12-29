import { el } from '../dom.js';
import { esc, fmtTime, posText, seasonName, t } from '../format.js';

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
    if (s.castle?.id === id) return s.castle?.name || t('building.type.castle', 'Castle');
    if (houses.has(id)) return houses.get(id).name || `${t('building.type.house', 'House')} ${id}`;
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
    if (w.isPregnant) task = `${task} (${t('web.pregnant', 'Pregnant').toLowerCase()})`;
    if (w.isDead) task = `${t('web.deceased', 'Deceased')}${w.deathTime ? ` ${t('web.day', 'Day').toLowerCase()} ${w.deathTime.day}` : ''}`;
    const skills = (w.skills || []).map((sk) => `${sk.skill}:${sk.level}`).join(', ');
    const wp = workplaceName(w);
    const sex = w.sex || '';
    const mood = moodMark(w.mood);
    const name = `${mood ? `${mood} ` : ''}${w.name || w.id}`;
    return `<tr data-kind="worker" data-id="${esc(w.id)}"><td>${esc(name)}</td><td>${esc(sex)}</td><td>${esc(age)}</td><td>${esc(task)}</td><td>${esc(home)}</td><td>${esc(wp)}</td><td>${esc(skills)}</td></tr>`;
  });
  el.peopleBody.innerHTML = row(rows, 7, t('web.noWorkers', 'No workers.'));
}

export function renderHouses(snapshot) {
  if (!el.housesBody) return;
  const rows = (snapshot?.houses || []).slice(0, 1200).map((h) => {
    const residents = (h.residentNames || []).join(', ') || (h.residentIDs || []).length;
    const cats = (h.catNames || []).join(', ');
    const stock = invText(h.inventory);
    const collected = prodText(h.collectedToday);
    const extra = `${t('web.today', 'Today').toLowerCase()}:${collected || '-'} ${t('web.daysOccupied', 'Days occupied').toLowerCase()}:${h.occupiedDays ?? '-'}d`;
    return `<tr data-kind="house" data-id="${esc(h.id)}"><td>${esc(h.name || h.id)}</td><td>${esc(h.level ?? '')}</td><td>${esc(residents)}</td><td>${esc(cats || '-')}</td><td>${esc(h.householdBudget ?? '')}</td><td>${esc((h.effectiveRisk ?? h.riskLevel ?? '-') + (h.riskLevel != null ? ` (${t('web.risk', 'Risk').toLowerCase()}:${h.riskLevel})` : ''))}</td><td>${esc((stock || '-') + ' | ' + extra)}</td></tr>`;
  });
  el.housesBody.innerHTML = row(rows, 7, t('web.noHouses', 'No houses.'));
}

export function renderBuildings(snapshot) {
  if (!el.buildingsBody) return;
  const buildings = (snapshot?.buildings || []).filter((b) => b.type !== 'chickenCoop' && b.type !== 'farmPlants' && b.type !== 'farmAnimals');
  const rows = buildings.slice(0, 1200).map((b) => {
    const workers = (b.assignedWorkerIDs || []).length;
    const today = prodText(b.producedToday);
    const info = invText(b.inventory) || (b.farmType ? `farm:${b.farmType}` : '-');
    return `<tr data-kind="building" data-id="${esc(b.id)}"><td>${esc(b.name || b.id)}</td><td>${esc(b.type || '')}</td><td>${esc(b.level ?? '')}</td><td>${esc(workers)}</td><td>${esc(b.status || '')}</td><td>${esc(today || '-')}</td><td>${esc(info)}</td></tr>`;
  });
  // include hotel row if present (Swift shows hotel)
  if (snapshot?.hotel) {
    rows.push(`<tr data-kind="hotel" data-id="hotel"><td>${esc(t('web.hotel', 'Hotel'))}</td><td>${esc(t('web.hotel', 'Hotel'))}</td><td>-</td><td>-</td><td>-</td><td>-</td><td>${esc(posText(snapshot.hotel))}</td></tr>`);
  }
  el.buildingsBody.innerHTML = row(rows, 7, t('web.noBuildings', 'No buildings.'));
}

export function renderFarms(snapshot) {
  if (!el.farmsBody) return;
  const farms = (snapshot?.buildings || []).filter((b) => b.type === 'farmPlants' || b.type === 'farmAnimals');
  const rows = farms.slice(0, 1200).map((b) => {
    const prod = prodText(b.producedToday);
    const stock = invText(b.inventory) || invText(b.farmStock) || '-';
    const typeLabel = b.farmType || b.type || '';
    return `<tr data-kind="building" data-id="${esc(b.id)}"><td>${esc(b.name || b.id)}</td><td>${esc(typeLabel)}</td><td>${esc(b.level ?? '')}</td><td>${esc(b.status || '')}</td><td>${esc(prod || '-')}</td><td>${esc(stock)}</td></tr>`;
  });
  el.farmsBody.innerHTML = row(rows, 6, t('web.noFarms', 'No farms.'));
  if (el.meadowsBody) {
    const mrows = (snapshot?.meadows || []).map((m) => `<tr data-kind="meadow" data-id="${esc(m.id)}"><td>${esc(m.name || m.id)}</td><td>${esc((m.horseNames||[]).length)}</td><td>${esc((m.horseNames||[]).join(', ') || '-')}</td><td>${esc(posText(m))}</td></tr>`);
    el.meadowsBody.innerHTML = row(mrows, 4, t('web.noMeadows', 'No meadows.'));
  }
}

export function renderCoops(snapshot) {
  if (!el.coopsBody) return;
  const rows = (snapshot?.coops || []).map((c) => {
    const animals = c.animals || [];
    const roosters = animals.filter((a)=>a.kind==='rooster' || a.isRooster).length;
    const hens = animals.filter((a)=>a.kind==='hen' || (!a.isRooster && !a.isChick && a.kind!=='rooster' && a.kind!=='chick')).length;
    const chicks = animals.filter((a)=>a.kind==='chick' || a.isChick).length;
    const eggs = `${t('web.eggs','Eggs')}: ${c.eggsLaidToday ?? '-'} / ${t('coop.eggs.uncollected','uncollected')}:${c.eggsUncollected ?? 0} / ${t('coop.eggs.incubating','incubating')}:${c.eggsIncubating ?? 0}`;
    const names = animals.map((a)=>a.name).filter(Boolean).join(', ');
    return `<tr data-kind="coop" data-id="${esc(c.buildingID ?? c.id)}"><td>${esc(c.name || c.buildingID || c.id)}</td><td>${esc(`${t('animal.kind.rooster','rooster')}:${roosters} ${t('animal.kind.hen','hen')}:${hens} ${t('animal.kind.chick','chick')}:${chicks}`)}<div class="subtle">${esc(names)}</div></td><td>${esc(eggs)}</td><td>${esc(c.foodStock ?? '-')}</td><td><button class="secondary small-btn" data-action="remove-coop" data-coop-id="${esc(c.buildingID ?? c.id)}">${esc(t('action.remove','Remove'))}</button></td></tr>`;
  });
  el.coopsBody.innerHTML = row(rows, 5, t('web.noCoops', 'No chicken coops.'));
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
    [t('building.type.castle','Castle'), c.name || '-'],
    [t('web.level','Level'), c.level ?? '-'],
    [t('web.queenRoom','Queen room'), c.queenRoom || '-'],
    [t('web.bridge','Bridge'), c.bridge || '-'],
    [t('castle.queen.label','Queen'), q.name || '-'],
    [t('web.mood','Mood'), moodMark ? `${moodMark} ${moodLabel}` : '-'],
    [t('web.activity','Activity'), c.queenActivityText || '-'],
    [t('web.queenFood','Queen food'), q.food ?? '-'],
    [t('web.spent','Spent'), q.moneySpentTotal ?? '-'],
    [t('web.earned','Earned'), q.moneyEarnedTotal ?? '-'],
    [t('web.spentToday','Spent today'), q.spentToday ?? '-'],
    [t('web.generalRisk','General risk'), s.generalRiskLevel ?? '-'],
    [t('settings.immigration','Immigration'), s.immigrationEnabled ? t('web.on','on') : t('web.off','off')],
    [t('settings.scavengerHunt','Scavenger hunt'), s.scavengerHuntEnabled ? t('web.on','on') : t('web.off','off')],
    [t('web.school','School'), s.school ? `${s.school.isInSession ? t('web.openYes','open:yes') : t('web.openNo','open:no')} ${t('web.pupils','pupils')}:${(s.school.pupilIDs||[]).length}` : '-'],
    [t('web.bus','Bus'), s.busService ? `${t('web.passengers','passengers')}:${(s.busService.passengerIDs||[]).length} ${t('web.waiting','waiting')}:${s.busService.waitingMinutes ?? 0}` : '-'],
    [t('web.train','Train'), s.trainStation ? `pos:${posText(s.trainStation)}` : '-'],
    [t('web.hotel','Hotel'), s.hotel ? `${t('web.guests','guests')}:${(s.hotel.remoteGuests||[]).length}` : '-']
  ];
  el.castlePanel.innerHTML = cards.map(([label,value]) => `<div class="stat"><div class="label">${esc(label)}</div><div class="value small">${esc(value)}</div></div>`).join('');
}

export function renderFair(snapshot) {
  if (!el.fairPanel) return;
  const fair = snapshot?.fair;
  if (!fair) { el.fairPanel.innerHTML = `<div class="subtle">${esc(t('web.noFairData','No fair data.'))}</div>`; return; }
  const prices = fair.souvenirPrices || {};
  const entries = Object.entries(prices);
  const priceRows = entries.map(([kind, price]) => `
    <div class="row" style="margin-top:8px;">
      <label class="subtle" style="min-width:120px;">${esc(kind)}</label>
      <input type="number" min="0" max="1000" value="${esc(price)}" data-fair-kind="${esc(kind)}" class="fair-price-input" style="width:100px;" />
      <button class="secondary small-btn" data-action="save-fair-price" data-fair-kind="${esc(kind)}">${esc(t('web.save','Save'))}</button>
    </div>`).join('');
  const defaultAttractionName = (kind) => kind === 'rollerCoaster' ? t('fair.attraction.rollerCoaster','Roller coaster') : kind === 'carousel' ? t('fair.attraction.carousel','Carousel') : kind;
  const attractionNames = fair.attractionNames || {};
  const attractionRows = ['rollerCoaster', 'carousel'].map((kind) => {
    const name = attractionNames[kind] || defaultAttractionName(kind);
    return `
      <div class="row" style="margin-top:8px;">
        <label class="subtle" style="min-width:120px;">${esc(defaultAttractionName(kind))}</label>
        <input type="text" maxlength="40" value="${esc(name)}" data-fair-attraction="${esc(kind)}" class="fair-attraction-input" style="width:min(260px,100%);" />
        <button class="secondary small-btn" data-action="save-fair-attraction" data-fair-attraction="${esc(kind)}">${esc(t('web.save','Save'))}</button>
      </div>`;
  }).join('');
  el.fairPanel.innerHTML = `
    <div class="overview-grid">
      <div class="stat"><div class="label">${esc(t('web.open','Open'))}</div><div class="value small">${esc(fair.isOpen ? t('web.yes','yes') : t('web.no','no'))}</div></div>
      <div class="stat"><div class="label">${esc(t('web.fair','Fair'))}</div><div class="value small">${esc(fair.isFairWeek ? t('web.yes','yes') : t('web.no','no'))}</div></div>
      <div class="stat"><div class="label">${esc(t('web.budget','Budget'))}</div><div class="value small">${esc(fair.wallet ?? '-')}</div></div>
    </div>
    <h3 style="margin-top:12px;">${esc(t('web.attractions','Attractions'))}</h3>
    ${attractionRows}
    <h3 style="margin-top:12px;">${esc(t('web.souvenirPrices','Souvenir prices'))}</h3>
    ${priceRows || `<div class="subtle">${esc(t('web.noPrices','No prices.'))}</div>`}
  `;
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
