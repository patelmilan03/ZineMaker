// Mini-zine folding choreography.
//
// The printed sheet is modelled as 8 rigid panels (one per page) that hinge
// along the creases. This module only does maths: given a time it returns a
// 4x4 matrix for every page, plus the scissors and cut state. Rendering
// lives elsewhere. THREE is passed in for its Matrix4/Vector3, so the same
// logic can be ported to Dart with vector_math.
//
// Units are centimetres. "Sheet frame": the sheet standing up like a poster,
// x across (4 columns), y up (2 rows), z towards the viewer (printed side).
// Each step's pose is then placed in the world by a frame matrix (lying on
// the desk, or standing up).

export const SHEET = {
  top: [5, 4, 3, 2], // printed upside down
  bottom: [6, 7, 8, 1],
};

/** Steps, in order. Durations are seconds of animation. */
export const FOLD_STEPS = [
  { key: 'print', title: 'Print it', caption: 'Print the PDF on one side of the paper, landscape, at 100%.', dur: 2.2 },
  { key: 'crease', title: 'Fold the long way', caption: 'Fold the sheet in half, top edge to bottom edge. Crease it well, then open it again.', dur: 3.4 },
  { key: 'panels', title: 'Make eight panels', caption: 'Fold it in half the short way, then in half again. Open it out: you now have eight panels.', dur: 5.0 },
  { key: 'cut', title: 'Cut the middle', caption: 'Fold it in half the short way. From the fold, cut along the middle crease to the next crease. Open it.', dur: 5.2 },
  { key: 'long', title: 'Fold it lengthwise', caption: 'Fold it the long way again, this time with the printed side out.', dur: 3.6 },
  { key: 'push', title: 'Push the ends in', caption: 'Hold both ends and push them towards each other. The slit opens into a cross.', dur: 3.6 },
  { key: 'flatten', title: 'Fold it flat', caption: 'Wrap the arms round so page 1 is on the front, then press the spine flat. Done!', dur: 4.6 },
];

const clamp01 = (v) => Math.min(1, Math.max(0, v));
export const ease = (t) => (t < 0.5 ? 4 * t * t * t : 1 - (-2 * t + 2) ** 3 / 2);
/** Eased progress of u through the window [a, b]. */
const seg = (u, a, b) => ease(clamp01((u - a) / (b - a)));

export function createFoldMotion(THREE, { pw, ph, t }) {
  const M = () => new THREE.Matrix4();
  const T = (x, y, z) => M().makeTranslation(x, y, z);
  const X = new THREE.Vector3(1, 0, 0);
  const Y = new THREE.Vector3(0, 1, 0);

  function rotAbout(px, py, pz, axis, angle) {
    return T(px, py, pz).multiply(M().makeRotationAxis(axis, angle)).multiply(T(-px, -py, -pz));
  }

  // ---------------------------------------------------------------- layout
  const pages = [];
  const col = {};
  const row = {};
  const base = {};
  SHEET.top.forEach((p, c) => {
    col[p] = c;
    row[p] = 0;
    base[p] = T((c - 1.5) * pw, ph / 2, 0).multiply(M().makeRotationZ(Math.PI));
    pages.push(p);
  });
  SHEET.bottom.forEach((p, c) => {
    col[p] = c;
    row[p] = 1;
    base[p] = T((c - 1.5) * pw, -ph / 2, 0);
    pages.push(p);
  });
  const inCols = (p, ...cs) => cs.includes(col[p]);

  // ---------------------------------------------------------------- frames
  const LIFT = 0.8; // gap under the sheet when it stands up
  const deskFrame = (lift = 0) => T(0, t / 2 + lift, 0).multiply(M().makeRotationX(-Math.PI / 2));
  const standFrame = () => T(0, ph + LIFT, 0);
  function standUpFrame(s) {
    // Rise first, then turn, so the lower edge never dips into the desk.
    const y = t / 2 + (ph + LIFT - t / 2) * seg(s, 0, 0.6);
    const a = (-Math.PI / 2) * (1 - seg(s, 0.25, 1));
    return T(0, y, 0).multiply(M().makeRotationX(a));
  }

  // ---------------------------------------------------------------- fold ops (sheet frame)
  const opA = (a) => rotAbout(0, 0, t / 2, X, a); // top row over onto bottom row (valley)
  const opB = (a) => rotAbout(0, 0, t / 2, Y, -a); // right half over onto left half (valley)
  const opC = (a) => rotAbout(-pw, 0, 1.5 * t, Y, a); // outer quarter over the stack (valley)
  const opD = (a) => rotAbout(0, 0, -t / 2, X, -a); // top row behind (mountain)

  function flatPose() {
    const out = {};
    pages.forEach((p) => (out[p] = base[p].clone()));
    return out;
  }

  // The cross: front layer 6-7-8-1, back layer 5-4-3-2, joined at the top
  // fold only for the outer columns. h = half the gap between the inner
  // creases (pw = flat strip, 0 = fully pushed in).
  function crossPose(h) {
    const s = Math.sqrt(Math.max(0, pw * pw - h * h));
    const z0 = -t / 2; // the surface between the two layers
    const P1 = [-h, z0];
    const P3 = [h, z0];
    const Cf = [0, z0 + s];
    const Cb = [0, z0 - s];
    // [A, B]: the panel's local left and right edges, in (x, z)
    const span = {
      6: [[-h - pw, z0], P1],
      7: [P1, Cf],
      8: [Cf, P3],
      1: [P3, [h + pw, z0]],
      5: [P1, [-h - pw, z0]],
      4: [Cb, P1],
      3: [P3, Cb],
      2: [[h + pw, z0], P3],
    };
    const out = {};
    for (const p of pages) {
      const [A, B] = span[p];
      const dx = B[0] - A[0];
      const dz = B[1] - A[1];
      const phi = Math.atan2(-dz, dx);
      const nx = Math.sin(phi);
      const nz = Math.cos(phi);
      const mx = (A[0] + B[0]) / 2 + (nx * t) / 2;
      const mz = (A[1] + B[1]) / 2 + (nz * t) / 2;
      out[p] = T(mx, -ph / 2, mz).multiply(M().makeRotationY(phi));
    }
    return out;
  }

  // Leaves of the finished booklet, as they sit in the cross.
  const LEAVES = [
    { pages: [1, 2], turn: 0, stack: 0 },
    { pages: [3, 4], turn: -Math.PI / 2, stack: 1 },
    { pages: [6, 5], turn: -Math.PI, stack: 2 },
    { pages: [7, 8], turn: (-3 * Math.PI) / 2, stack: 3 },
  ];

  // ---------------------------------------------------------------- steps
  const poses = {
    print(u) {
      const drop = 5 * (1 - seg(u, 0, 0.7));
      return { frame: deskFrame(drop), panels: flatPose() };
    },
    crease(u) {
      const a = Math.PI * (seg(u, 0, 0.42) - seg(u, 0.58, 1));
      const panels = flatPose();
      pages.forEach((p) => row[p] === 0 && panels[p].premultiply(opA(a)));
      return { frame: deskFrame(), panels };
    },
    panels(u) {
      const b = Math.PI * (seg(u, 0, 0.22) - seg(u, 0.78, 1));
      const c = Math.PI * (seg(u, 0.25, 0.45) - seg(u, 0.55, 0.75));
      const panels = flatPose();
      pages.forEach((p) => {
        if (inCols(p, 2, 3)) panels[p].premultiply(opB(b));
        if (inCols(p, 0, 3)) panels[p].premultiply(opC(c));
      });
      return { frame: deskFrame(), panels };
    },
    cut(u) {
      const b = Math.PI * (seg(u, 0, 0.2) - seg(u, 0.8, 1));
      const lift = 2.4 * (seg(u, 0.2, 0.3) - seg(u, 0.7, 0.8));
      const cut = clamp01((u - 0.32) / (0.68 - 0.32));
      const panels = flatPose();
      pages.forEach((p) => inCols(p, 2, 3) && panels[p].premultiply(opB(b)));
      // Scissors: come in from beyond the fold, cut to the next crease, leave.
      const inn = seg(u, 0.22, 0.32);
      const out = seg(u, 0.68, 0.78);
      const visible = u > 0.2 && u < 0.8;
      const xCut = -pw * cut;
      const pivotX = xCut + 1.4 + 9 * (1 - inn) + 9 * out;
      const open = u > 0.32 && u < 0.68 ? 0.06 + 0.3 * (0.5 + 0.5 * Math.sin(u * 70)) : 0.32 * (1 - out);
      const scissors = { visible, open, matrix: T(pivotX, 0, 0.5 * t) };
      return { frame: deskFrame(lift), panels, cut, scissors };
    },
    long(u) {
      const d = Math.PI * seg(u, 0.5, 1);
      const panels = flatPose();
      pages.forEach((p) => row[p] === 0 && panels[p].premultiply(opD(d)));
      return { frame: standUpFrame(clamp01(u / 0.45)), panels };
    },
    push(u) {
      const h = pw * (1 - seg(u, 0.05, 0.95));
      return { frame: standFrame(), panels: crossPose(h) };
    },
    flatten(u) {
      const p = seg(u, 0, 0.72);
      const q = seg(u, 0.74, 1);
      const panels = crossPose(0);
      const z0 = -t / 2;
      LEAVES.forEach((leaf) => {
        const m = T(0, 0, -2 * t * leaf.stack * p).multiply(rotAbout(0, 0, z0, Y, leaf.turn * p));
        leaf.pages.forEach((pg) => panels[pg].premultiply(m));
      });
      // Centre the finished booklet and give it a small turn towards the viewer.
      const present = T((-pw / 2) * q, 0, 0).multiply(M().makeRotationY(-0.25 * q));
      pages.forEach((pg) => panels[pg].premultiply(present));
      return { frame: standFrame(), panels };
    },
  };

  // ---------------------------------------------------------------- timeline
  let acc = 0;
  const steps = FOLD_STEPS.map((s) => {
    const out = { ...s, start: acc, end: acc + s.dur };
    acc += s.dur;
    return out;
  });
  const total = acc;

  function stepIndexAt(time) {
    for (let i = 0; i < steps.length; i++) if (time < steps[i].end) return i;
    return steps.length - 1;
  }

  /** Pose at time (seconds): world matrices per page, scissors, cut progress. */
  function poseAt(time) {
    const tt = Math.min(total, Math.max(0, time));
    const i = stepIndexAt(tt);
    const st = steps[i];
    const u = clamp01((tt - st.start) / st.dur);
    const r = poses[st.key](u);
    const world = {};
    pages.forEach((p) => (world[p] = r.frame.clone().multiply(r.panels[p])));
    const cutDone = i > 3 ? 1 : i === 3 ? r.cut ?? 0 : 0;
    const scissors = r.scissors ? { ...r.scissors, matrix: r.frame.clone().multiply(r.scissors.matrix) } : { visible: false };
    return { step: i, u, world, cut: cutDone, scissors };
  }

  return { pages, steps, total, poseAt, stepIndexAt, dims: { pw, ph, t } };
}
