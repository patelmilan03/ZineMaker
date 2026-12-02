// Friend Pro key input formatting: `ZM-ABCD-EFGH-JKLM-NPQR` (see
// functions/_lib/keys.ts). Pure, so the Dart app (domain/core/pro_key.dart)
// can match it.

const BODY_LEN = 16;
const GROUP = 4;

/**
 * Reformats whatever is in the key field: uppercases, drops spaces, hyphens
 * and other punctuation (so pastes with or without hyphens work), and puts
 * the hyphens back in the key's groups. A lone "Z" or "ZM" is left alone so
 * typing the prefix by hand works.
 */
export function formatProKey(input: string): string {
  let s = input.toUpperCase().replace(/[^A-Z0-9]/g, '');
  if (s === '') return '';
  if (s === 'Z' || s === 'ZM') return s;
  // A leading ZM is the prefix, unless the text is exactly one key body.
  if (s.startsWith('ZM') && s.length !== BODY_LEN) s = s.slice(2);
  s = s.slice(0, BODY_LEN);
  const groups: string[] = [];
  for (let i = 0; i < s.length; i += GROUP) groups.push(s.slice(i, i + GROUP));
  return groups.length ? `ZM-${groups.join('-')}` : 'ZM';
}
