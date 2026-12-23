// Front page. Every visitor to the site starts here: a sheet of paper on a
// desk is folded into a zine as the page scrolls, then what the app does.
import { inView, stagger } from 'motion';
import { animate } from 'motion/mini';
import { h, openSheet, reducedMotion } from './dom.ts';
import { brandLink } from './brand.ts';
import { FEATURES, WAYS } from './landingart.ts';
import { artImage, dropArt, heroZine, readyArt, STARTERS, startWith } from '../art/zines.ts';
import { createZine, type Zine } from '../core/model.ts';
import { renderPageToCanvas } from '../render/render.ts';
import { ensureFonts } from '../render/fonts.ts';
import { currentTheme, holdDeepMat, onThemeChange, wantsNight } from '../app/theme.ts';
import type { Scene } from '../desk/scene.ts';
import type { App, Params, ScreenApi } from '../app/app.ts';

const APK = 'https://github.com/patelmilan03/ZineMaker/releases/latest';

const STEPS = [
  { img: 'step1', title: 'Fill the pages', text: 'Drop in photos and type on the page itself.', alt: 'The editor, with a zine open at a spread of a photo and text' },
  { img: 'step2', title: 'Flip through it', text: 'See it as a book before you use any paper.', alt: 'The 3D preview, with a page part way through a turn' },
  { img: 'step3', title: 'Print and fold', text: 'The app shows every fold, and the one cut.', alt: 'The folding guide, showing the printed sheet part way through a fold' },
] as const;

/** Is there a graphics chip for the 3D desk? Drawn by the processor alone it takes a minute to appear and stutters. */
function fastWebGL(): boolean {
  const gl = document.createElement('canvas').getContext('webgl2', { failIfMajorPerformanceCaveat: true });
  if (!gl) return false;
  // Chrome's own software renderer doesn't always count as a caveat, so go by its name too.
  const info = gl.getExtension('WEBGL_debug_renderer_info');
  const name = String(gl.getParameter(info ? info.UNMASKED_RENDERER_WEBGL : gl.RENDERER));
  gl.getExtension('WEBGL_lose_context')?.loseContext();
  return !/swiftshader|llvmpipe|softpipe|software|basic render/i.test(name);
}

export function openPrivacy(): void {
  openSheet({
    title: 'Privacy',
    body: [
      h('p', { text: 'Your zines and photos stay on this device. They are never uploaded, and print files are made here too.' }),
      h('p', { text: 'AmaaZine has no account, no ads and nothing to buy. If you clear this browser’s data, your zines go with it, so export the ones you want to keep.' }),
    ],
  });
}

/** The colour the mat's lines are printed in, as "r,g,b" for the 3D scene. */
function matInk(): string {
  const hex = getComputedStyle(document.documentElement).getPropertyValue('--mat-pale').trim();
  return [1, 3, 5].map((i) => parseInt(hex.slice(i, i + 2), 16)).join(',');
}

export async function mount(host: HTMLElement, _params: Params, app: App): Promise<ScreenApi> {
  const still = reducedMotion();
  const deep = holdDeepMat(true);
  const enter = () => void app.go('home');
  const open = (cls = 'btn primary big') => h('button', { class: cls, type: 'button', text: 'Open the app', onClick: enter });
  const jump = (label: string, to: () => HTMLElement) =>
    h('button', { class: 'lp-link', type: 'button', text: label, onClick: () => to().scrollIntoView({ behavior: still ? 'auto' : 'smooth', block: 'start' }) });

  // ---------------------------------------------------------- hero and desk
  const box = h('div', {
    class: 'lp-desk',
    role: 'img',
    'aria-label': 'A wooden desk with a cutting mat. One printed sheet of paper is folded, cut once along a steel ruler and folded again into a small eight-page zine, which then flips open.',
  });
  const caps = h('div', { class: 'lp-caps', 'aria-hidden': 'true' });
  const end = h('div', { class: 'lp-end' }, h('p', { text: 'Now make yours' }), open());
  const track = h(
    'section',
    { class: 'lp-track' },
    h(
      'div',
      { class: 'lp-hero' },
      h(
        'header',
        { class: 'lp-nav wrap' },
        brandLink(app),
        h('nav', { class: 'lp-links', 'aria-label': 'On this page' }, jump('What it does', () => features), jump('More formats', () => ways), jump('Android app', () => android)),
        open('btn primary sm'),
      ),
      h(
        'div',
        { class: 'lp-copy' },
        h('h1', { class: 'lp-h1' }, h('span', { class: 'w1', text: 'Make a zine ' }), h('span', { class: 'w2', text: 'out of one ' }), h('span', { class: 'w3', text: 'sheet of paper' })),
        h('p', { class: 'lp-lede', text: 'AmaaZine is a free web app that turns your photos and words into a little magazine. Flip through it on screen, then print it, fold it and hand it to someone.' }),
        h('div', { class: 'lp-cta' }, open(), h('span', { text: 'No sign-up. Scroll to look inside.' })),
      ),
    ),
    h('div', { class: 'lp-stick' }, box, caps, end),
  );

  // ---------------------------------------------------------- how it works
  const how = h(
    'section',
    { class: 'lp-how' },
    h(
      'div',
      { class: 'wrap' },
      h('h2', { class: 'lp-h2', text: 'How it works' }),
      h(
        'ol',
        {},
        STEPS.map((s) =>
          h('li', {}, h('figure', {}, h('img', { src: `/landing/${s.img}.webp`, width: 1080, height: 700, loading: 'lazy', alt: s.alt })), h('h3', { text: s.title }), h('p', { text: s.text })),
        ),
      ),
    ),
  );

  // ---------------------------------------------------------- features, laid out as a printed sheet
  const sheet = h(
    'div',
    { class: 'lp-imp' },
    FEATURES.map((f, i) =>
      h(
        'div',
        { class: `lp-cell${i < 4 ? ' up' : ''}` },
        h('div', {}, h('span', { class: 'lp-pn', 'aria-hidden': 'true', text: String(f.page) }), h('span', { class: 'lp-pic', 'aria-hidden': 'true', html: f.svg }), h('h3', { text: f.title }), h('p', { text: f.text })),
      ),
    ),
    h('div', { class: 'lp-cut', 'aria-hidden': 'true' }),
  );
  const turn = h('button', { class: 'btn secondary', type: 'button', text: 'Show it the way it prints' });
  turn.addEventListener('click', () => {
    turn.textContent = sheet.classList.toggle('print') ? 'Turn them the right way up' : 'Show it the way it prints';
  });
  const features = h(
    'section',
    { class: 'lp-features' },
    h(
      'div',
      { class: 'wrap' },
      h(
        'div',
        { class: 'lp-intro' },
        h('h2', { class: 'lp-h2', text: 'What it does, laid out like a mini-zine' }),
        h('div', {}, h('p', { text: 'Half the pages print upside down, so they read the right way once the sheet is folded.' }), turn),
      ),
      sheet,
    ),
  );

  // ---------------------------------------------------------- formats and layouts
  const ways = h(
    'section',
    { class: 'lp-ways' },
    h(
      'div',
      { class: 'wrap' },
      h('h2', { class: 'lp-h2', text: 'More ways to fold and fill' }),
      h('div', { class: 'lp-way-grid' }, WAYS.map((w) => h('div', { class: w.wide ? 'wide' : '' }, h('span', { class: 'lp-pic', 'aria-hidden': 'true', html: w.svg }), h('h3', { text: w.title }), h('p', { text: w.text })))),
    ),
  );

  // ---------------------------------------------------------- Android
  const covers = h('div', { class: 'lp-phone-covers' });
  const android = h(
    'section',
    { class: 'lp-android' },
    h(
      'div',
      { class: 'wrap' },
      h(
        'div',
        { class: 'lp-android-copy' },
        h('h2', { class: 'lp-h2', text: 'Make zines on a phone with no internet' }),
        h('p', { class: 'lp-big', text: 'The Android app does everything on the phone itself, so it works on a train, on a trek or when your data runs out.' }),
        h('a', { class: 'btn primary big', href: APK, target: '_blank', rel: 'noopener', text: 'Download the APK' }),
        h('p', { class: 'note', text: 'It is a direct download and isn’t on the Play Store yet. Android will ask you to allow installs from your browser the first time.' }),
      ),
      h('div', { class: 'lp-phone', 'aria-hidden': 'true' }, h('div', { class: 'mat' }, h('p', { text: 'Your zines' }), covers)),
    ),
  );

  // ---------------------------------------------------------- end
  const finale = h(
    'section',
    { class: 'lp-final' },
    h(
      'div',
      { class: 'wrap' },
      h('h2', { class: 'lp-h1 lp-last', text: 'Got a sheet of paper?' }),
      open(),
      h('footer', { class: 'lp-foot' }, brandLink(app), h('span', { text: 'Free to use, with no account' }), h('button', { class: 'link-btn', type: 'button', text: 'Privacy', onClick: openPrivacy })),
    ),
  );

  const page = h('main', { class: 'landing scroll' }, track, how, features, ways, android, finale);
  host.appendChild(page);

  // ---------------------------------------------------------- pictures, once the page is up
  let dead = false;
  let scene: Scene | null = null;
  const theme = currentTheme();
  const flat = () => {
    // No 3D here: keep the still picture and drop the long scroll.
    if (!dead) track.classList.add('flat');
  };
  const load = async () => {
    if (!fastWebGL()) return flat();
    try {
      const mod = await import('../desk/scene.ts');
      if (dead) return;
      const made = await mod.openScene({
        box,
        track,
        scroller: page,
        caps,
        end,
        still,
        mat: { day: deep ? theme.night : theme.day, night: theme.night, ink: matInk() },
        night: wantsNight(),
        onReady: () => box.classList.add('live'),
        onFail: flat,
      });
      if (dead) made.destroy();
      else scene = made;
    } catch (e) {
      console.warn('[desk]', e);
      flat();
    }
  };
  const drawCovers = async () => {
    await ensureFonts();
    const zines: Zine[] = [heroZine(), ...STARTERS.map((s) => startWith(createZine({ format: 'mini', pageCount: 8, paper: 'a4', name: s.title }), s))];
    for (const zine of zines) {
      await readyArt(zine.pages.slice(0, 1));
      if (dead) return;
      covers.appendChild(renderPageToCanvas(zine, 1, 260, { target: 'thumb', getImage: artImage }).canvas);
    }
  };
  const seen = new IntersectionObserver((entries) => {
    if (!entries.some((e) => e.isIntersecting)) return;
    seen.disconnect();
    void drawCovers();
  }, { root: page, rootMargin: '600px' });
  seen.observe(android);
  void load();
  // Photos and format drawings land on the mat as they come into view.
  const drop = (section: HTMLElement, pieces: string) =>
    still
      ? () => {}
      : inView(
          section,
          () => {
            animate(section.querySelectorAll(pieces), { opacity: [0, 1], translate: ['0 -28px', '0 0'] }, { duration: 0.55, delay: stagger(0.09), ease: [0.2, 0.8, 0.3, 1] });
          },
          { root: page, amount: 0.25 },
        );
  const stopDrops = [drop(how, 'li'), drop(ways, '.lp-way-grid > div')];
  const stop = onThemeChange(() => scene?.night(wantsNight()));

  return {
    destroy: () => {
      dead = true;
      stop();
      stopDrops.forEach((end) => end());
      seen.disconnect();
      scene?.destroy();
      dropArt();
      holdDeepMat(false);
    },
  };
}
