class AppConstants {
  static const String apiBaseUrl = 'http://localhost:8000/api/v1';

  // Attendance endpoints
  static const String checkinPath = '/attendance/checkin';
  static const String checkoutPath = '/attendance/checkout';
  static const String attendanceTodayPath = '/attendance/today';

  // Location endpoint
  static const String locationPingPath = '/staff/location';

  // Auth endpoints
  static const String loginPath = '/auth/login';
  static const String mePath = '/auth/me';
  static const String passwordResetRequestPath = '/auth/password-reset/request';
  // The server sends the reset email before replying, which can take 20 s+.
  static const Duration passwordResetRequestTimeout = Duration(seconds: 60);
  static const String passwordResetVerifyPath = '/auth/password-reset/verify';
  static const String passwordResetConfirmPath = '/auth/password-reset/reset';

  // Location tracking
  static const int locationDistanceThresholdMeters = 50;
  static const int locationAddressRefreshSeconds = 30;
  static const int connectionLostThresholdSeconds = 180; // 3 min
}
