// M5 acceptance: the web app's main flows at phone and desktop sizes
// (create, add photo, edit text, undo/redo, reload, preview, export).
// Run by the 'app-phone' and 'app-desktop' projects in playwright.config.ts.
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { expect, test, type Page, type TestInfo } from '@playwright/test';

const repo = fileURLToPath(new URL('../../..', import.meta.url));
const photo = path.join(repo, 'shared', 'test-images', 'portrait.png');

/** Screens for a visual check against zinemaker-handoff/screens/ (SCREENS_DIR=… to keep them). */
async function snap(page: Page, info: TestInfo, name: string): Promise<void> {
  await page.waitForTimeout(400); // let the screen's enter transition finish
  const file = `${info.project.name}-${name}.png`;
  const dir = process.env.SCREENS_DIR;
  const shot = await page.screenshot({ path: dir ? path.join(dir, file) : undefined });
  await info.attach(file, { body: shot, contentType: 'image/png' });
}

// The first-run tour has its own spec (tour.spec.ts).
test.beforeEach(({ context }) => context.addInitScript(() => localStorage.setItem('zm-no-tour', '1')));

function watchErrors(page: Page): string[] {
  const errors: string[] = [];
  page.on('pageerror', (e) => errors.push(String(e)));
  page.on('console', (m) => {
    if (m.type() === 'error') errors.push(m.text());
  });
  return errors;
}

async function openHome(page: Page): Promise<void> {
  await page.goto('/library');
  // First visit seeds three sample zines and centres the middle one.
  await expect(page.locator('#home-title')).toHaveText('Soft Geometry', { timeout: 30_000 });
}

/** Open a spread from the page strip, then select one page on the stage. */
async function selectPage(page: Page, spread: string, p: number): Promise<void> {
  await page.getByRole('button', { name: spread, exact: true }).click();
  await page.locator(`.pg[data-page="${p}"]`).click();
}

/** A tap on a text page's words opens their style view (#122). */
async function tapWords(page: Page, p: number): Promise<void> {
  const box = (await page.locator(`.pg[data-page="${p}"]`).boundingBox())!;
  await page.mouse.click(box.x + box.width / 2, box.y + box.height * 0.8);
  await expect(page.locator('.style-bar')).toBeVisible();
}

test('create, add a photo, edit text, undo/redo, reload, preview, export', async ({ page }, info) => {
  const errors = watchErrors(page);
  await openHome(page);
  await snap(page, info, '01-home');

  // ---------------------------------------------------------------- new zine
  await page.getByRole('button', { name: 'New zine', exact: true }).click();
  await expect(page).toHaveURL(/\/new$/);
  // D13f: characters the print font lacks are left out, with a note.
  await page.locator('#new-name').fill('Test Zine ☕');
  await expect(page.locator('#new-name')).toHaveValue('Test Zine ');
  await expect(page.getByText('can’t be printed with the zine’s typewriter font')).toBeVisible();
  await snap(page, info, '02-new');
  await page.getByRole('button', { name: 'Create mini-zine' }).click();
  await expect(page).toHaveURL(/\/zine\/[^/?]+$/);
  const editorUrl = page.url();
  await expect(page.locator('.save-status')).toHaveText('Saved');
  await page.getByTestId('open-text').click();
  await expect(page.locator('#ctl-title')).toHaveValue('Test Zine');

  // ---------------------------------------------------------------- photo
  const chooser = page.waitForEvent('filechooser');
  await page.locator('.pg[data-page="1"]').click();
  await (await chooser).setFiles(photo);
  await expect(page.getByRole('button', { name: 'Replace photo' })).toBeVisible();
  await page.getByTestId('open-photo').click();
  await expect(page.locator('.dpi-line')).toContainText('Print quality');

  // ---------------------------------------------------------------- text
  await selectPage(page, 'Pages 2–3', 3);
  const caption = page.locator('#ctl-caption');
  await caption.click();
  await page.keyboard.type('Hello zine');
  await expect(caption).toHaveValue('Hello zine');
  await expect(page.locator('.counter')).toHaveText('10 / 140');
  await snap(page, info, '03-editor');

  // ---------------------------------------------------------------- undo / redo (D16b)
  // Typing in one field is one step; then the photo; then nothing.
  const undo = page.getByRole('button', { name: 'Undo', exact: true });
  const redo = page.getByRole('button', { name: 'Redo', exact: true });
  await page.keyboard.press('ControlOrMeta+z');
  await expect(page.locator('#ctl-caption')).toHaveValue('');
  await page.keyboard.press('ControlOrMeta+Shift+z');
  await expect(page.locator('#ctl-caption')).toHaveValue('Hello zine');
  await undo.click();
  await undo.click(); // removes the photo again
  await selectPage(page, 'Front cover', 1);
  await expect(page.getByRole('button', { name: 'Add photo' })).toBeVisible();
  await redo.click();
  await redo.click();
  await expect(redo).toBeDisabled();
  await expect(page.getByRole('button', { name: 'Replace photo' })).toBeVisible();

  // ---------------------------------------------------------------- autosave + reload
  await expect(page.locator('.save-status')).toHaveText('Saved');
  await page.reload();
  await expect(page).toHaveURL(editorUrl);
  await expect(page.getByRole('button', { name: 'Replace photo' })).toBeVisible({ timeout: 15_000 });
  await selectPage(page, 'Pages 2–3', 3);
  await expect(page.locator('#ctl-caption')).toHaveValue('Hello zine');

  // ---------------------------------------------------------------- preview
  await page.getByRole('button', { name: /^3D/ }).click();
  await expect(page).toHaveURL(/\/preview\?page=3&from=editor$/);
  const label = page.locator('.screen.preview .bar-sub');
  await expect(label).toHaveText('Pages 2–3 of 8');
  await page.getByRole('button', { name: 'Next page' }).click();
  await expect(label).toHaveText('Pages 4–5 of 8');
  await snap(page, info, '04-preview');

  // ---------------------------------------------------------------- fold tutorial (three.js)
  await page.getByRole('button', { name: 'How to fold' }).click();
  await expect(page.locator('.f3-chip')).toHaveText(/Step \d of 7/, { timeout: 20_000 });
  await snap(page, info, '06-fold-tutorial');
  await page.keyboard.press('Escape');
  await expect(page.locator('.backdrop')).toHaveCount(0);

  // ---------------------------------------------------------------- export
  await page.getByRole('button', { name: 'Export PDF' }).click();
  await expect(page).toHaveURL(/\/export\?from=preview$/);
  await expect(page.locator('.sheet-fig')).toHaveCount(1);
  await snap(page, info, '05-export');
  const download = page.waitForEvent('download');
  await page.getByRole('button', { name: 'Export PDF' }).click();
  const file = await download;
  expect(file.suggestedFilename()).toMatch(/\.pdf$/);
  const saved = info.outputPath(file.suggestedFilename());
  await file.saveAs(saved);
  const head = fs.readFileSync(saved).subarray(0, 5).toString('latin1');
  expect(head).toBe('%PDF-');
  expect(fs.statSync(saved).size).toBeGreaterThan(50_000);
  await expect(page.locator('.result')).toContainText('Print-ready PDF');

  // ---------------------------------------------------------------- browser Back
  await page.goBack();
  await expect(page).toHaveURL(/\/preview/);
  await page.goBack();
  await expect(page).toHaveURL(editorUrl);

  expect(errors).toEqual([]);
});

test('a browser that refuses to store Blobs (Safari in a private window) still keeps photos', async ({ page }) => {
  const errors = watchErrors(page);
  await page.addInitScript(() => {
    const put = IDBObjectStore.prototype.put;
    IDBObjectStore.prototype.put = function (value: Record<string, unknown>, key?: IDBValidKey) {
      if (Object.values(value).some((v) => v instanceof Blob)) throw new DOMException('Error preparing Blob/File data to be stored in object store', 'UnknownError');
      return key === undefined ? put.call(this, value) : put.call(this, value, key);
    };
  });
  await openHome(page); // the samples' photos were stored
  await page.getByRole('button', { name: 'New zine', exact: true }).click();
  await page.getByRole('button', { name: 'Create mini-zine' }).click();
  const chooser = page.waitForEvent('filechooser');
  await page.locator('.pg[data-page="1"]').click();
  await (await chooser).setFiles(photo);
  await expect(page.getByRole('button', { name: 'Replace photo' })).toBeVisible();
  await expect(page.locator('.save-status')).toHaveText('Saved');
  await page.reload();
  await expect(page.getByRole('button', { name: 'Replace photo' })).toBeVisible({ timeout: 15_000 });
  await page.getByRole('button', { name: 'Export', exact: true }).click();
  const download = page.waitForEvent('download');
  await page.getByRole('button', { name: 'Export PDF' }).click();
  expect(fs.statSync(await (await download).path()).size).toBeGreaterThan(50_000);
  expect(errors).toEqual([]);
});

test('library: open a sample, rename it, duplicate it', async ({ page }) => {
  const errors = watchErrors(page);
  await openHome(page);
  await page.getByRole('button', { name: 'More', exact: true }).click();
  await page.getByRole('button', { name: /Rename/ }).click();
  await page.getByLabel('Name in your library').fill('Renamed Zine');
  await page.getByRole('button', { name: 'Save' }).click();
  await expect(page.locator('#home-title')).toHaveText('Renamed Zine');
  await page.getByRole('button', { name: 'More', exact: true }).click();
  await page.getByRole('button', { name: /Duplicate/ }).click();
  await expect(page.locator('#home-title')).toHaveText('Renamed Zine copy');
  await page.reload();
  await expect(page.locator('.zine3d')).toHaveCount(4, { timeout: 15_000 });
  expect(errors).toEqual([]);
});

test('a zine keeps its format; a booklet can change its number of pages, with undo (#282)', async ({ page }) => {
  const errors = watchErrors(page);
  await openHome(page);
  // Soft Geometry is a mini-zine: nothing to change.
  await page.getByRole('button', { name: 'More', exact: true }).click();
  await expect(page.getByRole('button', { name: /Rename/ })).toBeVisible();
  await expect(page.getByRole('button', { name: /Change format|Number of pages/ })).toHaveCount(0);
  await page.keyboard.press('Escape');
  await expect(page.locator('.sheet')).toHaveCount(0);
  // Night Walks is a booklet of twelve pages.
  await page.getByRole('button', { name: 'Previous zine' }).click();
  await expect(page.locator('#home-title')).toHaveText('Night Walks');
  await page.getByRole('button', { name: 'More', exact: true }).click();
  await page.getByRole('button', { name: /Number of pages/ }).click();
  await expect(page.locator('.sheet [data-format]')).toHaveCount(0);
  await page.locator('.sheet [data-n="8"]').click();
  await page.getByTestId('apply-pages').click();
  // Twelve pages into eight: it asks before the extra ones go.
  await page.getByRole('button', { name: 'Remove and change' }).click();
  await expect(page.locator('.home-meta')).toContainText('8 pages · Booklet · A4');
  // Editor: the format is only shown; the page count changes and undoes.
  await page.getByRole('button', { name: 'Edit', exact: true }).click();
  await expect(page.locator('.save-status')).toHaveText('Saved');
  await page.getByTestId('open-zine').click();
  await expect(page.getByTestId('format-label')).toHaveText('Booklet · A4');
  await expect(page.locator('.panel button', { hasText: 'Format' })).toHaveCount(0);
  await page.getByTestId('open-pages').click();
  await page.locator('.sheet [data-n="16"]').click();
  await page.getByTestId('apply-pages').click();
  await expect(page.getByTestId('open-pages')).toContainText('16 pages');
  await page.getByRole('button', { name: 'Undo', exact: true }).click();
  await expect(page.getByTestId('open-pages')).toContainText('8 pages');
  expect(errors).toEqual([]);
});

test('a link to a missing zine goes to the library', async ({ page }) => {
  await page.goto('/zine/does-not-exist/export');
  await expect(page).toHaveURL(/\/library$/, { timeout: 30_000 });
  await expect(page.locator('#home-title')).toBeVisible();
});

test('standalone fold tutorial bundle (D4c) reports ready and steps', async ({ page }) => {
  const errors = watchErrors(page);
  await page.goto('/tutorial.html');
  await page.waitForFunction(() => Boolean((window as unknown as { zmTutorial?: unknown }).zmTutorial));
  await page.evaluate(async () => {
    const page = (n: number, numbers: boolean) => {
      const c = document.createElement('canvas');
      c.width = 210;
      c.height = 297;
      const ctx = c.getContext('2d')!;
      ctx.fillStyle = numbers ? '#fff' : `hsl(${n * 40}, 60%, 70%)`;
      ctx.fillRect(0, 0, c.width, c.height);
      ctx.fillStyle = '#000';
      ctx.font = '120px sans-serif';
      ctx.fillText(String(n), 70, 190);
      return c.toDataURL('image/png');
    };
    const nums = [1, 2, 3, 4, 5, 6, 7, 8];
    const w = window as unknown as { zmTutorial: { start: (o: unknown) => Promise<void> } };
    await w.zmTutorial.start({
      pageWidthMm: 74.25,
      pageHeightMm: 105,
      filledPages: 8,
      pages: { yours: nums.map((n) => page(n, false)), numbers: nums.map((n) => page(n, true)) },
    });
  });
  await expect(page.locator('.f3-chip')).toHaveText(/Step 1 of 7/, { timeout: 20_000 });
  const log = await page.evaluate(() => (window as unknown as { zmTutorialLog: unknown[] }).zmTutorialLog);
  expect(log).toContainEqual({ type: 'ready' });
  expect(log).toContainEqual({ type: 'step', index: 0 });
  // One button goes from step to step; after the last it leaves.
  for (let n = 2; n <= 7; n++) {
    await page.getByRole('button', { name: 'Next fold' }).click();
    await expect(page.locator('.f3-chip')).toHaveText(`Step ${n} of 7`);
  }
  await page.getByRole('button', { name: 'Back', exact: true }).click();
  await expect(page.locator('.f3-chip')).toHaveText('Step 6 of 7');
  await page.getByRole('button', { name: 'Step 7: Fold it flat' }).click();
  await page.getByRole('button', { name: 'That was the last one' }).click();
  const after = await page.evaluate(() => (window as unknown as { zmTutorialLog: unknown[] }).zmTutorialLog);
  expect(after).toContainEqual({ type: 'close' });
  expect(errors).toEqual([]);
});

test('rich text: bold a word, align, pick a font; every font is free; fonts measure like the tables', async ({ page }) => {
  const errors = watchErrors(page);
  await openHome(page);
  await page.getByRole('button', { name: 'New zine', exact: true }).click();
  await page.getByRole('button', { name: 'Create mini-zine' }).click();
  await expect(page.locator('.save-status')).toHaveText('Saved');
  await selectPage(page, 'Pages 2–3', 3);
  const caption = page.locator('#ctl-caption');
  await caption.click();
  await page.keyboard.type('Hello zine');
  await tapWords(page, 3);
  await caption.evaluate((el: HTMLTextAreaElement) => el.setSelectionRange(2, 2));
  const bar = page.locator('.style-bar');
  await bar.getByRole('button', { name: 'Bold' }).click();
  await expect(bar.getByRole('button', { name: 'Bold' })).toHaveAttribute('aria-pressed', 'true');
  await bar.getByRole('radio', { name: 'Right' }).click();
  await bar.getByRole('button', { name: 'Serif', exact: true }).click();
  // Characters still count as plain text.
  await expect(page.locator('.counter')).toHaveText('10 / 140');
  // Every font is free: the handwritten one is applied with no sheet.
  await bar.getByRole('button', { name: 'Handwritten' }).click();
  await expect(bar.locator('[data-font="hand"]')).toHaveAttribute('aria-pressed', 'true');
  await expect(page.locator('.sheet')).toHaveCount(0);
  await expect(page.locator('.save-status')).toHaveText('Saved');
  await page.reload();
  await selectPage(page, 'Pages 2–3', 3);
  await tapWords(page, 3);
  await expect(page.locator('.style-bar [data-font="hand"]')).toHaveAttribute('aria-pressed', 'true');
  await expect(page.locator('.style-bar').getByRole('radio', { name: 'Right' })).toHaveAttribute('aria-checked', 'true');

  // The browser draws each bundled font as wide as the shared advance tables say.
  const { FONTS, FONT_IDS } = await import('../../src/core/config.ts');
  const { fontCharEm } = await import('../../src/core/richtext.ts');
  const sample = 'Zines, folded by hand.';
  for (const id of FONT_IDS) {
    const f = FONTS[id];
    for (const bold of [false, true]) {
      const w = await page.evaluate(
        async ({ css, text }) => {
          await document.fonts.load(css, text);
          const ctx = document.createElement('canvas').getContext('2d')!;
          ctx.font = css;
          ctx.fontKerning = 'none';
          return ctx.measureText(text).width;
        },
        { css: `${bold ? f.bold : f.regular} 100px "${f.family}"`, text: sample },
      );
      const em = [...sample].reduce((s, ch) => s + fontCharEm(id, bold, ch.codePointAt(0)!), 0);
      expect(Math.abs(w - em * 100), `${id} bold=${bold}`).toBeLessThan(1);
    }
  }
  expect(errors).toEqual([]);
});

test('front page: a still picture without a graphics chip, then opens the app', async ({ page }) => {
  const errors = watchErrors(page);
  await page.goto('/');
  await expect(page.getByRole('heading', { level: 1 })).toHaveText(/Make a zine\s*out of one\s*sheet of paper/);
  // The picture of the desk is there at once, with or without a graphics chip.
  await expect(page.locator('.lp-lay.in img').first()).toBeVisible();
  // The samples wait until the app opens, so a first visit doesn't wait for them.
  await expect(page.locator('.boot')).toHaveCount(0);
  const foot = page.locator('.lp-foot');
  await expect(foot.getByRole('link', { name: 'Privacy policy' })).toHaveAttribute('href', '/privacy');
  await expect(foot.getByRole('link', { name: 'Terms of use' })).toHaveAttribute('href', '/terms');
  await page.getByRole('button', { name: 'Privacy' }).click();
  await expect(page.locator('.sheet')).toContainText('never uploaded');
  await page.getByRole('button', { name: 'Close' }).click();
  // With no scene to play, the hero's button goes to the steps.
  await page.getByRole('button', { name: 'See how a zine is made' }).click();
  await expect(page.getByRole('heading', { name: 'How it works' })).toBeInViewport();
  await page.locator('.landing').evaluate((el) => el.scrollTo({ top: 0 }));
  await page.getByRole('button', { name: 'Open the app' }).first().click();
  await expect(page).toHaveURL(/\/library$/);
  await expect(page.locator('.zine3d')).toHaveCount(3, { timeout: 30_000 });
  expect(errors).toEqual([]);
});

test('front page: the menu bar leaves on the way down and returns on the way up', async ({ page }) => {
  await page.goto('/');
  const bar = page.locator('.lp-bar');
  await expect(bar).toHaveAttribute('data-state', 'top');
  const scrollBy = (by: number) => page.locator('.landing').evaluate((el, n) => el.scrollBy({ top: n }), by);
  await scrollBy(900);
  await expect(bar).toHaveAttribute('data-state', 'away');
  await scrollBy(-80);
  await expect(bar).toHaveAttribute('data-state', 'paper');
  await scrollBy(-2000);
  await expect(bar).toHaveAttribute('data-state', 'top');
});

test('front page: the scene plays by itself until the visitor takes over', async ({ page }) => {
  // Say there is a graphics chip, but keep the 3D scene from arriving: the page then waits for it.
  await page.addInitScript(() => {
    const canvas = HTMLCanvasElement.prototype;
    const context = canvas.getContext as (this: HTMLCanvasElement, ...a: unknown[]) => unknown;
    const gl = { getExtension: () => null, getParameter: () => 'Test GPU', RENDERER: 0 };
    canvas.getContext = function (this: HTMLCanvasElement, type: string, o?: object) {
      return type === 'webgl2' ? gl : context.call(this, type, o);
    } as typeof canvas.getContext;
  });
  await page.route(/\/scene[^/]*\.(ts|js)/, () => {});
  await page.goto('/');
  await expect(page.locator('.lp-lay.in')).toHaveCount(1);
  const top = () => page.locator('.landing').evaluate((el) => el.scrollTop);
  const isStill = async () => {
    const at = await top();
    await page.waitForTimeout(300);
    expect(await top()).toBe(at);
  };
  const watch = page.getByRole('button', { name: 'See how a zine is made' });
  await isStill();
  await watch.click();
  await expect.poll(top).toBeGreaterThan(60);
  await page.keyboard.press('Shift');
  await isStill();
  // From the keyboard, the same button starts it and stops it.
  const before = await top();
  await watch.focus();
  await page.keyboard.press('Enter');
  await expect.poll(top).toBeGreaterThan(before + 60);
  await page.keyboard.press('Enter');
  await isStill();
  // It waits where the pictures end, rather than playing on without the scene.
  await page.locator('.landing').evaluate((el) => el.scrollTo({ top: 3.3 * el.clientHeight }));
  await watch.evaluate((el: HTMLElement) => el.click());
  await expect(page.locator('.lp-desk.late')).toHaveCount(1, { timeout: 15_000 });
  await isStill();
});

test('front page: the 3D desk loads', async ({ page }, info) => {
  test.skip(info.project.name !== 'app-prod', 'slow without a graphics chip, so once, on the real build');
  test.setTimeout(240_000);
  // Test machines have no graphics chip: say there is one, so the page draws 3D on the processor.
  await page.addInitScript(() => {
    const canvas = HTMLCanvasElement.prototype;
    const context = canvas.getContext as (this: HTMLCanvasElement, ...a: unknown[]) => unknown;
    canvas.getContext = function (this: HTMLCanvasElement, type: string, o?: object) {
      return context.call(this, type, o && { ...o, failIfMajorPerformanceCaveat: false });
    } as typeof canvas.getContext;
    const gl = WebGL2RenderingContext.prototype;
    const parameter = gl.getParameter;
    gl.getParameter = function (id) {
      return id === 0x9246 || id === gl.RENDERER ? 'Test GPU' : parameter.call(this, id);
    };
  });
  const errors = watchErrors(page);
  await page.goto('/');
  await expect(page.locator('.lp-lay.in')).toHaveCount(1);
  const scrollTo = (screens: number) => page.locator('.landing').evaluate((el, n) => el.scrollTo({ top: n * el.clientHeight }), screens);
  await scrollTo(1.1);
  await expect(page.locator('.dcap.photo.on')).toHaveText(/Pick eight photos/);
  // The 3D desk takes over from the picture once the photos have landed.
  await scrollTo(3.4);
  await expect(page.locator('.lp-desk.live')).toHaveCount(1, { timeout: 200_000 });
  await expect(page.locator('.lp-track.flat')).toHaveCount(0);
  expect(errors).toEqual([]);
});

test('starters: a filled accordion that opens out in the preview', async ({ page }) => {
  const errors = watchErrors(page);
  await openHome(page);
  await page.getByRole('button', { name: 'New zine', exact: true }).click();
  await page.locator('[data-start="travel"]').click();
  await page.locator('[data-format="accordion"]').click();
  await page.getByRole('button', { name: 'Create accordion' }).click();
  await expect(page.locator('.save-status')).toHaveText('Saved', { timeout: 30_000 });
  await expect(page.getByLabel('Zine name')).toHaveValue('Three Days Away');
  await page.getByRole('button', { name: /^3D/ }).click();
  await expect(page.locator('.st-panel')).toHaveCount(8);
  await page.getByRole('button', { name: 'Open it out' }).click();
  await expect(page.locator('.bar-sub')).toContainText('Opening out');
  expect(errors).toEqual([]);
});

test('themes: a mat and night mode stay after a reload', async ({ page }) => {
  await openHome(page);
  await page.getByRole('button', { name: 'Menu', exact: true }).click();
  await page.locator('[data-theme-id="tangerine"]').click();
  await page.getByRole('radio', { name: 'Night' }).click();
  await page.reload();
  await expect(page.locator('html')).toHaveAttribute('data-theme', 'tangerine');
  await expect(page.locator('html')).toHaveAttribute('data-mode', 'night');
});

test('the library fits the window without scrolling, and the menu shows the app version', async ({ page }) => {
  await page.goto('/library');
  await expect(page.locator('#home-title')).toHaveText('Soft Geometry', { timeout: 30_000 });
  const extra = () => page.locator('.scroll-area').evaluate((el) => el.scrollHeight - el.clientHeight);
  await expect.poll(extra).toBe(0);
  if (page.viewportSize()!.width > 1000) {
    await page.setViewportSize({ width: 1366, height: 650 }); // a small laptop
    await expect.poll(extra).toBe(0);
  }
  const version = /^version:\s*([^\s+]+)/m.exec(fs.readFileSync(path.join(repo, 'app', 'pubspec.yaml'), 'utf8'))![1]!;
  await page.getByRole('button', { name: 'Menu', exact: true }).click();
  await expect(page.locator('p.version').last()).toHaveText(`AmaaZine · ${version}`);
});
