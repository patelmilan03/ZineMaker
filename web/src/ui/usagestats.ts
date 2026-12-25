// "Allow usage statistics": on until the person turns it off. The Android app has the same switch.
// The website also says so in a small notice on the first visit.
import { h, toast } from './dom.ts';
import { setUsageStatsAllowed, setUsageStatsTold, usageStatsAllowed, usageStatsAvailable, usageStatsUntold } from '../app/analytics.ts';

/** Null in a build that sends no statistics. */
export function usageStatsSwitch(): HTMLElement | null {
  if (!usageStatsAvailable()) return null;
  const box = h('input', { class: 'switch', type: 'checkbox', role: 'switch', 'aria-describedby': 'usage-stats-note' }) as HTMLInputElement;
  box.checked = usageStatsAllowed();
  box.addEventListener('change', () => {
    setUsageStatsAllowed(box.checked);
    closeNotice();
  });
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

let notice: HTMLElement | null = null;

function closeNotice(): void {
  setUsageStatsTold();
  notice?.remove();
  notice = null;
}

/**
 * Shows the notice until it is answered. Only on the front page and in the
 * library: elsewhere it would lie on the tools at the bottom of the screen.
 */
export function usageStatsNotice(screen: string): void {
  notice?.remove();
  notice = null;
  if ((screen !== 'landing' && screen !== 'home') || !usageStatsUntold()) return;
  const off = () => {
    setUsageStatsAllowed(false);
    closeNotice();
    toast('Usage statistics are off');
  };
  notice = h(
    'section',
    { class: 'stats-notice', 'aria-label': 'Usage statistics' },
    h(
      'p',
      {},
      'AmaaZine counts visits, which screens you open and when you start or export a zine, with a random ID kept in this browser. Never your words or photos. ',
      h('a', { href: '/privacy', target: '_blank', rel: 'noopener', text: 'Privacy policy' }),
    ),
    h(
      'div',
      { class: 'stats-notice-row' },
      h('button', { class: 'btn secondary sm', type: 'button', text: 'Turn off', onClick: off }),
      h('button', { class: 'btn secondary sm', type: 'button', text: 'OK', onClick: closeNotice }),
    ),
  );
  document.body.appendChild(notice);
}
