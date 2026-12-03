/// Today's attendance record as returned by GET /attendance/today.
///
/// The server sends the record flat, or `null` when there is none:
///   {"id": 1, "date": "2026-12-03", "checkin_at": "2026-12-03T15:55:17",
///    "checkout_at": null, "checkin_lat": 10.99, "checkin_lng": 76.07,
///    "is_open": true}
///
/// Timestamps have no zone and are IST. They are read as IST, so elapsed time
/// is right on any device clock.
class TodaySession {
  final DateTime checkinAt;
  final DateTime? checkoutAt;

  const TodaySession({required this.checkinAt, this.checkoutAt});

  bool get isOpen => checkoutAt == null;
}

/// Parses the body of GET /attendance/today. Returns null when there is no
/// record for today. Also accepts a `session` wrapper, in case the shape changes.
TodaySession? parseTodaySession(Object? body) {
  if (body is! Map) return null;
  final raw = body['session'] is Map ? body['session'] as Map : body;

  final checkin = parseIst(raw['checkin_at'] ?? raw['check_in_time']);
  if (checkin == null) return null;

  final checkout = parseIst(raw['checkout_at'] ?? raw['check_out_time']);
  return TodaySession(checkinAt: checkin, checkoutAt: checkout);
}

DateTime? parseIst(Object? value) {
  if (value is! String || value.isEmpty) return null;
  final hasZone = RegExp(r'(Z|[+-]\d\d:?\d\d)$').hasMatch(value);
  final parsed = DateTime.tryParse(hasZone ? value : '$value+05:30');
  return parsed?.toUtc();
}
