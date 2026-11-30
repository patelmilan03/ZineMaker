// Undo/redo for the editor (M5, open question B5: default chosen in D16b).
import { describe, expect, it } from 'vitest';
import { UndoHistory } from '../../src/app/history.ts';

function clock(start = 0) {
  let t = start;
  return { now: () => t, advance: (ms: number) => (t += ms) };
}

describe('UndoHistory', () => {
  it('starts with nothing to undo or redo', () => {
    const h = new UndoHistory({ a: 1 });
    expect(h.canUndo).toBe(false);
    expect(h.canRedo).toBe(false);
    expect(h.undo()).toBeNull();
    expect(h.redo()).toBeNull();
    expect(h.current).toEqual({ a: 1 });
  });

  it('undoes and redoes steps in order', () => {
    const h = new UndoHistory({ a: 1 });
    h.record({ a: 2 });
    h.record({ a: 3 });
    expect(h.undo()).toEqual({ a: 2 });
    expect(h.undo()).toEqual({ a: 1 });
    expect(h.canUndo).toBe(false);
    expect(h.redo()).toEqual({ a: 2 });
    expect(h.redo()).toEqual({ a: 3 });
    expect(h.canRedo).toBe(false);
  });

  it('returns copies, so callers can mutate what they get', () => {
    const h = new UndoHistory({ list: [1] });
    h.record({ list: [1, 2] });
    const back = h.undo()!;
    back.list.push(99);
    expect(h.redo()).toEqual({ list: [1, 2] });
    expect(h.undo()).toEqual({ list: [1] });
  });

  it('ignores a record that changes nothing', () => {
    const h = new UndoHistory({ a: 1 });
    h.record({ a: 1 });
    expect(h.canUndo).toBe(false);
  });

  it('a new change after undo drops the redo branch', () => {
    const h = new UndoHistory({ a: 1 });
    h.record({ a: 2 });
    h.undo();
    h.record({ a: 5 });
    expect(h.canRedo).toBe(false);
    expect(h.undo()).toEqual({ a: 1 });
  });

  it('merges quick changes with the same key into one step (typing)', () => {
    const c = clock();
    const h = new UndoHistory({ t: '' }, { now: c.now, mergeMs: 1000 });
    for (const t of ['h', 'he', 'hel', 'hell', 'hello']) {
      h.record({ t }, 'text:caption');
      c.advance(200);
    }
    expect(h.undo()).toEqual({ t: '' });
    expect(h.canUndo).toBe(false);
    expect(h.redo()).toEqual({ t: 'hello' });
  });

  it('a pause longer than mergeMs starts a new step', () => {
    const c = clock();
    const h = new UndoHistory({ t: '' }, { now: c.now, mergeMs: 1000 });
    h.record({ t: 'one' }, 'text:caption');
    c.advance(1500);
    h.record({ t: 'one two' }, 'text:caption');
    expect(h.undo()).toEqual({ t: 'one' });
    expect(h.undo()).toEqual({ t: '' });
  });

  it('merging stops when the key changes or after an undo', () => {
    const c = clock();
    const h = new UndoHistory({ t: '', b: '' }, { now: c.now, mergeMs: 1000 });
    h.record({ t: 'x', b: '' }, 'text:caption');
    h.record({ t: 'x', b: 'y' }, 'text:body');
    expect(h.undo()).toEqual({ t: 'x', b: '' });
    h.record({ t: 'xz', b: '' }, 'text:caption');
    expect(h.undo()).toEqual({ t: 'x', b: '' });
  });

  it('changes without a key never merge', () => {
    const c = clock();
    const h = new UndoHistory({ n: 0 }, { now: c.now, mergeMs: 1000 });
    h.record({ n: 1 });
    h.record({ n: 2 });
    expect(h.undo()).toEqual({ n: 1 });
  });

  it('keeps at most `limit` steps, dropping the oldest', () => {
    const h = new UndoHistory({ n: 0 }, { limit: 3 });
    for (let n = 1; n <= 5; n++) h.record({ n });
    expect(h.undo()).toEqual({ n: 4 });
    expect(h.undo()).toEqual({ n: 3 });
    expect(h.undo()).toEqual({ n: 2 });
    expect(h.canUndo).toBe(false);
  });

  it('reset forgets everything', () => {
    const h = new UndoHistory({ n: 0 });
    h.record({ n: 1 });
    h.reset({ n: 7 });
    expect(h.canUndo).toBe(false);
    expect(h.current).toEqual({ n: 7 });
  });
});
