// Export: paper choice, a preview of the printed sheets, PDF + test sheet.
// Ported from the demo's ui/export.js; the PDF comes from M3's pipeline.
import { h, icon, fab, toast, segmented } from './dom.ts';
import { impose, printInstructions, type Imposition } from '../core/imposition.ts';
import { PAPERS, isProFeature, FREE_EXPORTS_PER_MONTH } from '../core/config.ts';
import { resetDate } from '../core/quota.ts';
import { countExport, exportsLeftThisMonth } from '../app/pro.ts';
import { suppliesFor } from '../core/imposition.ts';
import { formatLabel, pageImageIds, type Zine } from '../core/model.ts';
import { renderPageToCanvas } from '../render/render.ts';
import { peekPreview, preloadPreviews } from '../images/images.ts';
import { pdfFilename, imagesFilename } from '../pdf/filename.ts';

// pdf-lib is about 400 kB, so the PDF builder loads when this screen opens.
const loadPdf = () => import('../pdf/pdf.ts');
import { onExportStep, takeFreeExport, tourExported, finish } from './tour.ts';
import type { App, Params, ScreenApi } from '../app/app.ts';

const fmtSize = (bytes: number) => (bytes > 1e6 ? `${(bytes / 1e6).toFixed(1)} MB` : `${Math.max(1, Math.round(bytes / 1e3))} KB`);

export async function mount(host: HTMLElement, params: Params, app: App): Promise<ScreenApi> {
  const found = app.zine(params.id);
  if (!found) {
    void app.go('home', {}, { replace: true });
    return { destroy() {} };
  }
  let zine: Zine = found;
  let lastResult: { blob: Blob; name: string; test: boolean; kind: 'pdf' | 'jpeg' | 'png'; zipped?: boolean } | null = null;
  let fmt: 'pdf' | 'jpeg' | 'png' = 'pdf';
  let cancelled = false;
  let running = false;
  void loadPdf().catch(() => {}); // warm up while the user reads

  const back = fab('back', 'Back', goBack, 'icon-btn');
  const header = h('header', { class: 'bar' }, back, h('div', { class: 'bar-titles' }, h('h1', { class: 'bar-title', text: 'Export' }), h('p', { class: 'bar-sub', text: zine.name })));

  function goBack(): void {
    if (params.from === 'editor') void app.go('editor', { id: zine.id });
    else if (params.from === 'preview') void app.go('preview', { id: zine.id });
    else void app.go('home', { focusId: zine.id });
  }

  // ------------------------------------------------------------ summary + paper
  const summary = h('p', { class: 'export-summary' });
  const paperChips = Object.values(PAPERS).map((p) => {
    const feature = `paper.${p.key}`;
    const b = h('button', { class: 'chip paper', type: 'button', 'aria-pressed': 'false' }, h('span', { class: 'chip-main', text: p.label }), h('span', { class: 'chip-sub', text: p.detail }));
    if (isProFeature(feature)) b.appendChild(h('span', { class: 'lock-ic' }, icon('lock', 14)));
    b.dataset.paper = p.key;
    b.dataset.feature = feature;
    b.addEventListener('click', async () => {
      if (running) return;
      if (!app.isAllowed(feature)) return app.openUpgrade();
      if (zine.paper === p.key) return;
      zine = { ...zine, paper: p.key, updatedAt: Date.now() };
      await app.saveZine(zine);
      lastResult = null;
      renderResult();
      sync();
    });
    return b;
  });
  const paperNote = h('p', { class: 'note', text: 'Pages change shape slightly between paper sizes; photos keep their framing.' });

  // ------------------------------------------------------------ sheets preview
  const sheetsGrid = h('div', { class: 'sheets-grid' });
  const steps = h('ol', { class: 'print-steps' });
  // Optional: closed by default, so it only shows for people who want it.
  const suppliesList = h('ul', { class: 'supplies-list' });
  const supplies = h('details', { class: 'supplies' }, h('summary', { text: 'What you’ll need (optional)' }), suppliesList);

  // ------------------------------------------------------------ actions
  const exportLabel = h('span', { text: 'Export PDF' });
  const exportBtn = h('button', { class: 'btn primary wide', type: 'button' }, icon('download', 18), exportLabel);
  const fmtSeg = segmented({
    label: 'File type',
    options: [
      { value: 'pdf', label: 'PDF to print' },
      { value: 'jpeg', label: 'JPEG picture' },
      { value: 'png', label: 'PNG picture' },
    ],
    value: 'pdf',
    onChange: (val) => {
      if (running) return;
      fmt = val as typeof fmt;
      fmtSeg.setValue(val);
      syncFormat();
    },
  });
  const fmtNote = h('p', { class: 'note', 'data-testid': 'format-note' });
  function syncFormat(): void {
    exportLabel.textContent = fmt === 'pdf' ? 'Export PDF' : fmt === 'jpeg' ? 'Export JPEG' : 'Export PNG';
    testBtn.hidden = fmt !== 'pdf';
    testNote.hidden = fmt !== 'pdf';
    fmtNote.textContent =
      fmt === 'pdf'
        ? 'Print-ready sheets, folded and cut as shown above.'
        : impose(zine.format, zine.pageCount, zine.paper).sides.length === 1
          ? `The same printable sheet as the PDF, saved as one ${fmt.toUpperCase()} picture.`
          : `The same sheets as the PDF, one ${fmt.toUpperCase()} picture per side, saved together in a zip.`;
  }

  const testBtn = h('button', { class: 'btn secondary wide', type: 'button' }, icon('fold', 18), h('span', { text: 'Print test sheet' }));
  const testNote = h('p', { class: 'note', text: 'The test sheet has big page numbers instead of your content, so you can check the fold order on scrap paper first.' });
  exportBtn.addEventListener('click', () => run(false));
  // Free users see how many PDFs are left this month; hidden for Pro.
  const quotaBox = h('p', { class: 'quota-box', hidden: true, 'aria-live': 'polite' });
  async function syncQuota(): Promise<void> {
    if (app.state.pro) {
      quotaBox.hidden = true;
      return;
    }
    const left = Math.max(0, await exportsLeftThisMonth(FREE_EXPORTS_PER_MONTH));
    if (app.state.pro) return;
    quotaBox.textContent = `${left} ${left === 1 ? 'export' : 'exports'} left this month`;
    quotaBox.hidden = false;
  }
  testBtn.addEventListener('click', () => run(true));
  exportBtn.dataset.tour = 'export-pdf';
  fmtSeg.dataset.tour = 'file-type';
  const result = h('div', { class: 'result', hidden: true, 'aria-live': 'polite' });

  // progress overlay
  const bar = h('div', { class: 'progress-fill' });
  const progLabel = h('p', { class: 'progress-label', text: 'Preparing…' });
  const cancelBtn = h('button', { class: 'btn secondary sm', type: 'button', text: 'Cancel' });
  cancelBtn.addEventListener('click', () => {
    cancelled = true;
    progLabel.textContent = 'Stopping…';
  });
  const progress = h('div', { class: 'progress', role: 'progressbar', 'aria-valuemin': '0', 'aria-valuemax': '100' }, bar);
  const overlay = h(
    'div',
    { class: 'progress-overlay', hidden: true, role: 'alertdialog', 'aria-modal': 'true', 'aria-labelledby': 'prog-title' },
    h(
      'div',
      { class: 'progress-card' },
      h('h2', { id: 'prog-title', text: 'Making your export' }),
      progress,
      progLabel,
      h('p', { class: 'note', text: 'Rendering every page at 300 DPI on this device. Large zines take a few seconds.' }),
      cancelBtn,
    ),
  );

  const body = h(
    'div',
    { class: 'scroll-area' },
    h(
      'div',
      { class: 'col wide' },
      h('section', { class: 'block' }, summary),
      h(
        'section',
        { class: 'block', 'aria-labelledby': 'paper-h2' },
        h('h2', { id: 'paper-h2', text: 'Paper' }),
        h('div', { class: 'chips wrap', role: 'group', 'aria-labelledby': 'paper-h2' }, paperChips),
        paperNote,
      ),
      h('section', { class: 'block', 'aria-labelledby': 'sheets-h' }, h('h2', { id: 'sheets-h', text: 'What prints' }), sheetsGrid),
      h('section', { class: 'block', 'aria-labelledby': 'print-h' }, h('h2', { id: 'print-h', text: 'Printer settings' }), steps, supplies),
      h(
        'section',
        { class: 'block actions-block' },
        quotaBox,
        fmtSeg,
        fmtNote,
        exportBtn,
        testBtn,
        testNote,
        result,
        h('p', { class: 'privacy dark' }, icon('shield', 16), h('span', { text: 'Your export is made on this device. Your photos are never uploaded.' })),
      ),
    ),
  );
  const screen = h('main', { class: 'screen export light-ui' }, header, body, overlay);
  host.appendChild(screen);

  // ------------------------------------------------------------ rendering
  function sync(): void {
    const plan = impose(zine.format, zine.pageCount, zine.paper);
    const sheets = zine.format === 'mini' ? 1 : plan.sides.length / 2;
    summary.textContent = `${formatLabel(zine)} · ${zine.pageCount} pages · ${sheets} ${sheets === 1 ? 'sheet' : 'sheets'}`;
    paperChips.forEach((c) => {
      c.setAttribute('aria-pressed', String(c.dataset.paper === zine.paper));
      c.classList.toggle('locked', !app.isAllowed(c.dataset.feature!));
    });
    void syncQuota();
    steps.textContent = '';
    suppliesList.textContent = '';
    suppliesFor(zine.format).forEach((s) => suppliesList.appendChild(h('li', { text: s })));
    printInstructions(zine.format).steps.forEach((s) => steps.appendChild(h('li', { text: s })));
    if (zine.format === 'mini') steps.appendChild(h('li', { text: 'Cut only the dashed line in the middle, then fold (see How to fold).' }));
    else steps.appendChild(h('li', { text: 'Fold the stack in half and staple twice along the fold.' }));
    const foldLink = h('button', { class: 'link-btn', type: 'button', onClick: () => app.openFoldHelp(zine.format, zine) }, 'How to fold');
    steps.appendChild(h('li', { class: 'plain' }, foldLink));
    drawSheets(plan);
  }

  function drawSheets(plan: Imposition): void {
    sheetsGrid.textContent = '';
    const dpr = Math.min(window.devicePixelRatio || 1, 2);
    const single = plan.sides.length === 1;
    const gw = sheetsGrid.clientWidth || 320;
    const cssW = single ? Math.min(560, gw) : Math.min(340, Math.max(Math.min(220, gw), gw / 2 - 8));
    const k = (cssW * dpr) / plan.sheetWidthMm;
    plan.sides.forEach((side) => {
      const c = document.createElement('canvas');
      c.width = Math.round(plan.sheetWidthMm * k);
      c.height = Math.round(plan.sheetHeightMm * k);
      c.style.width = `${cssW}px`;
      c.style.aspectRatio = `${plan.sheetWidthMm} / ${plan.sheetHeightMm}`;
      c.style.height = 'auto';
      const ctx = c.getContext('2d')!;
      ctx.fillStyle = '#fff';
      ctx.fillRect(0, 0, c.width, c.height);
      side.cells.forEach((cell) => {
        const { canvas } = renderPageToCanvas(zine, cell.page, cell.widthMm * k, {
          target: 'print',
          getImage: peekPreview,
          rotate180: cell.rotation === 180,
        });
        ctx.drawImage(canvas, cell.xMm * k, cell.yMm * k, cell.widthMm * k, cell.heightMm * k);
        // light page edge so the fold positions are visible on screen
        ctx.strokeStyle = 'rgba(80,76,100,0.25)';
        ctx.lineWidth = 1;
        ctx.strokeRect(cell.xMm * k + 0.5, cell.yMm * k + 0.5, cell.widthMm * k - 1, cell.heightMm * k - 1);
        // page number tag
        ctx.save();
        const tag = String(cell.page);
        const fs = Math.max(10, 11 * dpr);
        ctx.font = `800 ${fs}px "Nunito Variable", Nunito, system-ui, sans-serif`;
        const tw = ctx.measureText(tag).width + fs * 0.9;
        const tx = cell.xMm * k + 4 * dpr;
        const ty = cell.rotation === 180 ? (cell.yMm + cell.heightMm) * k - fs * 1.6 - 4 * dpr : cell.yMm * k + 4 * dpr;
        ctx.fillStyle = 'rgba(35,34,43,0.82)';
        ctx.beginPath();
        ctx.roundRect(tx, ty, tw, fs * 1.6, fs * 0.8);
        ctx.fill();
        ctx.fillStyle = '#fff';
        ctx.textBaseline = 'middle';
        ctx.fillText(tag, tx + fs * 0.45, ty + fs * 0.82);
        ctx.restore();
      });
      side.marks.forEach((m) => {
        ctx.save();
        ctx.strokeStyle = '#c8553d';
        ctx.lineWidth = 2 * dpr;
        ctx.setLineDash([6 * dpr, 4 * dpr]);
        ctx.beginPath();
        ctx.moveTo(m.x1Mm * k, m.y1Mm * k);
        ctx.lineTo(m.x2Mm * k, m.y2Mm * k);
        ctx.stroke();
        ctx.restore();
      });
      const cap = zine.format === 'mini' ? 'One side · cut the dashed line' : `Sheet ${side.sheetIndex + 1} · ${side.side === 'front' ? 'front' : 'back'}`;
      sheetsGrid.appendChild(h('figure', { class: 'sheet-fig' }, c, h('figcaption', { text: cap })));
    });
  }

  // ------------------------------------------------------------ export
  async function run(test: boolean): Promise<void> {
    if (running) return;
    // The tour's own export uses no free export, the first time only. On a
    // replay the button just ends the tour (D19).
    let free = false;
    if (!test && onExportStep()) {
      free = await takeFreeExport();
      if (!free) return finish();
    }
    if (!test && !app.state.pro && !free) {
      const left = await exportsLeftThisMonth(FREE_EXPORTS_PER_MONTH);
      if (left <= 0) {
        const back = resetDate(Date.now()).toLocaleDateString(undefined, { day: 'numeric', month: 'long' });
        toast(`You’ve used your ${FREE_EXPORTS_PER_MONTH} free PDFs this month. They come back on ${back}, or unlock Pro.`, 'error');
        return app.openUpgrade();
      }
    }
    running = true;
    cancelled = false;
    overlay.hidden = false;
    bar.style.width = '0%';
    progLabel.textContent = 'Preparing…';
    cancelBtn.disabled = false;
    cancelBtn.focus();
    let pdf: Awaited<ReturnType<typeof loadPdf>> | null = null;
    try {
      pdf = await loadPdf();
      const hooks = {
        isCancelled: () => cancelled,
        onProgress: (f: number, text: string) => {
          const pct = Math.round(f * 100);
          bar.style.width = `${pct}%`;
          progress.setAttribute('aria-valuenow', String(pct));
          if (text && !cancelled) progLabel.textContent = text;
        },
      };
      const kind = test ? 'pdf' : fmt;
      const images = kind === 'pdf' ? null : await pdf.buildImages(zine, kind, hooks);
      const out = images ?? (await pdf.buildPdf(zine, { test, ...hooks }));
      if (!test && !app.state.pro && !free) {
        await countExport();
        void syncQuota();
      }
      const name = kind === 'pdf' ? pdfFilename(zine, test) : imagesFilename(zine, kind, images!.zipped);
      lastResult = { blob: out.blob, name, test, kind, zipped: images?.zipped };
      overlay.hidden = true;
      running = false;
      save(pdf.saveFile);
      if (free) void tourExported();
    } catch (err) {
      overlay.hidden = true;
      running = false;
      if (pdf && err instanceof pdf.ExportCancelled) toast('Export cancelled');
      else {
        console.error(err);
        toast((err as Error)?.message || 'Couldn’t make the export.', 'error');
      }
    }
  }

  let saveFile: ((blob: Blob, name: string) => void) | null = null;
  function save(fn?: (blob: Blob, name: string) => void): void {
    if (fn) saveFile = fn;
    if (!lastResult || !saveFile) return;
    saveFile(lastResult.blob, lastResult.name);
    renderResult();
    toast(lastResult.test ? 'Test sheet saved' : lastResult.kind === 'pdf' ? 'PDF saved' : lastResult.zipped ? 'Pictures saved' : 'Picture saved');
  }

  function renderResult(): void {
    result.textContent = '';
    if (!lastResult) {
      result.hidden = true;
      return;
    }
    result.hidden = false;
    const pictures = `${lastResult.kind.toUpperCase()} ${lastResult.zipped ? 'sheets (zip)' : 'sheet'}`;
    const what = lastResult.test ? 'Fold test sheet' : lastResult.kind === 'pdf' ? 'Print-ready PDF' : pictures;
    const again = h('button', { class: 'btn secondary sm', type: 'button' }, icon('download', 16), h('span', { text: 'Save again' }));
    again.addEventListener('click', () => save());
    result.append(
      h('span', { class: 'result-ic' }, icon('check', 18)),
      h('div', { class: 'result-copy' }, h('strong', { text: `${what} · ${fmtSize(lastResult.blob.size)}` }), h('span', { text: lastResult.name })),
      again,
    );
  }

  await preloadPreviews(zine.pages.flatMap(pageImageIds));
  syncFormat();
  sync();
  let roT: ReturnType<typeof setTimeout> | undefined;
  const ro = new ResizeObserver(() => {
    clearTimeout(roT);
    roT = setTimeout(() => drawSheets(impose(zine.format, zine.pageCount, zine.paper)), 150);
  });
  ro.observe(sheetsGrid);

  return {
    onProChange: sync,
    destroy() {
      cancelled = true;
      clearTimeout(roT);
      ro.disconnect();
    },
  };
}
