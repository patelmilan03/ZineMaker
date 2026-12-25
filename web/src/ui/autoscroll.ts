// Scrolls a page by itself at an even pace, until it gets there or the visitor
// takes over: a wheel, touch, click, key or scrollbar drag stops it.

export interface AutoScrollOptions {
  scroller: HTMLElement;
  /** Where to stop, in pixels. Asked every frame, because the window can change size. */
  end: () => number;
  /** How long it takes from the top to the end, not counting any wait. */
  seconds: number;
  /** True while the page isn't ready to go on. */
  hold: () => boolean;
  /** The button that starts it. A press on it is left to its own click. */
  button: HTMLElement;
}

export interface AutoScroll {
  readonly on: boolean;
  start(): void;
  stop(): void;
}

const EASE_IN = 0.9; // seconds to full speed
const INPUTS = ['wheel', 'touchstart', 'pointerdown', 'keydown'] as const;

export function autoScroll(o: AutoScrollOptions): AutoScroll {
  let raf = 0;
  let last = 0;
  let at = 0; // kept here, because browsers may round scrollTop
  let ran = 0;

  const onInput = (e: Event): void => {
    // The button keeps the focus after a click, so other keys on it still count.
    const press = e instanceof KeyboardEvent ? e.key === 'Enter' || e.key === ' ' : e.type !== 'wheel';
    if (press && o.button.contains(e.target as Node)) return;
    stop();
  };
  function stop(): void {
    if (!raf) return;
    cancelAnimationFrame(raf);
    raf = 0;
    INPUTS.forEach((type) => window.removeEventListener(type, onInput, true));
  }
  function step(now: number): void {
    const dt = last ? Math.min(0.1, (now - last) / 1000) : 0;
    last = now;
    // Someone else moved the page: a scrollbar drag, or a jump to another part.
    if (Math.abs(o.scroller.scrollTop - at) > 2) return stop();
    if (!o.hold()) {
      ran += dt;
      const end = o.end();
      const speed = end / (o.seconds - EASE_IN / 2);
      at = Math.min(end, at + Math.min(1, ran / EASE_IN) * speed * dt);
      o.scroller.scrollTop = at;
      if (at >= end) return stop();
    }
    raf = requestAnimationFrame(step);
  }

  return {
    get on() {
      return raf !== 0;
    },
    start() {
      if (raf) return;
      at = o.scroller.scrollTop;
      last = ran = 0;
      INPUTS.forEach((type) => window.addEventListener(type, onInput, { capture: true, passive: true }));
      raf = requestAnimationFrame(step);
    },
    stop,
  };
}
