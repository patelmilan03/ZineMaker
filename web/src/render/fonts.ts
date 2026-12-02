// Self-hosted print font (D14c): Courier Prime latin + latin-ext, regular and
// bold, from @fontsource (OFL-1.1). Both subsets keep every character at
// 1228/2048 em, so courierMeasureEm stays exact (D11e, D13f).
import '@fontsource/courier-prime/latin-400.css';
import '@fontsource/courier-prime/latin-700.css';
import '@fontsource/courier-prime/latin-ext-400.css';
import '@fontsource/courier-prime/latin-ext-700.css';
// Text-block fonts (all OFL-1.1, @fontsource 5.3.0, latin + latin-ext),
// the same files app/tool/make_text_fonts.py turns into the app's TTFs.
import '@fontsource/inter/latin-400.css';
import '@fontsource/inter/latin-700.css';
import '@fontsource/inter/latin-ext-400.css';
import '@fontsource/inter/latin-ext-700.css';
import '@fontsource/lora/latin-400.css';
import '@fontsource/lora/latin-700.css';
import '@fontsource/lora/latin-ext-400.css';
import '@fontsource/lora/latin-ext-700.css';
import '@fontsource/caveat/latin-400.css';
import '@fontsource/caveat/latin-700.css';
import '@fontsource/caveat/latin-ext-400.css';
import '@fontsource/caveat/latin-ext-700.css';
import '@fontsource/playfair-display/latin-700.css';
import '@fontsource/playfair-display/latin-900.css';
import '@fontsource/playfair-display/latin-ext-700.css';
import '@fontsource/playfair-display/latin-ext-900.css';
import '@fontsource/oswald/latin-400.css';
import '@fontsource/oswald/latin-700.css';
import '@fontsource/oswald/latin-ext-400.css';
import '@fontsource/oswald/latin-ext-700.css';
import { TYPE, FONTS, FONT_IDS } from '../core/config.ts';

export const FONT_STACK = `"${TYPE.family}", ${TYPE.fallback}`;

/** Wait until the print font can be drawn (canvas won't wait by itself). */
export async function ensureFonts(): Promise<void> {
  try {
    await Promise.all([
      document.fonts.load(`400 20px "${TYPE.family}"`),
      document.fonts.load(`700 20px "${TYPE.family}"`),
      ...FONT_IDS.filter((id) => id !== 'mono').flatMap((id) => {
        const f = FONTS[id];
        return [document.fonts.load(`${f.regular} 20px "${f.family}"`), document.fonts.load(`${f.bold} 20px "${f.family}"`)];
      }),
    ]);
  } catch {
    // Drawing falls back to Courier New; line breaks don't change (D11e).
  }
}
