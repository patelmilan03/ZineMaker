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
let deep = false; // the front page asks for the deep version of a light mat
export const wantsNight = (): boolean => (mode === 'auto' ? device.matches : mode === 'night');
export const isNight = (): boolean => deep || wantsNight();

/** Runs after every change of theme, mode or device setting. Returns the way to stop listening. */
export function onThemeChange(fn: () => void): () => void {
  listeners.add(fn);
  return () => listeners.delete(fn);
}

function paint(): void {
  const root = document.documentElement;
  if (theme === DEFAULT) root.removeAttribute('data-theme');
  else root.setAttribute('data-theme', theme.id);
  // 'deep' darkens the mat and leaves the sheets of paper light.
  root.setAttribute('data-mode', wantsNight() ? 'night' : deep ? 'deep' : 'day');
  document.querySelector('meta[name=theme-color]')?.setAttribute('content', isNight() ? theme.night : theme.day);
  for (const fn of listeners) fn();
}

export function applyTheme(id: string, save = false): void {
  theme = THEMES.find((t) => t.id === id) ?? DEFAULT;
  if (save) write(KEY, theme.id);
  paint();
}

/** How light the mat's day colour is, 0 to 1. */
function lightness(hex: string): number {
  const [r, g, b] = [1, 3, 5].map((i) => parseInt(hex.slice(i, i + 2), 16) / 255) as [number, number, number];
  return 0.2126 * r + 0.7152 * g + 0.0722 * b;
}

/**
 * The front page is a dark scene with white words on it, so light mats show
 * their deep night colour while it is open.
 */
export function holdDeepMat(on: boolean): boolean {
  deep = on && lightness(theme.day) > 0.35;
  paint();
  return deep;
}

export function applyMode(next: Mode): void {
  mode = next;
  write(MODE_KEY, next);
  paint();
}

device.addEventListener('change', () => {
  if (mode === 'auto') paint();
});
