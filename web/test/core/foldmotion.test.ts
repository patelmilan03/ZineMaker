// Ported from zinemaker-handoff/tests/fold.test.mjs. Checks 4 and 5 only printed
// values in the demo; here they are real assertions (approved in M1 planning).
import { describe, expect, it } from 'vitest';
import * as THREE from 'three';
import { createFoldMotion } from '../../src/core/foldmotion.ts';

const pw = 7.425;
const ph = 10.5;
const t = 0.04;
const m = createFoldMotion(THREE, { pw, ph, t });
const corners: Array<[number, number]> = [
  [-pw / 2, -ph / 2],
  [pw / 2, -ph / 2],
  [pw / 2, ph / 2],
  [-pw / 2, ph / 2],
];
const pos = (mat: THREE.Matrix4) => new THREE.Vector3().setFromMatrixPosition(mat);
const normal = (mat: THREE.Matrix4) => new THREE.Vector3(0, 0, 1).transformDirection(mat);
const step = (i: number) => m.steps[i]!;

describe('fold motion', () => {
  it('has 7 steps over 27.6 s', () => {
    expect(m.steps.length).toBe(7);
    expect(m.total).toBeCloseTo(27.6, 9);
  });

  it('1) is continuous at step boundaries', () => {
    for (let i = 0; i < m.steps.length - 1; i++) {
      const a = m.poseAt(step(i).end - 1e-6);
      const b = m.poseAt(step(i + 1).start + 1e-6);
      for (const p of m.pages) {
        const d = pos(a.world[p]!).distanceTo(pos(b.world[p]!));
        const dn = normal(a.world[p]!).distanceTo(normal(b.world[p]!));
        expect(d < 0.02 && dn < 0.01, `jump at ${step(i).key}->${step(i + 1).key} page ${p}: ${d} ${dn}`).toBe(true);
      }
    }
  });

  it('2) never goes below the desk', () => {
    let minY = Infinity;
    for (let time = 0; time <= m.total; time += 0.02) {
      const r = m.poseAt(time);
      for (const p of m.pages) {
        for (const [x, y] of corners) {
          const v = new THREE.Vector3(x, y, 0).applyMatrix4(r.world[p]!);
          if (v.y < minY) minY = v.y;
        }
      }
    }
    expect(minY, 'paper goes through the desk').toBeGreaterThan(-0.05);
  });

  it('3) finishes as a booklet: pages 1–8 front to back, parallel, upright, aligned', () => {
    const end = m.poseAt(m.total);
    const n1 = normal(end.world[1]!);
    const depth = m.pages.map((p) => {
      const w = end.world[p]!;
      return {
        p,
        depth: pos(w).dot(n1),
        facing: normal(w).dot(n1),
        up: new THREE.Vector3(0, 1, 0).transformDirection(w).y,
      };
    });
    depth.sort((a, b) => b.depth - a.depth);
    expect(depth.map((d) => d.p)).toEqual([1, 2, 3, 4, 5, 6, 7, 8]);
    for (const { p, facing, up } of depth) {
      expect(Math.abs(Math.abs(facing) - 1), `page ${p} not parallel`).toBeLessThan(1e-6);
      expect(Math.sign(facing), `page ${p} faces wrong way`).toBe(p % 2 ? 1 : -1);
      expect(up, `page ${p} not upright`).toBeGreaterThan(0.999);
    }
    const c1 = pos(end.world[1]!);
    for (const p of m.pages) {
      const off = pos(end.world[p]!).sub(c1);
      off.sub(n1.clone().multiplyScalar(off.dot(n1)));
      expect(off.length(), `page ${p} misaligned`).toBeLessThan(0.02);
    }
  });

  it('4) at the end of the push the fins are perpendicular to the arms', () => {
    const cross = m.poseAt(step(5).end - 1e-6);
    const n7 = normal(cross.world[7]!);
    const n1 = normal(cross.world[1]!);
    expect(Math.abs(n7.dot(n1))).toBeLessThan(1e-6);
    expect(n7.distanceTo(new THREE.Vector3(-1, 0, 0))).toBeLessThan(1e-6);
    expect(n1.distanceTo(new THREE.Vector3(0, 0, 1))).toBeLessThan(1e-6);
  });

  it('5) the eight-panel fold stacks four layers, two panels per layer, one sheet thickness apart', () => {
    const mid = m.poseAt(step(2).start + 0.5 * step(2).dur);
    const ys = m.pages.map((p) => pos(mid.world[p]!).y).sort((a, b) => a - b);
    const expected = [0, 0, 1, 1, 2, 2, 3, 3].map((k) => t / 2 + k * t);
    ys.forEach((y, i) => expect(Math.abs(y - expected[i]!), `layer height ${i}`).toBeLessThan(1e-9));
  });
});
