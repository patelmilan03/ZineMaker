// D13f: zines use only Courier Prime's own characters.
import { describe, expect, it } from 'vitest';
import { isPrintable, printableOnly, PRINTABLE_COUNT } from '../../src/core/charset.ts';

describe('charset (D13f)', () => {
  it('holds the 358 characters both shipped weights map', () => {
    expect(PRINTABLE_COUNT).toBe(358);
  });

  it('allows ASCII, Latin-1, latin-ext and the common punctuation', () => {
    for (const ch of ['a', 'Z', '0', ' ', '~', 'é', 'ß', 'Ł', 'ő', 'ț', '’', '“', '”', '…', '–', '—', '€', '•', '™']) {
      expect(isPrintable(ch), ch).toBe(true);
    }
  });

  it('refuses emoji, ₹, Devanagari, CJK and tabs', () => {
    for (const ch of ['😀', '₹', 'क', '中', '\t', '​']) {
      expect(isPrintable(ch), ch).toBe(false);
    }
  });

  it('allows line breaks (multi-line text fields)', () => {
    expect(isPrintable('\n')).toBe(true);
  });

  it('printableOnly drops what the font lacks and reports it', () => {
    expect(printableOnly('Café ☕ at 9 ₹')).toEqual({ text: 'Café  at 9 ', removed: true });
    expect(printableOnly('plain text')).toEqual({ text: 'plain text', removed: false });
    expect(printableOnly('flag 🇮🇳!')).toEqual({ text: 'flag !', removed: true });
  });

  it('turns tabs and Windows line breaks into what the font has', () => {
    expect(printableOnly('a\tb\r\nc')).toEqual({ text: 'a b\nc', removed: false });
  });
});
