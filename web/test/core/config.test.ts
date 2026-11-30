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
  it('background features (from the demo test)', () => {
    expect(isAllowed('background.squares', false)).toBe(true);
    expect(isAllowed('background.dots', false)).toBe(false);
    expect(isAllowed('background.spacing', true)).toBe(true);
  });

  it('M1 changes: swap is free; unlimited zines and exports are Pro (D5-T3, D6e)', () => {
    expect(TIERS['layout.swap']).toBe('free');
    expect(isAllowed('layout.swap', false)).toBe(true);
    expect(isProFeature('zines.unlimited')).toBe(true);
    expect(isProFeature('exports.unlimited')).toBe(true);
    expect(isAllowed('zines.unlimited', false)).toBe(false);
    expect(isAllowed('exports.unlimited', true)).toBe(true);
    expect(FREE_ZINE_LIMIT).toBe(3);
    expect(FREE_EXPORTS_PER_MONTH).toBe(20);
  });

  it('unknown features stay locked, even for Pro', () => {
    expect(isAllowed('no.such.feature', true)).toBe(false);
    expect(isProFeature('no.such.feature')).toBe(false);
  });
});

describe('app info', () => {
  it('has the working title and version 0.5.0', () => {
    expect(APP.name).toBe('ZineMaker');
    expect(APP.version).toBe('0.5.0');
  });
});
