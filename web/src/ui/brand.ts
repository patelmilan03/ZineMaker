// The AmaaZine wordmark: narrow letters with a stretched "aa".
import { h } from './dom.ts';
import type { App } from '../app/app.ts';

export function brandLink(app: App): HTMLAnchorElement {
  return h(
    'a',
    {
      class: 'brand',
      href: '/',
      'aria-label': 'AmaaZine front page',
      onClick: (e: Event) => {
        e.preventDefault();
        void app.go('landing');
      },
    },
    h('span', { 'aria-hidden': 'true' }, 'Am', h('b', { text: 'aa' }), 'Zine'),
  );
}
