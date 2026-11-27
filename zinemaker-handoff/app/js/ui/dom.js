// Tiny DOM helpers. User text always goes through textContent.
import { svgIcon } from '../icons.js';

export function h(tag, attrs = {}, ...children) {
  const el = document.createElement(tag);
  for (const [key, val] of Object.entries(attrs || {})) {
    if (val === null || val === undefined || val === false) continue;
    if (key === 'class') el.className = val;
    else if (key === 'style' && typeof val === 'object') Object.assign(el.style, val);
    else if (key === 'html') el.innerHTML = val; // trusted static markup only (icons, diagrams)
    else if (key === 'text') el.textContent = val;
    else if (key.startsWith('on') && typeof val === 'function') el.addEventListener(key.slice(2).toLowerCase(), val);
    else if (val === true) el.setAttribute(key, '');
    else el.setAttribute(key, String(val));
  }
  append(el, children);
  return el;
}

function append(el, children) {
  for (const c of children) {
    if (c === null || c === undefined || c === false) continue;
    if (Array.isArray(c)) append(el, c);
    else if (c instanceof Node) el.appendChild(c);
    else el.appendChild(document.createTextNode(String(c)));
  }
}

export function icon(name, size) {
  return h('span', { class: 'ic', html: svgIcon(name, size) });
}

/** Circular icon button. */
export function fab(name, label, onClick, cls = 'fab') {
  return h('button', { class: cls, type: 'button', 'aria-label': label, title: label, onClick }, icon(name));
}

export const reducedMotion = () => window.matchMedia('(prefers-reduced-motion: reduce)').matches;

// ---------------------------------------------------------------- toast
let toastTimer = null;
export function toast(message, kind = 'info') {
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
const openStack = [];

/**
 * Bottom sheet on phones, centred card on wide screens.
 * Returns { el, close }.
 */
export function openSheet({ title, body, className = '', onClose, labelledBy } = {}) {
  const prevFocus = document.activeElement;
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
  const onKey = (e) => {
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
  function close(result) {
    if (closed) return;
    closed = true;
    document.removeEventListener('keydown', onKey, true);
    backdrop.classList.remove('open');
    const i = openStack.indexOf(api);
    if (i >= 0) openStack.splice(i, 1);
    setTimeout(() => backdrop.remove(), reducedMotion() ? 0 : 220);
    try {
      prevFocus?.focus?.({ preventScroll: true });
    } catch {}
    onClose?.(result);
  }
  const api = { el: panel, close };
  openStack.push(api);
  setTimeout(() => {
    const first = panel.querySelector('[autofocus]') || panel.querySelector('input, textarea, button:not(.icon-btn)') || closeBtn;
    first?.focus?.({ preventScroll: true });
  }, 30);
  return api;
}

function trapFocus(e, panel) {
  const items = [...panel.querySelectorAll('button, input, textarea, select, [tabindex]:not([tabindex="-1"])')].filter(
    (x) => !x.disabled && x.offsetParent !== null,
  );
  if (!items.length) return;
  const first = items[0];
  const last = items[items.length - 1];
  if (e.shiftKey && document.activeElement === first) {
    e.preventDefault();
    last.focus();
  } else if (!e.shiftKey && document.activeElement === last) {
    e.preventDefault();
    first.focus();
  }
}

export function confirmDialog({ title, message, confirmLabel = 'OK', danger = false }) {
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

export function promptDialog({ title, label, value = '', maxLength = 60, confirmLabel = 'Save' }) {
  return new Promise((resolve) => {
    let answered = false;
    const id = `p-${Math.random().toString(36).slice(2, 7)}`;
    const input = h('input', { class: 'field', id, type: 'text', maxlength: maxLength, autocomplete: 'off', autofocus: true });
    input.value = value;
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

/** Segmented control. options: [{value, label, icon?, locked?}] */
export function segmented({ label, options, value, onChange, small = false }) {
  const group = h('div', { class: `seg${small ? ' small' : ''}`, role: 'radiogroup', 'aria-label': label });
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
    const i = buttons.indexOf(document.activeElement);
    if (i < 0) return;
    e.preventDefault();
    const n = buttons[(i + (e.key === 'ArrowRight' ? 1 : buttons.length - 1)) % buttons.length];
    n.focus();
    n.click();
  });
  group.setValue = (v) => buttons.forEach((b) => b.setAttribute('aria-checked', String(b.dataset.v === String(v))));
  return group;
}

/** Labelled range slider row. */
export function slider({ id, label, min, max, step, value, format, onInput, onChange }) {
  const out = h('output', { class: 'slider-val', for: id });
  const input = h('input', { type: 'range', id, min, max, step, class: 'range' });
  input.value = value;
  const show = () => {
    out.textContent = format ? format(Number(input.value)) : input.value;
    const pct = ((input.value - min) / (max - min)) * 100;
    input.style.setProperty('--pct', `${pct}%`);
  };
  show();
  input.addEventListener('input', () => {
    show();
    onInput?.(Number(input.value));
  });
  input.addEventListener('change', () => onChange?.(Number(input.value)));
  const row = h('div', { class: 'slider-row' }, h('label', { for: id, class: 'slider-label', text: label }), input, out);
  row.setValue = (v) => {
    input.value = v;
    show();
  };
  return row;
}
