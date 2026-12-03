import 'today_session.dart';

/// One calendar day from GET /attendance/month.
/// `status` is one of: present, active, absent, off, future.
class DayRecord {
  final DateTime date;
  final String status;
  final DateTime? checkinAt;
  final DateTime? checkoutAt;
  final int? durationMinutes;
  final double? distanceKm;

  const DayRecord({
    required this.date,
    required this.status,
    this.checkinAt,
    this.checkoutAt,
    this.durationMinutes,
    this.distanceKm,
  });

  factory DayRecord.fromJson(Map<String, dynamic> json) {
    final parts = (json['date'] as String).split('-');
    return DayRecord(
      date: DateTime(int.parse(parts[0]), int.parse(parts[1]), int.parse(parts[2])),
      status: json['status'] as String,
      checkinAt: parseIst(json['checkin_at']),
      checkoutAt: parseIst(json['checkout_at']),
      durationMinutes: (json['duration_minutes'] as num?)?.toInt(),
      distanceKm: (json['distance_km'] as num?)?.toDouble(),
    );
  }
}

class MonthStats {
  final int presentDays;
  final int absentDays;
  final double totalHours;
  final double totalKm;
  final String? avgCheckinTime;

  const MonthStats({
    required this.presentDays,
    required this.absentDays,
    required this.totalHours,
    required this.totalKm,
    this.avgCheckinTime,
  });

  factory MonthStats.fromJson(Map<String, dynamic> json) => MonthStats(
        presentDays: (json['present_days'] as num).toInt(),
        absentDays: (json['absent_days'] as num).toInt(),
        totalHours: (json['total_hours'] as num).toDouble(),
        totalKm: (json['total_km'] as num).toDouble(),
        avgCheckinTime: json['avg_checkin_time'] as String?,
      );
}

class MonthAttendance {
  final List<DayRecord> days;
  final MonthStats summary;

  const MonthAttendance({required this.days, required this.summary});

  factory MonthAttendance.fromJson(Map<String, dynamic> json) => MonthAttendance(
        days: [
          for (final d in json['days'] as List) DayRecord.fromJson(d as Map<String, dynamic>),
        ],
        summary: MonthStats.fromJson(json['summary'] as Map<String, dynamic>),
      );
}
