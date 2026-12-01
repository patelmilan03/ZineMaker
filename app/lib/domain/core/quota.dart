// Free export allowance: freeExportsPerMonth print-ready PDFs per calendar
// month (D6e). Dart port of web/src/core/quota.ts. Counted per device until
// accounts exist; the fold test sheet and "Save again" never count.

class ExportLog {
  const ExportLog(this.month, this.count);

  /// Calendar month as "YYYY-MM" in UTC.
  final String month;
  final int count;

  Map<String, Object?> toJson() => {'month': month, 'count': count};

  static ExportLog? fromJson(Object? v) {
    if (v is! Map || v['month'] is! String || v['count'] is! num) return null;
    return ExportLog(v['month'] as String, (v['count'] as num).toInt());
  }

  @override
  bool operator ==(Object other) => other is ExportLog && other.month == month && other.count == count;
  @override
  int get hashCode => Object.hash(month, count);
}

String monthOf(int nowMs) {
  final d = DateTime.fromMillisecondsSinceEpoch(nowMs, isUtc: true);
  return '${d.year}-${d.month.toString().padLeft(2, '0')}';
}

ExportLog currentLog(ExportLog? log, int nowMs) {
  final month = monthOf(nowMs);
  return log != null && log.month == month ? log : ExportLog(month, 0);
}

int exportsLeft(ExportLog? log, int limit, int nowMs) {
  final left = limit - currentLog(log, nowMs).count;
  return left < 0 ? 0 : left;
}

ExportLog recordExport(ExportLog? log, int nowMs) {
  final c = currentLog(log, nowMs);
  return ExportLog(c.month, c.count + 1);
}

/// First moment of next month (UTC), when the allowance resets.
DateTime resetDate(int nowMs) {
  final d = DateTime.fromMillisecondsSinceEpoch(nowMs, isUtc: true);
  return DateTime.utc(d.year, d.month + 1, 1);
}
