// The "What's new" sheet: opens by itself once after an update, or from the Menu.
import { h, icon, openSheet } from './dom.ts';
import { RELEASES, type Release } from '../app/whatsnew.ts';

export function openWhatsNew(releases: readonly Release[] = RELEASES): void {
  const sheet = openSheet({
    title: 'What’s new',
    className: 'whats-new',
    body: [
      ...releases.map((r) =>
        h(
          'section',
          {},
          h('h3', { class: 'news-date', text: r.date }),
          h(
            'ul',
            { class: 'news' },
            r.items.map((n) =>
              h(
                'li',
                {},
                h('span', { class: 'li-ic', 'aria-hidden': 'true' }, icon(n.icon, 24)),
                h('div', { class: 'li-copy' }, h('p', { class: 'li-title', text: n.title }), h('p', { class: 'li-sub', text: n.text })),
              ),
            ),
          ),
        ),
      ),
      h('button', { class: 'btn primary wide', type: 'button', text: 'Got it', onClick: () => sheet.close() }),
    ],
  });
}
