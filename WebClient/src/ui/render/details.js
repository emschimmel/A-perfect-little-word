import { el } from '../dom.js';
import { esc, posText } from '../format.js';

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
    box.innerHTML = '<div class="subtle">Klik op een rij of kaartobject voor details/acties.</div>';
    return;
  }
  const s = snapshot || {};
  const { kind, id } = selection;

  if (kind === 'worker') {
    const w = (s.workers || []).find((x) => String(x.id) === String(id));
    if (!w) return void (box.innerHTML = '<div class="subtle">Bewoner niet gevonden.</div>');
    const skills = (w.skills || []).map((sk) => `${sk.skill}:${sk.level}`).join(', ');
    box.innerHTML = `
      <div class="detail-head"><h3>${esc(w.name || w.id)}</h3><span class="subtle">${esc(w.kind || '')}${w.isDead ? ' · overleden' : ''}</span></div>
      <div class="overview-grid">
        ${kv('ID', w.id)}${kv('Taak', w.activityText || w.activity || '-')}
        ${kv('Thuis', w.homeName || '-')}${kv('Positie', posText(w))}
        ${kv('Leeftijd/niveau', w.highestSkillLevel ?? '-')}
        ${kv('Zwanger', w.isPregnant ? 'ja' : 'nee')}
        ${kv('Studeert', w.studyingSkill || '-')}
      </div>
      <div class="subtle" style="margin-top:8px;">Skills: ${esc(skills || '-')}</div>
      <div class="row" style="margin-top:10px;">
        <input id="rename-worker-name" type="text" placeholder="Nieuwe naam" maxlength="40" value="${esc(w.name || '')}" />
        <button id="rename-worker-btn">Hernoem</button>
        <button id="focus-selection-btn" class="secondary">Focus op kaart</button>
      </div>`;
    return;
  }

  if (kind === 'building') {
    const b = (s.buildings || []).find((x) => String(x.id) === String(id));
    if (!b) return void (box.innerHTML = '<div class="subtle">Gebouw niet gevonden.</div>');
    const inv = (b.inventory || []).map((i) => `${i.resource}:${i.amount}`).join(', ');
    const produced = (b.producedToday || []).map((i) => `${i.resource}:${i.amount}`).join(', ');
    const farmControls = (b.type === 'farmPlants' || b.type === 'farmAnimals') ? `
      <div class="row" style="margin-top:10px;">
        <label class="subtle">Boerderijtype</label>
        <select id="farm-type-select">
          <option value="grainFarm" ${b.farmType==='grainFarm'?'selected':''}>grainFarm</option>
          <option value="vegetableGarden" ${b.farmType==='vegetableGarden'?'selected':''}>vegetableGarden</option>
          <option value="orchard" ${b.farmType==='orchard'?'selected':''}>orchard</option>
          <option value="cowPasture" ${b.farmType==='cowPasture'?'selected':''}>cowPasture</option>
          <option value="sheepPasture" ${b.farmType==='sheepPasture'?'selected':''}>sheepPasture</option>
          <option value="pigPen" ${b.farmType==='pigPen'?'selected':''}>pigPen</option>
          <option value="chickenCoop" ${b.farmType==='chickenCoop'?'selected':''}>chickenCoop</option>
        </select>
        <button id="set-farm-type-btn">Zet type</button>
      </div>` : '';
    box.innerHTML = `
      <div class="detail-head"><h3>${esc(b.name || b.id)}</h3><span class="subtle">${esc(b.type || '')}</span></div>
      <div class="overview-grid">
        ${kv('ID', b.id)}${kv('Niveau', b.level ?? '-')}${kv('Status', b.status || '-')}
        ${kv('Positie', posText(b))}${kv('Werkers', (b.assignedWorkerIDs||[]).length)}
        ${kv('Farm type', b.farmType || '-')}
        ${kv('Vandaag geproduceerd', produced || '-')}
      </div>
      <div class="subtle" style="margin-top:8px;">Inventaris: ${esc(inv || '-')}</div>
      <div class="row" style="margin-top:10px;">
        <input id="rename-building-name" type="text" placeholder="Nieuwe naam" maxlength="40" value="${esc(b.name || '')}" />
        <button id="rename-building-btn">Hernoem</button>
        <button id="focus-selection-btn" class="secondary">Focus op kaart</button>
      </div>
      ${farmControls}`;
    return;
  }

  if (kind === 'house') {
    const h = (s.houses || []).find((x) => String(x.id) === String(id));
    if (!h) return void (box.innerHTML = '<div class="subtle">Huis niet gevonden.</div>');
    const residents = list(h.residentNames || []);
    const cats = list(h.catNames || []);
    const inv = (h.inventory || []).map((i) => `${i.resource}:${i.amount}`).join(', ');
    const birth = h.birthConsideration;
    const birthText = birth ? `volwassen vrouwen:${birth.adultWomen ?? '-'} kinderen:${birth.children ?? '-'} voedsel:${birth.foodAvailable ?? '-'} nodig:${birth.foodRequired ?? '-'}` : '-';
    const houseCats = (s.animals || []).filter((a) => a.kind === 'cat' && String(a.homeID) === String(h.id));
    const catControls = houseCats.map((c) => `
      <div class="row" style="margin-top:6px;">
        <span class="subtle" style="min-width:120px;">${esc(c.name || c.id)}</span>
        <input type="text" data-cat-id="${esc(c.id)}" class="cat-name-input" value="${esc(c.name || '')}" maxlength="40" />
        <button class="secondary small-btn" data-action="rename-cat" data-cat-id="${esc(c.id)}">Naam</button>
        <button class="danger small-btn" data-action="remove-cat" data-cat-id="${esc(c.id)}">Verwijder</button>
      </div>`).join('');
    const collected = (h.collectedToday || []).map((i)=>`${i.resource}:${i.amount}`).join(', ');
    box.innerHTML = `
      <div class="detail-head"><h3>${esc(h.name || h.id)}</h3><span class="subtle">huis</span></div>
      <div class="overview-grid">
        ${kv('ID', h.id)}${kv('Niveau', h.level ?? '-')}${kv('Bewoners', residents || '-')}
        ${kv('Katten', cats || '-')}
        ${kv('Budget', h.householdBudget ?? '-')}${kv('Risico', h.riskLevel ?? '-')}
        ${kv('Effectief risico', h.effectiveRisk ?? '-')} ${kv('Positie', posText(h))}
        ${kv('Belasting/dag', h.taxPerDay ?? '-')}
        ${kv('Dagen bewoond', h.occupiedDays ?? '-')}
      </div>
      <div class="subtle" style="margin-top:8px;">Inventaris: ${esc(inv || '-')}</div>
      <div class="subtle" style="margin-top:8px;">Vandaag verzameld/geproduceerd: ${esc(collected || '-')}</div>
      <div class="subtle" style="margin-top:8px;">Kind-overweging: ${esc(birthText)}</div>
      <div class="row" style="margin-top:10px;">
        <label class="subtle">Huisrisico</label>
        <select id="house-risk-select">${[0,1,2,3,4,5,6].map(v=>`<option value="${v}" ${Number(h.riskLevel)===v?'selected':''}>${v}</option>`).join('')}</select>
        <button id="house-risk-btn">Zet risico</button>
      </div>
      <div class="row" style="margin-top:10px;">
        <input id="rename-building-name" type="text" placeholder="Nieuwe naam" maxlength="40" value="${esc(h.name || '')}" />
        <button id="rename-building-btn">Hernoem huis</button>
        <button id="focus-selection-btn" class="secondary">Focus op kaart</button>
      </div>
      <div style="margin-top:10px;">
        <div class="subtle"><strong>Katten</strong></div>
        ${catControls || '<div class="subtle">Geen katten.</div>'}
        <div class="row" style="margin-top:8px;"><button id="add-cat-btn" class="secondary">Kat toevoegen</button></div>
      </div>`;
    return;
  }

  if (kind === 'animal') {
    const a = (s.animals || []).find((x) => String(x.id) === String(id));
    if (!a) return void (box.innerHTML = '<div class="subtle">Dier niet gevonden.</div>');
    box.innerHTML = `<div class="detail-head"><h3>${esc(a.name || a.id)}</h3><span class="subtle">${esc(a.kind||'')}</span></div>
      <div class="overview-grid">${kv('ID',a.id)}${kv('Thuis',a.homeID??'-')}${kv('Positie',posText(a))}</div>`;
    return;
  }

  if (kind === 'gatherable') {
    const g = (s.gatherables || []).find((x) => String(x.id) === String(id));
    if (!g) return void (box.innerHTML = `<div class="subtle">Gatherable ${esc(id)}.</div>`);
    box.innerHTML = `<div class="detail-head"><h3>${esc(g.kind || 'gatherable')}</h3><span class="subtle">resource</span></div>
      <div class="overview-grid">${kv('ID',g.id)}${kv('Soort',g.kind||'-')}${kv('Positie',posText(g))}${kv('Boom',g.treeKind||'-')}</div>`;
    return;
  }

  if (kind === 'castle') {
    const c = s.castle || {};
    box.innerHTML = `<div class="detail-head"><h3>${esc(c.name || 'Kasteel')}</h3><span class="subtle">kasteel</span></div>
      <div class="overview-grid">${kv('ID',c.id)}${kv('Niveau',c.level??'-')}${kv('Kamer koningin',c.queenRoom??'-')}${kv('Brug',c.bridge??'-')}${kv('Positie',posText(c))}</div>
      <div class="row" style="margin-top:10px;"><input id="rename-building-name" type="text" placeholder="Nieuwe naam" maxlength="40" value="${esc(c.name||'')}" /><button id="rename-building-btn">Hernoem kasteel</button></div>
      <div class="row" style="margin-top:10px;"><button id="open-bridge-btn">Open brug</button><button id="focus-selection-btn" class="secondary">Focus op kaart</button></div>`;
    return;
  }
  if (kind === 'station') {
    const st = s.trainStation || {};
    box.innerHTML = `<div class="detail-head"><h3>Treinstation</h3><span class="subtle">station</span></div>
      <div class="overview-grid">${kv('ID',st.id)}${kv('Positie',posText(st))}</div>`;
    return;
  }
  if (kind === 'bus') {
    const b = s.busService || {};
    box.innerHTML = `<div class="detail-head"><h3>Bus</h3><span class="subtle">dienst</span></div>
      <div class="overview-grid">${kv('Passagiers',(b.passengerIDs||[]).length)}${kv('Wachten',b.waitingMinutes??'-')}${kv('Positie',posText(b))}</div>`;
    return;
  }
  if (kind === 'meadow') {
    const m = (s.meadows || []).find((x) => String(x.id) === String(id));
    if (!m) return void (box.innerHTML = '<div class="subtle">Weiland niet gevonden.</div>');
    box.innerHTML = `<div class="detail-head"><h3>${esc(m.name || m.id)}</h3><span class="subtle">weiland</span></div>
      <div class="overview-grid">${kv('ID',m.id)}${kv('Paarden',(m.horseNames||[]).length)}${kv('Positie',posText(m))}</div>
      <div class="subtle" style="margin-top:8px;">Paarden: ${esc((m.horseNames||[]).join(', ')||'-')}</div>`;
    return;
  }
  if (kind === 'hotel') {
    const h = s.hotel || {};
    box.innerHTML = `<div class="detail-head"><h3>Hotel</h3><span class="subtle">hotel</span></div>
      <div class="overview-grid">${kv('Positie',posText(h))}${kv('Gasten',(h.remoteGuests||[]).length)}</div>`;
    return;
  }
  if (kind === 'coop') {
    const c = (s.coops || []).find((x) => String(x.id) === String(id) || String(x.buildingID) === String(id));
    if (!c) return void (box.innerHTML = '<div class="subtle">Kippenhok niet gevonden.</div>');
    const animals = c.animals || [];
    const rows = animals.map((a) => `
      <div class="row" style="margin-top:6px;">
        <span class="subtle" style="min-width:140px;">${esc(a.name || a.id)} (${esc(a.kind || (a.isRooster?'rooster':a.isChick?'chick':'hen'))})</span>
        <input type="text" data-coop-animal-id="${esc(a.id)}" class="coop-animal-name-input" value="${esc(a.name||'')}" maxlength="40" />
        <button class="secondary small-btn" data-action="rename-coop-animal" data-coop-id="${esc(c.buildingID ?? c.id)}" data-animal-id="${esc(a.id)}">Naam</button>
        <button class="danger small-btn" data-action="remove-coop-animal" data-coop-id="${esc(c.buildingID ?? c.id)}" data-animal-id="${esc(a.id)}">Verwijder</button>
      </div>`).join('');
    box.innerHTML = `<div class="detail-head"><h3>${esc(c.name || c.buildingID || c.id)}</h3><span class="subtle">kippenhok</span></div>
      <div class="overview-grid">${kv('Building',c.buildingID??'-')}${kv('Dieren',animals.length)}${kv('Eieren gelegd',c.eggsLaidToday ?? '-')} ${kv('Ongehaald',c.eggsUncollected ?? 0)} ${kv('Broed',c.eggsIncubating ?? 0)} ${kv('Voer',c.foodStock ?? '-')}</div>
      <div style="margin-top:10px;"><div class="subtle"><strong>Dieren</strong></div>${rows || '<div class="subtle">Geen dieren.</div>'}
        <div class="row" style="margin-top:10px;">
          <select id="add-coop-animal-kind"><option value="hen">hen</option><option value="rooster">rooster</option><option value="chick">chick</option></select>
          <input id="add-coop-mother-id" type="number" placeholder="motherID (kuiken)" style="width:140px;" />
          <button id="add-coop-animal-btn" class="secondary" data-coop-id="${esc(c.buildingID ?? c.id)}">Dier toevoegen</button>
        </div>
        <div class="row" style="margin-top:8px;"><button class="danger" data-action="remove-coop" data-coop-id="${esc(c.buildingID ?? c.id)}">Verwijder kippenhok</button></div>
      </div>`;
    return;
  }

  box.innerHTML = `<div class="subtle">Geen details voor ${esc(kind)}.</div>`;
}
