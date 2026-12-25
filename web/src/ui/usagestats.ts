// "Allow usage statistics": on until the person turns it off. The Android app has the same switch.
import { h } from './dom.ts';
import { setUsageStatsAllowed, usageStatsAllowed, usageStatsAvailable } from '../app/analytics.ts';

/** Null in a build that sends no statistics. */
export function usageStatsSwitch(): HTMLElement | null {
  if (!usageStatsAvailable()) return null;
  const box = h('input', { class: 'switch', type: 'checkbox', role: 'switch', 'aria-describedby': 'usage-stats-note' }) as HTMLInputElement;
  box.checked = usageStatsAllowed();
  box.addEventListener('change', () => setUsageStatsAllowed(box.checked));
  return h(
    'label',
    { class: 'list-item switch-row' },
    h(
      'span',
      { class: 'li-copy' },
      h('span', { class: 'li-title', text: 'Allow usage statistics' }),
      h('span', { class: 'li-sub', id: 'usage-stats-note', text: 'Sends which screens you open and when you start or export a zine, with a random ID for this browser. Never your words or photos.' }),
    ),
    box,
  );
}
