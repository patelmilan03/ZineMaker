// App colour themes: nine cutting mats. Stored per browser; applied as
// data-theme and data-mode on <html>. Night follows the device unless the
// visitor picks day or night.
export interface Theme {
  id: string;
  name: string;
  dark: boolean; // dark sheets too, whatever the mode
  swatch: [string, string, string, string]; // mat, sheet, primary, secondary
  day: string; // the mat's colour, also used for the browser chrome
  night: string;
}

export type Mode = 'auto' | 'day' | 'night';

import { THEMES } from './themes.gen';

export { THEMES };

const KEY = 'zm-theme';
const MODE_KEY = 'zm-mode';
const DEFAULT = THEMES[0]!;
const device = window.matchMedia('(prefers-color-scheme: dark)');
const listeners = new Set<() => void>();

function read(key: string): string | null {
  try {
    return localStorage.getItem(key);
  } catch {
    return null; // private mode: keep the default
  }
}

function write(key: string, value: string): void {
  try {
    localStorage.setItem(key, value);
  } catch {
    // not saved; applies for this visit
  }
}

let theme = THEMES.find((t) => t.id === read(KEY)) ?? DEFAULT;
const savedMode = read(MODE_KEY);
let mode: Mode = savedMode === 'day' || savedMode === 'night' ? savedMode : 'auto';

export const currentTheme = (): Theme => theme;
export const currentMode = (): Mode => mode;
export const isNight = (): boolean => (mode === 'auto' ? device.matches : mode === 'night');

/** Runs after every change of theme, mode or device setting. Returns the way to stop listening. */
export function onThemeChange(fn: () => void): () => void {
  listeners.add(fn);
  return () => listeners.delete(fn);
}

function paint(): void {
  const root = document.documentElement;
  if (theme === DEFAULT) root.removeAttribute('data-theme');
  else root.setAttribute('data-theme', theme.id);
  root.setAttribute('data-mode', isNight() ? 'night' : 'day');
  document.querySelector('meta[name=theme-color]')?.setAttribute('content', isNight() ? theme.night : theme.day);
  for (const fn of listeners) fn();
}

export function applyTheme(id: string, save = false): void {
  theme = THEMES.find((t) => t.id === id) ?? DEFAULT;
  if (save) write(KEY, theme.id);
  paint();
}

export function applyMode(next: Mode): void {
  mode = next;
  write(MODE_KEY, next);
  paint();
}

device.addEventListener('change', () => {
  if (mode === 'auto') paint();
});
