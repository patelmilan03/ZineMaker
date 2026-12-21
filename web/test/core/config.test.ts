// Ported from zinemaker-handoff/tests/core.test.mjs (tier checks), plus the M1 tier-map changes.
import { describe, expect, it } from 'vitest';
import {
  APP,
  FREE_EXPORTS_PER_MONTH,
  FREE_ZINE_LIMIT,
  isAllowed,
  isProFeature,
  TIERS,
} from '../../src/core/config.ts';

describe('tiers', () => {
  it('everything is free: nothing is locked and nothing is a Pro feature', () => {
    for (const key of [...Object.keys(TIERS), 'no.such.feature']) {
      expect(isAllowed(key, false)).toBe(true);
      expect(isProFeature(key)).toBe(false);
    }
  });
});

describe('app info', () => {
  it('has the working title and version 0.5.0', () => {
    expect(APP.name).toBe('AmaaZine');
    expect(APP.version).toBe('0.5.0');
  });
});
