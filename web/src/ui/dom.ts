// Tiny DOM helpers, ported from the demo's ui/dom.js. User text always goes
// through textContent; `html` is for trusted static markup only (icons, diagrams).
import { svgIcon } from './icons.ts';

export type Child = Node | string | number | null | undefined | false | Child[];
export type Attrs = Record<string, unknown>;

export function h<K extends keyof HTMLElementTagNameMap>(tag: K, attrs?: Attrs | null, ...children: Child[]): HTMLElementTagNameMap[K] {
  const el = document.createElement(tag);
  for (const [key, val] of Object.entries(attrs || {})) {
    if (val === null || val === undefined || val === false) continue;
    if (key === 'class') el.className = String(val);
    else if (key === 'style' && typeof val === 'object') Object.assign(el.style, val);
    else if (key === 'html') el.innerHTML = String(val);
    else if (key === 'text') el.textContent = String(val);
    else if (key.startsWith('on') && typeof val === 'function') el.addEventListener(key.slice(2).toLowerCase(), val as EventListener);
    else if (val === true) el.setAttribute(key, '');
    else el.setAttribute(key, String(val));
  }
  append(el, children);
  return el;
}

function append(el: HTMLElement, children: Child[]): void {
  for (const c of children) {
    if (c === null || c === undefined || c === false) continue;
    if (Array.isArray(c)) append(el, c);
    else if (c instanceof Node) el.appendChild(c);
    else el.appendChild(document.createTextNode(String(c)));
  }
}

export function icon(name: string, size?: number): HTMLSpanElement {
  return h('span', { class: 'ic', html: svgIcon(name, size) });
}

/** Circular icon button. */
export function fab(name: string, label: string, onClick: (e: MouseEvent) => void, cls = 'fab'): HTMLButtonElement {
  return h('button', { class: cls, type: 'button', 'aria-label': label, title: label, onClick }, icon(name));
}

export const reducedMotion = (): boolean => window.matchMedia('(prefers-reduced-motion: reduce)').matches;

/** Closest ancestor match for an event target that may not be an Element. */
export function closestOf(target: EventTarget | null, selector: string): Element | null {
  return target instanceof Element ? target.closest(selector) : null;
}

// ---------------------------------------------------------------- help
/** The one open help note and the "?" it belongs to. It floats over the page, so opening it moves nothing. */
let help: { el: HTMLDivElement; btn: HTMLButtonElement; pinned: boolean } | null = null;
let helpTimer: ReturnType<typeof setTimeout> | undefined;

export function hideHelp(): void {
  clearTimeout(helpTimer);
  if (!help) return;
  help.btn.setAttribute('aria-expanded', 'false');
  help.btn.removeAttribute('aria-describedby');
  help.el.remove();
  help = null;
  document.removeEventListener('keydown', onHelpKey, true);
  document.removeEventListener('pointerdown', onHelpOutside, true);
  document.removeEventListener('scroll', hideHelp, true);
  window.removeEventListener('resize', hideHelp);
}

function onHelpKey(e: KeyboardEvent): void {
  if (e.key !== 'Escape') return;
  e.preventDefault(); // closes the note only
  hideHelp();
}

function onHelpOutside(e: PointerEvent): void {
  if (help && !help.el.contains(e.target as Node) && !help.btn.contains(e.target as Node)) hideHelp();
}

function showHelp(btn: HTMLButtonElement, text: string, pinned: boolean): void {
  clearTimeout(helpTimer);
  if (help?.btn === btn) return void (help.pinned ||= pinned);
  hideHelp();
  const el = h('div', { class: 'help-note', id: 'help-note', role: 'tooltip', text });
  el.addEventListener('pointerenter', () => clearTimeout(helpTimer));
  el.addEventListener('pointerleave', leaveHelp);
  document.body.appendChild(el);
  const b = btn.getBoundingClientRect();
  const { offsetWidth: w, offsetHeight: tall } = el;
  const above = b.top - tall - 6;
  el.style.left = `${Math.max(8, Math.min(b.right - w, window.innerWidth - w - 8))}px`;
  el.style.top = `${above >= 8 ? above : Math.min(b.bottom + 6, window.innerHeight - tall - 8)}px`;
  btn.setAttribute('aria-expanded', 'true');
  btn.setAttribute('aria-describedby', el.id);
  help = { el, btn, pinned };
  document.addEventListener('keydown', onHelpKey, true);
  document.addEventListener('pointerdown', onHelpOutside, true);
  document.addEventListener('scroll', hideHelp, true);
  window.addEventListener('resize', hideHelp);
}

/** The pointer left: wait a moment, so it can move onto the note. */
function leaveHelp(): void {
  if (help?.pinned) return;
  clearTimeout(helpTimer);
  helpTimer = setTimeout(hideHelp, 160);
}

/** A "?" that shows a note on hover, keyboard focus or a tap. `text` may be worked out when it opens. */
export function helpTip(about: string, text: string | (() => string)): HTMLButtonElement {
  const btn = h('button', { class: 'help-btn', type: 'button', 'aria-label': `Help: ${about}`, 'aria-expanded': 'false', text: '?' });
  const show = (pinned: boolean) => showHelp(btn, typeof text === 'string' ? text : text(), pinned);
  btn.addEventListener('pointerenter', (e) => e.pointerType === 'mouse' && show(false));
  btn.addEventListener('pointerleave', (e) => e.pointerType === 'mouse' && leaveHelp());
  btn.addEventListener('focus', () => btn.matches(':focus-visible') && show(false));
  btn.addEventListener('blur', () => help?.btn === btn && hideHelp());
  btn.addEventListener('click', () => (help?.btn === btn && help.pinned ? hideHelp() : show(true)));
  return btn;
}

// ---------------------------------------------------------------- toast
let toastTimer: ReturnType<typeof setTimeout> | undefined;
export function toast(message: string, kind: 'info' | 'error' = 'info'): void {
  let el = document.getElementById('toast');
  if (!el) {
    el = h('div', { id: 'toast', role: 'status', 'aria-live': 'polite' });
    document.body.appendChild(el);
  }
  el.className = `toast show ${kind}`;
  el.textContent = message;
  clearTimeout(toastTimer);
  toastTimer = setTimeout(() => el.classList.remove('show'), 2600);
}

// ---------------------------------------------------------------- sheets
export interface Sheet {
  el: HTMLElement;
  close: (result?: unknown) => void;
}

const openStack: Sheet[] = [];

export interface SheetOptions {
  title?: string;
  body: Child;
  className?: string;
  onClose?: (result?: unknown) => void;
  labelledBy?: string;
}

/** Bottom sheet on phones, centred card on wide screens. */
export function openSheet({ title, body, className = '', onClose, labelledBy }: SheetOptions): Sheet {
  const prevFocus = document.activeElement as HTMLElement | null;
  const titleId = `sheet-t-${Math.random().toString(36).slice(2, 7)}`;
  const closeBtn = fab('close', 'Close', () => close(), 'icon-btn ink');
  const panel = h(
    'div',
    { class: `sheet ${className}`, role: 'dialog', 'aria-modal': 'true', 'aria-labelledby': labelledBy || titleId },
    h('div', { class: 'sheet-grip', 'aria-hidden': 'true' }),
    title ? h('div', { class: 'sheet-head' }, h('h2', { id: titleId, text: title }), closeBtn) : null,
    h('div', { class: 'sheet-body' }, body),
  );
  const backdrop = h('div', { class: 'backdrop' }, panel);
  backdrop.addEventListener('pointerdown', (e) => {
    if (e.target === backdrop) close();
  });
  const onKey = (e: KeyboardEvent) => {
    if (e.key === 'Escape' && openStack[openStack.length - 1] === api) {
      e.stopPropagation();
      close();
    }
    if (e.key === 'Tab') trapFocus(e, panel);
  };
  document.addEventListener('keydown', onKey, true);
  document.body.appendChild(backdrop);
  requestAnimationFrame(() => backdrop.classList.add('open'));
  let closed = false;
  function close(result?: unknown): void {
    if (closed) return;
    closed = true;
    document.removeEventListener('keydown', onKey, true);
    backdrop.classList.remove('open');
    const i = openStack.indexOf(api);
    if (i >= 0) openStack.splice(i, 1);
    setTimeout(() => backdrop.remove(), reducedMotion() ? 0 : 220);
    try {
      prevFocus?.focus?.({ preventScroll: true });
    } catch {
      // ignore
    }
    onClose?.(result);
  }
  const api: Sheet = { el: panel, close };
  openStack.push(api);
  setTimeout(() => {
    const first =
      panel.querySelector<HTMLElement>('[autofocus]') ||
      panel.querySelector<HTMLElement>('input, textarea, button:not(.icon-btn)') ||
      closeBtn;
    first?.focus?.({ preventScroll: true });
  }, 30);
  return api;
}

/** Close every open sheet (used when the route changes). */
export function closeAllSheets(): void {
  [...openStack].reverse().forEach((s) => s.close());
}

function trapFocus(e: KeyboardEvent, panel: HTMLElement): void {
  const items = [...panel.querySelectorAll<HTMLElement>('button, input, textarea, select, [tabindex]:not([tabindex="-1"])')].filter(
    (x) => !(x as HTMLButtonElement).disabled && x.offsetParent !== null,
  );
  if (!items.length) return;
  const first = items[0]!;
  const last = items[items.length - 1]!;
  if (e.shiftKey && document.activeElement === first) {
    e.preventDefault();
    last.focus();
  } else if (!e.shiftKey && document.activeElement === last) {
    e.preventDefault();
    first.focus();
  }
}

export function confirmDialog({
  title,
  message,
  confirmLabel = 'OK',
  danger = false,
}: {
  title: string;
  message: string;
  confirmLabel?: string;
  danger?: boolean;
}): Promise<boolean> {
  return new Promise((resolve) => {
    let answered = false;
    const yes = h('button', { class: `btn ${danger ? 'danger' : 'primary'}`, type: 'button' }, confirmLabel);
    const no = h('button', { class: 'btn secondary', type: 'button' }, 'Cancel');
    const sheet = openSheet({
      title,
      className: 'dialog',
      body: [h('p', { class: 'dialog-msg', text: message }), h('div', { class: 'dialog-actions' }, no, yes)],
      onClose: () => {
        if (!answered) resolve(false);
      },
    });
    yes.addEventListener('click', () => {
      answered = true;
      resolve(true);
      sheet.close();
    });
    no.addEventListener('click', () => sheet.close());
  });
}

export function promptDialog({
  title,
  label,
  value = '',
  maxLength = 60,
  confirmLabel = 'Save',
  clean,
}: {
  title: string;
  label: string;
  value?: string;
  maxLength?: number;
  confirmLabel?: string;
  clean?: (v: string) => string;
}): Promise<string | null> {
  return new Promise((resolve) => {
    let answered = false;
    const id = `p-${Math.random().toString(36).slice(2, 7)}`;
    const input = h('input', { class: 'field', id, type: 'text', maxlength: maxLength, autocomplete: 'off', autofocus: true });
    input.value = value;
    if (clean) input.addEventListener('input', () => (input.value = clean(input.value)));
    const ok = h('button', { class: 'btn primary', type: 'submit' }, confirmLabel);
    const cancel = h('button', { class: 'btn secondary', type: 'button' }, 'Cancel');
    const form = h(
      'form',
      { class: 'dialog-form' },
      h('label', { class: 'field-label', for: id, text: label }),
      input,
      h('div', { class: 'dialog-actions' }, cancel, ok),
    );
    const sheet = openSheet({
      title,
      className: 'dialog',
      body: form,
      onClose: () => {
        if (!answered) resolve(null);
      },
    });
    form.addEventListener('submit', (e) => {
      e.preventDefault();
      const v = input.value.trim();
      if (!v) {
        input.focus();
        return;
      }
      answered = true;
      resolve(v);
      sheet.close();
    });
    cancel.addEventListener('click', () => sheet.close());
    setTimeout(() => input.select(), 60);
  });
}

export interface SegOption {
  value: string;
  label: string;
  icon?: string | null;
  locked?: boolean;
}

export type Segmented = HTMLDivElement & { setValue: (v: string) => void };

/** Segmented control. */
export function segmented({
  label,
  options,
  value,
  onChange,
  small = false,
}: {
  label: string;
  options: SegOption[];
  value: string;
  onChange: (v: string) => void;
  small?: boolean;
}): Segmented {
  const group = h('div', { class: `seg${small ? ' small' : ''}`, role: 'radiogroup', 'aria-label': label }) as Segmented;
  const buttons = options.map((o) => {
    const b = h(
      'button',
      { type: 'button', role: 'radio', 'aria-checked': String(o.value === value), class: 'seg-opt', 'data-v': o.value },
      o.icon ? icon(o.icon, 18) : null,
      h('span', { text: o.label }),
      o.locked ? icon('lock', 14) : null,
    );
    b.addEventListener('click', () => onChange(o.value));
    return b;
  });
  buttons.forEach((b) => group.appendChild(b));
  group.addEventListener('keydown', (e) => {
    if (e.key !== 'ArrowLeft' && e.key !== 'ArrowRight') return;
    const i = buttons.indexOf(document.activeElement as HTMLButtonElement);
    if (i < 0) return;
    e.preventDefault();
    const n = buttons[(i + (e.key === 'ArrowRight' ? 1 : buttons.length - 1)) % buttons.length]!;
    n.focus();
    n.click();
  });
  group.setValue = (v: string) => buttons.forEach((b) => b.setAttribute('aria-checked', String(b.dataset.v === String(v))));
  return group;
}

export type Slider = HTMLDivElement & { setValue: (v: number) => void };

/** Labelled range slider row. */
export function slider({
  id,
  label,
  min,
  max,
  step,
  value,
  format,
  onInput,
  onChange,
}: {
  id: string;
  label: string;
  min: number;
  max: number;
  step: number;
  value: number;
  format?: (v: number) => string;
  onInput?: (v: number) => void;
  onChange?: (v: number) => void;
}): Slider {
  const out = h('output', { class: 'slider-val', for: id });
  const input = h('input', { type: 'range', id, min, max, step, class: 'range' });
  input.value = String(value);
  const show = () => {
    out.textContent = format ? format(Number(input.value)) : input.value;
    const pct = ((Number(input.value) - min) / (max - min)) * 100;
    input.style.setProperty('--pct', `${pct}%`);
  };
  show();
  input.addEventListener('input', () => {
    show();
    onInput?.(Number(input.value));
  });
  input.addEventListener('change', () => onChange?.(Number(input.value)));
  const row = h('div', { class: 'slider-row' }, h('label', { for: id, class: 'slider-label', text: label }), input, out) as Slider;
  row.setValue = (v: number) => {
    input.value = String(v);
    show();
  };
  return row;
}
