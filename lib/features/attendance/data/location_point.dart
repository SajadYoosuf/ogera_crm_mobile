/// Lifecycle of one saved location point.
///
///   pending  → saved on the phone, waiting to upload
///   sending  → claimed by an uploader right now (claimed_at is set)
///   sent     → the server accepted it; kept for 7 days for the day view
///   rejected → the server refused it with a 4xx; never retried
class PointStatus {
  static const pending = 'pending';
  static const sending = 'sending';
  static const sent = 'sent';
  static const rejected = 'rejected';

  const PointStatus._();
}

class LocationPoint {
  final int? id;
  final double latitude;
  final double longitude;
  final double? accuracyM;

  /// UTC. Stored as epoch milliseconds.
  final DateTime recordedAt;
  final String status;
  final int attempts;
  final String? lastError;
  final DateTime? sentAt;

  const LocationPoint({
    this.id,
    required this.latitude,
    required this.longitude,
    this.accuracyM,
    required this.recordedAt,
    required this.status,
    this.attempts = 0,
    this.lastError,
    this.sentAt,
  });

  /// A new point, ready to be saved on the phone.
  factory LocationPoint.pending({
    required double latitude,
    required double longitude,
    double? accuracyM,
    required DateTime recordedAt,
  }) =>
      LocationPoint(
        latitude: latitude,
        longitude: longitude,
        accuracyM: accuracyM,
        recordedAt: recordedAt.toUtc(),
        status: PointStatus.pending,
      );

  factory LocationPoint.fromRow(Map<String, Object?> row) => LocationPoint(
        id: row['id'] as int,
        latitude: (row['latitude'] as num).toDouble(),
        longitude: (row['longitude'] as num).toDouble(),
        accuracyM: (row['accuracy_m'] as num?)?.toDouble(),
        recordedAt: DateTime.fromMillisecondsSinceEpoch(
            row['recorded_at'] as int,
            isUtc: true),
        status: row['status'] as String,
        attempts: row['attempts'] as int,
        lastError: row['last_error'] as String?,
        sentAt: row['sent_at'] == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(row['sent_at'] as int,
                isUtc: true),
      );

  Map<String, Object?> toRow() => <String, Object?>{
        'latitude': latitude,
        'longitude': longitude,
        'accuracy_m': accuracyM,
        'recorded_at': recordedAt.millisecondsSinceEpoch,
        'status': status,
        'attempts': attempts,
        'last_error': lastError,
        'sent_at': sentAt?.millisecondsSinceEpoch,
      };
}
