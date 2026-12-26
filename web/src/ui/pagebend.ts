// How a page of the book bends and where a drag takes it. No DOM here, so it can be tested.
// The same curve and rules as the Android app (app/lib/ui/preview/widgets/page_flip.dart);
// both come from the web prototype's book. Keep the two in step (D24).

/** Leaves per second that count as a flick. */
export const FLICK = 0.8;
/** How much of a leaf a slow drag must lift for the turn to finish. */
export const ENOUGH = 0.3;
/** Width of a page turn under the pointer, in page widths. */
export const REACH = 1.7;

/** The camera looks down a little. */
export const TILT = -0.3;
export const NX = 26;
export const NY = 8;

const clamp = (v: number, a: number, b: number): number => (v < a ? a : v > b ? b : v);
export function ease(t: number): number {
  const c = clamp(t, 0, 1);
  return c * c * (3 - 2 * c);
}

export const isRest = (t: number): boolean => Math.abs(t - Math.round(t)) < 0.02;

/** 0 for a closed book, 1 once it lies open. `v` is how many leaves are turned: 2.5 is the third one halfway. */
export const openness = (v: number, leaves: number): number => ease(Math.min(1, v, leaves - v));

/** A closed book is centred on its cover, an open one on its fold. In page widths. */
export const bookShift = (v: number, leaves: number): number => (v < 1 ? -0.5 * (1 - ease(v)) : v > leaves - 1 ? 0.5 * ease(v - leaves + 1) : 0);

/**
 * Angle of leaf `i` at `s` (0 the fold, 1 the outer edge) and `y` (0 bottom,
 * 1 top). 0 lies flat on the right, pi lies flat on the left.
 */
export function leafAngle(i: number, v: number, open: number, s: number, y: number): number {
  const p = clamp(v - i, 0, 1);
  const under = Math.max(0, i - Math.floor(v));
  const rest = 0.42 * open * (1 - Math.min(0.5, under * 0.06));
  // The top corner trails the bottom one, so the leaf twists as it lifts.
  const pj = clamp(p * 1.16 - 0.16 * y * Math.sin(Math.PI * p), 0, 1);
  const pp = p >= 1 ? 1 : p <= 0 ? 0 : ease(pj) * 0.35 + pj * 0.65;
  const bend = Math.sin(Math.PI * pp) * 1.25;
  const r0 = rest * Math.exp(-s * 6.5);
  return clamp(r0 + (Math.PI - 2 * r0) * pp + bend * (s - 0.42), 0, Math.PI);
}

/** One leaf as a bent grid: x, y, z (page widths, y up, z towards the reader), angle and s for each point. */
export function leafGrid(i: number, v: number, leaves: number, aspect: number, out: Float32Array): void {
  const open = openness(v, leaves);
  let q = 0;
  for (let j = 0; j <= NY; j++) {
    let x = 0;
    let z = 0;
    for (let k = 0; k <= NX; k++) {
      const f = leafAngle(i, v, open, k / NX, j / NY);
      if (k > 0) {
        x += Math.cos(f) / NX;
        z += Math.sin(f) / NX;
      }
      out[q++] = x;
      out[q++] = (j / NY - 0.5) / aspect;
      out[q++] = z;
      out[q++] = f;
      out[q++] = k / NX;
    }
  }
}

/** The two resting places a drag that starts at `t` stays between. From rest: one leaf either way. Caught mid-turn: only that leaf. */
export function dragRange(t: number, leaves: number): [number, number] {
  const near = Math.round(t);
  const rest = isRest(t);
  return [clamp(rest ? near - 1 : Math.floor(t), 0, leaves), clamp(rest ? near + 1 : Math.ceil(t), 0, leaves)];
}

/** Where the book comes to rest after a drag from `from` to `t`, let go at `speed` leaves a second; `last` is the last movement in pixels. */
export function dragEnd(from: number, t: number, speed: number, last: number, leaves: number): number {
  const [lo, hi] = dragRange(from, leaves);
  let to: number;
  if (Math.abs(speed) > FLICK) to = speed > 0 ? Math.floor(t) + 1 : Math.ceil(t) - 1;
  else if (isRest(from)) {
    const moved = t - from;
    to = Math.abs(moved) < ENOUGH ? Math.round(from) : moved > 0 ? Math.ceil(t) : Math.floor(t);
  } else to = last < 0 ? Math.ceil(t) : Math.floor(t); // the way it was last moved
  return clamp(to, lo, hi);
}
