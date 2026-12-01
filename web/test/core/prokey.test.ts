import { describe, expect, it } from 'vitest';
import { formatProKey } from '../../src/core/prokey.ts';

describe('formatProKey', () => {
  it('adds hyphens while typing', () => {
    expect(formatProKey('')).toBe('');
    expect(formatProKey('z')).toBe('Z');
    expect(formatProKey('zm')).toBe('ZM');
    expect(formatProKey('zma')).toBe('ZM-A');
    expect(formatProKey('ZM-ABCD')).toBe('ZM-ABCD');
    expect(formatProKey('ZM-ABCDE')).toBe('ZM-ABCD-E');
    expect(formatProKey('a')).toBe('ZM-A');
  });
  it('reformats pastes with or without hyphens and spaces', () => {
    expect(formatProKey('ZM-ABCD-EFGH-JKLM-NPQR')).toBe('ZM-ABCD-EFGH-JKLM-NPQR');
    expect(formatProKey(' zm abcd efgh jklm npqr ')).toBe('ZM-ABCD-EFGH-JKLM-NPQR');
    expect(formatProKey('ABCDEFGHJKLMNPQR')).toBe('ZM-ABCD-EFGH-JKLM-NPQR');
    expect(formatProKey('ZMCDEFGHJKLMNPQR')).toBe('ZM-ZMCD-EFGH-JKLM-NPQR');
    expect(formatProKey('ZM-ZMCD-EFGH-JKLM-NPQR')).toBe('ZM-ZMCD-EFGH-JKLM-NPQR');
  });
  it('stops at a full key', () => {
    expect(formatProKey('ZM-ABCD-EFGH-JKLM-NPQRXYZ')).toBe('ZM-ABCD-EFGH-JKLM-NPQR');
  });
});
