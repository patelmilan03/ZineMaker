// Landing page (Penpot: 03 Screens / Landing (web)). Every visitor starts here.
// Pro items are visible but disabled, each with a "Coming soon" tag (Penpot guide, section 4).
import { h, icon } from './dom.ts';
import { APP } from '../core/config.ts';
import type { App, Params, ScreenApi } from '../app/app.ts';

const SAMPLES: Array<{ title: string; tone: string; sticker?: string }> = [
  { title: 'My first zine', tone: 'lime' },
  { title: 'Dino diary', tone: 'pink', sticker: 'WOW' },
  { title: 'Recipes', tone: 'tangerine', sticker: 'NEW!' },
];

const STEPS: Array<[string, string]> = [
  ['Pick a layout', 'Start from a blank 8 page sheet or a template.'],
  ['Make it yours', 'Add text, photos and stickers, tap to edit.'],
  ['Preview and print', 'Flip it in 3D, then export a PDF to fold.'],
];

const PRO: Array<[string, string, string]> = [
  ['More formats', 'Single folio, accordion and poster zine', 'fold'],
  ['Two photos on a page', 'Side by side or stacked, one photo across two pages', 'image'],
  ['Free-form pages', 'Move, resize and turn photos and words anywhere', 'move'],
];

function comingSoon(): HTMLElement {
  return h('span', { class: 'coming-soon', text: 'Coming soon' });
}

export async function mount(host: HTMLElement, _params: Params, app: App): Promise<ScreenApi> {
  const start = () => void app.go('new');
  const library = () => void app.go('home');

  const nav = h(
    'header',
    { class: 'lp-nav' },
    h('a', { class: 'brand', href: '/', 'aria-label': `${APP.name} home` }, h('span', { class: 'logo', 'aria-hidden': 'true' }, 'AZ'), h('span', { class: 'brand-name', text: APP.name })),
    h(
      'nav',
      { class: 'lp-links', 'aria-label': 'Main' },
      h('button', { class: 'lp-link', type: 'button', text: 'Library', onClick: library }),
      h('button', { class: 'lp-link', type: 'button', text: 'How it works', onClick: () => how.scrollIntoView({ behavior: 'smooth', block: 'start' }) }),
      h('span', { class: 'lp-link disabled', 'aria-disabled': 'true' }, icon('lock', 14), 'Pro', comingSoon()),
    ),
    h('button', { class: 'btn primary sm', type: 'button', text: 'Start a zine', onClick: start }),
  );

  const hero = h(
    'section',
    { class: 'lp-hero' },
    h(
      'div',
      { class: 'lp-hero-copy' },
      h('h1', { class: 'lp-title', text: 'Make a zine in minutes.' }),
      h('p', { class: 'lp-lead', text: 'Fold one sheet into an eight page zine. Add text, photos and stickers, preview it in 3D, then print it at home.' }),
      h(
        'div',
        { class: 'lp-cta' },
        h('button', { class: 'btn primary', type: 'button', text: 'Start a zine', onClick: start }),
        h('button', { class: 'btn light', type: 'button', text: 'Open my zines', onClick: library }),
      ),
      h('ul', { class: 'lp-chips' }, ...['Fold-ready PDFs', 'Stickers + tape', '3D preview'].map((t) => h('li', { class: 'lp-chip' }, icon('check', 16), t))),
    ),
    h(
      'div',
      { class: 'lp-shelf', 'aria-hidden': 'true' },
      ...SAMPLES.map((s, i) =>
        h(
          'div',
          { class: `lp-card tone-${s.tone}`, style: { '--tilt': `${[-6, 3, -2][i]}deg` } as unknown as Partial<CSSStyleDeclaration> },
          s.sticker ? h('span', { class: 'lp-sticker', text: s.sticker }) : null,
          h('span', { class: 'lp-card-title', text: s.title }),
          h('span', { class: 'lp-card-meta', text: '8 pages' }),
        ),
      ),
    ),
  );

  const how = h(
    'section',
    { class: 'lp-section', id: 'how' },
    h('h2', { class: 'lp-h2', text: 'How it works' }),
    h(
      'ol',
      { class: 'lp-steps' },
      ...STEPS.map(([t, d], i) => h('li', { class: 'lp-step' }, h('span', { class: 'lp-num', text: String(i + 1) }), h('h3', { text: t }), h('p', { text: d }))),
    ),
  );

  const offline = h(
    'section',
    { class: 'lp-section lp-offline' },
    h('div', { class: 'lp-offline-ic', 'aria-hidden': 'true' }, icon('shield', 28)),
    h(
      'div',
      { class: 'lp-offline-copy' },
      h('h2', { class: 'lp-h2', text: 'Also on your phone, no internet needed' }),
      h('p', { class: 'lp-sub', text: 'The AmaaZine Android app is offline first. Open your zines, flip through them and export fold-ready PDFs anywhere, without connecting to the internet.' }),
      h('a', { class: 'btn light', href: 'https://github.com/patelmilan03/ZineMaker/releases/latest', target: '_blank', rel: 'noopener', text: 'Get the Android app' }),
    ),
  );

  const pro = h(
    'section',
    { class: 'lp-section' },
    h('h2', { class: 'lp-h2', text: 'Free today, maybe Pro one day' }),
    h('p', { class: 'lp-sub', text: 'Everything in AmaaZine is free right now. These are the extras that may move to Pro later, so you know what to expect.' }),
    h(
      'ul',
      { class: 'lp-pro' },
      ...PRO.map(([t, d, ic]) =>
        h('li', { class: 'lp-pro-row' }, h('span', { class: 'lp-pro-ic' }, icon(ic as 'sparkle', 22)), h('span', { class: 'lp-pro-copy' }, h('strong', { text: t }), h('span', { text: d })), h('span', { class: 'free-today', text: 'Free today' })),
      ),
    ),
  );

  const finale = h(
    'section',
    { class: 'lp-final' },
    h('h2', { class: 'lp-h2', text: 'Ready to fold your first zine?' }),
    h('button', { class: 'btn primary', type: 'button', text: 'Start a zine', onClick: start }),
  );

  const foot = h('footer', { class: 'lp-foot', text: `${APP.name}. Made for zine makers.` });
  const page = h('main', { class: 'landing' }, nav, hero, how, offline, pro, finale, foot);
  host.appendChild(page);
  return { destroy: () => page.remove() };
}
