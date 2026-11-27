// The committed shared fixtures must equal a fresh build from the core (D2b).
// Same comparison as `npm run fixtures:check`, so `npm test` also fails when they're stale.
import { describe, expect, it } from 'vitest';
import { buildFixtures } from '../fixtures/build.ts';
import { checkFixtures } from '../fixtures/files.ts';
import { serialize } from '../fixtures/serialize.ts';

describe('shared fixtures', () => {
  it('are up to date (run `npm run fixtures` if this fails)', () => {
    expect(checkFixtures()).toEqual({ stale: [], missing: [], extra: [] });
  });

  it('build identically twice', () => {
    expect(buildFixtures()).toEqual(buildFixtures());
  });

  it('serialize deterministically: inline primitive arrays, Infinity as null, LF + trailing newline', () => {
    expect(serialize({ a: [1, 2.5, -0], b: Infinity, c: [{ d: 'x' }], e: undefined })).toBe(
      '{\n  "a": [1, 2.5, 0],\n  "b": null,\n  "c": [\n    {\n      "d": "x"\n    }\n  ]\n}\n',
    );
  });
});
