import 'package:flutter/foundation.dart';
import 'package:dio/dio.dart';
import '../../../core/api_client.dart';
import '../../../core/constants.dart';
import '../data/today_session.dart';
import '../models/attendance_state.dart';

class AttendanceProvider extends ChangeNotifier {
  AttendanceState _state = const AttendanceState();

  AttendanceState get state => _state;

  void _emit(AttendanceState next) {
    _state = next;
    notifyListeners();
  }

  Future<void> fetchToday() async {
    try {
      final res = await apiClient.get(AppConstants.attendanceTodayPath);
      final session = parseTodaySession(res.data);

      if (session == null) {
        _emit(_state.copyWith(sessionStatus: SessionStatus.noSession));
        return;
      }

      _emit(_state.copyWith(
        sessionStatus:
            session.isOpen ? SessionStatus.active : SessionStatus.closedToday,
        checkedInAt: session.checkinAt.toLocal(),
        error: null,
      ));
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) {
        _emit(_state.copyWith(sessionStatus: SessionStatus.noSession));
      }
      // Keep the last known state. If nothing is known yet, say so instead
      // of showing the loading skeleton forever.
      if (_state.sessionStatus == SessionStatus.unknown) {
        _emit(_state.copyWith(sessionStatus: SessionStatus.unavailable));
      }
    }
  }

  /// The server answers 409 when today already has a record, open or closed.
  /// That is not an error for the user: an open session means "go live",
  /// and a closed one means "already done today" (shown as info, not a banner).
  Future<CheckinOutcome> checkIn(double latitude, double longitude) async {
    _emit(_state.copyWith(isLoading: true, error: null));
    try {
      await apiClient.post(AppConstants.checkinPath, data: {
        'latitude': latitude,
        'longitude': longitude,
      });
      await fetchToday();
      _emit(_state.copyWith(isLoading: false));
      return CheckinOutcome.created;
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      if (status == 409) {
        await fetchToday();
        _emit(_state.copyWith(isLoading: false, error: null));
        return _state.sessionStatus == SessionStatus.active
            ? CheckinOutcome.resumed
            : CheckinOutcome.alreadyClosed;
      }
      String msg = 'Check-in failed. Please try again.';
      if (status == 403) {
        _emit(_state.copyWith(isLoading: false, error: null, checkinForbidden: true));
        return CheckinOutcome.failed;
      }
      _emit(_state.copyWith(isLoading: false, error: msg));
      return CheckinOutcome.failed;
    }
  }

  Future<bool> checkOut() async {
    _emit(_state.copyWith(isLoading: true, error: null));
    try {
      await apiClient.post(AppConstants.checkoutPath);
      _emit(_state.copyWith(
        isLoading: false,
        sessionStatus: SessionStatus.closedToday,
        checkedInAt: null,
        currentAddress: null,
        lastPingSentAt: null,
      ));
      return true;
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      String msg = 'Check-out failed. Please try again.';
      if (status == 404 || status == 409) {
        await fetchToday();
        msg = 'Session already ended.';
      }
      _emit(_state.copyWith(isLoading: false, error: msg));
      return false;
    }
  }

  void updateAddress(String? address) {
    _emit(_state.copyWith(currentAddress: address));
  }

  void updateNetworkState(NetworkState network) {
    _emit(_state.copyWith(networkState: network));
  }

  void updateMovementState(MovementState movement) {
    _emit(_state.copyWith(movementState: movement));
  }

  void markPingSent({bool throttled = false}) {
    _emit(_state.copyWith(
      lastPingSentAt: DateTime.now(),
      isThrottled: throttled,
    ));
  }

  /// M4: If there is an open session from a previous day (IST), close it
  /// silently. Returns a toast message to show, or null if nothing was done.
  Future<String?> closeStaleSessionIfNeeded() async {
    if (_state.sessionStatus != SessionStatus.active) return null;
    final checkedIn = _state.checkedInAt;
    if (checkedIn == null) return null;

    final todayIst = _todayInIst();
    final sessionDayIst = _toIstDate(checkedIn);

    if (!sessionDayIst.isBefore(todayIst)) return null;

    // Session is from a previous day — close it silently
    try {
      await apiClient.post(AppConstants.checkoutPath);
      _emit(_state.copyWith(
        sessionStatus: SessionStatus.noSession,
        checkedInAt: null,
        currentAddress: null,
        lastPingSentAt: null,
      ));
      return "Yesterday's session was closed automatically.";
    } on DioException {
      return "Yesterday's session couldn't be closed. Please check out manually.";
    }
  }

  static DateTime _todayInIst() {
    final now = DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 30));
    return DateTime(now.year, now.month, now.day);
  }

  static DateTime _toIstDate(DateTime dt) {
    final ist = dt.toUtc().add(const Duration(hours: 5, minutes: 30));
    return DateTime(ist.year, ist.month, ist.day);
  }
}
