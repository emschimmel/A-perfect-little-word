import { el } from '../dom.js';
import { esc } from '../format.js';

export function renderEvents(events) {
  const targets = [el.events, el.eventsMain].filter(Boolean);
  for (const tEl of targets) tEl.innerHTML = '';
  if (!events || !events.length) {
    for (const tEl of targets) tEl.innerHTML = '<li class="subtle">Geen events.</li>';
    return;
  }
  for (const tEl of targets) {
    for (const ev of events) {
      const li = document.createElement('li');
      const meta = document.createElement('div');
      meta.className = 'meta';
      meta.textContent = `Dag ${ev.day ?? '-'} ${String(Math.floor((ev.minuteOfDay || 0) / 60)).padStart(2, '0')}:${String((ev.minuteOfDay || 0) % 60).padStart(2, '0')} · ${ev.severity ?? ''} · ${ev.type ?? ''}`;
      const text = document.createElement('div');
      text.textContent = ev.text || '(geen tekst)';
      li.append(meta, text);
      tEl.append(li);
    }
  }
}
