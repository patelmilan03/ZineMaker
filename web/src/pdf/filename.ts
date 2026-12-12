// PDF file name from the demo's pdf.js: slug of the zine name, paper, and a
// suffix for the fold test sheet.
import type { Zine } from '../core/model.ts';

export function pdfFilename(zine: Pick<Zine, 'name' | 'paper'>, test: boolean): string {
  const base =
    (zine.name || 'zine')
      .toLowerCase()
      .replace(/[^a-z0-9]+/g, '-')
      .replace(/^-+|-+$/g, '')
      .slice(0, 40) || 'zine';
  return `${base}${test ? '-fold-test' : ''}-${zine.paper}.pdf`;
}

/** Zip of page pictures: `<name>-jpeg.zip` or `<name>-png.zip`. */
export function imagesFilename(zine: Pick<Zine, 'name'>, format: 'jpeg' | 'png'): string {
  return pdfFilename({ name: zine.name, paper: 'a4' }, false).replace(/-a4\.pdf$/, `-${format}.zip`);
}
