import { el } from '../dom.js';
import { esc, posText, t } from '../format.js';

function kv(label, value) {
  return `<div class="stat"><div class="label">${esc(label)}</div><div class="value small">${esc(value ?? '-')}</div></div>`;
}
function list(items, empty = '-') {
  if (!items || !items.length) return empty;
  return items.join(', ');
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
    box.innerHTML = `
      <div class="detail-head"><h3>${esc(w.name || w.id)}</h3><span class="subtle">${esc(w.kind || '')}${w.isDead ? ` · ${t('web.deceased','Deceased').toLowerCase()}` : ''}</span></div>
      <div class="overview-grid">
        ${kv('ID', w.id)}${kv(t('web.activity','Activity'), w.activityText || w.activity || '-')}
        ${kv(t('web.home','Home'), w.homeName || '-')}${kv(t('web.position','Position'), posText(w))}
        ${kv(t('web.age','Age'), w.highestSkillLevel ?? '-')}
        ${kv(t('web.pregnant','Pregnant'), w.isPregnant ? t('web.yes','yes') : t('web.no','no'))}
        ${kv(t('web.studying','Studying'), w.studyingSkill || '-')}
      </div>
      <div class="subtle" style="margin-top:8px;">${esc(t('web.skills','Skills'))}: ${esc(skills || '-')}</div>
      <div class="row" style="margin-top:10px;">
        <input id="rename-worker-name" type="text" placeholder="${esc(t('label.name','Name'))}" maxlength="40" value="${esc(w.name || '')}" />
        <button id="rename-worker-btn">${esc(t('web.rename','Rename'))}</button>
        <button id="focus-selection-btn" class="secondary">${esc(t('web.focus','Focus on map'))}</button>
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
        <select id="farm-type-select">
          <option value="grainFarm" ${b.farmType==='grainFarm'?'selected':''}>grainFarm</option>
          <option value="vegetableGarden" ${b.farmType==='vegetableGarden'?'selected':''}>vegetableGarden</option>
          <option value="orchard" ${b.farmType==='orchard'?'selected':''}>orchard</option>
          <option value="cowPasture" ${b.farmType==='cowPasture'?'selected':''}>cowPasture</option>
          <option value="sheepPasture" ${b.farmType==='sheepPasture'?'selected':''}>sheepPasture</option>
          <option value="pigPen" ${b.farmType==='pigPen'?'selected':''}>pigPen</option>
          <option value="chickenCoop" ${b.farmType==='chickenCoop'?'selected':''}>chickenCoop</option>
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
        <input id="rename-building-name" type="text" placeholder="${esc(t('label.name','Name'))}" maxlength="40" value="${esc(b.name || '')}" />
        <button id="rename-building-btn">${esc(t('web.rename','Rename'))}</button>
        <button id="focus-selection-btn" class="secondary">${esc(t('web.focus','Focus on map'))}</button>
      </div>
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
        <button class="secondary small-btn" data-action="rename-cat" data-cat-id="${esc(c.id)}">${esc(t('web.rename','Rename'))}</button>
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
        <select id="house-risk-select">${[0,1,2,3,4,5,6].map(v=>`<option value="${v}" ${Number(h.riskLevel)===v?'selected':''}>${v}</option>`).join('')}</select>
        <button id="house-risk-btn">${esc(t('web.setRisk','Set risk'))}</button>
      </div>
      <div class="row" style="margin-top:10px;">
        <input id="rename-building-name" type="text" placeholder="${esc(t('label.name','Name'))}" maxlength="40" value="${esc(h.name || '')}" />
        <button id="rename-building-btn">${esc(t('web.renameHouse','Rename house'))}</button>
        <button id="focus-selection-btn" class="secondary">${esc(t('web.focus','Focus on map'))}</button>
      </div>
      <div style="margin-top:10px;">
        <div class="subtle"><strong>${esc(t('web.cats','Cats'))}</strong></div>
        ${catControls || `<div class="subtle">${esc(t('web.none','-'))}</div>`}
        <div class="row" style="margin-top:8px;"><button id="add-cat-btn" class="secondary">${esc(t('action.addCat','Add cat'))}</button></div>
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
    if (!g) return void (box.innerHTML = `<div class="subtle">Gatherable ${esc(id)}.</div>`);
    box.innerHTML = `<div class="detail-head"><h3>${esc(g.kind || 'gatherable')}</h3><span class="subtle">${esc(t('web.resource','Resource').toLowerCase())}</span></div>
      <div class="overview-grid">${kv('ID',g.id)}${kv(t('web.kind','Kind'),g.kind||'-')}${kv(t('web.position','Position'),posText(g))}${kv(t('web.tree','Tree'),g.treeKind||'-')}</div>`;
    return;
  }

  if (kind === 'castle') {
    const c = s.castle || {};
    box.innerHTML = `<div class="detail-head"><h3>${esc(c.name || 'Kasteel')}</h3><span class="subtle">${esc(t('building.type.castle','Castle').toLowerCase())}</span></div>
      <div class="overview-grid">${kv('ID',c.id)}${kv(t('web.level','Level'),c.level??'-')}${kv(t('web.queenRoom','Queen room'),c.queenRoom??'-')}${kv(t('web.bridge','Bridge'),c.bridge??'-')}${kv(t('web.position','Position'),posText(c))}</div>
      <div class="row" style="margin-top:10px;"><input id="rename-building-name" type="text" placeholder="${esc(t('label.name','Name'))}" maxlength="40" value="${esc(c.name||'')}" /><button id="rename-building-btn">${esc(t('web.rename','Rename'))}</button></div>
      <div class="row" style="margin-top:10px;"><button id="open-bridge-btn">${esc(t('web.openBridge','Open castle bridge'))}</button><button id="focus-selection-btn" class="secondary">${esc(t('web.focus','Focus on map'))}</button></div>`;
    return;
  }
  if (kind === 'station') {
    const st = s.trainStation || {};
    box.innerHTML = `<div class="detail-head"><h3>Treinstation</h3><span class="subtle">${esc(t('web.station','Station').toLowerCase())}</span></div>
      <div class="overview-grid">${kv('ID',st.id)}${kv(t('web.position','Position'),posText(st))}</div>`;
    return;
  }
  if (kind === 'bus') {
    const b = s.busService || {};
    box.innerHTML = `<div class="detail-head"><h3>Bus</h3><span class="subtle">${esc(t('web.bus','Bus').toLowerCase())}</span></div>
      <div class="overview-grid">${kv(t('web.passengers','Passengers'),(b.passengerIDs||[]).length)}${kv(t('web.waiting','Waiting'),b.waitingMinutes??'-')}${kv(t('web.position','Position'),posText(b))}</div>`;
    return;
  }
  if (kind === 'meadow') {
    const m = (s.meadows || []).find((x) => String(x.id) === String(id));
    if (!m) return void (box.innerHTML = `<div class="subtle">${esc(t("web.unknown","Unknown"))}</div>`);
    box.innerHTML = `<div class="detail-head"><h3>${esc(m.name || m.id)}</h3><span class="subtle">${esc(t('web.meadow','Meadow').toLowerCase())}</span></div>
      <div class="overview-grid">${kv('ID',m.id)}${kv(t('web.horses','Horses'),(m.horseNames||[]).length)}${kv(t('web.position','Position'),posText(m))}</div>
      <div class="subtle" style="margin-top:8px;">${esc(t('web.horses','Horses'))}: ${esc((m.horseNames||[]).join(', ')||'-')}</div>`;
    return;
  }
  if (kind === 'hotel') {
    const h = s.hotel || {};
    box.innerHTML = `<div class="detail-head"><h3>Hotel</h3><span class="subtle">${esc(t('web.hotel','Hotel').toLowerCase())}</span></div>
      <div class="overview-grid">${kv(t('web.position','Position'),posText(h))}${kv(t('web.guests','Guests'),(h.remoteGuests||[]).length)}</div>`;
    return;
  }
  if (kind === 'coop') {
    const c = (s.coops || []).find((x) => String(x.id) === String(id) || String(x.buildingID) === String(id));
    if (!c) return void (box.innerHTML = `<div class="subtle">${esc(t("web.unknown","Unknown"))}</div>`);
    const animals = c.animals || [];
    const rows = animals.map((a) => `
      <div class="row" style="margin-top:6px;">
        <span class="subtle" style="min-width:140px;">${esc(a.name || a.id)} (${esc(a.kind || (a.isRooster?'rooster':a.isChick?'chick':'hen'))})</span>
        <input type="text" data-coop-animal-id="${esc(a.id)}" class="coop-animal-name-input" value="${esc(a.name||'')}" maxlength="40" />
        <button class="secondary small-btn" data-action="rename-coop-animal" data-coop-id="${esc(c.buildingID ?? c.id)}" data-animal-id="${esc(a.id)}">${esc(t('web.rename','Rename'))}</button>
        <button class="danger small-btn" data-action="remove-coop-animal" data-coop-id="${esc(c.buildingID ?? c.id)}" data-animal-id="${esc(a.id)}">${esc(t('action.remove','Remove'))}</button>
      </div>`).join('');
    box.innerHTML = `<div class="detail-head"><h3>${esc(c.name || c.buildingID || c.id)}</h3><span class="subtle">${esc(t('building.type.coop','Chicken coop').toLowerCase())}</span></div>
      <div class="overview-grid">${kv(t('building.detail.building','Building'),c.buildingID??'-')}${kv(t('web.animals','Animals'),animals.length)}${kv(t('web.eggs','Eggs'),c.eggsLaidToday ?? '-')} ${kv(t('coop.eggs.uncollected','uncollected'),c.eggsUncollected ?? 0)} ${kv(t('coop.eggs.incubating','incubating'),c.eggsIncubating ?? 0)} ${kv(t('web.food','Food'),c.foodStock ?? '-')}</div>
      <div style="margin-top:10px;"><div class="subtle"><strong>${esc(t('web.animals','Animals'))}</strong></div>${rows || `<div class="subtle">${esc(t('web.none','-'))}</div>`}
        <div class="row" style="margin-top:10px;">
          <select id="add-coop-animal-kind"><option value="hen">hen</option><option value="rooster">rooster</option><option value="chick">chick</option></select>
          <input id="add-coop-mother-id" type="number" placeholder="${esc(t('web.motherHint','motherID (chick)'))}" style="width:140px;" />
          <button id="add-coop-animal-btn" class="secondary" data-coop-id="${esc(c.buildingID ?? c.id)}">${esc(t('web.addAnimal','Add animal'))}</button>
        </div>
        <div class="row" style="margin-top:8px;"><button class="danger" data-action="remove-coop" data-coop-id="${esc(c.buildingID ?? c.id)}">${esc(t('action.removeCoop','Remove chicken coop'))}</button></div>
      </div>`;
    return;
  }

  box.innerHTML = `<div class="subtle">${t("web.noDetails","No details.")} ${esc(kind)}.</div>`;
}
