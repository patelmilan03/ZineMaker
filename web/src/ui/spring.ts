// A small damped spring, stepped by hand so many values can share one frame.

export interface Spring {
  x: number; // where it is
  v: number; // how fast it moves, per second
  unit: number; // the size of one visible unit, for deciding when it has landed
}

export const spring = (x: number, unit = 1): Spring => ({ x, v: 0, unit });

/**
 * Moves the spring towards `to` for `dt` seconds. `damp` 1 lands without
 * overshoot, lower values bounce. Returns true while it still moves.
 */
export function springTo(s: Spring, to: number, stiffness: number, dt: number, damp = 1, jump = false): boolean {
  if (jump || (Math.abs(s.x - to) < 0.0006 * s.unit && Math.abs(s.v) < 0.01 * s.unit)) {
    s.x = to;
    s.v = 0;
    return false;
  }
  const n = Math.max(1, Math.ceil(dt / 0.008));
  const step = dt / n;
  for (let i = 0; i < n; i++) {
    s.v += (-stiffness * stiffness * (s.x - to) - 2 * damp * stiffness * s.v) * step;
    s.x += s.v * step;
  }
  return true;
}
