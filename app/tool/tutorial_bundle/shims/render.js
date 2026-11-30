// The app renders the pages (Flutter renderer) and sends them as images; this
// stands in for the demo's renderPageToCanvas by drawing those images.
let pages = { yours: [], numbers: [] };

export function setPages(p) {
  pages = p;
}

export function renderPageToCanvas(zine, pageNumber, widthPx, opts = {}) {
  const img = (opts.test ? pages.numbers : pages.yours)[pageNumber - 1];
  const canvas = document.createElement('canvas');
  canvas.width = Math.round(widthPx);
  canvas.height = Math.round((widthPx * zine.pageHeightMm) / zine.pageWidthMm);
  const ctx = canvas.getContext('2d');
  ctx.fillStyle = '#ffffff';
  ctx.fillRect(0, 0, canvas.width, canvas.height);
  if (img) ctx.drawImage(img, 0, 0, canvas.width, canvas.height);
  return { canvas, info: {} };
}
