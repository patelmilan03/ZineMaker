// Free export allowance: FREE_EXPORTS_PER_MONTH print-ready PDFs per calendar
// month (D6e). Pure, so it ports to Dart. Until accounts exist it is counted
// per device; the fold test sheet and "Save again" never count.

export interface ExportLog {
  /** Calendar month as "YYYY-MM" in UTC. */
  month: string;
  count: number;
}

export function monthOf(nowMs: number): string {
  const d = new Date(nowMs);
  return `${d.getUTCFullYear()}-${String(d.getUTCMonth() + 1).padStart(2, '0')}`;
}

/** The log for this month: last month's count no longer applies. */
export function currentLog(log: ExportLog | null, nowMs: number): ExportLog {
  const month = monthOf(nowMs);
  return log && log.month === month ? log : { month, count: 0 };
}

export function exportsLeft(log: ExportLog | null, limit: number, nowMs: number): number {
  return Math.max(0, limit - currentLog(log, nowMs).count);
}

export function recordExport(log: ExportLog | null, nowMs: number): ExportLog {
  const c = currentLog(log, nowMs);
  return { month: c.month, count: c.count + 1 };
}

/** First moment of next month (UTC), when the allowance resets. */
export function resetDate(nowMs: number): Date {
  const d = new Date(nowMs);
  return new Date(Date.UTC(d.getUTCFullYear(), d.getUTCMonth() + 1, 1));
}
