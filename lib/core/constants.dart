class AppConstants {
  static const String apiBaseUrl = 'https://api.ogera.app/api/v1';

  // Attendance endpoints
  static const String checkinPath = '/attendance/checkin';
  static const String checkoutPath = '/attendance/checkout';
  static const String attendanceTodayPath = '/attendance/today';

  // Location endpoint
  static const String locationPingPath = '/staff/location';

  // Auth endpoints
  static const String loginPath = '/auth/login';
  static const String passwordResetRequestPath = '/password-reset/request';
  static const String passwordResetConfirmPath = '/password-reset/confirm';

  // Location tracking
  static const int locationDistanceThresholdMeters = 50;
  static const int locationAddressRefreshSeconds = 30;
  static const int connectionLostThresholdSeconds = 180; // 3 min
}
