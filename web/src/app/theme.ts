// App colour themes (Penpot page 07). Stored per browser; applied as data-theme on <html>.
export interface Theme {
  id: string;
  name: string;
  swatch: [string, string, string, string]; // paper, primary, secondary, accent
  color: string; // browser chrome colour
}

export const THEMES: readonly Theme[] = [
  { id: 'lime', name: 'Loud lime', swatch: ['#f8f6f1', '#c8f031', '#ff4fa3', '#ff8a3d'], color: '#f8f6f1' },
  { id: 'bubblegum', name: 'Bubblegum', swatch: ['#f8f6f1', '#ff4fa3', '#c8f031', '#ff8a3d'], color: '#f8f6f1' },
  { id: 'tangerine', name: 'Tangerine', swatch: ['#f8f6f1', '#ff8a3d', '#ff4fa3', '#c8f031'], color: '#f8f6f1' },
  { id: 'midnight', name: 'Midnight ink', swatch: ['#f8f6f1', '#292572', '#c8f031', '#ff4fa3'], color: '#f8f6f1' },
  { id: 'dark', name: 'Dark', swatch: ['#13111c', '#a78bfa', '#f9a8d4', '#2a2640'], color: '#13111c' },
  { id: 'minimal', name: 'Minimal', swatch: ['#f8f6f1', '#1b1464', '#ffffff', '#d81b7e'], color: '#f8f6f1' },
  { id: 'pastel', name: 'Pastel', swatch: ['#f8f6f1', '#ffdbbb', '#baddff', '#bafff5'], color: '#f8f6f1' },
  { id: 'cotton', name: 'Cotton candy skies', swatch: ['#f8f6f1', '#b298e7', '#f5b8d5', '#b8e3e9'], color: '#f8f6f1' },
];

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
