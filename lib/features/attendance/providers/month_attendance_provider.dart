import 'package:flutter/foundation.dart';
import '../../../core/api_client.dart';
import '../../../core/constants.dart';
import '../data/month_attendance.dart';

class MonthAttendanceProvider extends ChangeNotifier {
  MonthAttendanceProvider() : _month = _startOfMonth(DateTime.now());

  DateTime _month;
  MonthAttendance? _data;
  bool _loading = false;
  bool _failed = false;
  int _requestId = 0;

  DateTime get month => _month;
  MonthAttendance? get data => _data;
  bool get loading => _loading;
  bool get failed => _failed;
  bool get canGoForward => _month.isBefore(_startOfMonth(DateTime.now()));

  Future<void> shift(int delta) async {
    if (delta > 0 && !canGoForward) return;
    _month = DateTime(_month.year, _month.month + delta, 1);
    _data = null;
    notifyListeners();
    await load();
  }

  Future<void> load() async {
    final id = ++_requestId;
    _loading = true;
    _failed = false;
    notifyListeners();
    try {
      final res = await apiClient.get(
        AppConstants.attendanceMonthPath,
        params: {'year': _month.year, 'month': _month.month},
      );
      if (id != _requestId) return;
      _data = MonthAttendance.fromJson(res.data as Map<String, dynamic>);
    } catch (_) {
      if (id != _requestId) return;
      _failed = true;
    }
    _loading = false;
    notifyListeners();
  }

  static DateTime _startOfMonth(DateTime d) => DateTime(d.year, d.month, 1);
}
