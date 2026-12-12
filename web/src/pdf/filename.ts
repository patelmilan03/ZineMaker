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

/**
 * Sheet pictures: one side saves as `<name>-<paper>.jpg` / `.png`; several
 * sides go in `<name>-<paper>-jpeg.zip` / `-png.zip`.
 */
export function imagesFilename(zine: Pick<Zine, 'name' | 'paper'>, format: 'jpeg' | 'png', zipped: boolean): string {
  return pdfFilename(zine, false).replace(/\.pdf$/, zipped ? `-${format}.zip` : format === 'jpeg' ? '.jpg' : '.png');
}
