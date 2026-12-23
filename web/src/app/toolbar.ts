// Which tools the editor shows, picked in the Menu and stored per browser:
// 'tabs' keeps everything in the side panel; 'floating' adds the movable bar
// above the page and the panel that shows one view at a time (D22).
export type ToolbarStyle = 'tabs' | 'floating';

const KEY = 'zm-toolbar';

function read(): ToolbarStyle {
  try {
    return localStorage.getItem(KEY) === 'floating' ? 'floating' : 'tabs';
  } catch {
    return 'tabs'; // private mode: keep the default
  }
}

let style = read();

export const currentToolbar = (): ToolbarStyle => style;

/** Takes effect the next time the editor opens. */
export function applyToolbar(next: ToolbarStyle): void {
  style = next;
  try {
    localStorage.setItem(KEY, next);
  } catch {
    // not saved; applies for this visit
  }
}
