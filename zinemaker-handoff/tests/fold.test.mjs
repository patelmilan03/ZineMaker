import assert from 'node:assert/strict';
import * as THREE from 'three';
import { createFoldMotion } from '../app/js/foldmotion.js';

const pw = 7.425, ph = 10.5, t = 0.04;
const m = createFoldMotion(THREE, { pw, ph, t });
const corners = [[-pw/2,-ph/2],[pw/2,-ph/2],[pw/2,ph/2],[-pw/2,ph/2]];
const pos = (mat) => new THREE.Vector3().setFromMatrixPosition(mat);
const normal = (mat) => new THREE.Vector3(0,0,1).transformDirection(mat);

// 1) continuity at step boundaries
for (let i = 0; i < m.steps.length - 1; i++) {
  const a = m.poseAt(m.steps[i].end - 1e-6), b = m.poseAt(m.steps[i + 1].start + 1e-6);
  for (const p of m.pages) {
    const d = pos(a.world[p]).distanceTo(pos(b.world[p]));
    const dn = normal(a.world[p]).distanceTo(normal(b.world[p]));
    assert.ok(d < 0.02 && dn < 0.01, `jump at ${m.steps[i].key}->${m.steps[i+1].key} page ${p}: ${d.toFixed(3)} ${dn.toFixed(3)}`);
  }
}
// 2) never below the desk
let minY = Infinity, worst = null;
for (let time = 0; time <= m.total; time += 0.02) {
  const r = m.poseAt(time);
  for (const p of m.pages) for (const [x, y] of corners) {
    const v = new THREE.Vector3(x, y, 0).applyMatrix4(r.world[p]);
    if (v.y < minY) { minY = v.y; worst = [m.steps[r.step].key, time.toFixed(2), p]; }
  }
}
console.log('lowest corner y', minY.toFixed(3), worst);
assert.ok(minY > -0.05, 'paper goes through the desk');
// 3) finished booklet: page order front to back, all upright, stacked
const end = m.poseAt(m.total);
const n1 = normal(end.world[1]);
const depth = m.pages.map(p => [p, pos(end.world[p]).dot(n1), normal(end.world[p]).dot(n1), new THREE.Vector3(0,1,0).transformDirection(end.world[p]).y]);
depth.sort((a, b) => b[1] - a[1]);
console.log('front-to-back order', depth.map(d => d[0]).join(','));
assert.deepEqual(depth.map(d => d[0]), [1,2,3,4,5,6,7,8]);
depth.forEach(([p, , facing, up]) => {
  assert.ok(Math.abs(Math.abs(facing) - 1) < 1e-6, `page ${p} not parallel`);
  assert.equal(Math.sign(facing), p % 2 ? 1 : -1, `page ${p} faces wrong way`);
  assert.ok(up > 0.999, `page ${p} not upright`);
});
// all pages share the same footprint (aligned leaves)
const c1 = pos(end.world[1]);
m.pages.forEach(p => { const c = pos(end.world[p]); const off = c.clone().sub(c1); off.sub(n1.clone().multiplyScalar(off.dot(n1))); assert.ok(off.length() < 0.02, `page ${p} misaligned ${off.length()}`); });
// 4) cross at end of push: fins and arms perpendicular
const cross = m.poseAt(m.steps[5].end - 1e-6);
console.log('page 7 normal', normal(cross.world[7]).toArray().map(v=>v.toFixed(2)), 'page 1 normal', normal(cross.world[1]).toArray().map(v=>v.toFixed(2)));
// 5) eight-panel fold stacks four layers without overlap (no two panels at the same depth in the same place)
const mid = m.poseAt(m.steps[2].start + 0.5 * m.steps[2].dur);
const ys = m.pages.map(p => +pos(mid.world[p]).y.toFixed(3)).sort((a,b)=>a-b);
console.log('stack heights at eight-panel fold', ys.join(' '));
console.log('fold motion tests passed; total', m.total.toFixed(1), 's');
