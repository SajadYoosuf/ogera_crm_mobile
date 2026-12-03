import 'package:flutter/foundation.dart';
import 'package:dio/dio.dart';
import '../../../core/api_client.dart';
import '../../../core/constants.dart';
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
      final data = res.data as Map<String, dynamic>?;

      if (data == null || data['session'] == null) {
        _emit(_state.copyWith(sessionStatus: SessionStatus.noSession));
        return;
      }

      final session = data['session'] as Map<String, dynamic>;
      final checkinStr = session['check_in_time'] as String?;
      final isOpen = session['check_out_time'] == null;

      _emit(_state.copyWith(
        sessionStatus: isOpen ? SessionStatus.active : SessionStatus.noSession,
        checkedInAt:
            checkinStr != null ? DateTime.tryParse(checkinStr)?.toLocal() : null,
        error: null,
      ));
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) {
        _emit(_state.copyWith(sessionStatus: SessionStatus.noSession));
      }
      // non-fatal — keep last known state
    }
  }

  Future<bool> checkIn(double? latitude, double? longitude) async {
    _emit(_state.copyWith(isLoading: true, error: null));
    try {
      await apiClient.post(AppConstants.checkinPath, data: {
        'latitude': latitude,
        'longitude': longitude,
      });
      await fetchToday();
      _emit(_state.copyWith(isLoading: false));
      return true;
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      String msg = 'Check-in failed. Please try again.';
      if (status == 409) {
        await fetchToday(); // already checked in — sync state
        msg = 'You are already checked in.';
      } else if (status == 403) {
        msg = 'Check-in is only available for field staff.';
      }
      _emit(_state.copyWith(isLoading: false, error: msg));
      return false;
    }
  }

  Future<bool> checkOut() async {
    _emit(_state.copyWith(isLoading: true, error: null));
    try {
      await apiClient.post(AppConstants.checkoutPath);
      _emit(_state.copyWith(
        isLoading: false,
        sessionStatus: SessionStatus.noSession,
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
