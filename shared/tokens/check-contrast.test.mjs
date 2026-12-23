// node --test shared/tokens/check-contrast.test.mjs
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { contrast, failures } from './check-contrast.mjs';

test('contrast follows WCAG', () => {
  assert.equal(contrast('#000000', '#ffffff').toFixed(1), '21.0');
  assert.equal(contrast('#ffffff', '#ffffff'), 1);
  assert.equal(contrast('#767676', '#ffffff').toFixed(2), '4.54');
});

test('an unreadable pair and a missing colour are both reported', () => {
  const found = failures({ 'on-action': '#ffffff', action: '#f7e65a' });
  assert.ok(found.some((f) => f.startsWith('on-action on action is')));
  assert.ok(found.some((f) => f.startsWith('no colour for')));
});
