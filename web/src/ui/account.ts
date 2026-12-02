// Sign-in and account sheets for Pro accounts.

import { h, icon, toast, openSheet, confirmDialog } from './dom.ts';
import * as account from '../app/account.ts';
import { EMAIL_SIGN_IN } from '../core/config.ts';

const field = (id: string, label: string, attrs: Record<string, unknown>) => {
  const input = h('input', { class: 'field', id, ...attrs });
  return { input, nodes: [h('label', { class: 'field-label', for: id, text: label }), input] };
};

/** What to say after signing in. */
export function welcome(r: account.Refreshed): void {
  if (r.note === 'key-full') toast('Signed in. This device’s Pro key is already linked to two other accounts.');
  else if (r.note === 'offline') toast('Signed in. We couldn’t check Pro just now and will try again.');
  else toast(r.account?.pro ? 'Signed in. Pro is unlocked.' : 'Signed in. This account doesn’t have Pro yet.');
}

/** Google, and an email code when EMAIL_SIGN_IN is on. `onChange` runs after a successful sign-in. */
export function openSignIn(onChange: () => void | Promise<void>): void {
  const msg = h('p', { class: 'note', role: 'status' });
  const google = h('button', { class: 'btn secondary wide', type: 'button' }, 'Continue with Google');
  const email = field('signin-email', 'Email', { type: 'email', autocomplete: 'email', required: true, maxlength: 254, placeholder: 'you@example.com' });
  const code = field('signin-code', 'Code from the email', { type: 'text', inputmode: 'numeric', autocomplete: 'one-time-code', maxlength: 12 });
  const send = h('button', { class: 'btn primary wide', type: 'submit' }, 'Email me a code');
  const confirm = h('button', { class: 'btn primary wide', type: 'submit' }, 'Sign in');
  const back = h('button', { class: 'btn secondary wide', type: 'button' }, 'Use a different email');
  const sentTo = h('p', { class: 'sheet-lede' });

  const emailStep = h('form', { class: 'dialog-form', novalidate: true }, ...email.nodes, send);
  const codeStep = h('form', { class: 'dialog-form', novalidate: true }, sentTo, ...code.nodes, confirm, back);
  const first = h('div', { class: 'stack' }, h('p', { class: 'sheet-lede', text: 'Only Pro needs an account. Making zines stays free, with no sign-in.' }), google, EMAIL_SIGN_IN ? emailStep : null);
  codeStep.hidden = true;

  const sheet = openSheet({ title: 'Sign in', className: 'dialog', body: [first, codeStep, msg] });
  const busy = (b: boolean) => [google, send, confirm, back].forEach((el) => (el.disabled = b));
  const showCode = (on: boolean) => {
    first.hidden = on;
    codeStep.hidden = !on;
    msg.textContent = '';
    (on ? code.input : email.input).focus();
  };

  google.addEventListener('click', async () => {
    busy(true);
    msg.textContent = 'Opening Google…';
    const r = await account.signInWithGoogle();
    if (r.ok) return; // the page is leaving for Google
    busy(false);
    msg.textContent = r.message;
  });

  emailStep.addEventListener('submit', async (e) => {
    e.preventDefault();
    const address = email.input.value.trim();
    if (!address || !email.input.checkValidity()) {
      msg.textContent = 'Enter your email address.';
      return email.input.focus();
    }
    busy(true);
    msg.textContent = 'Sending…';
    const r = await account.sendCode(address);
    busy(false);
    if (!r.ok) {
      msg.textContent = r.message;
      return;
    }
    sentTo.textContent = `We emailed a code to ${address}. It can take a minute; check spam too.`;
    code.input.value = '';
    showCode(true);
  });

  codeStep.addEventListener('submit', async (e) => {
    e.preventDefault();
    if (!code.input.value.trim()) return code.input.focus();
    busy(true);
    msg.textContent = 'Checking…';
    const r = await account.verifyCode(email.input.value, code.input.value);
    busy(false);
    if (!r.ok) {
      msg.textContent = r.message;
      return;
    }
    sheet.close();
    await onChange();
    welcome(r);
  });

  back.addEventListener('click', () => showCode(false));
}

/** The signed-in account: sign out or delete it. */
export function openAccount(current: account.AccountStatus, onChange: () => void | Promise<void>): void {
  const msg = h('p', { class: 'note', role: 'status' });
  const out = h('button', { class: 'btn secondary wide', type: 'button' }, 'Sign out');
  const remove = h('button', { class: 'btn danger wide', type: 'button' }, 'Delete account');
  const sheet = openSheet({
    title: 'Your account',
    body: [
      h(
        'div',
        { class: 'list-item key-row' },
        h('span', { class: 'li-ic' }, icon('sparkle', 20)),
        h(
          'span',
          { class: 'li-copy' },
          h('span', { class: 'li-title', text: current.email }),
          h('span', { class: 'li-sub', text: current.pro ? 'Pro is active' : 'No Pro on this account yet' }),
        ),
      ),
      h('p', { class: 'note', text: 'Signing out keeps your zines on this device.' }),
      h('div', { class: 'stack' }, out, remove),
      msg,
    ],
  });
  out.addEventListener('click', async () => {
    out.disabled = remove.disabled = true;
    await account.signOut();
    sheet.close();
    await onChange();
    toast('Signed out');
  });
  remove.addEventListener('click', async () => {
    const ok = await confirmDialog({
      title: 'Delete your account?',
      message: 'This permanently deletes the account and anything saved to it. Zines on this device stay.',
      confirmLabel: 'Delete account',
      danger: true,
    });
    if (!ok) return;
    out.disabled = remove.disabled = true;
    const r = await account.deleteAccount();
    out.disabled = remove.disabled = false;
    if (!r.ok) {
      msg.textContent = r.message;
      return;
    }
    sheet.close();
    await onChange();
    toast('Account deleted');
  });
}
