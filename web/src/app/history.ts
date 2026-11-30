// Undo/redo as whole-state snapshots (D16b, answers B5 by default).
// One step per committed edit. Quick changes recorded with the same key
// (typing in one field) merge into one step until a pause of mergeMs.
// Snapshots are stored as JSON strings, so callers always get fresh copies.

export interface UndoHistoryOptions {
  limit?: number; // most steps kept (default 100)
  mergeMs?: number; // same-key changes closer than this merge (default 1000)
  now?: () => number;
}

export class UndoHistory<T> {
  private past: string[] = [];
  private future: string[] = [];
  private present: string;
  private lastKey: string | null = null;
  private lastAt = 0;
  private readonly limit: number;
  private readonly mergeMs: number;
  private readonly now: () => number;

  constructor(initial: T, opts: UndoHistoryOptions = {}) {
    this.present = JSON.stringify(initial);
    this.limit = opts.limit ?? 100;
    this.mergeMs = opts.mergeMs ?? 1000;
    this.now = opts.now ?? Date.now;
  }

  get canUndo(): boolean {
    return this.past.length > 0;
  }

  get canRedo(): boolean {
    return this.future.length > 0;
  }

  get current(): T {
    return JSON.parse(this.present) as T;
  }

  /** Call after every committed change, with the new state. */
  record(state: T, key?: string): void {
    const next = JSON.stringify(state);
    if (next === this.present) return;
    const t = this.now();
    const merge = key !== undefined && key === this.lastKey && t - this.lastAt <= this.mergeMs && this.past.length > 0;
    if (!merge) {
      this.past.push(this.present);
      if (this.past.length > this.limit) this.past.shift();
    }
    this.present = next;
    this.future = [];
    this.lastKey = key ?? null;
    this.lastAt = t;
  }

  undo(): T | null {
    const prev = this.past.pop();
    if (prev === undefined) return null;
    this.future.push(this.present);
    this.present = prev;
    this.lastKey = null;
    return this.current;
  }

  redo(): T | null {
    const next = this.future.pop();
    if (next === undefined) return null;
    this.past.push(this.present);
    this.present = next;
    this.lastKey = null;
    return this.current;
  }

  /** Close the current merge group (field or page change). */
  breakMerge(): void {
    this.lastKey = null;
  }

  reset(state: T): void {
    this.past = [];
    this.future = [];
    this.present = JSON.stringify(state);
    this.lastKey = null;
  }
}
