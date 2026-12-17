class AppConstants {
  // Backend base URL, overridable per build so the phone reaches the same backend as the web.
  // "localhost" is the phone itself, so pings never reach the PC backend unless this is set, e.g.
  //   flutter run --dart-define=API_BASE_URL=http://192.168.0.103:8000/api/v1
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://api.crm.ogera.biz/api/v1',
  );

  // Attendance endpoints
  static const String checkinPath = '/attendance/checkin';
  static const String checkoutPath = '/attendance/checkout';
  static const String attendanceTodayPath = '/attendance/today';
  static const String attendanceMonthPath = '/attendance/month';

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


  // Leads endpoints
  static const String leadsPath = '/leads';
  static const String leadSourcesPath = '/lead-sources';
  static const String leadStatusesPath = '/leads/statuses';
  static const String branchesPath = '/branches';
  // Location tracking
  static const int locationDistanceThresholdMeters = 50;
  static const int locationAddressRefreshSeconds = 30;
  static const int connectionLostThresholdSeconds = 180; // 3 min
}

