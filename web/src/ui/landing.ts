// Front page. Every visitor to the site starts here: a sheet of paper on a
// desk is folded into a zine as the page scrolls (desk/opening.ts), then what
// the app does.
import { usageStatsSwitch } from './usagestats.ts';
import { inView, stagger } from 'motion';
import { animate } from 'motion/mini';
import { h, openSheet, reducedMotion } from './dom.ts';
import { brandLink } from './brand.ts';
import { autoScroll } from './autoscroll.ts';
import { FEATURES, WAYS } from './landingart.ts';
import { artImage, dropArt, heroZine, readyArt, STARTERS, startWith } from '../art/zines.ts';
import { createZine, type Zine } from '../core/model.ts';
import { renderPageToCanvas } from '../render/render.ts';
import { ensureFonts } from '../render/fonts.ts';
import { currentTheme, holdDeepMat, onThemeChange, THEMES, wantsNight } from '../app/theme.ts';
import { startOpening } from '../desk/opening.ts';
import type { App, Params, ScreenApi } from '../app/app.ts';

const APK = 'https://github.com/patelmilan03/ZineMaker/releases/latest';

const STEPS = [
  { img: 'step1', title: 'Fill the pages', text: 'Drop in photos and type on the page itself.', alt: 'The editor, with a zine open at a spread of a photo and text' },
  { img: 'step2', title: 'Flip through it', text: 'See it as a book before you use any paper.', alt: 'The 3D preview, with a page part way through a turn' },
  { img: 'step3', title: 'Print and fold', text: 'The app shows every fold, and the one cut.', alt: 'The folding guide, showing the printed sheet part way through a fold' },
] as const;

/** How long the page takes to play its whole story, in seconds. */
const PLAY_SECONDS = 25;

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
      h('p', { text: 'You don’t need an account, and there are no ads and nothing to buy. If you clear this browser’s data, your zines go with it, so export the ones you want to keep.' }),
      usageStatsSwitch(),
      h('p', {}, h('a', { class: 'link-btn', href: '/privacy', target: '_blank', rel: 'noopener', text: 'Privacy policy' }), ' ', h('a', { class: 'link-btn', href: '/terms', target: '_blank', rel: 'noopener', text: 'Terms of use' })),
    ],
  });
}

/** The menu bar: plain at the very top, away while reading on, back as a taped strip of tracing paper on the way up. */
function watchBar(bar: HTMLElement, scroller: HTMLElement): void {
  let at = 0;
  let run = 0; // how far the page has moved in one direction
  scroller.addEventListener(
    'scroll',
    () => {
      const moved = scroller.scrollTop - at;
      at = scroller.scrollTop;
      run = Math.sign(moved) === Math.sign(run) ? run + moved : moved;
      const was = bar.dataset.state;
      bar.dataset.state = at < 36 ? 'top' : run < -26 ? 'paper' : run > 10 || was === 'top' ? 'away' : was;
    },
    { passive: true },
  );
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

  // ---------------------------------------------------------- menu bar, hero and desk
  const bar = h(
    'div',
    { class: 'lp-bar', 'data-state': 'top' },
    h(
      'div',
      { class: 'lp-strip' },
      h('i', { class: 'lp-vellum', 'aria-hidden': 'true' }),
      h(
        'header',
        { class: 'lp-nav wrap' },
        brandLink(app),
        h('nav', { class: 'lp-links', 'aria-label': 'On this page' }, jump('What it does', () => features), jump('More formats', () => ways), jump('Android app', () => android)),
        open('btn primary sm'),
      ),
    ),
  );
  // Plays the whole folding scene. Without the scene, or with less motion asked for, it goes to the steps instead.
  const watch = h('button', {
    class: 'btn primary big',
    type: 'button',
    text: 'See how a zine is made',
    onClick: (e: MouseEvent) => {
      if (e.detail > 1) return; // the second half of a double click
      if (still || track.classList.contains('flat')) how.scrollIntoView({ behavior: still ? 'auto' : 'smooth', block: 'start' });
      else if (play.on) play.stop();
      else play.start();
    },
  });
  const hero = h(
    'div',
    { class: 'lp-hero' },
    h(
      'div',
      { class: 'lp-copy wrap' },
      h('h1', { class: 'lp-h1' }, h('span', { class: 'w1', text: 'Make a zine ' }), h('span', { class: 'w2', text: 'out of one ' }), h('span', { class: 'w3', text: 'sheet of paper' })),
      h('p', { class: 'lp-lede', text: 'AmaaZine is a free web app that turns your photos and words into a little magazine. Flip through it on screen, then print it, fold it and hand it to someone.' }),
      h('div', { class: 'lp-cta' }, watch, h('span', { text: 'Free, and no sign-up.' })),
    ),
    h('button', { class: 'lp-cue', type: 'button', onClick: () => page.scrollTo({ top: page.clientHeight, behavior: still ? 'auto' : 'smooth' }) }, h('span', { text: 'Or scroll at your own pace' }), h('i', { 'aria-hidden': 'true' })),
  );
  const mine = app.state.zines.slice().sort((a, b) => b.updatedAt - a.updatedAt);
  const own = mine.some((z) => !z.sample);
  const end = h('div', { class: 'lp-end' }, h('p', { text: own ? 'Pick one up, or make another' : 'Now make yours' }), open());
  const stick = h('div', { class: 'lp-stick' }, end);
  const steps = h(
    'section',
    { class: 'sr-only' },
    h('h2', { text: 'How to make a zine' }),
    h('ol', {}, ['Pick eight photos and add a few words.', 'Print them on one sheet of A4 or Letter, on one side.', 'Fold it three times.', 'Make one cut and wrap the pages round.'].map((text) => h('li', { text }))),
  );
  const track = h('section', { class: 'lp-track' }, hero, steps, stick);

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
      h(
        'footer',
        { class: 'lp-foot' },
        brandLink(app),
        h('span', { text: 'Free to use, with no account' }),
        h('button', { class: 'link-btn', type: 'button', text: 'Privacy in short', onClick: openPrivacy }),
        h('a', { class: 'link-btn', href: '/privacy', target: '_blank', rel: 'noopener', text: 'Privacy policy' }),
        h('a', { class: 'link-btn', href: '/terms', target: '_blank', rel: 'noopener', text: 'Terms of use' }),
      ),
    ),
  );

  const page = h('main', { class: 'landing scroll' }, bar, track, how, features, ways, android, finale);
  host.appendChild(page);
  watchBar(bar, page);

  // ---------------------------------------------------------- pictures, once the page is up
  let dead = false;
  const play = autoScroll({
    scroller: page,
    end: () => track.offsetHeight - page.clientHeight,
    seconds: PLAY_SECONDS,
    hold: () => film.waiting(),
    button: watch,
  });
  const theme = currentTheme();
  const fill = deep ? theme.night : theme.day;
  const film = startOpening({
    stick,
    track,
    hero,
    scroller: page,
    night: wantsNight(),
    still,
    live: fastWebGL(),
    // The scene and its pictures have the green mat already; any other is printed over it.
    mat: { day: fill, night: theme.night, ...(theme === THEMES[0] ? {} : { fill, ink: matInk() }) },
    zine: heroZine,
    mine,
    open: (id) => void app.go('preview', { id, from: 'home' }),
    end,
    // No 3D here: keep the still picture and drop the long scroll.
    onFlat: () => {
      const playing = play.on;
      play.stop();
      track.classList.add('flat');
      if (playing) how.scrollIntoView({ block: 'start' });
    },
  });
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
  const stop = onThemeChange(() => film.night(wantsNight()));

  return {
    destroy: () => {
      dead = true;
      play.stop();
      stop();
      stopDrops.forEach((end) => end());
      seen.disconnect();
      film.destroy();
      dropArt();
      holdDeepMat(false);
    },
  };
}
