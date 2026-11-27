import { describe, expect, it } from 'vitest';
import { APP } from '../src/core/app-info';

describe('app info', () => {
  it('has the working title', () => {
    expect(APP.name).toBe('ZineMaker');
  });
});
