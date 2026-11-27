// Deterministic JSON writer for the shared fixtures (D11f).
//
// - 2-space indent, LF line endings, trailing newline.
// - Arrays holding only primitives stay on one line (keeps matrices readable).
// - Numbers are written at full precision, as JavaScript prints them
//   (shortest text that round-trips to the same double). Non-finite numbers
//   become null (fitText's default maxLines = Infinity).
// - Object keys keep the order they were built in; builders fix that order.

type Json = null | boolean | number | string | Json[] | { [key: string]: Json | undefined };

const isPrimitive = (v: unknown) => v === null || typeof v !== 'object';

function scalar(v: unknown): string {
  if (typeof v === 'number') return Number.isFinite(v) ? JSON.stringify(v) : 'null';
  if (v === undefined) return 'null';
  return JSON.stringify(v);
}

function write(v: unknown, indent: string): string {
  if (isPrimitive(v)) return scalar(v);
  const inner = `${indent}  `;
  if (Array.isArray(v)) {
    if (v.length === 0) return '[]';
    if (v.every(isPrimitive)) return `[${v.map(scalar).join(', ')}]`;
    return `[\n${v.map((x) => inner + write(x, inner)).join(',\n')}\n${indent}]`;
  }
  const entries = Object.entries(v as Record<string, unknown>).filter(([, x]) => x !== undefined);
  if (entries.length === 0) return '{}';
  return `{\n${entries.map(([k, x]) => `${inner}${JSON.stringify(k)}: ${write(x, inner)}`).join(',\n')}\n${indent}}`;
}

export function serialize(value: Json | object): string {
  return `${write(value, '')}\n`;
}
