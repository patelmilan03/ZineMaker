// Takes the pictures that open the front page (public/lay) from the live 3D
// desk. Run it again when the desk's objects, light, first page of paper or
// first camera stops change:
//   npm run dev            (in one terminal)
//   node scripts/desk-pictures.mjs [http://localhost:5173] [day|night]
// The stapler, the mug and the loose photos are cut-outs and are left alone.
import { writeFileSync } from 'node:fs';
import { createRequire } from 'node:module';

const { chromium } = createRequire(import.meta.url)('@playwright/test');
const site = process.argv[2] ?? 'http://localhost:5173';
const modes = process.argv[3] ? [process.argv[3]] : ['day', 'night'];

const browser = await chromium.launch({
  executablePath: process.env.CHROMIUM || undefined,
  args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'],
});
for (const mode of modes) {
  const page = await browser.newPage({ viewport: { width: 1375, height: 828 } });
  page.on('pageerror', (e) => console.error(e.message));
  await page.goto(`${site}/library`);
  const shots = await page.evaluate(async (night) => {
    const { makeDesk } = await import('/src/desk/scene.ts');
    const { heroZine } = await import('/src/art/zines.ts');
    const box = document.createElement('div');
    box.style.cssText = 'position:fixed;inset:0';
    document.body.replaceChildren(box);
    const part = () => document.createElement('div');
    const desk = await new Promise((resolve, reject) => {
      void makeDesk(box, {
        caps: part(), end: part(), zine: heroZine, mine: [], night,
        mat: { day: '#000000', night: '#000000' },
        open() {}, wake() {}, onFail: reject,
        onReady: () => queueMicrotask(() => resolve(made)),
      }).then((d) => (made = d));
      let made;
    });
    desk.later = async () => {};
    const { S: scene, R: renderer } = desk;
    const uniforms = desk.pm.uniforms;
    const at = (x, z) => scene.children.find((o) => !o.isLight && o.position.y > 0 && Math.abs(o.position.x - x) < 0.01 && Math.abs(o.position.z - z) < 0.01);
    // The stapler and the mug are pictures of their own: keep only their shadows.
    for (const tall of [at(2.35, -1.62), at(-4.95, 2.3)]) {
      tall.traverse((m) => {
        if (!m.isMesh) return;
        m.material = m.material.clone();
        m.material.colorWrite = m.material.depthWrite = false;
      });
    }
    const printed = desk.front.map;
    const white = document.createElement('canvas');
    white.width = white.height = 64;
    const ctx = white.getContext('2d');
    ctx.fillStyle = '#fdfcf8';
    ctx.fillRect(0, 0, 64, 64);
    const empty = desk.tex(white);
    const out = {};
    // Pixels per unit, and units from the middle of the sheet to the picture's edges (see camera.ts).
    for (const [name, small, k, left, right, up, down] of [['desk', false, 250, 9, 4.6, 4, 3.4], ['phone', true, 215, 2.75, 2.75, 5.7, 5.4]]) {
      desk.quality(small ? 2 : 0);
      desk.small = small;
      desk.W = small ? 390 : 1375;
      desk.H = small ? 844 : 828;
      desk.mx = desk.my = 0;
      desk.pose(0);
      const blur = uniforms.ap.value;
      const full = desk.dist * 2 * Math.tan((13 * Math.PI) / 180) * k;
      uniforms.vig.value = uniforms.fade.value = 0;
      desk.gobo(0);
      const take = (l, r, u, d) => {
        const w = Math.round((l + r) * k);
        const h = Math.round((u + d) * k);
        desk.cam.aspect = 1;
        desk.cam.setViewOffset(full, full, full / 2 - l * k, full / 2 - u * k, w, h);
        desk.cam.updateProjectionMatrix();
        renderer.setPixelRatio(1);
        renderer.setSize(w, h, false);
        for (const target of [desk.rt, desk.rt2]) target.setSize(w, h);
        uniforms.res.value.set(w, h);
        uniforms.mx.value = 0.013 * full;
        uniforms.ap.value = (blur * full) / h;
        renderer.shadowMap.needsUpdate = true;
        desk.draw();
        return renderer.domElement.toDataURL('image/webp', small ? 0.72 : 0.82).split(',')[1];
      };
      desk.front.map = printed;
      out[name] = take(left, right, up, down);
      desk.front.map = empty;
      out[`${name}-blank`] = take(2.2, 2.2, 1.6, 1.6);
    }
    return out;
  }, mode === 'night');
  for (const [name, data] of Object.entries(shots)) {
    writeFileSync(new URL(`../public/lay/${name}-${mode}.webp`, import.meta.url), Buffer.from(data, 'base64'));
    console.log(`${name}-${mode}.webp`, Math.round((data.length * 0.75) / 1024), 'KB');
  }
  await page.close();
}
await browser.close();
