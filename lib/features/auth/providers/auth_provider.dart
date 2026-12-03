import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:dio/dio.dart';
import '../../../core/api_client.dart';
import '../../../core/constants.dart';
import '../models/auth_state.dart';

class AuthProvider extends ChangeNotifier {
  AuthState _state = const AuthState();

  AuthState get state => _state;

  void _emit(AuthState next) {
    _state = next;
    notifyListeners();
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
        roleSlug: claims['role']?.toString(),
        name: claims['name']?.toString(),
      ));
    } catch (_) {
      await apiClient.clearToken();
      _emit(_state.copyWith(status: AuthStatus.unauthenticated));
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
      _emit(_state.copyWith(
        status: AuthStatus.authenticated,
        employeeId: claims['sub']?.toString(),
        tenantSlug: claims['tenant']?.toString(),
        roleSlug: claims['role']?.toString(),
        name: claims['name']?.toString(),
        isLoading: false,
      ));
    } on DioException catch (e) {
      _emit(_state.copyWith(
        isLoading: false,
        error: _mapDioError(e),
      ));
    }
  }

  Future<void> logout() async {
    await apiClient.clearToken();
    _emit(const AuthState(status: AuthStatus.unauthenticated));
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
