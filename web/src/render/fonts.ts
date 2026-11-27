// Self-hosted print font (D14c): Courier Prime latin + latin-ext, regular and
// bold, from @fontsource (OFL-1.1). Both subsets keep every character at
// 1228/2048 em, so courierMeasureEm stays exact (D11e, D13f).
import '@fontsource/courier-prime/latin-400.css';
import '@fontsource/courier-prime/latin-700.css';
import '@fontsource/courier-prime/latin-ext-400.css';
import '@fontsource/courier-prime/latin-ext-700.css';
import { TYPE } from '../core/config.ts';

export const FONT_STACK = `"${TYPE.family}", ${TYPE.fallback}`;

/** Wait until the print font can be drawn (canvas won't wait by itself). */
export async function ensureFonts(): Promise<void> {
  try {
    await Promise.all([
      document.fonts.load(`400 20px "${TYPE.family}"`),
      document.fonts.load(`700 20px "${TYPE.family}"`),
    ]);
  } catch {
    // Drawing falls back to Courier New; line breaks don't change (D11e).
  }
}
