// The fold tutorial inside the web app: a sheet with the 3D scene, fed with
// pages drawn by our renderer. Loaded on demand (three.js is a separate chunk).
import { h, openSheet } from '../ui/dom.ts';
import { renderPageToCanvas } from '../render/render.ts';
import { peekPreview, preloadPreviews } from '../images/images.ts';
import { zinePageSize, filledPageCount, pageImageIds, type Zine } from '../core/model.ts';
import { mountFoldTutorial, type FoldTutorial, type TutorialMode } from './scene.ts';
import type { App } from '../app/app.ts';

const PAGES = [1, 2, 3, 4, 5, 6, 7, 8];

export async function openFoldTutorial(app: App, zine: Zine): Promise<void> {
  let tutorial: FoldTutorial | null = null;
  const body = h('div', { class: 'f3-body' });
  const loading = h('div', { class: 'f3-stage' }, h('div', { class: 'f3-loading' }, h('span', { class: 'spinner' }), h('span', { text: 'Loading 3D…' })));
  body.appendChild(loading);
  const sheet = openSheet({
    title: 'How to fold a mini-zine',
    className: 'fold3d',
    body,
    onClose: () => tutorial?.destroy(),
  });

  await preloadPreviews(zine.pages.flatMap(pageImageIds));
  if (!sheet.el.isConnected) return; // closed while loading
  const draw = (test: boolean) => PAGES.map((p) => renderPageToCanvas(zine, p, 420, { target: 'print', getImage: peekPreview, test }).canvas);
  const { widthMm, heightMm } = zinePageSize(zine);
  const initialMode: TutorialMode = filledPageCount(zine) >= 3 ? 'yours' : 'numbers';
  loading.remove();
  // The table is the theme's cutting mat.
  const style = getComputedStyle(document.documentElement);
  const colour = (token: string) => style.getPropertyValue(token).trim();
  tutorial = mountFoldTutorial(body, {
    table: { top: colour('--mat'), edge: colour('--mat-deep') },
    pageWidthMm: widthMm,
    pageHeightMm: heightMm,
    pages: { yours: draw(false), numbers: draw(true) },
    initialMode,
    onFallback: (reason) => {
      sheet.close();
      app.openFoldSteps2D('mini', `${reason} Here are the steps as pictures.`);
    },
    onPictures: () => {
      sheet.close();
      app.openFoldSteps2D('mini');
    },
  });
}
