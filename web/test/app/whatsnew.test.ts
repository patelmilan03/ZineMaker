import { describe, expect, it } from 'vitest';
import { RELEASES, unseenReleases, type Release } from '../../src/app/whatsnew.ts';
import { svgIcon } from '../../src/ui/icons.ts';

const r = (id: string): Release => ({ id, date: id, items: [] });
const all = [r('c'), r('b'), r('a')];

describe("what's new", () => {
  it('tells only what came after the last one seen', () => {
    expect(unseenReleases('a', all).map((x) => x.id)).toEqual(['c', 'b']);
    expect(unseenReleases('c', all)).toEqual([]);
  });

  it('tells only the latest to someone from before it existed', () => {
    expect(unseenReleases(null, all).map((x) => x.id)).toEqual(['c']);
    expect(unseenReleases('gone', all).map((x) => x.id)).toEqual(['c']);
  });

  it('has unique ids and icons that exist', () => {
    expect(new Set(RELEASES.map((x) => x.id)).size).toBe(RELEASES.length);
    for (const n of RELEASES.flatMap((x) => x.items)) expect(svgIcon(n.icon), n.icon).toContain('d="');
  });
});
