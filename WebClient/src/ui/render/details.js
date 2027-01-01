import { el } from '../dom.js';
import { buildingStatusName, buildingTypeName, esc, farmTypeKeys, farmTypeName, posText, resourceAmountsText, resourceKeys, skillName, t } from '../format.js';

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

const NA = () => t('detail.value.unavailable');
const GATHERABLE_RESOURCE = { tree: 'wood', iron: 'iron', stone: 'stone', plant: 'food', wildAnimal: 'food' };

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

export function renderDetails(snapshot, selection) {
  const box = el.details;
  if (!box) return;
  if (!snapshot || !selection) {
    box.innerHTML = `<div class="subtle">${esc(t(snapshot ? 'web.detail.empty' : 'web.game.none'))}</div>`;
    return;
  }
  const s = snapshot;
  const { kind, id } = selection;

  if (kind === 'worker') {
    const w = (s.workers || []).find((x) => String(x.id) === String(id));
    if (!w) return void (box.innerHTML = missing());
    const skills = (w.skills || []).filter((sk) => sk.level > 0).map((sk) => `${skillName(sk.skill)} ${sk.level}`).join(', ');
    const moodMark = w.mood === 'happy' ? '🙂' : w.mood === 'angry' ? '☹️' : w.mood === 'neutral' ? '😐' : '';
    const kindLabel = t(w.kind === 'child' ? 'person.kind.child' : 'person.kind.adult');
    box.innerHTML = `
      ${head(editableName('worker', w.id, w.name || String(w.id)), `${moodMark ? `${moodMark} ${t(`ui.mood.${w.mood}`)} · ` : ''}${kindLabel}${w.isDead ? ` · ${t('resident.death.label')}` : ''}`)}
      <div class="overview-grid">
        ${kv(t('resident.card.activity'), w.activityText || NA())}
        ${kv(t('resident.home.label'), w.homeName || NA())}
        ${kv(t('resident.card.age'), w.highestSkillLevel ?? NA())}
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
    const isFarm = b.type === 'farmPlants' || b.type === 'farmAnimals';
    const farmSelect = isFarm ? `
      <div class="row" style="margin-top:10px;">
        <label class="subtle" for="detail-farm-type">${esc(t('farm.type.fieldLabel'))}</label>
        <select id="detail-farm-type" data-action="farm-type" data-id="${esc(b.id)}" data-testid="farm-type">
          ${b.farmType == null || !Object.hasOwn(farmTypeKeys, b.farmType) ? `<option value="" selected>${esc(farmTypeName(b.farmType))}</option>` : ''}
          ${Object.entries(farmTypeKeys).map(([type, key]) => `<option value="${type}" ${b.farmType === type ? 'selected' : ''}>${esc(t(key))}</option>`).join('')}
        </select>
      </div>` : '';
    box.innerHTML = `
      ${head(editableName('building', b.id, b.name || buildingTypeName(b.type)), buildingTypeName(b.type))}
      <div class="overview-grid">
        ${kv(t('workplace.card.level'), b.level ?? NA())}
        ${kv(t('building.detail.status'), buildingStatusName(b.status))}
        ${kv(t('nav.workers'), (b.assignedWorkerIDs || []).length)}
        ${isFarm ? kv(t('farm.type.fieldLabel'), farmTypeName(b.farmType)) : ''}
        ${kv(t('workplace.output.today'), resourceAmountsText(b.producedToday) || NA())}
        ${kv(t('house.card.stock'), resourceAmountsText(b.inventory) || NA())}
        ${kv(t('web.field.position'), posText(b))}
      </div>
      ${farmSelect}
      ${appearanceBlock('building', b)}`;
    return;
  }

  if (kind === 'house') {
    const h = (s.houses || []).find((x) => String(x.id) === String(id));
    if (!h) return void (box.innerHTML = missing());
    const houseCats = (s.animals || []).filter((a) => a.kind === 'cat' && String(a.homeID) === String(h.id));
    const catRows = houseCats.map((c) => `
      <div class="row" style="margin-top:6px;">
        <span class="editable-name" tabindex="0" role="button" data-rename="cat" data-id="${esc(c.id)}" data-testid="cat-rename">${esc(c.name || c.id)}</span>
        <button class="close-circle" data-action="remove-cat" data-cat-id="${esc(c.id)}" data-cat-name="${esc(c.name || '')}" aria-label="${esc(t('action.remove'))}">✕</button>
      </div>`).join('');
    box.innerHTML = `
      ${head(editableName('house', h.id, h.name || String(h.id)), buildingTypeName('house'))}
      <div class="overview-grid">
        ${kv(t('house.card.level'), h.level ?? NA())}
        ${kv(t('house.card.residents'), list(h.residentNames, NA()))}
        ${kv(t('house.card.budget'), h.householdBudget ?? NA())}
        ${kv(t('house.tax.perDay'), h.taxPerDay ?? NA())}
        ${kv(t('house.card.stock'), resourceAmountsText(h.inventory) || NA())}
        ${kv(t('web.field.position'), posText(h))}
      </div>
      ${riskControl(h)}
      ${appearanceBlock('house', h)}
      <div style="margin-top:10px;">
        <div class="subtle"><strong>${esc(t('house.card.cats'))}</strong></div>
        ${catRows || `<div class="subtle">${esc(NA())}</div>`}
        <div class="row" style="margin-top:8px;"><button class="secondary" data-action="add-cat" data-house-id="${esc(h.id)}" data-testid="house-add-cat">${esc(t('action.addCat'))}</button></div>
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
    const coopID = c.buildingID ?? c.id;
    const animals = c.animals || [];
    const rows = animals.map((a) => {
      const k = a.kind === 'rooster' || a.isRooster ? 'rooster' : a.kind === 'chick' || a.isChick ? 'chick' : 'hen';
      return `<div class="row" style="margin-top:6px;">
        <span class="editable-name" tabindex="0" role="button" data-rename="coop-animal" data-coop-id="${esc(coopID)}" data-id="${esc(a.id)}" data-testid="coop-animal-rename">${esc(a.name || a.id)}</span>
        <span class="subtle">${esc(t(`coop.list.${k}`))}</span>
        <button class="close-circle" data-action="remove-coop-animal" data-coop-id="${esc(coopID)}" data-animal-id="${esc(a.id)}" data-animal-name="${esc(a.name || '')}" aria-label="${esc(t('action.remove'))}">✕</button>
      </div>`;
    }).join('');
    box.innerHTML = `${head(`<h3>${esc(c.name || buildingTypeName('chickenCoop'))}</h3>`, t('building.type.coop'))}
      <div class="overview-grid">${kv(t('coop.animals.title'), animals.length)}${kv(t('coop.eggs.laidToday'), c.eggsLaidToday ?? 0)}${kv(t('coop.eggs.uncollected'), c.eggsUncollected ?? 0)}${kv(t('coop.eggs.incubating'), c.eggsIncubating ?? 0)}${kv(t('resource.food'), c.foodStock ?? NA())}</div>
      <div style="margin-top:10px;"><div class="subtle"><strong>${esc(t('coop.animals.title'))}</strong></div>${rows || `<div class="subtle">${esc(t('coop.animals.empty'))}</div>`}
        <div class="row" style="margin-top:10px;">
          <button class="secondary small-btn" data-action="add-coop-hen" data-coop-id="${esc(coopID)}" data-testid="coop-add-hen">${esc(t('action.addHen'))}</button>
          <button class="secondary small-btn" data-action="add-coop-rooster" data-coop-id="${esc(coopID)}" data-testid="coop-add-rooster">${esc(t('action.addRooster'))}</button>
          <button class="danger small-btn" data-action="remove-coop" data-coop-id="${esc(coopID)}" data-testid="coop-delete">${esc(t('action.removeCoop'))}</button>
        </div>
      </div>`;
    return;
  }

  box.innerHTML = missing();
}
