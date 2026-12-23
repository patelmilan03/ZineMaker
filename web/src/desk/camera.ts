// The camera of the front page's desk. The live 3D scene and the pictures that
// stand in for it at the start both use this, so one can take over from the
// other without a jump. If a stop before beat 1.6 changes, the pictures in
// public/lay have to be made again.

/** Length of the story, in beats. One beat is a little under one screen of scrolling. */
export const BEATS = 13.8;

/** Up and down, in degrees. */
export const FOV = 26;
/** How tall one unit of distance looks. 1 unit = 10 cm on the desk. */
const TAN = 2 * Math.tan((FOV * Math.PI) / 360);

/** Beat, width and height that must fit, pitch, yaw, target x y z, picture shift x y. */
type Stop = readonly [beat: number, w: number, h: number, pitch: number, yaw: number, x: number, y: number, z: number, shiftX: number, shiftY: number];

const STOPS: readonly Stop[] = [
  [0, 8.3, 5.0, 57, -8, 0, 0, 0, 0.29, 0.05],
  [1, 4.4, 3.3, 66, -2, 0, 0, 0, 0, -0.075],
  [1.6, 4.4, 3.3, 58, 4, 0, 0, 0, 0, -0.075],
  [2.6, 4.6, 3.1, 40, 20, 0, 0.25, 0, 0, -0.06],
  [3.6, 3.9, 2.75, 50, 4, 0, 0, 0, 0, -0.08],
  [4.9, 3.7, 2.6, 43, -17, 0, 0, 0, 0, -0.095],
  [6, 3.9, 2.35, 27, -14, 0, 0.42, 0, 0, -0.06],
  [6.9, 3.2, 2.45, 44, 16, 0, 0.35, 0, 0, -0.07],
  [7.9, 2.5, 2.0, 24, -10, 0.37, 0.5, 0, 0, -0.05],
  [8.8, 1.74, 1.95, 40, 0, 0, 0.95, 0, 0, 0.02],
  [12.4, 1.74, 1.95, 40, 0, 0, 0.95, 0, 0, 0.02],
  [13.4, 4.5, 3.95, 57, 5, 0, 0, -0.42, 0, -0.1],
];
/** Phones start closer, with the sheet under the headline. */
const SMALL_START: Stop = [0, 3.5, 2.6, 60, -10, 0, 0, 0, 0, 0.245];

const clamp01 = (v: number): number => Math.min(1, Math.max(0, v));

/** Where the camera is at a beat, eased from stop to stop. */
export function shot(p: number, small: boolean): number[] {
  let i = 0;
  while (i < STOPS.length - 2 && STOPS[i + 1]![0] <= p) i++;
  const a = i === 0 && small ? SMALL_START : STOPS[i]!;
  const b = STOPS[i + 1]!;
  const before = STOPS[i - 1] ?? a;
  const after = STOPS[i + 2] ?? b;
  const d = b[0] - a[0];
  const u = clamp01((p - a[0]) / d);
  const u2 = u * u;
  const u3 = u2 * u;
  return a.map((v, k) => {
    if (!k) return p;
    const to = b[k]!;
    if (to === v) return v;
    const from = before[k]!;
    const next = after[k]!;
    const leave = !i || from === v ? 0 : ((to - from) / (b[0] - before[0])) * d * 0.6;
    const arrive = after === b || next === to ? 0 : ((next - v) / (after[0] - a[0])) * d * 0.6;
    return (2 * u3 - 3 * u2 + 1) * v + (u3 - 2 * u2 + u) * leave + (3 * u2 - 2 * u3) * to + (u3 - u2) * arrive;
  });
}

// ------------------------------------------------------------ flat pictures seen by that camera
type Vec3 = readonly [number, number, number];
/** A 3 by 4 projection to screen pixels, by columns: x, y, z and the constant. */
export type Lens = readonly [Vec3, Vec3, Vec3, Vec3];

const MAT = 0.03; // the mat's thickness: the camera aims at its top

function project(pitch: number, yaw: number, y: number, far: number, focal: number, cx: number, cy: number): Lens {
  const P = (pitch * Math.PI) / 180;
  const Y = (yaw * Math.PI) / 180;
  const f: Vec3 = [-Math.sin(Y) * Math.cos(P), -Math.sin(P), -Math.cos(Y) * Math.cos(P)];
  const r: Vec3 = [Math.cos(Y), 0, -Math.sin(Y)];
  const u: Vec3 = [r[1] * f[2] - r[2] * f[1], r[2] * f[0] - r[0] * f[2], r[0] * f[1] - r[1] * f[0]];
  const eye: Vec3 = [-f[0] * far, y - f[1] * far, -f[2] * far];
  const col = (a: number, b: number, c: number): Vec3 => [focal * a + cx * c, -focal * b + cy * c, c];
  const back = (a: Vec3): number => -(a[0] * eye[0] + a[1] * eye[1] + a[2] * eye[2]);
  return [col(r[0], u[0], f[0]), col(r[1], u[1], f[1]), col(r[2], u[2], f[2]), col(back(r), back(u), back(f))];
}

/** What the scene's camera shows at a beat in a box of this size, with the pointer at mx, my (-1 to 1). */
export function lensAt(p: number, width: number, height: number, mx = 0, my = 0): Lens {
  const small = width < 861;
  const s = shot(p, small) as unknown as Stop;
  const far = Math.max(s[2] / TAN, (s[1] * (small ? 0.93 : 1)) / ((TAN * width) / height));
  return project(s[3] + my * 2.2, s[4] + mx * 3.4, s[6] + MAT, far, height / TAN, width * (0.5 + s[8]), height * (0.5 + s[9]));
}

/** Pixels per unit in the pictures in public/lay, for the two sets. */
const shotScale = (small: boolean): number => (small ? 215 : 250);

/** The camera the pictures were taken with. cx and cy: units from the picture's corner to the middle of the sheet. */
function takenWith(small: boolean, cx: number, cy: number): Lens {
  const k = shotScale(small);
  const high = small ? 7.044153846 : 5;
  return project(small ? 60 : 57, small ? -10 : -8, MAT, high / TAN, (k * high) / TAN, cx * k, cy * k);
}
/** The wide pictures of the desk. */
export const deskLens = (small: boolean): Lens => (small ? takenWith(true, 2.75, 5.7) : takenWith(false, 9, 4));
/** The close picture of the empty sheet: 4.4 by 3.2 units. */
export const blankLens = (small: boolean): Lens => takenWith(small, 2.2, 1.6);
export const blankSize = (small: boolean): [number, number] => [4.4 * shotScale(small), 3.2 * shotScale(small)];

const cross = (u: Vec3, v: Vec3): Vec3 => [u[1] * v[2] - u[2] * v[1], u[2] * v[0] - u[0] * v[2], u[0] * v[1] - u[1] * v[0]];

/**
 * Moves a flat picture taken by lens `from` to where lens `to` sees the same
 * level surface, h above the desk. x0, y0: the picture's corner in the full shot.
 */
export function warp(from: Lens, to: Lens, h: number, x0 = 0, y0 = 0): string {
  const plane = (m: Lens): [Vec3, Vec3, Vec3] => [m[0], m[2], [m[1][0] * h + m[3][0], m[1][1] * h + m[3][1], m[1][2] * h + m[3][2]]];
  const [p, q, s] = plane(from);
  const b = plane(to);
  const inv = [cross(q, s), cross(s, p), cross(p, q)];
  const cols = [0, 1, 2].map((k) => [0, 1, 2].map((r) => b[0][r]! * inv[0]![k]! + b[1][r]! * inv[1]![k]! + b[2][r]! * inv[2]![k]!));
  const at = cols[2]!.map((v, r) => v + cols[0]![r]! * x0 + cols[1]![r]! * y0);
  const n = [cols[0]!, cols[1]!, at].map((c) => c.map((v) => +(v / at[2]!).toPrecision(9)));
  const [x, y, t] = n as [number[], number[], number[]];
  return `matrix3d(${[x[0], x[1], 0, x[2], y[0], y[1], 0, y[2], 0, 0, 1, 0, t[0], t[1], 0, 1].join(',')})`;
}

/** The point on the desk, h above it, that a lens shows at screen pixel x, y. Returns [x, z]. */
export function deskPoint(m: Lens, x: number, y: number, h: number): [number, number] {
  const row = (r: 0 | 1, v: number): Vec3 => [m[0][r] - v * m[0][2], m[2][r] - v * m[2][2], -(m[1][r] * h + m[3][r] - v * (m[1][2] * h + m[3][2]))];
  const a = row(0, x);
  const b = row(1, y);
  const d = a[0] * b[1] - a[1] * b[0];
  return [(a[2] * b[1] - a[1] * b[2]) / d, (a[0] * b[2] - a[2] * b[0]) / d];
}

/** The pixel where a lens shows a point. */
export function pixelOf(m: Lens, x: number, y: number, z: number): [number, number] {
  const v = [0, 1, 2].map((r) => m[0][r]! * x + m[1][r]! * y + m[2][r]! * z + m[3][r]!) as [number, number, number];
  return [v[0] / v[2], v[1] / v[2]];
}
