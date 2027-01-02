import { el } from '../dom.js';
import { buildingDuration, coopCard, durationText, houseDuration, productionText } from './cards.js';
import { activityName, buildingStatusName, buildingTypeName, esc, farmTypeKeys, farmTypeName, fmtDecimal, fmtPercent, posText, resourceAmountsText, resourceKeys, skillName, t } from '../format.js';

function kv(label, value) {
  return `<div class="stat"><div class="label">${esc(label)}</div><div class="value small">${esc(value ?? '-')}</div></div>`;
}
function list(items, empty = '-') {
  if (!items || !items.length) return empty;
  return items.join(', ');
}

function hexColor(value, fallback = '#999999') {
  return typeof value === 'string' && /^#[0-9a-fA-F]{6}$/.test(value) ? value : fallback;
}
function layoutOptions(kind, type) {
  if (kind === 'castle') return [['0','building.layout.standard'],['1','layout.castle.gateFlags'],['2','layout.castle.sideTower'],['3','layout.castle.roofTower'],['4','layout.castle.cornerTowers'],['5','castle.layout.balcony']];
  if (type === 'farmPlants') return [['0','building.layout.standard'],['1','layout.crops.grainSilo'],['2','layout.crops.windmill'],['3','farm.layout.haystack'],['4','layout.crops.farmyard'],['5','layout.crops.harvestBarn']];
  if (type === 'farmAnimals') return [['0','building.layout.standard'],['1','layout.animals.feedSilo'],['2','layout.animals.feedMill'],['3','farm.layout.haystack'],['4','layout.animals.yard'],['5','layout.animals.barn']];
  if (type === 'market') return [['0','building.layout.standard'],['1','layout.market.staggered'],['2','layout.market.crosswise'],['3','layout.market.corner'],['4','layout.market.square'],['5','layout.market.triangle']];
  return [['0','building.layout.standard'],['1','layout.generic.entrance'],['2','layout.generic.annex'],['3','layout.generic.raised'],['4','layout.generic.extension'],['5','layout.generic.gallery']];
}
function skinOptions() {
  return [['0','building.layout.standard'],['1','skin.house.timbered'],['2','skin.house.stoneCottage'],['3','skin.house.woodland'],['4','skin.house.flowers'],['5','skin.house.manor']];
}
function optionHtml(values, selected) {
  return values.map(([v,k]) => `<option value="${v}" ${String(selected)===String(v)?'selected':''}>${esc(t(k))}</option>`).join('');
}
function appearanceBlock(kind, entity) {
  const a = entity?.appearance;
  if (!a) return '';
  const wall = hexColor(a.wallColorHex, '#c9a27a');
  const roof = a.roofColorHex == null ? null : hexColor(a.roofColorHex, '#8b3a2f');
  const layout = a.layoutIndex ?? 0;
  const skin = a.houseSkinIndex ?? a.layoutIndex ?? 0;
  const type = entity?.type || '';
  const showSkin = kind === 'house';
  const showRoof = roof != null;
  return `
      <div style="margin-top:10px;">
        <div class="subtle"><strong>${esc(t('web.field.appearance'))}</strong></div>
        <div class="row" style="margin-top:6px; align-items:end;">
          <label class="subtle">${esc(t('building.appearance.wall'))}<br><input id="appearance-wall" data-testid="building-wall-color" type="color" value="${esc(wall)}"></label>
          ${showRoof ? `<label class="subtle">${esc(t('building.appearance.roof'))}<br><input id="appearance-roof" data-testid="building-roof-color" type="color" value="${esc(roof)}"></label>` : ''}
          <label class="subtle">${esc(t('building.layout.label'))}<br><select id="appearance-layout" data-testid="building-layout">${optionHtml(layoutOptions(kind, type), layout)}</select></label>
          ${showSkin ? `<label class="subtle">${esc(t('house.style.label'))}<br><select id="appearance-skin" data-testid="building-style">${optionHtml(skinOptions(), skin)}</select></label>` : ''}
          <button class="secondary" data-action="apply-appearance">${esc(t('web.action.save'))}</button>
        </div>
      </div>`;
}

function hasPendingAppearance(box, snapshot, selection) {
  const wall = box.querySelector('#appearance-wall');
  if (!wall) return false;
  const entity = selection.kind === 'castle' ? snapshot.castle :
    selection.kind === 'house' ? (snapshot.houses || []).find((h) => String(h.id) === String(selection.id)) :
    (snapshot.buildings || []).find((b) => String(b.id) === String(selection.id));
  const appearance = entity?.appearance;
  if (!appearance) return false;
  const controls = [
    [wall, hexColor(appearance.wallColorHex, '#c9a27a')],
    [box.querySelector('#appearance-roof'), hexColor(appearance.roofColorHex, '#8b3a2f')],
    [box.querySelector('#appearance-layout'), String(appearance.layoutIndex ?? 0)],
    [box.querySelector('#appearance-skin'), String(appearance.houseSkinIndex ?? appearance.layoutIndex ?? 0)],
  ];
  return controls.some(([control, value]) => control && control.value.toLowerCase() !== value.toLowerCase());
}

const NA = () => t('detail.value.unavailable');
const GATHERABLE_RESOURCE = { tree: 'wood', iron: 'iron', stone: 'stone', plant: 'food', wildAnimal: 'food' };
const yesNo = (value) => value == null ? NA() : t(value ? 'answer.yes' : 'answer.no');

function farmStock(building) {
  if (building.farmStock == null) return NA();
  const contents = (building.farmFoodInventory?.amounts || [])
    .filter((item) => item.quantity > 0)
    .map((item) => `${t(`food.kind.${item.kind}`)} ${item.quantity}`);
  const total = `${building.farmStock} ${t('resource.food')}`;
  return contents.length ? `${contents.join(' · ')} — ${total}` : total;
}

function names(ids, snapshot) {
  if (!Array.isArray(ids)) return NA();
  return ids.map((id) => (snapshot.workers || []).find((w) => String(w.id) === String(id))?.name ?? `#${id}`).join(', ') || NA();
}

function editableName(kind, id, name, extra = '') {
  return `<h3><span class="editable-name" tabindex="0" role="button" title="${esc(t('action.rename'))}" data-rename="${kind}" data-id="${esc(id)}"${extra}>${esc(name)}</span></h3>`;
}
function head(titleHtml, subtitle) {
  return `<div class="detail-head">${titleHtml}<span class="subtle">${esc(subtitle || '')}</span></div>`;
}
function focusButton(kind, id) {
  return `<button class="secondary" data-action="open-entity" data-kind="${kind}" data-id="${esc(id)}" data-testid="map-focus-entity">${esc(t('web.action.focus'))}</button>`;
}
function missing() {
  return `<div class="subtle">${esc(NA())}</div>`;
}
function riskControl(h) {
  const level = Number(h.riskLevel) || 0;
  return `<div class="stack-tight" style="margin-top:10px;">
      <label class="subtle" for="detail-house-risk">${esc(t('house.card.riskSetting'))}: ${level}</label>
      <input id="detail-house-risk" type="range" class="wide-slider" min="0" max="6" step="1" value="${level}" data-action="house-risk" data-house-id="${esc(h.id)}" data-testid="house-risk">
    </div>`;
}

function workerRows(ids, snapshot) {
  return ids.map((id) => {
    const worker = (snapshot.workers || []).find((w) => String(w.id) === String(id));
    if (!worker) return `<div class="subtle">#${esc(id)} · ${esc(NA())}</div>`;
    const disabled = worker.isDead || (worker.position == null && worker.insideBuildingID == null);
    const location = worker.position ? posText(worker) :
      snapshot.houses?.find((h) => String(h.id) === String(worker.insideBuildingID))?.name ??
      snapshot.buildings?.find((b) => String(b.id) === String(worker.insideBuildingID))?.name ??
      (worker.insideBuildingID != null && String(snapshot.castle?.id) === String(worker.insideBuildingID) ? snapshot.castle.name : NA());
    return `<div class="row"><button class="secondary" data-action="open-entity" data-kind="worker" data-id="${esc(id)}" ${disabled ? 'disabled' : ''}>${esc(worker.name)}</button>
      <span>${esc(activityName(worker.activity))}</span><span class="subtle">${esc(location)}</span></div>`;
  }).join('');
}

function marketStalls(market, snapshot) {
  if (!market) return '';
  const rows = (market.stalls || []).map((stall) => {
    const seller = stall.sellerID == null ? null : (snapshot.workers || []).find((worker) => String(worker.id) === String(stall.sellerID));
    const label = seller?.name ?? (stall.sellerID == null ? '—' : `#${stall.sellerID}`);
    const canFollow = seller && !seller.isDead && (seller.position != null || seller.insideBuildingID != null);
    const sellerCell = canFollow
      ? `<button class="secondary" data-action="open-entity" data-kind="worker" data-id="${esc(seller.id)}">${esc(label)}</button>`
      : esc(label);
    const item = stall.item == null ? '—' : t(resourceKeys[stall.item] || stall.item);
    return `<tr><td>${esc(stall.index + 1)}</td><td>${sellerCell}</td><td>${esc(item)}</td><td>${esc(stall.price ?? '—')}</td></tr>`;
  }).join('');
  return `<div style="margin-top:10px;"><strong>${esc(t('market.stalls.title'))}</strong>
    <table><thead><tr><th>#</th><th>${esc(t('market.table.seller'))}</th><th>${esc(t('market.table.item'))}</th><th>${esc(t('market.table.price'))}</th></tr></thead><tbody>${rows}</tbody></table></div>`;
}

export function renderDetails(snapshot, selection) {
  const box = el.details;
  if (!box) return;
  if (el.detailPanel) el.detailPanel.hidden = !snapshot || !selection;
  if (!snapshot || !selection) {
    delete box.dataset.selection;
    box.innerHTML = `<div class="subtle">${esc(t(snapshot ? 'web.detail.empty' : 'web.game.none'))}</div>`;
    return;
  }
  const s = snapshot;
  const { kind, id } = selection;
  const selectionKey = `${kind}:${id}`;
  if (box.dataset.selection === selectionKey &&
      ((box.contains(document.activeElement) && document.activeElement.matches('input, select, textarea')) ||
       hasPendingAppearance(box, s, selection))) return;
  box.dataset.selection = selectionKey;

  if (kind === 'worker') {
    const w = (s.workers || []).find((x) => String(x.id) === String(id));
    if (!w) return void (box.innerHTML = missing());
    const skills = (w.skills || []).filter((sk) => sk.level > 0).map((sk) => `${skillName(sk.skill)} ${sk.level}`).join(', ');
    const moodMark = w.mood === 'happy' ? '🙂' : w.mood === 'angry' ? '☹️' : w.mood === 'neutral' ? '😐' : '';
    const kindLabel = t(w.kind === 'child' ? 'person.kind.child' : 'person.kind.adult');
    box.innerHTML = `
      ${head(editableName('worker', w.id, w.name || String(w.id)), `${moodMark ? `${moodMark} ${t(`ui.mood.${w.mood}`)} · ` : ''}${kindLabel}${w.isDead ? ` · ${t('resident.death.label')}` : ''}`)}
      <div class="overview-grid">
        ${kv(t('resident.card.activity'), activityName(w.activity))}
        ${kv(t('resident.home.label'), w.homeName || NA())}
        ${kv(t('resident.card.age'), kindLabel)}
        ${kv(t('resident.age.skillLevel'), w.kind === 'child' ? w.age ?? NA() : NA())}
        ${w.isPregnant ? kv(t('resident.pregnancy.status'), t('answer.yes')) : ''}
        ${w.studyingSkill ? kv(t('resident.study.target'), skillName(w.studyingSkill)) : ''}
        ${kv(t('web.field.position'), posText(w))}
      </div>
      <div class="subtle" style="margin-top:8px;">${esc(t('resident.card.skills'))}: ${esc(skills || NA())}</div>
      <div class="row" style="margin-top:10px;">${focusButton('worker', w.id)}</div>`;
    return;
  }

  if (kind === 'building') {
    const b = (s.buildings || []).find((x) => String(x.id) === String(id));
    if (!b) return void (box.innerHTML = missing());
    if (b.type === 'chickenCoop') return renderDetails(snapshot, { kind: 'coop', id });
    const isFarm = b.type === 'farmPlants' || b.type === 'farmAnimals';
    const market = (s.markets || []).find((m) => String(m.buildingID) === String(b.id));
    const school = String(s.school?.buildingID) === String(b.id) ? s.school : null;
    const farmSelect = isFarm ? `
      <div class="row" style="margin-top:10px;">
        <label class="subtle" for="detail-farm-type">${esc(t('farm.type.fieldLabel'))}</label>
        <select id="detail-farm-type" data-action="farm-type" data-id="${esc(b.id)}" data-testid="farm-type" ${b.farmType == null ? 'disabled' : ''}>
          ${b.farmType == null || !Object.hasOwn(farmTypeKeys, b.farmType) ? `<option value="" selected>${esc(farmTypeName(b.farmType))}</option>` : ''}
          ${Object.entries(farmTypeKeys).map(([type, key]) => `<option value="${type}" ${b.farmType === type ? 'selected' : ''}>${esc(t(key))}</option>`).join('')}
        </select>
      </div>` : '';
    box.innerHTML = `
      ${head(editableName('building', b.id, b.name || buildingTypeName(b.type)), buildingTypeName(b.type))}
      <div class="overview-grid">
        ${kv(t('workplace.card.level'), b.level ?? NA())}
        ${isFarm ? '' : kv(t('workplace.detail.duration'), durationText(buildingDuration(b, s)))}
        ${kv(t('building.detail.status'), buildingStatusName(b.status))}
        ${kv(t('nav.workers'), `${(b.assignedWorkerIDs || []).length} / ${b.workerCapacity ?? NA()}`)}
        ${isFarm ? kv(t('farm.type.fieldLabel'), farmTypeName(b.farmType)) : ''}
        ${kv(t('workplace.output.today'), productionText(b.producedToday))}
        ${isFarm ? kv(t('farm.detail.stock'), farmStock(b)) : ''}
        ${isFarm ? kv(t('farm.card.idleDays'), b.consecutiveIdleDays ?? NA()) : ''}
        ${isFarm ? kv(t('farm.work.today'), b.hasWorkedToday == null ? NA() : t(b.hasWorkedToday ? 'farm.care.doneToday' : 'farm.care.pendingToday')) : ''}
        ${b.upgradeProgress == null ? '' : kv(t('building.upgrade.progress'), fmtPercent(b.upgradeProgress, 0))}
        ${b.upgradeTargetLevel == null ? '' : kv(t('building.upgrade.target'), b.upgradeTargetLevel)}
        ${market ? kv(t('market.status.open'), yesNo(market.isOpen)) : ''}
        ${market ? kv(t('market.prices.title'), Array.isArray(market.prices) ? market.prices.map((p) => `${t(resourceKeys[p.item] || p.item)}: ${p.price}`).join(', ') || t('market.prices.empty') : NA()) : ''}
        ${kv(t('web.field.position'), posText(b))}
      </div>
      ${farmSelect}
      <div style="margin-top:10px;"><strong>${esc(t('building.workers.assigned'))}</strong>
        ${workerRows(b.assignedWorkerIDs || [], s) || `<div class="subtle">${esc(t('workplace.card.noWorkers'))}</div>`}</div>
      ${school ? `<div style="margin-top:10px;">${kv(t('school.session.status'), yesNo(school.isInSession))}
        ${kv(t('school.staff.teachers'), names(school.teacherIDs, s))}
        ${kv(t('school.students'), names(school.pupilIDs, s))}
        ${kv(t('school.playground.people'), names(school.playgroundIDs, s))}</div>` : ''}
      ${marketStalls(market, s)}
      ${appearanceBlock('building', b)}`;
    return;
  }

  if (kind === 'house') {
    const h = (s.houses || []).find((x) => String(x.id) === String(id));
    if (!h) return void (box.innerHTML = missing());
    const houseCats = (s.animals || []).filter((a) => a.kind === 'cat' && String(a.homeID) === String(h.id));
    const catCount = h.catCount ?? houseCats.length;
    const catRows = houseCats.map((c) => `
      <div class="row" style="margin-top:6px;">
        <span class="editable-name" tabindex="0" role="button" data-rename="cat" data-id="${esc(c.id)}" data-testid="cat-rename">${esc(c.name || c.id)}</span>
        <button class="close-circle" data-action="remove-cat" data-cat-id="${esc(c.id)}" data-cat-name="${esc(c.name || '')}" aria-label="${esc(t('action.remove'))}">✕</button>
      </div>`).join('');
    box.innerHTML = `
      ${head(editableName('house', h.id, h.name || String(h.id)), buildingTypeName('house'))}
      <div class="overview-grid">
        ${kv(t('house.card.level'), h.level ?? NA())}
        ${kv(t('house.detail.duration'), durationText(houseDuration(h)))}
        ${kv(t('house.card.residents'), list(h.residentNames, NA()))}
        ${kv(t('house.detail.capacity'), h.capacity == null ? NA() : `${(h.residentIDs || []).length} / ${h.capacity}`)}
        ${kv(t('house.card.budget'), h.householdBudget ?? NA())}
        ${kv(t('house.tax.perDay'), h.taxPerDay ?? NA())}
        ${kv(t('house.card.stock'), Array.isArray(h.inventory) ? resourceAmountsText(h.inventory) || t('inventory.empty') : NA())}
        ${kv(t('house.hunger.warning'), yesNo(h.isStarving))}
        ${kv(t('house.output.today'), productionText(h.collectedToday))}
        ${kv(t('house.detail.risk'), h.effectiveRisk == null ? NA() : fmtDecimal(h.effectiveRisk))}
        ${kv(t('web.field.position'), posText(h))}
      </div>
      <div style="margin-top:10px;"><strong>${esc(t('house.detail.residents'))}</strong>
        ${workerRows(h.residentIDs || [], s) || `<div class="subtle">${esc(t('house.detail.noResidents'))}</div>`}</div>
      ${riskControl(h)}
      ${appearanceBlock('house', h)}
      <div class="row" style="margin-top:10px;">
        <button class="secondary" data-action="house-storage" data-house-id="${esc(h.id)}" data-storage="chest" ${h.visitorHouseStock ? '' : 'disabled'}>${esc(t('walk.storage.chest'))}</button>
        <button class="secondary" data-action="house-storage" data-house-id="${esc(h.id)}" data-storage="fridge" ${h.visitorHouseStock ? '' : 'disabled'}>${esc(t('walk.storage.fridge'))}</button>
      </div>
      <div style="margin-top:10px;">
        <div class="subtle"><strong>${esc(t('house.card.cats'))}</strong></div>
        ${catRows || `<div class="subtle">${esc(NA())}</div>`}
        <div class="row" style="margin-top:8px;"><button class="secondary" data-action="add-cat" data-house-id="${esc(h.id)}" data-testid="house-add-cat" ${catCount >= 5 ? 'disabled' : ''}>${esc(t('action.addCat'))}</button></div>
      </div>`;
    return;
  }

  if (kind === 'animal') {
    const a = (s.animals || []).find((x) => String(x.id) === String(id));
    if (!a) return void (box.innerHTML = missing());
    const home = (s.houses || []).find((h) => String(h.id) === String(a.homeID));
    const title = a.kind === 'cat' ? editableName('cat', a.id, a.name || String(a.id)) : `<h3>${esc(a.name || a.id)}</h3>`;
    box.innerHTML = `${head(title, a.kind === 'cat' ? t('house.card.cats') : '')}
      <div class="overview-grid">${kv(t('resident.home.label'), home?.name ?? NA())}${kv(t('web.field.position'), posText(a))}</div>`;
    return;
  }

  if (kind === 'gatherable') {
    const g = (s.gatherables || []).find((x) => String(x.id) === String(id));
    if (!g) return void (box.innerHTML = missing());
    const resource = GATHERABLE_RESOURCE[g.kind];
    const name = resource ? t(resourceKeys[resource]) : (g.kind || NA());
    box.innerHTML = `${head(`<h3>${esc(name)}</h3>`, '')}
      <div class="overview-grid">${kv(t('web.field.position'), posText(g))}</div>`;
    return;
  }

  if (kind === 'castle') {
    const c = s.castle || {};
    box.innerHTML = `${head(editableName('building', c.id, c.name || buildingTypeName('castle')), buildingTypeName('castle'))}
      <div class="overview-grid">${kv(t('castle.card.level'), c.level ?? NA())}${kv(t('web.field.position'), posText(c))}</div>
      ${appearanceBlock('castle', c)}
      <div class="row" style="margin-top:10px;">
        <button class="secondary" data-action="find-queen" data-testid="castle-go-queen">${esc(t('action.findQueen'))}</button>
        <button class="secondary" data-action="find-jester" data-testid="castle-go-jester">${esc(t('action.findJester'))}</button>
      </div>`;
    return;
  }
  if (kind === 'station') {
    box.innerHTML = `${head(`<h3>${esc(t('station.train.name'))}</h3>`, '')}
      <div class="overview-grid">${kv(t('web.field.position'), posText(s.trainStation || {}))}</div>`;
    return;
  }
  if (kind === 'bus') {
    const b = s.busService || {};
    box.innerHTML = `${head(`<h3>${esc(t('bus.route.station'))}</h3>`, '')}
      <div class="overview-grid">${kv(t('bus.resident.aboard'), (b.passengerIDs || []).length)}${kv(t('web.field.position'), posText(b))}</div>`;
    return;
  }
  if (kind === 'meadow') {
    const m = (s.meadows || []).find((x) => String(x.id) === String(id));
    if (!m) return void (box.innerHTML = `<div class="subtle">${esc(t('meadow.detail.missing'))}</div>`);
    const ids = m.horseIDs || [];
    const horses = (m.horseNames || []).map((name, i) => (ids[i] == null ? '' :
      `<div style="margin-top:4px;">🐴 <span class="editable-name" tabindex="0" role="button" data-rename="horse" data-id="${esc(ids[i])}">${esc(name || ids[i])}</span></div>`)).join('');
    box.innerHTML = `${head(`<h3>${esc(m.name || t('meadow.detail.title'))}</h3>`, t('meadow.detail.title'))}
      <div class="overview-grid">${kv(t('meadow.list.horses'), ids.length)}${kv(t('web.field.position'), posText(m))}</div>
      <div style="margin-top:10px;"><div class="subtle"><strong>${esc(t('meadow.list.horses'))}</strong></div>${horses || `<div class="subtle">${esc(NA())}</div>`}</div>`;
    return;
  }
  if (kind === 'hotel') {
    const h = s.hotel || {};
    box.innerHTML = `${head(`<h3>${esc(t('hotel.name'))}</h3>`, '')}
      <div class="overview-grid">${kv(t('hotel.remote.guests'), (h.remoteGuests || []).length)}${kv(t('web.field.position'), posText(h))}</div>`;
    return;
  }
  if (kind === 'coop') {
    const c = (s.coops || []).find((x) => String(x.id) === String(id) || String(x.buildingID) === String(id));
    if (!c) return void (box.innerHTML = `<div class="subtle">${esc(t('coop.error.missing'))}</div>`);
    const b = (s.buildings || []).find((x) => String(x.id) === String(c.buildingID ?? c.id));
    box.innerHTML = `${b ? `<div class="overview-grid">
        ${kv(t('coop.detail.level'), b.level ?? NA())}
        ${b.status === 'upgrading' || b.status === 'underConstruction' ? kv(t('coop.detail.status'), buildingStatusName(b.status)) : ''}
        ${b.upgradeProgress == null ? '' : kv(t('building.upgrade.progress'), fmtPercent(b.upgradeProgress, 0))}
        ${b.upgradeTargetLevel == null ? '' : kv(t('building.upgrade.target'), b.upgradeTargetLevel)}
      </div>` : ''}
      ${coopCard(c, s, c === s.coops[0], true)}`;
    return;
  }

  box.innerHTML = missing();
}
