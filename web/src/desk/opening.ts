// The front page's film. It opens on pictures of the desk, so there is
// something to see at once; eight loose photos land on the sheet as the page
// scrolls, and then the live 3D desk takes over from the very same view.
import { BEATS, deskLens, lensAt, warp } from './camera.ts';
import { createFlight, type Flight } from './flight.ts';
import { matPicture, type Layer, type MatLook } from './pictures.ts';
import type { Desk } from './desk.js';
import type { Zine } from '../core/model.ts';
import { h } from '../ui/dom.ts';

export interface OpeningOptions {
  stick: HTMLElement; // the screen that stays put while the track scrolls by
  track: HTMLElement;
  hero: HTMLElement; // the headline, which scrolls away over the picture
  scroller: HTMLElement;
  night: boolean;
  still: boolean; // reduced motion: calm pictures instead of a film
  live: boolean; // there is a graphics chip for the 3D desk
  mat: { day: string; night: string } & MatLook;
  zine: () => Zine;
  mine: Zine[]; // the visitor's zines, newest first
  open: (id: string) => void; // one of them was picked up at the end
  end: HTMLElement;
  /** No 3D after all: only the picture is left. */
  onFlat: () => void;
}

export interface Opening {
  /** The page has scrolled as far as the pictures go, and the 3D desk isn't ready yet. */
  waiting(): boolean;
  night(on: boolean): void;
  destroy(): void;
}

/** Screens of scrolling in which the photos fly, before the story's second beat. */
const FLIGHT = 2.35;
const PHOTO_CAPS = ['Pick eight photos', 'Print them on one sheet'];

// Height over the desk, and the corner in the full picture.
const LAYERS: Record<'wide' | 'small', [Layer, number, number, number][]> = {
  wide: [['', 0.03, 0, 0], ['-stapler', 0.3, 2475, 505], ['-mug', 0.6, 635, 1506]],
  small: [['', 0.03, 0, 0], ['-stapler', 0.3, 779, 772]],
};

export function startOpening(o: OpeningOptions): Opening {
  const pictures = h('div', { class: 'lp-lay', 'aria-hidden': 'true' });
  const fly = h('div', { class: 'lp-fly', 'aria-hidden': 'true' });
  const need = h('p', { class: 'lp-need', 'aria-hidden': 'true', text: 'You need a printer, one sheet of paper and scissors.' });
  const box = h('div', {
    class: 'lp-desk',
    role: 'img',
    'aria-label': 'A wooden desk with a cutting mat. One printed sheet of paper is folded, cut once along a steel ruler and folded again into a small eight-page zine, which then flips open.',
  });
  const wait = h('p', { class: 'lp-wait', 'aria-hidden': 'true', text: 'Laying out the desk' });
  const caps = h('div', { class: 'lp-caps', 'aria-hidden': 'true' });
  const photoCaps = PHOTO_CAPS.map((text) => {
    const el = h('div', { class: 'dcap c photo' });
    text.split(' ').forEach((word, i) => {
      const s = h('span', { text: word });
      s.style.setProperty('--i', String(i));
      el.append(s, ' ');
    });
    return el;
  });
  caps.append(...photoCaps);
  o.stick.prepend(pictures, fly, need, h('div', { class: 'lp-vig', 'aria-hidden': 'true' }), box, wait, caps);

  let dead = false;
  let flat = !o.live;
  let night = o.night;
  let raf = 0;
  let last = 0;

  // ---------------------------------------------------------- the pictures
  let flight: Flight | null = null;
  let set: 'wide' | 'small' | null = null;
  let round = 0; // counts picture changes, so a slow one can't overtake
  let blobs: string[] = [];
  let shown = false; // the desk itself is on screen

  async function loadPictures(): Promise<void> {
    const mine = ++round;
    const small = set === 'small';
    const old = blobs;
    blobs = [];
    // The stapler and the mug have no mat in them, so they are never repainted.
    const make = async ([layer, height, x, y]: (typeof LAYERS)['wide'][number]) => {
      const url = await matPicture(small, layer, night, layer ? {} : o.mat);
      const img = h('img', { alt: '', draggable: 'false', fetchpriority: layer ? 'auto' : 'high' });
      Object.assign(img.dataset, { height, x, y });
      img.src = url;
      if (url.startsWith('blob:')) blobs.push(url);
      await img.decode().catch(() => {});
      return img;
    };
    const imgs = await Promise.all(LAYERS[small ? 'small' : 'wide'].map(make));
    if (dead || mine !== round) return;
    pictures.replaceChildren(...imgs);
    pictures.classList.add('in');
    shown = true;
    old.forEach((url) => URL.revokeObjectURL(url));
    wake();
    if (!flight) return;
    const sheet = await matPicture(small, '-blank', night, o.mat);
    if (sheet.startsWith('blob:')) blobs.push(sheet);
    if (!dead && mine === round) flight.setSheet(sheet, night);
  }

  /** Puts the pictures where the scene's camera would see them. */
  function drawPictures(p: number, mx: number, my: number, W: number, H: number): void {
    const from = deskLens(W < 861);
    const to = lensAt(p, W, H, mx, my);
    for (const img of pictures.children as HTMLCollectionOf<HTMLImageElement>) {
      const { height, x, y } = img.dataset;
      img.style.transform = warp(from, to, Number(height), Number(x), Number(y));
    }
  }

  // ---------------------------------------------------------- the 3D desk
  let desk: Desk | null = null;
  let asked = false;
  function goFlat(): void {
    if (flat || dead) return;
    flat = true;
    desk = null;
    pic.live = pic.gone = false;
    pic.p = null;
    pictures.style.visibility = '';
    box.classList.remove('live', 'late');
    caption(-1);
    o.onFlat();
    wake();
  }
  async function loadDesk(): Promise<void> {
    try {
      const { makeDesk } = await import('./scene.ts');
      const made = await makeDesk(box, { ...o, night, caps, wake, onReady: wake, onFail: goFlat });
      if (dead) return made.kill();
      desk = made;
    } catch (e) {
      console.warn('[desk]', e);
      goFlat();
    }
  }

  // ---------------------------------------------------------- one frame
  const pic = {
    p: null as number | null, // the camera's beat
    x: null as number | null, // screens scrolled, following the scroll softly
    mx: 0,
    my: 0,
    tx: 0,
    ty: 0,
    hover: false,
    live: false, // the 3D desk has taken over
    liveAt: 0,
    backAt: 0,
    gone: false, // and the pictures are hidden
  };
  let said = -1;
  function caption(n: number): void {
    if (n === said) return;
    said = n;
    photoCaps.forEach((el, i) => {
      el.classList.toggle('on', i === n);
      el.classList.toggle('past', n > i || n < 0);
    });
    need.classList.toggle('on', n >= 0);
  }

  function drawOpening(W: number, H: number, now: number): void {
    drawPictures(pic.p!, pic.mx, pic.my, W, H);
    const x = pic.x ?? 0;
    caption(o.still || flat ? -1 : x > 0.75 && x < 1.62 ? 0 : x >= 1.62 && x < 2.8 ? 1 : -1);
    flight?.draw(flat ? 0 : x, lensAt(pic.p!, W, H, pic.mx, pic.my), W, H, now);
  }

  /** Returns true while it wants another frame. */
  function frame(dt: number, now: number): boolean {
    const W = o.stick.clientWidth;
    const H = o.stick.clientHeight;
    if (!W || !H) return false;
    const want = W < 861 ? 'small' : 'wide';
    if (want !== set) {
      set = want;
      void loadPictures();
    }
    if (flat) {
      pic.p = 0;
      pic.mx = pic.my = 0;
      drawOpening(W, H, now);
      return false;
    }
    const q = o.scroller.scrollTop;
    const over = o.hero.offsetHeight + (o.still ? 0.6 : FLIGHT) * H; // where the story proper begins
    const length = o.track.offsetHeight - H - over;
    if (q > over + length + H) return false; // past the desk: nothing to draw
    const start = Math.max(0, (q - (over - H * 1.05)) / (H * 1.05));
    const beat = q < over ? start * start : 1 + ((q - over) / length) * (BEATS - 1);

    let more = false;
    if (!pic.gone) {
      // The pictures carry the page until the 3D desk is ready and the page is moving.
      const to = Math.min(o.still ? (q < over * 0.6 ? 0 : 1.2) : beat, 1.55);
      if (pic.p === null || o.still) pic.p = to;
      if (pic.live && desk) {
        pic.p = Math.min(desk.p ?? to, 1.6);
        pic.mx = desk.mx;
        pic.my = desk.my;
        if (now - pic.liveAt > 520) {
          pic.gone = true;
          pictures.style.visibility = 'hidden';
        }
      } else {
        const sway = pic.hover || o.still ? 0 : 1;
        const near = 1 - Math.exp(-dt * 4);
        pic.p += (to - pic.p) * (1 - Math.exp(-dt * 7));
        if (Math.abs(to - pic.p) < 0.0008) pic.p = to;
        pic.mx += (pic.tx + Math.sin(now * 0.00042) * 0.34 * sway - pic.mx) * near;
        pic.my += (pic.ty + Math.sin(now * 0.00031) * 0.3 * sway - pic.my) * near;
      }
      pic.x = pic.x === null || o.still ? q / H : pic.x + (q / H - pic.x) * (1 - Math.exp(-dt * 9));
      drawOpening(W, H, now);
      more = !o.still;
      box.classList.toggle('late', beat > 1.55 && !pic.live);
    }
    if (!asked && shown) {
      asked = true;
      void loadDesk();
    }
    if (!desk?.ready) return more;

    // Hand over while the page is moving, from the exact same view.
    const past = o.still ? q > H * 0.5 : q > over - H * 0.5 && (pic.x === null || pic.gone || pic.x > over / H - 0.52);
    if (past && !pic.live) {
      pic.live = true;
      pic.liveAt = now;
      desk.show(beat > 1.55 ? Math.min(beat, BEATS) : pic.p!, pic);
      box.classList.remove('late');
      caption(-1);
    }
    if (!past && pic.live) {
      // Scrolling back up: the picture returns first, then the 3D desk fades off it.
      if ((desk.p ?? 0) > 0.4 && !o.still) return desk.frame(dt, beat, o.still, now);
      Object.assign(pic, { live: false, gone: false, backAt: now, p: desk.p, mx: desk.mx, my: desk.my, x: q / H });
      if (o.still) Object.assign(pic, { p: 0, mx: 0, my: 0 });
      pictures.style.visibility = '';
      drawOpening(W, H, now);
      box.classList.remove('live');
      return true;
    }
    if (!pic.live) {
      if (desk.shown && now - pic.backAt > 460) desk.shown = false;
      return more;
    }
    const go = desk.frame(dt, beat, o.still, now);
    if (desk.last) box.classList.add('live');
    return go || (more && !pic.gone) || (o.still && !pic.gone);
  }

  function step(now: number): void {
    raf = 0;
    const more = frame(last ? Math.min(0.1, (now - last) / 1000) : 1 / 60, now);
    last = more ? now : 0;
    if (more) wake();
  }
  function wake(): void {
    if (!raf && !dead) raf = requestAnimationFrame(step);
  }

  const onPoint = (e: PointerEvent): void => {
    if (e.pointerType !== 'mouse' || o.still || flat) return;
    pic.hover = true;
    pic.tx = (e.clientX / window.innerWidth) * 2 - 1;
    pic.ty = (e.clientY / window.innerHeight) * 2 - 1;
  };
  const onLeave = (): void => {
    pic.hover = false;
    pic.tx = pic.ty = 0;
  };
  o.scroller.addEventListener('scroll', wake, { passive: true });
  o.scroller.addEventListener('pointermove', onPoint, { passive: true });
  o.scroller.addEventListener('pointerleave', onLeave);
  window.addEventListener('resize', wake);
  if (!flat && !o.still) flight = createFlight(fly, wake);
  if (flat) o.onFlat();
  wake();

  return {
    waiting: () => box.classList.contains('late'),
    night(on) {
      if (on === night) return;
      night = on;
      if (set) void loadPictures();
      if (desk?.ready) desk.night(on);
      wake();
    },
    destroy() {
      dead = true;
      cancelAnimationFrame(raf);
      o.scroller.removeEventListener('scroll', wake);
      o.scroller.removeEventListener('pointermove', onPoint);
      o.scroller.removeEventListener('pointerleave', onLeave);
      window.removeEventListener('resize', wake);
      flight?.destroy();
      desk?.kill();
      blobs.forEach((url) => URL.revokeObjectURL(url));
    },
  };
}
