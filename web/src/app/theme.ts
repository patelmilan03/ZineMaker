// App colour themes (Penpot page 07). Stored per browser; applied as data-theme on <html>.
export interface Theme {
  id: string;
  name: string;
  swatch: [string, string, string, string]; // paper, primary, secondary, accent
  color: string; // browser chrome colour
}

import { THEMES } from './themes.gen';

export { THEMES };

const KEY = 'zm-theme';

export function currentTheme(): Theme {
  let id = 'lime';
  try {
    id = localStorage.getItem(KEY) || 'lime';
  } catch {
    // private mode: keep the default
  }
  return THEMES.find((t) => t.id === id) ?? THEMES[0]!;
}

export function applyTheme(id: string, save = false): void {
  const t = THEMES.find((x) => x.id === id) ?? THEMES[0]!;
  const root = document.documentElement;
  if (t.id === 'lime') root.removeAttribute('data-theme');
  else root.setAttribute('data-theme', t.id);
  document.querySelector('meta[name=theme-color]')?.setAttribute('content', t.color);
  if (save) {
    try {
      localStorage.setItem(KEY, t.id);
    } catch {
      // not saved; applies for this visit
    }
  }
}
