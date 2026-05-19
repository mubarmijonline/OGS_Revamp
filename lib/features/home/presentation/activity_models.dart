import '../../../core/constants/route_names.dart';
import 'package:intl/intl.dart';

/// Unified date formatter for every activity row / group header.
///
/// Backend hands us a few different shapes:
///   - "2026-05-09 17:48:11"       (24h, full)
///   - "2026-05-09 05:48 PM"       (12h, am/pm)
///   - "2026-05-09"                (date only)
///   - "Sat, 9 May 5:48 PM"        (already pretty)
///
/// We try each known pattern in turn, then fall back to the raw string so a
/// new format never blanks the UI. The output is always:
///   "Sat, 9 May · 5:48 PM"  (or "Sat, 9 May" when no time component is found)
String formatActivityDate(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return '';

  DateTime? dt;
  bool hasTime = false;
  for (final entry in const <({String pattern, bool time})>[
    (pattern: 'yyyy-MM-dd HH:mm:ss', time: true),
    (pattern: 'yyyy-MM-dd hh:mm a', time: true),
    (pattern: 'yyyy-MM-dd HH:mm', time: true),
    (pattern: 'yyyy-MM-dd', time: false),
    (pattern: 'dd MMM yyyy hh:mm a', time: true),
    (pattern: 'dd MMM yyyy', time: false),
  ]) {
    try {
      dt = DateFormat(entry.pattern).parseStrict(trimmed);
      hasTime = entry.time;
      break;
    } catch (_) {
      // try next pattern
    }
  }
  // Last-ditch ISO parse
  dt ??= DateTime.tryParse(trimmed);
  if (dt == null) return trimmed;

  final dateFmt = DateFormat('EEE, d MMM');
  if (!hasTime && (dt.hour == 0 && dt.minute == 0 && dt.second == 0)) {
    return dateFmt.format(dt);
  }
  return '${dateFmt.format(dt)} · ${DateFormat('h:mm a').format(dt)}';
}

/// Returns true if a `request_status` (or similar) value should be considered
/// "deleted" / "approved-but-deleted" / "rejected" / "cancelled" and therefore
/// hidden from activity lists.
bool isDeletedActivityStatus(String? status) {
  if (status == null) return false;
  final s = status.toLowerCase().trim();
  return s == 'approved - attendance deleted' ||
      s == 'rejected' ||
      s == 'cancelled' ||
      s == 'canceled' ||
      s == 'deleted' ||
      s.contains('deleted');
}

/// Logical kind of an activity row.
enum ActivityKind {
  attendance,
  attendanceRequest,
  wallet,
  walletRequest,
  paymentRequest,
}

/// Normalised representation of one activity row, regardless of its source.
/// Backed by the original raw map so we can still pass the right `record_id`
/// to the universal-receipt endpoint.
class ActivityEntry {
  final ActivityKind kind;
  final int recordId;
  final String subject;
  final String instructor;
  final num amount;
  final String currency;
  final String dateDisplay;
  final String dateSortKey;
  final String? status;
  final String? rejectionReason;
  final Map<String, dynamic> raw;

  ActivityEntry({
    required this.kind,
    required this.recordId,
    required this.subject,
    required this.instructor,
    required this.amount,
    required this.currency,
    required this.dateDisplay,
    required this.dateSortKey,
    required this.status,
    required this.raw,
    this.rejectionReason,
  });

  /// String to pass as `receipt_type` to /mobile_universal_receipt.
  String get receiptType {
    switch (kind) {
      case ActivityKind.attendance:
        return 'attendance';
      case ActivityKind.attendanceRequest:
        return 'attendance_request';
      case ActivityKind.wallet:
        return 'wallet';
      case ActivityKind.walletRequest:
        return 'wallet_request';
      case ActivityKind.paymentRequest:
        return 'payment_request';
    }
  }

  static int _toInt(dynamic v) {
    if (v is int) return v;
    if (v is num) return v.toInt();
    return int.tryParse(v?.toString() ?? '') ?? 0;
  }

  static num _toNum(dynamic v) {
    if (v is num) return v;
    return num.tryParse(v?.toString() ?? '') ?? 0;
  }

  /// Pull a non-empty `rejection_reason`-style field from the row, or null.
  static String? _readReason(Map<String, dynamic> row) {
    for (final key in const [
      'rejection_reason',
      'reject_reason',
      'rejected_reason',
      'reason_of_reject',
      'cancel_reason',
      'cancellation_reason',
      'reason',
    ]) {
      final v = row[key]?.toString().trim() ?? '';
      if (v.isNotEmpty && v.toLowerCase() != 'null') return v;
    }
    return null;
  }

  /// Build from `/mobile_recent_attendent_class` row.
  static ActivityEntry? fromAttendance(Map<String, dynamic> row) {
    final id = _toInt(row['attendance_id']);
    if (id <= 0) return null;
    final dateDisp = (row['added_date2'] ?? row['date'] ?? '').toString();
    final dateSort =
        (row['date'] ?? row['added_date'] ?? row['added_date2'] ?? '').toString();
    return ActivityEntry(
      kind: ActivityKind.attendance,
      recordId: id,
      subject: (row['display_name'] ?? '').toString(),
      instructor: (row['instructor_name'] ?? '').toString(),
      amount: _toNum(row['money_paid']),
      currency: (row['currency'] ?? 'EGP').toString(),
      dateDisplay: dateDisp,
      dateSortKey: dateSort,
      status: 'attendance',
      raw: row,
    );
  }

  /// Build from `/mobile_attendance_request_data` row.
  /// Per the Track Requests contract we do NOT filter by status — every row
  /// is shown so the badge color can drive triage.
  static ActivityEntry? fromAttendanceRequest(Map<String, dynamic> row) {
    final status = row['request_status']?.toString();
    final id = _toInt(row['attendance_request_id']);
    if (id <= 0) return null;
    // Prefer the pre-formatted added_date2; fall back to request_date.
    final dateDisp =
        (row['added_date2'] ?? row['request_date'] ?? '').toString();
    return ActivityEntry(
      kind: ActivityKind.attendanceRequest,
      recordId: id,
      subject: (row['display_name'] ?? '').toString(),
      instructor: (row['instructor_name'] ?? '').toString(),
      amount: _toNum(row['money_paid']),
      currency: (row['currency'] ?? 'EGP').toString(),
      dateDisplay: dateDisp,
      dateSortKey: dateDisp,
      status: status,
      rejectionReason: _readReason(row),
      raw: row,
    );
  }

  /// Build from `/mobile_wallet_transactions` row. `subject`/`instructor` may
  /// be supplied from the parent class context if missing in the row.
  static ActivityEntry? fromWallet(
    Map<String, dynamic> row, {
    String? fallbackSubject,
    String? fallbackInstructor,
  }) {
    final status = row['request_status']?.toString();
    // Wallet ledger rows use `wallet_transaction_id`. Rejected top-up rows
    // have no transaction id (the money never moved) — only a
    // `wallet_request_id`. Detect that case and route to the wallet_request
    // receipt instead so we don't collide with a same-numbered transaction.
    final txnId = _toInt(row['wallet_transaction_id'] ?? row['transaction_id']);
    final reqId = _toInt(row['wallet_request_id']);
    final isRequestRow = txnId <= 0 && reqId > 0;
    final id = isRequestRow ? reqId : txnId;
    if (id <= 0) return null;
    final dateDisp =
        (row['added_date2'] ?? row['date'] ?? row['request_date'] ?? '')
            .toString();
    return ActivityEntry(
      kind: isRequestRow ? ActivityKind.walletRequest : ActivityKind.wallet,
      recordId: id,
      subject: (row['display_name']?.toString().isNotEmpty == true
              ? row['display_name']
              : fallbackSubject) ??
          '',
      instructor: (row['instructor_name']?.toString().isNotEmpty == true
              ? row['instructor_name']
              : fallbackInstructor) ??
          '',
      amount: _toNum(row['balance'] ?? row['money_paid'] ?? row['plus']),
      currency: (row['currency'] ?? 'EGP').toString(),
      dateDisplay: dateDisp,
      dateSortKey: dateDisp,
      status: status,
      rejectionReason: isRequestRow ? _readReason(row) : null,
      raw: row,
    );
  }

  /// Build from `/mobile_wallet_request_data` row (a wallet TOP-UP request).
  /// Per the Track Requests contract we keep every row (Pending / Approved /
  /// Rejected) and let the status pill do the triage.
  static ActivityEntry? fromWalletRequest(
    Map<String, dynamic> row, {
    String? fallbackSubject,
    String? fallbackInstructor,
  }) {
    final status = row['request_status']?.toString();
    final id = _toInt(row['wallet_request_id']);
    if (id <= 0) return null;
    // Prefer added_date2; fall back to request_date.
    final dateDisp =
        (row['added_date2'] ?? row['request_date'] ?? '').toString();
    return ActivityEntry(
      kind: ActivityKind.walletRequest,
      recordId: id,
      subject: (row['display_name']?.toString().isNotEmpty == true
              ? row['display_name']
              : fallbackSubject) ??
          '',
      instructor: (row['instructor_name']?.toString().isNotEmpty == true
              ? row['instructor_name']
              : fallbackInstructor) ??
          '',
      amount: _toNum(row['money_paid'] ?? row['balance']),
      currency: (row['currency'] ?? 'EGP').toString(),
      dateDisplay: dateDisp,
      dateSortKey: dateDisp,
      status: status,
      rejectionReason: _readReason(row),
      raw: row,
    );
  }

  /// Build from `/mobile_payment_request_data` row.
  /// Backend now emits canonical `request_status` text (Pending/Approved/
  /// Rejected); we keep the `approved_flag` mapping as a fallback for older
  /// rows.
  static ActivityEntry? fromPaymentRequest(Map<String, dynamic> row) {
    final canonical = row['request_status']?.toString().trim() ?? '';
    String status;
    if (canonical.isNotEmpty) {
      status = canonical;
    } else {
      final flag = row['approved_flag']?.toString();
      if (flag == '1') {
        status = 'Approved';
      } else if (flag == '0') {
        status = 'Rejected';
      } else {
        status = 'Pending';
      }
    }
    // Per Track Requests contract: do NOT filter by status — show every row.
    final id = _toInt(row['payment_request_id']);
    if (id <= 0) return null;
    // Prefer added_date2 (yyyy-MM-dd hh:mm AM/PM) — request_date is RFC-1123
    // for payments and won't string-sort correctly across endpoints.
    final dateDisp =
        (row['added_date2'] ?? row['request_date'] ?? '').toString();
    return ActivityEntry(
      kind: ActivityKind.paymentRequest,
      recordId: id,
      subject: (row['display_name'] ?? row['class_id'] ?? '').toString(),
      instructor: (row['instructor_name'] ?? '').toString(),
      amount: _toNum(row['money_paid']),
      currency: (row['currency'] ?? 'EGP').toString(),
      dateDisplay: dateDisp,
      dateSortKey: dateDisp,
      status: status,
      rejectionReason: _readReason(row),
      raw: row,
    );
  }
}

/// Group of activity entries belonging to the same subject (display_name).
class ActivityGroup {
  final String subject;
  final String instructor;
  final List<ActivityEntry> entries;

  ActivityGroup({
    required this.subject,
    required this.instructor,
    required this.entries,
  });

  String get lastDateDisplay =>
      entries.isEmpty ? '' : entries.first.dateDisplay;

  /// Pretty-printed last-activity date using [formatActivityDate].
  String get lastDateFormatted => formatActivityDate(lastDateDisplay);

  int get count => entries.length;

  /// Counts per kind (only kinds that occur — no zero entries).
  Map<ActivityKind, int> get kindBreakdown {
    final m = <ActivityKind, int>{};
    for (final e in entries) {
      m[e.kind] = (m[e.kind] ?? 0) + 1;
    }
    return m;
  }

  /// Sum of every entry's amount (signed). Used as a quick "wallet impact"
  /// indicator when the group represents wallet activity.
  num get totalAmount =>
      entries.fold<num>(0, (sum, e) => sum + e.amount);

  /// Currency to use for [totalAmount] — picks the first non-empty value.
  String get currency =>
      entries.firstWhere((e) => e.currency.isNotEmpty,
              orElse: () => entries.first).currency;
}

/// Group a flat list by subject. Preserves the input order within each group
/// (callers should sort first if a particular order is required).
List<ActivityGroup> groupBySubject(List<ActivityEntry> entries) {
  final map = <String, List<ActivityEntry>>{};
  final instructors = <String, String>{};
  for (final e in entries) {
    final key = e.subject.trim().isEmpty ? '—' : e.subject.trim();
    map.putIfAbsent(key, () => <ActivityEntry>[]).add(e);
    if ((instructors[key] ?? '').isEmpty && e.instructor.isNotEmpty) {
      instructors[key] = e.instructor;
    }
  }
  return map.entries
      .map((kv) => ActivityGroup(
            subject: kv.key,
            instructor: instructors[kv.key] ?? '',
            entries: kv.value,
          ))
      .toList();
}

/// Routing helper — returns the extra payload for the universal-receipt route.
Map<String, dynamic> universalReceiptExtra(ActivityEntry entry) => {
      'receiptType': entry.receiptType,
      'recordId': entry.recordId,
    };

/// Convenience constant mirroring the existing route.
const String universalReceiptRoute = RouteNames.universalReceipt;
