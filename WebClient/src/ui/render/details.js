import { el } from '../dom.js';
import { esc, posText, t } from '../format.js';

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
        <div class="subtle"><strong>${esc(t('web.appearance','Appearance'))}</strong></div>
        <div class="row" style="margin-top:6px; align-items:end;">
          <label class="subtle">${esc(t('building.appearance.wall','Wall colour'))}<br><input id="appearance-wall" data-testid="building-wall-color" type="color" value="${esc(wall)}"></label>
          ${showRoof ? `<label class="subtle">${esc(t('building.appearance.roof','Roof colour'))}<br><input id="appearance-roof" data-testid="building-roof-color" type="color" value="${esc(roof)}"></label>` : ''}
          <label class="subtle">${esc(t('building.layout.label','Layout'))}<br><select id="appearance-layout" data-testid="building-layout">${optionHtml(layoutOptions(kind, type), layout)}</select></label>
          ${showSkin ? `<label class="subtle">${esc(t('web.houseStyle','House style'))}<br><select id="appearance-skin" data-testid="building-style">${optionHtml(skinOptions(), skin)}</select></label>` : ''}
          <button id="apply-appearance-btn" class="secondary">${esc(t('web.save','Save'))}</button>
        </div>
      </div>`;
}

export function renderDetails(snapshot, selection) {
  const box = el.details;
  if (!box) return;
  if (!selection) {
    box.innerHTML = `<div class="subtle">${esc(t('web.noDetails','Click a row or map object for details/actions.'))}</div>`;
    return;
  }
  const s = snapshot || {};
  const { kind, id } = selection;

  if (kind === 'worker') {
    const w = (s.workers || []).find((x) => String(x.id) === String(id));
    if (!w) return void (box.innerHTML = `<div class="subtle">${esc(t('web.unknown','Unknown'))}</div>`);
    const skills = (w.skills || []).map((sk) => `${sk.skill}:${sk.level}`).join(', ');
    const moodLabel = w.mood ? t(`ui.mood.${w.mood}`, w.mood) : '-';
    const moodMark = w.mood === 'happy' ? '🙂' : w.mood === 'angry' ? '☹️' : w.mood === 'neutral' ? '😐' : '';
    box.innerHTML = `
      <div class="detail-head"><h3>${esc((moodMark ? moodMark + ' ' : '') + (w.name || w.id))}</h3><span class="subtle">${esc(w.kind || '')}${w.isDead ? ` · ${t('web.deceased','Deceased').toLowerCase()}` : ''}</span></div>
      <div class="overview-grid">
        ${kv('ID', w.id)}${kv(t('web.activity','Activity'), w.activityText || w.activity || '-')}
        ${kv(t('web.home','Home'), w.homeName || '-')}${kv(t('web.position','Position'), posText(w))}
        ${kv(t('web.age','Age'), w.highestSkillLevel ?? '-')}
        ${kv(t('web.mood','Mood'), moodMark ? `${moodMark} ${moodLabel}` : '-')}
        ${kv(t('web.pregnant','Pregnant'), w.isPregnant ? t('web.yes','yes') : t('web.no','no'))}
        ${kv(t('web.studying','Studying'), w.studyingSkill || '-')}
      </div>
      <div class="subtle" style="margin-top:8px;">${esc(t('web.skills','Skills'))}: ${esc(skills || '-')}</div>
      <div class="row" style="margin-top:10px;">
        <input id="rename-worker-name" type="text" data-testid="workers-rename" placeholder="${esc(t('label.name','Name'))}" maxlength="40" value="${esc(w.name || '')}" />
        <button id="rename-worker-btn">${esc(t('web.rename','Rename'))}</button>
        <button id="focus-selection-btn" class="secondary" data-testid="worker-follow">${esc(t('web.focus','Focus on map'))}</button>
      </div>`;
    return;
  }

  if (kind === 'building') {
    const b = (s.buildings || []).find((x) => String(x.id) === String(id));
    if (!b) return void (box.innerHTML = `<div class="subtle">${esc(t('web.unknown','Unknown'))}</div>`);
    const inv = (b.inventory || []).map((i) => `${i.resource}:${i.amount}`).join(', ');
    const produced = (b.producedToday || []).map((i) => `${i.resource}:${i.amount}`).join(', ');
    const farmControls = (b.type === 'farmPlants' || b.type === 'farmAnimals') ? `
      <div class="row" style="margin-top:10px;">
        <label class="subtle">${esc(t('web.farmType','Farm type'))}</label>
        <select id="farm-type-select" data-testid="farm-type">
          <option value="grainFarm" ${b.farmType==='grainFarm'?'selected':''}>${esc(t('farm.type.grainFarm','Grain farm'))}</option>
          <option value="vegetableGarden" ${b.farmType==='vegetableGarden'?'selected':''}>${esc(t('farm.type.vegetableGarden','Vegetable garden'))}</option>
          <option value="orchard" ${b.farmType==='orchard'?'selected':''}>${esc(t('farm.type.orchard','Orchard'))}</option>
          <option value="cowPasture" ${b.farmType==='cowPasture'?'selected':''}>${esc(t('farm.type.cowPasture','Cow pasture'))}</option>
          <option value="sheepPasture" ${b.farmType==='sheepPasture'?'selected':''}>${esc(t('farm.type.sheepPasture','Sheep pasture'))}</option>
          <option value="pigPen" ${b.farmType==='pigPen'?'selected':''}>${esc(t('farm.type.pigPen','Pig pen'))}</option>
          <option value="chickenCoop" ${b.farmType==='chickenCoop'?'selected':''}>${esc(t('farm.type.chickenCoop','Chicken coop'))}</option>
        </select>
        <button id="set-farm-type-btn">${esc(t('web.setType','Set type'))}</button>
      </div>` : '';
    box.innerHTML = `
      <div class="detail-head"><h3>${esc(b.name || b.id)}</h3><span class="subtle">${esc(b.type || '')}</span></div>
      <div class="overview-grid">
        ${kv('ID', b.id)}${kv(t('web.level','Level'), b.level ?? '-')}${kv(t('web.status','Status'), b.status || '-')}
        ${kv(t('web.position','Position'), posText(b))}${kv(t('tab.workers','Workers'), (b.assignedWorkerIDs||[]).length)}
        ${kv(t('web.farmType','Farm type'), b.farmType || '-')}
        ${kv(t('web.today','Today'), produced || '-')}
      </div>
      <div class="subtle" style="margin-top:8px;">${t("web.stock","Stock")}: ${esc(inv || '-')}</div>
      <div class="row" style="margin-top:10px;">
        <input id="rename-building-name" type="text" data-testid="building-rename" placeholder="${esc(t('label.name','Name'))}" maxlength="40" value="${esc(b.name || '')}" />
        <button id="rename-building-btn">${esc(t('web.rename','Rename'))}</button>
        <button id="focus-selection-btn" class="secondary" data-testid="map-focus-entity">${esc(t('web.focus','Focus on map'))}</button>
      </div>
      ${appearanceBlock('building', b)}
      ${farmControls}`;
    return;
  }

  if (kind === 'house') {
    const h = (s.houses || []).find((x) => String(x.id) === String(id));
    if (!h) return void (box.innerHTML = `<div class="subtle">${esc(t('web.unknown','Unknown'))}</div>`);
    const residents = list(h.residentNames || []);
    const cats = list(h.catNames || []);
    const inv = (h.inventory || []).map((i) => `${i.resource}:${i.amount}`).join(', ');
    const birth = h.birthConsideration;
    const birthText = birth ? `${t('web.adultWomen','adult women')}:${birth.adultWomen ?? '-'} ${t('web.children','children')}:${birth.children ?? '-'} ${t('web.food','food')}:${birth.foodAvailable ?? '-'} ${t('web.needed','needed')}:${birth.foodRequired ?? '-'}` : '-';
    const houseCats = (s.animals || []).filter((a) => a.kind === 'cat' && String(a.homeID) === String(h.id));
    const catControls = houseCats.map((c) => `
      <div class="row" style="margin-top:6px;">
        <span class="subtle" style="min-width:120px;">${esc(c.name || c.id)}</span>
        <input type="text" data-cat-id="${esc(c.id)}" class="cat-name-input" value="${esc(c.name || '')}" maxlength="40" />
        <button class="secondary small-btn" data-action="rename-cat" data-cat-id="${esc(c.id)}" data-testid="cat-rename">${esc(t('web.rename','Rename'))}</button>
        <button class="danger small-btn" data-action="remove-cat" data-cat-id="${esc(c.id)}">${esc(t('action.remove','Remove'))}</button>
      </div>`).join('');
    const collected = (h.collectedToday || []).map((i)=>`${i.resource}:${i.amount}`).join(', ');
    box.innerHTML = `
      <div class="detail-head"><h3>${esc(h.name || h.id)}</h3><span class="subtle">${esc(t('building.type.house','House').toLowerCase())}</span></div>
      <div class="overview-grid">
        ${kv('ID', h.id)}${kv(t('web.level','Level'), h.level ?? '-')}${kv(t('web.residents','Residents'), residents || '-')}
        ${kv(t('web.cats','Cats'), cats || '-')}
        ${kv(t('web.budget','Budget'), h.householdBudget ?? '-')}${kv(t('web.risk','Risk'), h.riskLevel ?? '-')}
        ${kv(t('web.risk','Risk'), h.effectiveRisk ?? '-')} ${kv(t('web.position','Position'), posText(h))}
        ${kv(t('web.taxPerDay','Tax/day'), h.taxPerDay ?? '-')}
        ${kv(t('web.daysOccupied','Days occupied'), h.occupiedDays ?? '-')}
      </div>
      <div class="subtle" style="margin-top:8px;">${t("web.stock","Stock")}: ${esc(inv || '-')}</div>
      <div class="subtle" style="margin-top:8px;">${t("web.today","Today")}: ${esc(collected || '-')}</div>
      <div class="subtle" style="margin-top:8px;">${esc(t('web.birthCheck','Birth check'))}: ${esc(birthText)}</div>
      <div class="row" style="margin-top:10px;">
        <label class="subtle">${esc(t('web.risk','Risk'))}</label>
        <select id="house-risk-select" data-testid="house-risk">${[0,1,2,3,4,5,6].map(v=>`<option value="${v}" ${Number(h.riskLevel)===v?'selected':''}>${v}</option>`).join('')}</select>
        <button id="house-risk-btn">${esc(t('web.setRisk','Set risk'))}</button>
      </div>
      <div class="row" style="margin-top:10px;">
        <input id="rename-building-name" type="text" data-testid="house-rename" placeholder="${esc(t('label.name','Name'))}" maxlength="40" value="${esc(h.name || '')}" />
        <button id="rename-building-btn">${esc(t('web.renameHouse','Rename house'))}</button>
        <button id="focus-selection-btn" class="secondary" data-testid="map-focus-entity">${esc(t('web.focus','Focus on map'))}</button>
      </div>
      ${appearanceBlock('house', h)}
      <div style="margin-top:10px;">
        <div class="subtle"><strong>${esc(t('web.cats','Cats'))}</strong></div>
        ${catControls || `<div class="subtle">${esc(t('web.none','-'))}</div>`}
        <div class="row" style="margin-top:8px;"><button id="add-cat-btn" class="secondary" data-testid="house-add-cat">${esc(t('action.addCat','Add cat'))}</button></div>
      </div>`;
    return;
  }

  if (kind === 'animal') {
    const a = (s.animals || []).find((x) => String(x.id) === String(id));
    if (!a) return void (box.innerHTML = `<div class="subtle">${esc(t("web.unknown","Unknown"))}</div>`);
    box.innerHTML = `<div class="detail-head"><h3>${esc(a.name || a.id)}</h3><span class="subtle">${esc(a.kind||'')}</span></div>
      <div class="overview-grid">${kv('ID',a.id)}${kv(t('web.home','Home'),a.homeID??'-')}${kv(t('web.position','Position'),posText(a))}</div>`;
    return;
  }

  if (kind === 'gatherable') {
    const g = (s.gatherables || []).find((x) => String(x.id) === String(id));
    if (!g) return void (box.innerHTML = `<div class="subtle">${esc(t('web.resource','Resource'))} ${esc(id)}.</div>`);
    box.innerHTML = `<div class="detail-head"><h3>${esc(g.kind || t('web.resource','Resource'))}</h3><span class="subtle">${esc(t('web.resource','Resource').toLowerCase())}</span></div>
      <div class="overview-grid">${kv('ID',g.id)}${kv(t('web.kind','Kind'),g.kind||'-')}${kv(t('web.position','Position'),posText(g))}${kv(t('web.tree','Tree'),g.treeKind||'-')}</div>`;
    return;
  }

  if (kind === 'castle') {
    const c = s.castle || {};
    box.innerHTML = `<div class="detail-head"><h3>${esc(c.name || t('building.type.castle','Castle'))}</h3><span class="subtle">${esc(t('building.type.castle','Castle').toLowerCase())}</span></div>
      <div class="overview-grid">${kv('ID',c.id)}${kv(t('web.level','Level'),c.level??'-')}${kv(t('web.queenRoom','Queen room'),c.queenRoom??'-')}${kv(t('web.bridge','Bridge'),c.bridge??'-')}${kv(t('web.position','Position'),posText(c))}</div>
      <div class="row" style="margin-top:10px;"><input id="rename-building-name" type="text" data-testid="castle-rename-main" placeholder="${esc(t('label.name','Name'))}" maxlength="40" value="${esc(c.name||'')}" /><button id="rename-building-btn" data-testid="castle-rename">${esc(t('web.rename','Rename'))}</button></div>
      ${appearanceBlock('castle', c)}
      <div class="row" style="margin-top:10px;"><button id="open-bridge-btn" data-testid="castle-go-queen">${esc(t('web.openBridge','Open castle bridge'))}</button><button id="focus-selection-btn" class="secondary" data-testid="castle-go-jester">${esc(t('web.focus','Focus on map'))}</button></div>`;
    return;
  }
  if (kind === 'station') {
    const st = s.trainStation || {};
    box.innerHTML = `<div class="detail-head"><h3>${esc(t('web.station','Station'))}</h3><span class="subtle">${esc(t('web.station','Station').toLowerCase())}</span></div>
      <div class="overview-grid">${kv('ID',st.id)}${kv(t('web.position','Position'),posText(st))}</div>`;
    return;
  }
  if (kind === 'bus') {
    const b = s.busService || {};
    box.innerHTML = `<div class="detail-head"><h3>${esc(t('web.bus','Bus'))}</h3><span class="subtle">${esc(t('web.bus','Bus').toLowerCase())}</span></div>
      <div class="overview-grid">${kv(t('web.passengers','Passengers'),(b.passengerIDs||[]).length)}${kv(t('web.waiting','Waiting'),b.waitingMinutes??'-')}${kv(t('web.position','Position'),posText(b))}</div>`;
    return;
  }
  if (kind === 'meadow') {
    const m = (s.meadows || []).find((x) => String(x.id) === String(id));
    if (!m) return void (box.innerHTML = `<div class="subtle">${esc(t("web.unknown","Unknown"))}</div>`);
    const ids = m.horseIDs || [];
    const names = m.horseNames || [];
    const horseRows = names.map((name, i) => {
      const horseID = ids[i];
      if (horseID == null) return '';
      return `
      <div class="row" style="margin-top:6px;">
        <span class="subtle" style="min-width:120px;">${esc(name || horseID)}</span>
        <input type="text" data-horse-id="${esc(horseID)}" class="horse-name-input" value="${esc(name || '')}" maxlength="40" />
        <button class="secondary small-btn" data-action="rename-horse" data-horse-id="${esc(horseID)}">${esc(t('web.rename','Rename'))}</button>
      </div>`;
    }).join('');
    box.innerHTML = `<div class="detail-head"><h3>${esc(m.name || m.id)}</h3><span class="subtle">${esc(t('web.meadow','Meadow').toLowerCase())}</span></div>
      <div class="overview-grid">${kv('ID',m.id)}${kv(t('web.horses','Horses'),(m.horseNames||[]).length)}${kv(t('web.position','Position'),posText(m))}</div>
      <div style="margin-top:10px;"><div class="subtle"><strong>${esc(t('web.horses','Horses'))}</strong></div>${horseRows || `<div class="subtle">${esc((m.horseNames||[]).join(', ')||'-')}</div>`}</div>
      <div class="row" style="margin-top:10px;"><button id="focus-selection-btn" class="secondary">${esc(t('web.focus','Focus on map'))}</button></div>`;
    return;
  }
  if (kind === 'hotel') {
    const h = s.hotel || {};
    box.innerHTML = `<div class="detail-head"><h3>${esc(t('web.hotel','Hotel'))}</h3><span class="subtle">${esc(t('web.hotel','Hotel').toLowerCase())}</span></div>
      <div class="overview-grid">${kv(t('web.position','Position'),posText(h))}${kv(t('web.guests','Guests'),(h.remoteGuests||[]).length)}</div>`;
    return;
  }
  if (kind === 'coop') {
    const c = (s.coops || []).find((x) => String(x.id) === String(id) || String(x.buildingID) === String(id));
    if (!c) return void (box.innerHTML = `<div class="subtle">${esc(t("web.unknown","Unknown"))}</div>`);
    const animals = c.animals || [];
    const rows = animals.map((a) => `
      <div class="row" style="margin-top:6px;">
        <span class="subtle" style="min-width:140px;">${esc(a.name || a.id)} (${esc(t(`animal.kind.${a.kind || (a.isRooster?'rooster':a.isChick?'chick':'hen')}`, a.kind || (a.isRooster?'rooster':a.isChick?'chick':'hen')))})</span>
        <input type="text" data-coop-animal-id="${esc(a.id)}" class="coop-animal-name-input" value="${esc(a.name||'')}" maxlength="40" />
        <button class="secondary small-btn" data-action="rename-coop-animal" data-coop-id="${esc(c.buildingID ?? c.id)}" data-animal-id="${esc(a.id)}" data-testid="coop-animal-rename">${esc(t('web.rename','Rename'))}</button>
        <button class="danger small-btn" data-action="remove-coop-animal" data-coop-id="${esc(c.buildingID ?? c.id)}" data-animal-id="${esc(a.id)}" data-testid="coop-delete">${esc(t('action.remove','Remove'))}</button>
      </div>`).join('');
    box.innerHTML = `<div class="detail-head"><h3>${esc(c.name || c.buildingID || c.id)}</h3><span class="subtle">${esc(t('building.type.coop','Chicken coop').toLowerCase())}</span></div>
      <div class="overview-grid">${kv(t('building.detail.building','Building'),c.buildingID??'-')}${kv(t('web.animals','Animals'),animals.length)}${kv(t('web.eggs','Eggs'),c.eggsLaidToday ?? '-')} ${kv(t('coop.eggs.uncollected','uncollected'),c.eggsUncollected ?? 0)} ${kv(t('coop.eggs.incubating','incubating'),c.eggsIncubating ?? 0)} ${kv(t('web.food','Food'),c.foodStock ?? '-')}</div>
      <div style="margin-top:10px;"><div class="subtle"><strong>${esc(t('web.animals','Animals'))}</strong></div>${rows || `<div class="subtle">${esc(t('web.none','-'))}</div>`}
        <div class="row" style="margin-top:10px;">
          <select id="add-coop-animal-kind"><option value="hen">${esc(t('animal.kind.hen','hen'))}</option><option value="rooster">${esc(t('animal.kind.rooster','rooster'))}</option><option value="chick">${esc(t('animal.kind.chick','chick'))}</option></select>
          <input id="add-coop-mother-id" type="number" placeholder="${esc(t('web.motherHintId','mother ID (chick)'))}" style="width:140px;" />
          <button id="add-coop-animal-btn" class="secondary" data-coop-id="${esc(c.buildingID ?? c.id)}" data-testid="coop-add-chick">${esc(t('web.addAnimal','Add animal'))}</button>
          <button class="secondary small-btn" data-action="add-coop-hen" data-coop-id="${esc(c.buildingID ?? c.id)}" data-testid="coop-add-hen">${esc(t('animal.kind.hen','hen'))}</button>
          <button class="secondary small-btn" data-action="add-coop-rooster" data-coop-id="${esc(c.buildingID ?? c.id)}" data-testid="coop-add-rooster">${esc(t('animal.kind.rooster','rooster'))}</button>
        </div>
        <div class="row" style="margin-top:8px;"><button class="danger" data-action="remove-coop" data-coop-id="${esc(c.buildingID ?? c.id)}" data-testid="coop-delete">${esc(t('action.removeCoop','Remove chicken coop'))}</button></div>
      </div>`;
    return;
  }

  box.innerHTML = `<div class="subtle">${t("web.noDetails","No details.")} ${esc(kind)}.</div>`;
}
