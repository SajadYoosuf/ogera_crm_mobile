import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:dio/dio.dart';
import '../../../core/api_client.dart';
import '../../../core/constants.dart';
import '../models/auth_state.dart';


class AuthProvider extends ChangeNotifier {
  AuthState _state = const AuthState();

  AuthState get state => _state;

  void _emit(AuthState next) {
    _state = next;
    if (SchedulerBinding.instance.schedulerPhase != SchedulerPhase.idle &&
        SchedulerBinding.instance.schedulerPhase != SchedulerPhase.postFrameCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (hasListeners) notifyListeners();
      });
    } else {
      notifyListeners();
    }
  }

  Future<void> init() async {
    final token = await apiClient.getToken();
    if (token == null) {
      _emit(_state.copyWith(status: AuthStatus.unauthenticated));
      return;
    }
    // Decode JWT payload to read claims without a library dependency
    try {
      final parts = token.split('.');
      if (parts.length != 3) throw const FormatException('bad jwt');
      final payload = utf8.decode(
        base64Url.decode(base64Url.normalize(parts[1])),
      );
      final claims = jsonDecode(payload) as Map<String, dynamic>;
      _emit(_state.copyWith(
        status: AuthStatus.authenticated,
        employeeId: claims['sub']?.toString(),
        tenantSlug: claims['tenant']?.toString(),
      ));
    } catch (_) {
      await apiClient.clearToken();
      _emit(_state.copyWith(status: AuthStatus.unauthenticated));
      return;
    }
    // Wire the 401 → logout interceptor now that we have a valid session.
    ApiClient.onUnauthorized = logout;
    // The JWT carries only sub, tenant and phf, so role and name come from /auth/me.
    await _loadProfile();
  }

  Future<void> _loadProfile() async {
    try {
      final res = await apiClient.get(AppConstants.mePath);
      final employee = res.data['employee'] as Map<String, dynamic>;
      _emit(_state.copyWith(
        employeeId: employee['id']?.toString(),
        name: employee['name']?.toString(),
        email: employee['email']?.toString(),
        roleSlug: employee['role_slug']?.toString(),
        companyName: _companyName(res.data),
      ));
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) {
        await apiClient.clearToken();
        _emit(const AuthState(status: AuthStatus.unauthenticated));
      }
      // Other failures keep the session; role stays empty until the next load.
   }
  }

  Future<void> login(String email, String password) async {
    _emit(_state.copyWith(isLoading: true, error: null));
    try {
      final res = await apiClient.post(
        AppConstants.loginPath,
        data: {'email': email, 'password': password},
      );
      final token = res.data['access_token'] as String;
      await apiClient.saveToken(token);

      final parts = token.split('.');
      final payload = utf8.decode(
        base64Url.decode(base64Url.normalize(parts[1])),
      );
      final claims = jsonDecode(payload) as Map<String, dynamic>;
      // Role and name are not in the JWT; the login response carries the employee.
      final employee = res.data['employee'] as Map<String, dynamic>;
      _emit(_state.copyWith(
        status: AuthStatus.authenticated,
        employeeId: employee['id']?.toString() ?? claims['sub']?.toString(),
        tenantSlug: claims['tenant']?.toString(),
        roleSlug: employee['role_slug']?.toString(),
        name: employee['name']?.toString(),
        email: employee['email']?.toString(),
        companyName: _companyName(res.data),
        isLoading: false,
      ));
      // Wire the 401 → logout interceptor for the new session.
      ApiClient.onUnauthorized = logout;
    } on DioException catch (e) {
      _emit(_state.copyWith(
        isLoading: false,
        error: _mapDioError(e),
      ));
    }
  }

  static String? _companyName(Object? body) {
    final company = body is Map ? body['company'] : null;
    return company is Map ? company['name']?.toString() : null;
  }

  Future<void> logout({String? reason}) async {
    // Clear the callback first to prevent re-entrant logout if the token
    // clear itself triggers a network call that returns 401.
    ApiClient.onUnauthorized = null;
    await apiClient.clearToken();
    _emit(AuthState(status: AuthStatus.unauthenticated, error: reason));
  }

  String _mapDioError(DioException e) {
    if (e.type == DioExceptionType.connectionError ||
        e.type == DioExceptionType.unknown) {
      return 'No internet connection. Please check your network.';
    }
    final status = e.response?.statusCode;
    if (status == 401 || status == 403) {
      return 'Incorrect email or password.';
    }
    if (status == 423) {
      return 'Your account has been locked. Contact your manager.';
    }
    return 'Something went wrong. Please try again.';
  }
}
