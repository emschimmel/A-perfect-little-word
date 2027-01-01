import { el } from '../dom.js';
import { esc, t } from '../format.js';
import { state } from '../../state.js';
import { renderCards } from './cards.js';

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
      <button type="submit" class="secondary small-btn">${esc(t('web.action.save'))}</button>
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
  if (!fair) { el.fairPanel.innerHTML = `<div class="subtle">${esc(t('detail.value.unavailable'))}</div>`; return; }
  const metadata = state.fairPresentation;
  const noFairYet = metadata?.beforeFirstFair === true;
  const unknownOrZero = noFairYet ? 0 : null;
  const disabled = snapshot.isGameOver === true;
  const currentLabel = fair.isFairWeek || (fair.editionStartDays?.length === 0)
    ? 'fair.item.thisFair' : 'fair.item.lastFair';
  const visitorLabel = fair.isFairWeek || (fair.editionStartDays?.length === 0)
    ? 'fair.visit.thisFair' : 'fair.visit.lastFair';
  const days = fair.daysUntilNextEdition ?? metadata?.daysUntilFair;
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
  const products = { popcorn: ['🍿', 'fair.food.popcorn'], chickenSkewers: ['🍢', 'fair.food.skewers'], iceCream: ['🍦', 'fair.food.iceCream'], fries: ['🍟', 'fair.food.fries'] };
  const stallRows = Object.keys(fairSides).filter((side) =>
    side === 'west' || stalls?.some((stall) => stall.side === side && stall.isOpen === true)
  ).map((side) => {
    const stall = stalls?.find((item) => item.side === side);
    const name = fair.stallNames?.[side] || t(fairSides[side]);
    const product = fair.stallProducts?.find((item) => item.side === side)?.product;
    const id = stall?.stallID;
    const total = id != null && statistics?.foodSalesAvailable && Array.isArray(statistics.editions) && statistics.editions.every((edition) => edition.foodStalls.some((item) => item.stallID === id))
      ? statistics.foodStalls.find((item) => item.stallID === id)?.totalSales : null;
    const editions = id == null ? '' : (statistics?.editions ?? []).map((edition) => fairStat(t('fair.stats.edition', edition.startDay), edition.foodStalls.find((item) => item.stallID === id)?.sales)).join('');
    const status = !fair.isFairWeek || stall?.isOpen == null ? '' : stall.isOpen
      ? t('fair.stall.open') : t('market.status.closed');
    return `<div class="fair-card" data-testid="fair-stall-${side}"><div class="fair-card-title">${fairEdit('stall', side, name, name, disabled)}</div>
      <div class="fair-stall-columns"><label>${esc(t('fair.stall.product'))} <select data-testid="fair-stall-product" data-action="fair-product" data-side="${side}" ${disabled || !product ? 'disabled' : ''}>
        ${!product ? `<option value="">${esc(fairValue(null))}</option>` : ''}${Object.entries(products).map(([key, info]) => `<option value="${key}" ${product === key ? 'selected' : ''}>${info[0]} ${esc(t(info[1]))}</option>`).join('')}</select></label>
        ${status ? `<div class="${stall?.isOpen ? 'fair-open' : 'subtle'}">${esc(status)}</div>` : ''}
        ${stall ? `<div><div class="subtle">${esc(t('nav.workers'))}</div>${esc(fairStallStaff(stall, snapshot.workers ?? []))}</div>
        <div><div>${esc(t('fair.stall.portions'))}</div>${fairStat(t('fair.stats.total'), total)}${editions}</div>` : ''}</div></div>`;
  }).join('');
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
      <span>${esc(fair.wallet == null ? fairValue(null) : t('queen.card.coins', fair.wallet))}</span><span>${esc(countdown)}${fair.residentCount != null && fair.minimumResidents != null && fair.residentCount < fair.minimumResidents ? `<br><small>${esc(t('fair.residents.tooFew', [fair.residentCount, fair.minimumResidents]))}</small>` : ''}</span></div>
    <div class="fair-overview">
      <div class="fair-card fair-prices" data-testid="fair-souvenirs"><div class="fair-price-row fair-price-heading">
        <strong>${esc(t('fair.tab.prices'))}</strong><span>${esc(t('fair.item.price'))}</span>
        <span class="fair-number">${esc(t(currentLabel))}</span><span class="fair-number">${esc(t('fair.item.totalSold'))}</span>
      </div>${priceRows}</div>
      <div class="fair-card" data-testid="fair-visitors"><strong>${esc(t('fair.visitors.title'))}</strong>
        <div>👥 ${esc(t('fair.visitors.count'))}</div>
        ${fairStat(t('fair.visitors.now'), fair.parkVisitorsNow, true)}
        ${fairStat(t(visitorLabel), unknownOrZero, true)}${fairStat(t('fair.visit.total'), unknownOrZero, true)}
        ${fairStat(`💵 ${t('fair.entry.price')}`, metadata?.admissionPrice)}
      </div>
    </div>
    <h3>${esc(t('fair.stalls.title'))}</h3>${stallRows}
    <h3>${esc(t('fair.tab.rides'))}</h3>${attractionRows}`;
}

export function renderAll(snapshot) {
  renderCards(snapshot || {});
  renderFair(snapshot || {});
}
