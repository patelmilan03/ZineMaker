import assert from 'node:assert/strict';
import * as I from '../app/js/imposition.js';
import * as L from '../app/js/layout.js';
import { fitText, wrapText } from '../app/js/textfit.js';
import * as M from '../app/js/model.js';

// Mini-zine layout from the brief
const mini = I.impose('mini', 8, 'a4');
const top = mini.sides[0].cells.filter(c => c.yMm === 0).sort((a,b)=>a.xMm-b.xMm);
const bot = mini.sides[0].cells.filter(c => c.yMm > 0).sort((a,b)=>a.xMm-b.xMm);
assert.deepEqual(top.map(c=>c.page), [5,4,3,2]);
assert.ok(top.every(c=>c.rotation===180));
assert.deepEqual(bot.map(c=>c.page), [6,7,8,1]);
assert.ok(bot.every(c=>c.rotation===0));
const cut = mini.sides[0].marks[0];
assert.deepEqual([cut.x1Mm, cut.x2Mm, cut.y1Mm, cut.y2Mm], [297/4, 297*3/4, 105, 105]);
assert.equal(mini.pageWidthMm, 74.25); assert.equal(mini.pageHeightMm, 105);

// Booklet N=8 example from the brief
const b8 = I.impose('booklet', 8, 'a4');
const fmt = s => s.cells.map(c=>c.page).join('|');
assert.deepEqual(b8.sides.map(fmt), ['8|1','2|7','6|3','4|5']);
assert.equal(b8.duplex, 'short-edge');
// Every page appears exactly once for N = 4..40
for (let n = 4; n <= 40; n += 4) {
  const imp = I.impose('booklet', n, 'letter');
  const pages = imp.sides.flatMap(s=>s.cells.map(c=>c.page)).sort((a,b)=>a-b);
  assert.deepEqual(pages, Array.from({length:n},(_,i)=>i+1), `n=${n}`);
  assert.equal(imp.sides.length, n/2);
  // Physical check: back-left is behind front-right, flip on short edge
  for (let i = 0; i < n/4; i++) {
    const f = imp.sides[2*i], b = imp.sides[2*i+1];
    // front right p, back left must be p+1 (same leaf), front left q, back right q-1
    assert.equal(b.cells[0].page, f.cells[1].page + 1);
    assert.equal(b.cells[1].page, f.cells[0].page - 1);
  }
}
const b16 = I.impose('booklet', 16, 'a4');
assert.deepEqual(b16.sides.map(fmt), ['16|1','2|15','14|3','4|13','12|5','6|11','10|7','8|9']);
assert.throws(() => I.impose('booklet', 10, 'a4'));
assert.throws(() => I.impose('mini', 12, 'a4'));
assert.throws(() => I.impose('mini', 8, 'tabloid'));
assert.deepEqual(I.readingSpreads(8), [[1],[2,3],[4,5],[6,7],[8]]);
assert.deepEqual(I.leaves(8), [{front:1,back:2},{front:3,back:4},{front:5,back:6},{front:7,back:8}]);
assert.deepEqual(I.pageSize('booklet','letter'), {widthMm:139.7, heightMm:215.9});

// Photo maths: fill covers, pan clamps, dpi
const slot = {x:0,y:0,w:100,h:150};
const r = L.resolvePhoto(slot, {mode:'fill',zoom:1,quarter:0,fine:0,panX:5,panY:0}, 3000, 4000);
assert.ok(Math.abs(r.scale - Math.max(100/3000,150/4000)) < 1e-9);
// pan clamped: image 3000*0.0375=112.5 wide vs 100 → max 6.25mm
assert.ok(Math.abs((r.cx - 50) - 6.25) < 1e-6, String(r.cx));
// rotated fill still covers corners
for (const fine of [-45,-20,7,33,45]) {
  const q = L.resolvePhoto(slot, {mode:'fill',zoom:1,quarter:1,fine,panX:1,panY:-1}, 3000, 4000);
  // check each slot corner lies within the image
  for (const [x,y] of [[0,0],[100,0],[0,150],[100,150]]) {
    const dx = x - q.cx, dy = y - q.cy;
    const c = Math.cos(-q.angle), s = Math.sin(-q.angle);
    const ix = dx*c - dy*s, iy = dx*s + dy*c;
    assert.ok(Math.abs(ix) <= 3000*q.scale/2 + 1e-6 && Math.abs(iy) <= 4000*q.scale/2 + 1e-6, `corner out fine=${fine}`);
  }
}
const f = L.resolvePhoto(slot, {mode:'fit',zoom:1,quarter:0,fine:0,panX:0.3,panY:0.3}, 3000, 4000);
assert.equal(f.panX, 0); // centred, nothing to pan at zoom 1
assert.ok(f.dpi > 0);
assert.equal(L.dpiStatus(310), 'ok'); assert.equal(L.dpiStatus(200), 'warn'); assert.equal(L.dpiStatus(100), 'low');

// Text: monospace measure 0.6em per char
const mono = t => t.length * 0.6;
assert.deepEqual(wrapText('aaa bbb ccc', 4.8, mono), ['aaa bbb', 'ccc']);
const longText = 'word '.repeat(120).trim(); // 599 chars
for (const paper of ['a4','letter']) {
  const ps = I.pageSize('mini', paper);
  const box = L.pageBoxes('text', ps.widthMm, ps.heightMm).full;
  const rng = L.fullTextRangePt(ps.widthMm);
  const fit = fitText(longText, box, rng.min, rng.max, 1.35, mono);
  assert.ok(fit.fits, `600 chars must fit mini ${paper}: ${fit.sizePt}`);
  console.log(paper, 'mini full text 600 chars fits at', fit.sizePt, 'pt; range', rng);
}

// Model
const z = M.createZine({format:'booklet', pageCount:8, paper:'a4', name:'Test'});
assert.deepEqual([1,2,3,4,5,6,7,8].map(p=>M.pageRole(z,p)), ['cover','photo','text','photo','text','photo','text','back']);
z.pages[1].caption = 'left'; z.pages[2].caption = 'right';
const sw = M.swapLayout(z);
assert.deepEqual([2,3].map(p=>M.pageRole(sw,p)), ['text','photo']);
assert.equal(sw.pages[1].caption, 'right');
console.log('all core tests passed');

// Backgrounds: zine default + page override
{
  const { BACKGROUND, isAllowed } = await import('../app/js/config.js');
  const z = M.createZine({ format: 'mini', pageCount: 8, paper: 'a4', name: 'BG', background: 'squares' });
  assert.equal(M.pageBackground(z, 3).pattern, 'squares');
  z.pages[2].background = 'dots';
  assert.equal(M.pageBackground(z, 3).pattern, 'dots');
  z.pages[3].background = 'none';
  assert.equal(M.pageBackground(z, 4).pattern, 'none');
  assert.equal(M.pageBackground(z, 5).spacingMm, BACKGROUND.defaults.spacingMm);
  assert.ok(M.hasPageOverrides(z));
  const old = { ...z, background: undefined }; // zine saved before backgrounds existed
  assert.equal(M.pageBackground(old, 1).pattern, 'none');
  assert.equal(isAllowed('background.squares', false), true);
  assert.equal(isAllowed('background.dots', false), false);
  assert.equal(isAllowed('background.spacing', true), true);
  console.log('background tests passed');
}
