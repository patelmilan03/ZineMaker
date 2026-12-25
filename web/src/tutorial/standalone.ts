// Standalone fold tutorial for the Android app's WebView (D4c).
// Built as tutorial.html. Interface agreed with M6 (docs/fold-tutorial-bundle.md):
//   in:  window.zmTutorial.start({ pageWidthMm, pageHeightMm, filledPages,
//                                  pages: { yours: [8 data URLs], numbers: [8 data URLs] } })
//        Pages are plain renders of pages 1..8 in page order; the cut line is drawn here.
//        window.zmTutorial.step(1 | -1): what the next and back buttons do
//   out: JSON strings to window.ZmTutorial.postMessage (if that channel exists):
//        {type:'ready'} {type:'step',index} {type:'fallback',reason} {type:'close'} {type:'pictures'}
import '@fontsource-variable/anek-latin/wdth.css';
import '../styles/app.css';
import { h } from '../ui/dom.ts';
import { foldHeader, mountFoldTutorial, type FoldTutorial, type TutorialMode } from './scene.ts';

export interface StartOptions {
  pageWidthMm: number;
  pageHeightMm: number;
  filledPages: number;
  pages: Record<TutorialMode, string[]>;
}

type Message = { type: 'ready' } | { type: 'step'; index: number } | { type: 'fallback'; reason: string } | { type: 'close' } | { type: 'pictures' };

declare global {
  interface Window {
    zmTutorial: { start: (o: StartOptions) => Promise<void>; step: (dir: number) => void };
    ZmTutorial?: { postMessage: (msg: string) => void };
    /** Every message sent, for tests and debugging. */
    zmTutorialLog?: Message[];
  }
}

function send(msg: Message): void {
  (window.zmTutorialLog ||= []).push(msg);
  try {
    window.ZmTutorial?.postMessage(JSON.stringify(msg));
  } catch (e) {
    console.warn('[tutorial] channel failed', e);
  }
}

function loadImage(src: string): Promise<HTMLImageElement> {
  return new Promise((resolve, reject) => {
    const img = new Image();
    img.onload = () => resolve(img);
    img.onerror = () => reject(new Error('page image failed to load'));
    img.src = src;
  });
}

let current: FoldTutorial | null = null;

async function start(o: StartOptions): Promise<void> {
  current?.destroy();
  current = null;
  const root = document.getElementById('tutorial')!;
  root.textContent = '';
  let pages: Record<TutorialMode, HTMLImageElement[]>;
  try {
    pages = {
      yours: await Promise.all(o.pages.yours.map(loadImage)),
      numbers: await Promise.all(o.pages.numbers.map(loadImage)),
    };
  } catch (e) {
    send({ type: 'fallback', reason: (e as Error).message });
    return;
  }
  const close = () => send({ type: 'close' });
  const head = foldHeader(close);
  const body = h('div', { class: 'f3-body' });
  root.append(head.el, body);
  current = mountFoldTutorial(body, {
    pageWidthMm: o.pageWidthMm,
    pageHeightMm: o.pageHeightMm,
    pages,
    initialMode: o.filledPages >= 3 ? 'yours' : 'numbers',
    again: head.again,
    onDone: close,
    onStep: (index) => send({ type: 'step', index }),
    onFallback: (reason) => send({ type: 'fallback', reason }),
    onPictures: () => send({ type: 'pictures' }),
  });
  if (current) send({ type: 'ready' });
}

window.zmTutorial = { start, step: (dir) => current?.step(dir) };
