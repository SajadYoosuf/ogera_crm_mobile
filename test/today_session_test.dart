import 'package:flutter_test/flutter_test.dart';
import 'package:ogera_crm_mobile/features/attendance/data/today_session.dart';

void main() {
  test('open record from the real server shape is an open session', () {
    final s = parseTodaySession({
      'id': 1,
      'date': '2026-12-03',
      'checkin_at': '2026-12-03T15:55:17.594736',
      'checkout_at': null,
      'checkin_lat': 10.9987001,
      'checkin_lng': 76.0724183,
      'is_open': true,
    });
    expect(s, isNotNull);
    expect(s!.isOpen, isTrue);
    // Naive timestamps are IST (+05:30): 15:55 IST is 10:25 UTC.
    expect(s.checkinAt, DateTime.utc(2026, 12, 3, 10, 25, 17, 594, 736));
  });

  test('closed record is not open', () {
    final s = parseTodaySession({
      'checkin_at': '2026-12-03T09:00:00',
      'checkout_at': '2026-12-03T17:00:00',
      'is_open': false,
    });
    expect(s!.isOpen, isFalse);
  });

  test('null body means no session today', () {
    expect(parseTodaySession(null), isNull);
  });

  test('accepts the older session wrapper', () {
    final s = parseTodaySession({
      'session': {'check_in_time': '2026-12-03T09:00:00Z', 'check_out_time': null},
    });
    expect(s!.isOpen, isTrue);
  });
}
