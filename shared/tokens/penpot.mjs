// Reading the Penpot snapshot (penpot.json).

/** Follows "{color.x}" references into the primitives set. */
export function resolveValue(sets, value) {
  const ref = /^\{(.+)\}$/.exec(value);
  return ref ? resolveValue(sets, sets.primitives[ref[1]]) : value;
}

/** The colours of one token set, keyed without the "color." prefix. */
export function colours(sets, name) {
  return Object.fromEntries(
    Object.entries(sets[name])
      .filter(([k]) => k.startsWith('color.'))
      .map(([k, v]) => [k.slice('color.'.length), resolveValue(sets, v).toLowerCase()]),
  );
}
