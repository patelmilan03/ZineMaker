import { describe, expect, it } from 'vitest';
import { currentLog, exportsLeft, monthOf, recordExport, resetDate } from '../../src/core/quota.ts';

const t = (iso: string) => Date.parse(iso);

describe('free export allowance', () => {
  it('starts full, counts down, and stops at zero', () => {
    let log = null as ReturnType<typeof recordExport> | null;
    expect(exportsLeft(log, 20, t('2026-11-30T10:00:00Z'))).toBe(20);
    for (let i = 0; i < 20; i++) log = recordExport(log, t('2026-11-30T10:00:00Z'));
    expect(exportsLeft(log, 20, t('2026-11-30T23:00:00Z'))).toBe(0);
  });
  it('resets in a new month', () => {
    const log = { month: '2026-11', count: 20 };
    expect(exportsLeft(log, 20, t('2026-12-01T00:00:00Z'))).toBe(20);
    expect(currentLog(log, t('2026-12-01T00:00:00Z'))).toEqual({ month: '2026-12', count: 0 });
    expect(recordExport(log, t('2026-12-02T00:00:00Z'))).toEqual({ month: '2026-12', count: 1 });
  });
  it('knows the month and the reset date, across the year end', () => {
    expect(monthOf(t('2026-01-05T00:00:00Z'))).toBe('2026-01');
    expect(resetDate(t('2026-11-30T10:00:00Z')).toISOString()).toBe('2026-12-01T00:00:00.000Z');
    expect(resetDate(t('2026-12-31T23:59:00Z')).toISOString()).toBe('2027-01-01T00:00:00.000Z');
  });
});
