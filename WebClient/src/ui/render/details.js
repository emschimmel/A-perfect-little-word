import { el } from '../dom.js';
import { buildingStatusName, esc, farmTypeKeys, farmTypeName, posText, resourceAmountsText, t } from '../format.js';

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
  return values.map(([v,k]) => `<option value="${v}" ${String(selected)===String(v)?'selected':''}>${esc(t(k,k))}</option>`).join('');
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
          ${showSkin ? `<label class="subtle">${esc(t('web.houseStyle'))}<br><select id="appearance-skin" data-testid="building-style">${optionHtml(skinOptions(), skin)}</select></label>` : ''}
          <button id="apply-appearance-btn" class="secondary">${esc(t('web.action.save'))}</button>
        </div>
      </div>`;
}

export function renderDetails(snapshot, selection) {
  const box = el.details;
  if (!box) return;
  if (!selection) {
    box.innerHTML = `<div class="subtle">${esc(t('web.noDetails'))}</div>`;
    return;
  }
  const s = snapshot || {};
  const { kind, id } = selection;

  if (kind === 'worker') {
    const w = (s.workers || []).find((x) => String(x.id) === String(id));
    if (!w) return void (box.innerHTML = `<div class="subtle">${esc(t('web.unknown'))}</div>`);
    const skills = (w.skills || []).map((sk) => `${sk.skill}:${sk.level}`).join(', ');
    const moodLabel = w.mood ? t(`ui.mood.${w.mood}`, w.mood) : '-';
    const moodMark = w.mood === 'happy' ? '🙂' : w.mood === 'angry' ? '☹️' : w.mood === 'neutral' ? '😐' : '';
    box.innerHTML = `
      <div class="detail-head"><h3>${esc((moodMark ? moodMark + ' ' : '') + (w.name || w.id))}</h3><span class="subtle">${esc(w.kind || '')}${w.isDead ? ` · ${t('web.deceased').toLowerCase()}` : ''}</span></div>
      <div class="overview-grid">
        ${kv(t('web.id'), w.id)}${kv(t('web.activity'), w.activityText || w.activity || '-')}
        ${kv(t('web.home'), w.homeName || '-')}${kv(t('web.position'), posText(w))}
        ${kv(t('web.age'), w.highestSkillLevel ?? '-')}
        ${kv(t('web.mood'), moodMark ? `${moodMark} ${moodLabel}` : '-')}
        ${kv(t('web.pregnant'), w.isPregnant ? t('web.yes') : t('web.no'))}
        ${kv(t('web.studying'), w.studyingSkill || '-')}
      </div>
      <div class="subtle" style="margin-top:8px;">${esc(t('web.skills'))}: ${esc(skills || '-')}</div>
      <div class="row" style="margin-top:10px;">
        <input id="rename-worker-name" type="text" data-testid="workers-rename" placeholder="${esc(t('label.name'))}" maxlength="40" value="${esc(w.name || '')}" />
        <button id="rename-worker-btn">${esc(t('web.rename'))}</button>
        <button id="focus-selection-btn" class="secondary" data-testid="worker-follow">${esc(t('web.focus'))}</button>
      </div>`;
    return;
  }

  if (kind === 'building') {
    const b = (s.buildings || []).find((x) => String(x.id) === String(id));
    if (!b) return void (box.innerHTML = `<div class="subtle">${esc(t('web.unknown'))}</div>`);
    const isFarm = b.type === 'farmPlants' || b.type === 'farmAnimals';
    const inv = (b.inventory || []).map((i) => `${i.resource}:${i.amount}`).join(', ');
    const produced = (b.producedToday || []).map((i) => `${i.resource}:${i.amount}`).join(', ');
    const farmControls = isFarm ? `
      <div class="row" style="margin-top:10px;">
        <label class="subtle" for="farm-type-select">${esc(t('farm.type.fieldLabel'))}</label>
        <select id="farm-type-select" data-testid="farm-type">
          ${b.farmType == null || !Object.hasOwn(farmTypeKeys, b.farmType) ? `<option value="" selected>${esc(farmTypeName(b.farmType))}</option>` : ''}
          ${Object.entries(farmTypeKeys).map(([type, key]) => `<option value="${type}" ${b.farmType === type ? 'selected' : ''}>${esc(t(key))}</option>`).join('')}
        </select>
        <button id="set-farm-type-btn">${esc(t('web.farm.apply'))}</button>
      </div>` : '';
    if (isFarm) {
      const stock = resourceAmountsText(b.inventory) || (b.farmStock != null ? String(b.farmStock) : '-');
      box.innerHTML = `
        <div class="detail-head"><h3>${esc(b.name || b.id)}</h3><span class="subtle">${esc(t(b.type === 'farmPlants' ? 'building.type.plantFarm' : 'building.type.animalFarm'))}</span></div>
        <div class="overview-grid">
          ${kv(t('web.field.id'), b.id)}${kv(t('farm.detail.level'), b.level ?? '-')}
          ${kv(t('farm.detail.status'), buildingStatusName(b.status))}
          ${kv(t('web.field.position'), posText(b))}${kv(t('nav.workers'), (b.assignedWorkerIDs || []).length)}
          ${kv(t('farm.type.fieldLabel'), farmTypeName(b.farmType))}
          ${kv(t('farm.detail.output'), resourceAmountsText(b.producedToday) || '-')}
          ${kv(t('farm.detail.stock'), stock)}
        </div>
        <div class="row" style="margin-top:10px;">
          <input id="rename-building-name" type="text" data-testid="building-rename" placeholder="${esc(t('rename.input.name'))}" maxlength="40" value="${esc(b.name || '')}" />
          <button id="rename-building-btn">${esc(t('action.rename'))}</button>
          <button id="focus-selection-btn" class="secondary" data-testid="map-focus-entity">${esc(t('web.action.focus'))}</button>
        </div>
        ${appearanceBlock('building', b)}
        ${farmControls}`;
      return;
    }
    box.innerHTML = `
      <div class="detail-head"><h3>${esc(b.name || b.id)}</h3><span class="subtle">${esc(b.type || '')}</span></div>
      <div class="overview-grid">
        ${kv(t('web.id'), b.id)}${kv(t('web.level'), b.level ?? '-')}${kv(t('web.status'), b.status || '-')}
        ${kv(t('web.position'), posText(b))}${kv(t('nav.workers'), (b.assignedWorkerIDs||[]).length)}
        ${kv(t('web.farmType'), b.farmType || '-')}
        ${kv(t('web.today'), produced || '-')}
      </div>
      <div class="subtle" style="margin-top:8px;">${t("web.stock")}: ${esc(inv || '-')}</div>
      <div class="row" style="margin-top:10px;">
        <input id="rename-building-name" type="text" data-testid="building-rename" placeholder="${esc(t('label.name'))}" maxlength="40" value="${esc(b.name || '')}" />
        <button id="rename-building-btn">${esc(t('web.rename'))}</button>
        <button id="focus-selection-btn" class="secondary" data-testid="map-focus-entity">${esc(t('web.focus'))}</button>
      </div>
      ${appearanceBlock('building', b)}
      ${farmControls}`;
    return;
  }

  if (kind === 'house') {
    const h = (s.houses || []).find((x) => String(x.id) === String(id));
    if (!h) return void (box.innerHTML = `<div class="subtle">${esc(t('web.unknown'))}</div>`);
    const residents = list(h.residentNames || []);
    const cats = list(h.catNames || []);
    const inv = (h.inventory || []).map((i) => `${i.resource}:${i.amount}`).join(', ');
    const birth = h.birthConsideration;
    const birthText = birth ? `${t('web.adultWomen')}:${birth.adultWomen ?? '-'} ${t('web.children')}:${birth.children ?? '-'} ${t('web.food')}:${birth.foodAvailable ?? '-'} ${t('web.needed')}:${birth.foodRequired ?? '-'}` : '-';
    const houseCats = (s.animals || []).filter((a) => a.kind === 'cat' && String(a.homeID) === String(h.id));
    const catControls = houseCats.map((c) => `
      <div class="row" style="margin-top:6px;">
        <span class="subtle" style="min-width:120px;">${esc(c.name || c.id)}</span>
        <input type="text" data-cat-id="${esc(c.id)}" class="cat-name-input" value="${esc(c.name || '')}" maxlength="40" />
        <button class="secondary small-btn" data-action="rename-cat" data-cat-id="${esc(c.id)}" data-testid="cat-rename">${esc(t('web.rename'))}</button>
        <button class="danger small-btn" data-action="remove-cat" data-cat-id="${esc(c.id)}">${esc(t('action.remove'))}</button>
      </div>`).join('');
    const collected = (h.collectedToday || []).map((i)=>`${i.resource}:${i.amount}`).join(', ');
    box.innerHTML = `
      <div class="detail-head"><h3>${esc(h.name || h.id)}</h3><span class="subtle">${esc(t('building.type.house').toLowerCase())}</span></div>
      <div class="overview-grid">
        ${kv(t('web.id'), h.id)}${kv(t('web.level'), h.level ?? '-')}${kv(t('web.residents'), residents || '-')}
        ${kv(t('web.cats'), cats || '-')}
        ${kv(t('web.budget'), h.householdBudget ?? '-')}${kv(t('web.risk'), h.riskLevel ?? '-')}
        ${kv(t('web.risk'), h.effectiveRisk ?? '-')} ${kv(t('web.position'), posText(h))}
        ${kv(t('web.taxPerDay'), h.taxPerDay ?? '-')}
        ${kv(t('web.daysOccupied'), h.occupiedDays ?? '-')}
      </div>
      <div class="subtle" style="margin-top:8px;">${t("web.stock")}: ${esc(inv || '-')}</div>
      <div class="subtle" style="margin-top:8px;">${t("web.today")}: ${esc(collected || '-')}</div>
      <div class="subtle" style="margin-top:8px;">${esc(t('web.birthCheck'))}: ${esc(birthText)}</div>
      <div class="row" style="margin-top:10px;">
        <label class="subtle">${esc(t('web.risk'))}</label>
        <select id="house-risk-select" data-testid="house-risk">${[0,1,2,3,4,5,6].map(v=>`<option value="${v}" ${Number(h.riskLevel)===v?'selected':''}>${v}</option>`).join('')}</select>
        <button id="house-risk-btn">${esc(t('web.setRisk'))}</button>
      </div>
      <div class="row" style="margin-top:10px;">
        <input id="rename-building-name" type="text" data-testid="house-rename" placeholder="${esc(t('label.name'))}" maxlength="40" value="${esc(h.name || '')}" />
        <button id="rename-building-btn">${esc(t('web.renameHouse'))}</button>
        <button id="focus-selection-btn" class="secondary" data-testid="map-focus-entity">${esc(t('web.focus'))}</button>
      </div>
      ${appearanceBlock('house', h)}
      <div style="margin-top:10px;">
        <div class="subtle"><strong>${esc(t('web.cats'))}</strong></div>
        ${catControls || `<div class="subtle">${esc(t('web.none'))}</div>`}
        <div class="row" style="margin-top:8px;"><button id="add-cat-btn" class="secondary" data-testid="house-add-cat">${esc(t('action.addCat'))}</button></div>
      </div>`;
    return;
  }

  if (kind === 'animal') {
    const a = (s.animals || []).find((x) => String(x.id) === String(id));
    if (!a) return void (box.innerHTML = `<div class="subtle">${esc(t("web.unknown"))}</div>`);
    box.innerHTML = `<div class="detail-head"><h3>${esc(a.name || a.id)}</h3><span class="subtle">${esc(a.kind||'')}</span></div>
      <div class="overview-grid">${kv(t('web.id'),a.id)}${kv(t('web.home'),a.homeID??'-')}${kv(t('web.position'),posText(a))}</div>`;
    return;
  }

  if (kind === 'gatherable') {
    const g = (s.gatherables || []).find((x) => String(x.id) === String(id));
    if (!g) return void (box.innerHTML = `<div class="subtle">${esc(t('web.resource'))} ${esc(id)}.</div>`);
    box.innerHTML = `<div class="detail-head"><h3>${esc(g.kind || t('web.resource'))}</h3><span class="subtle">${esc(t('web.resource').toLowerCase())}</span></div>
      <div class="overview-grid">${kv(t('web.id'),g.id)}${kv(t('web.kind'),g.kind||'-')}${kv(t('web.position'),posText(g))}${kv(t('web.tree'),g.treeKind||'-')}</div>`;
    return;
  }

  if (kind === 'castle') {
    const c = s.castle || {};
    box.innerHTML = `<div class="detail-head"><h3>${esc(c.name || t('building.type.castle'))}</h3><span class="subtle">${esc(t('building.type.castle').toLowerCase())}</span></div>
      <div class="overview-grid">${kv(t('web.id'),c.id)}${kv(t('web.level'),c.level??'-')}${kv(t('web.queenRoom'),c.queenRoom??'-')}${kv(t('web.bridge'),c.bridge??'-')}${kv(t('web.position'),posText(c))}</div>
      <div class="row" style="margin-top:10px;"><input id="rename-building-name" type="text" data-testid="castle-rename-main" placeholder="${esc(t('label.name'))}" maxlength="40" value="${esc(c.name||'')}" /><button id="rename-building-btn" data-testid="castle-rename">${esc(t('web.rename'))}</button></div>
      ${appearanceBlock('castle', c)}
      <div class="row" style="margin-top:10px;"><button id="open-bridge-btn" data-testid="castle-go-queen">${esc(t('web.openBridge'))}</button><button id="focus-selection-btn" class="secondary" data-testid="castle-go-jester">${esc(t('web.focus'))}</button></div>`;
    return;
  }
  if (kind === 'station') {
    const st = s.trainStation || {};
    box.innerHTML = `<div class="detail-head"><h3>${esc(t('web.station'))}</h3><span class="subtle">${esc(t('web.station').toLowerCase())}</span></div>
      <div class="overview-grid">${kv(t('web.id'),st.id)}${kv(t('web.position'),posText(st))}</div>`;
    return;
  }
  if (kind === 'bus') {
    const b = s.busService || {};
    box.innerHTML = `<div class="detail-head"><h3>${esc(t('web.bus'))}</h3><span class="subtle">${esc(t('web.bus').toLowerCase())}</span></div>
      <div class="overview-grid">${kv(t('web.passengers'),(b.passengerIDs||[]).length)}${kv(t('web.waiting'),b.waitingMinutes??'-')}${kv(t('web.position'),posText(b))}</div>`;
    return;
  }
  if (kind === 'meadow') {
    const m = (s.meadows || []).find((x) => String(x.id) === String(id));
    if (!m) return void (box.innerHTML = `<div class="subtle">${esc(t('meadow.detail.missing'))}</div>`);
    const ids = m.horseIDs || [];
    const names = m.horseNames || [];
    const horseRows = names.map((name, i) => {
      const horseID = ids[i];
      if (horseID == null) return '';
      return `
      <div class="row" style="margin-top:6px;">
        <span class="subtle" style="min-width:120px;">${esc(name || horseID)}</span>
        <input type="text" data-horse-id="${esc(horseID)}" class="horse-name-input" value="${esc(name || '')}" maxlength="40" />
        <button class="secondary small-btn" data-action="rename-horse" data-horse-id="${esc(horseID)}">${esc(t('action.rename'))}</button>
      </div>`;
    }).join('');
    box.innerHTML = `<div class="detail-head"><h3>${esc(m.name || m.id)}</h3><span class="subtle">${esc(t('meadow.detail.title'))}</span></div>
      <div class="overview-grid">${kv(t('web.field.id'),m.id)}${kv(t('meadow.list.horses'),(m.horseNames||[]).length)}${kv(t('web.field.position'),posText(m))}</div>
      <div style="margin-top:10px;"><div class="subtle"><strong>${esc(t('meadow.list.horses'))}</strong></div>${horseRows || `<div class="subtle">${esc((m.horseNames||[]).join(', ')||'-')}</div>`}</div>
      <div class="row" style="margin-top:10px;"><button id="focus-selection-btn" class="secondary">${esc(t('web.action.focus'))}</button></div>`;
    return;
  }
  if (kind === 'hotel') {
    const h = s.hotel || {};
    box.innerHTML = `<div class="detail-head"><h3>${esc(t('hotel.name'))}</h3><span class="subtle">${esc(t('hotel.name').toLowerCase())}</span></div>
      <div class="overview-grid">${kv(t('web.field.position'),posText(h))}${kv(t('hotel.remote.guests'),(h.remoteGuests||[]).length)}</div>`;
    return;
  }
  if (kind === 'coop') {
    const c = (s.coops || []).find((x) => String(x.id) === String(id) || String(x.buildingID) === String(id));
    if (!c) return void (box.innerHTML = `<div class="subtle">${esc(t('coop.error.missing'))}</div>`);
    const animals = c.animals || [];
    const rows = animals.map((a) => `
      <div class="row" style="margin-top:6px;">
        <span class="subtle" style="min-width:140px;">${esc(a.name || a.id)} (${esc(t(`coop.list.${a.kind === 'rooster' || a.isRooster ? 'rooster' : a.kind === 'chick' || a.isChick ? 'chick' : 'hen'}`))})</span>
        <input type="text" data-coop-animal-id="${esc(a.id)}" class="coop-animal-name-input" value="${esc(a.name||'')}" maxlength="40" />
        <button class="secondary small-btn" data-action="rename-coop-animal" data-coop-id="${esc(c.buildingID ?? c.id)}" data-animal-id="${esc(a.id)}" data-testid="coop-animal-rename">${esc(t('action.rename'))}</button>
        <button class="danger small-btn" data-action="remove-coop-animal" data-coop-id="${esc(c.buildingID ?? c.id)}" data-animal-id="${esc(a.id)}" data-testid="coop-delete">${esc(t('action.remove'))}</button>
      </div>`).join('');
    box.innerHTML = `<div class="detail-head"><h3>${esc(c.name || c.buildingID || c.id)}</h3><span class="subtle">${esc(t('building.type.coop').toLowerCase())}</span></div>
      <div class="overview-grid">${kv(t('coop.detail.building'),c.buildingID??'-')}${kv(t('coop.animals.title'),animals.length)}${kv(t('coop.eggs.laidToday'),c.eggsLaidToday ?? '-')} ${kv(t('coop.eggs.uncollected'),c.eggsUncollected ?? 0)} ${kv(t('coop.eggs.incubating'),c.eggsIncubating ?? 0)} ${kv(t('resource.food'),c.foodStock ?? '-')}</div>
      <div style="margin-top:10px;"><div class="subtle"><strong>${esc(t('coop.animals.title'))}</strong></div>${rows || `<div class="subtle">${esc(t('coop.animals.empty'))}</div>`}
        <div class="row" style="margin-top:10px;">
          <select id="add-coop-animal-kind"><option value="hen">${esc(t('coop.kind.hen'))}</option><option value="rooster">${esc(t('coop.kind.rooster'))}</option><option value="chick">${esc(t('coop.kind.chick'))}</option></select>
          <input id="add-coop-mother-id" type="number" placeholder="${esc(t('web.coop.motherId'))}" style="width:140px;" />
          <button id="add-coop-animal-btn" class="secondary" data-coop-id="${esc(c.buildingID ?? c.id)}" data-testid="coop-add-chick">${esc(t('web.coop.addAnimal'))}</button>
          <button class="secondary small-btn" data-action="add-coop-hen" data-coop-id="${esc(c.buildingID ?? c.id)}" data-testid="coop-add-hen">${esc(t('action.addHen'))}</button>
          <button class="secondary small-btn" data-action="add-coop-rooster" data-coop-id="${esc(c.buildingID ?? c.id)}" data-testid="coop-add-rooster">${esc(t('action.addRooster'))}</button>
        </div>
        <div class="row" style="margin-top:8px;"><button class="danger" data-action="remove-coop" data-coop-id="${esc(c.buildingID ?? c.id)}" data-testid="coop-delete">${esc(t('action.removeCoop'))}</button></div>
      </div>`;
    return;
  }

  box.innerHTML = `<div class="subtle">${t("web.noDetails")} ${esc(kind)}.</div>`;
}
