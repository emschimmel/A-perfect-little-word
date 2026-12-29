import { el } from '../dom.js';
import { esc, fmtTime, posText, seasonName } from '../format.js';

function row(cells, colspan, empty) {
  return cells.length ? cells.join('') : `<tr><td colspan="${colspan}" class="subtle">${esc(empty)}</td></tr>`;
}

export function renderOverview(snapshot) {
  if (!el.overview) return;
  const s = snapshot || {};
  const queenMoney = s.queen?.moneyEarnedTotal != null && s.queen?.moneySpentTotal != null
    ? (s.queen.moneyEarnedTotal - s.queen.moneySpentTotal) : '-';
  const stats = [
    ['Dag', s.day ?? '-'],
    ['Tijd', fmtTime(s.dayProgress)],
    ['Seizoen', seasonName(s.season)],
    ['Weer', s.season?.weather ?? '-'],
    ['Temperatuur', s.season?.temperatureCelsius != null ? `${s.season.temperatureCelsius}°C` : '-'],
    ['Bevolking', (s.workers || []).length],
    ['Gebouwen', (s.buildings || []).length],
    ['Huizen', (s.houses || []).length],
    ['Dieren', (s.animals || []).length],
    ['Kippenhokken', (s.coops || []).length],
    ['Markten', (s.markets || []).length],
    ['Muntstukken (koningin)', queenMoney],
    ['Voedsel (koningin)', s.queen?.food ?? '-'],
    ['Strengheid', s.queen?.strictness ?? '-'],
    ['Snelheid', s.speed ?? '-'],
    ['Pauze', s.isPaused ? 'ja' : 'nee'],
    ['Kermis open', s.fair?.isOpen ? 'ja' : 'nee'],
    ['Schipholtrein actief', s.trainStation ? 'ja' : 'nee'],
    ['Hotel gasten', (s.hotel?.remoteGuests || []).length],
    ['Schema', s.schemaVersion ?? '-']
  ];
  el.overview.innerHTML = stats.map(([label, value]) => `<div class="stat"><div class="label">${esc(label)}</div><div class="value">${esc(value)}</div></div>`).join('');
}

export function renderPeople(snapshot) {
  if (!el.peopleBody) return;
  const workers = snapshot?.workers || [];
  const rows = workers.slice(0, 500).map((w) => {
    const age = (w.age === null || w.age === undefined) ? (w.highestSkillLevel ?? '') : w.age;
    const home = w.homeName || w.houseName || '';
    const task = w.activityText || w.activity || '';
    const skills = (w.skills || []).map((sk) => `${sk.skill}:${sk.level}`).join(', ');
    return `<tr><td>${esc(w.name || w.id)}</td><td>${esc(w.kind || '')}</td><td>${esc(age)}</td><td>${esc(task)}</td><td>${esc(home)}</td><td>${esc(skills)}</td></tr>`;
  });
  el.peopleBody.innerHTML = row(rows, 6, 'Geen bewoners.');
}

export function renderBuildings(snapshot) {
  if (el.buildingsBody) {
    const rows = (snapshot?.buildings || []).slice(0, 800).map((b) => {
      return `<tr><td>${esc(b.name || b.id)}</td><td>${esc(b.type || '')}</td><td>${esc(b.level ?? '')}</td><td>${esc(posText(b))}</td><td>${esc((b.assignedWorkerIDs || []).length)}</td><td>${esc(b.status || '')}</td></tr>`;
    });
    el.buildingsBody.innerHTML = row(rows, 6, 'Geen gebouwen.');
  }
  if (el.housesBody) {
    const rows = (snapshot?.houses || []).slice(0, 800).map((h) => {
      const residents = (h.residentNames || []).join(', ') || (h.residentIDs || []).length;
      return `<tr><td>${esc(h.name || h.id)}</td><td>${esc(h.level ?? '')}</td><td>${esc(residents)}</td><td>${esc(h.householdBudget ?? '')}</td><td>${esc(posText(h))}</td></tr>`;
    });
    el.housesBody.innerHTML = row(rows, 5, 'Geen huizen.');
  }
}

export function renderAnimals(snapshot) {
  if (el.animalsBody) {
    const rows = (snapshot?.animals || []).slice(0, 800).map((a) => {
      return `<tr><td>${esc(a.name || a.id)}</td><td>${esc(a.kind || '')}</td><td>${esc(a.homeID ?? '')}</td><td>${esc(posText(a))}</td></tr>`;
    });
    el.animalsBody.innerHTML = row(rows, 4, 'Geen dieren.');
  }
  if (el.coopsBody) {
    const rows = (snapshot?.coops || []).slice(0, 200).map((c) => {
      return `<tr><td>${esc(c.id ?? '')}</td><td>${esc(c.buildingID ?? '')}</td><td>${esc((c.animals || []).length)}</td><td>${esc(c.eggsUncollected ?? 0)}</td><td>${esc(c.foodStock ?? 0)}</td></tr>`;
    });
    el.coopsBody.innerHTML = row(rows, 5, 'Geen kippenhokken.');
  }
  if (el.meadowsBody) {
    const rows = (snapshot?.meadows || []).slice(0, 200).map((m) => {
      return `<tr><td>${esc(m.name || m.id)}</td><td>${esc((m.horseNames || []).length)}</td><td>${esc((m.horseNames || []).join(', '))}</td><td>${esc(posText(m))}</td></tr>`;
    });
    el.meadowsBody.innerHTML = row(rows, 4, 'Geen weilanden.');
  }
}

export function renderEconomy(snapshot) {
  if (el.resourcesBody) {
    const rows = (snapshot?.resourceTotals || []).map((r) => `<tr><td>${esc(r.resource || '')}</td><td>${esc(r.amount ?? 0)}</td></tr>`);
    el.resourcesBody.innerHTML = row(rows, 2, 'Geen resources.');
  }
  if (el.marketsBody) {
    const rows = (snapshot?.markets || []).map((m) => `<tr><td>${esc(m.id ?? '')}</td><td>${esc(m.isOpen ? 'ja' : 'nee')}</td><td>${esc(m.unusedDays ?? 0)}</td><td>${esc((m.stalls || []).length)}</td></tr>`);
    el.marketsBody.innerHTML = row(rows, 4, 'Geen markten.');
  }
  if (el.services) {
    const s = snapshot || {};
    const cards = [
      ['School', s.school ? `open:${s.school.isInSession ? 'ja' : 'nee'} leerlingen:${(s.school.pupilIDs||[]).length}` : '-'],
      ['Bus', s.busService ? `passagiers:${(s.busService.passengerIDs||[]).length} wachten:${s.busService.waitingMinutes ?? 0}` : '-'],
      ['Trein', s.trainStation ? `id:${s.trainStation.id ?? '-'} pos:${posText(s.trainStation)}` : '-'],
      ['Hotel', s.hotel ? `gasten:${(s.hotel.remoteGuests||[]).length}` : '-'],
      ['Kasteel', s.castle ? `${s.castle.name || ''} kamer:${s.castle.queenRoom || '-'}` : '-'],
      ['Kermis', s.fair ? `open:${s.fair.isOpen ? 'ja' : 'nee'} portemonnee:${s.fair.wallet?.amount ?? '-'}` : '-'],
      ['Krant', s.newspaper ? `dag:${s.newspaper.day ?? '-'}` : '-']
    ];
    el.services.innerHTML = cards.map(([label,value]) => `<div class="stat"><div class="label">${esc(label)}</div><div class="value small">${esc(value)}</div></div>`).join('');
  }
}

export function renderAll(snapshot) {
  renderOverview(snapshot);
  renderPeople(snapshot);
  renderBuildings(snapshot);
  renderAnimals(snapshot);
  renderEconomy(snapshot);
}
