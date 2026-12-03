import 'package:flutter/foundation.dart';
import 'package:dio/dio.dart';
import '../../../core/api_client.dart';
import '../../../core/constants.dart';

/// Shared state for the three-step password reset:
///   1. request  — email in, 6-digit code emailed     (codeSent)
///   2. verify   — code in, short-lived reset token out
///   3. reset    — token + new password                 (passwordReset)
class PasswordResetState {
  final bool isLoading;
  final bool passwordReset;
  final String? error;

  const PasswordResetState({
    this.isLoading = false,
    this.passwordReset = false,
    this.error,
  });

  PasswordResetState copyWith({
    bool? isLoading,
    bool? passwordReset,
    String? error,
  }) =>
      PasswordResetState(
        isLoading: isLoading ?? this.isLoading,
        passwordReset: passwordReset ?? this.passwordReset,
        error: error,
      );
}

class PasswordResetProvider extends ChangeNotifier {
  PasswordResetState _state = const PasswordResetState();

  PasswordResetState get state => _state;

  void _emit(PasswordResetState next) {
    _state = next;
    notifyListeners();
  }

  /// Step 1. Returns true when the server accepted the email and emailed a code.
  Future<bool> requestCode(String email) async {
    _emit(_state.copyWith(isLoading: true, error: null));
    try {
      print('passwordResetRequestPath: ${AppConstants.passwordResetRequestPath}');
      print('receiveTimeout: ${AppConstants.passwordResetRequestTimeout}');
      final Response res = await apiClient.post(
        AppConstants.passwordResetRequestPath,
        data: {'email': email},
        receiveTimeout: AppConstants.passwordResetRequestTimeout,
      );
      print('response:');
      print('result from requestCode: $res');
    
      _emit(_state.copyWith(isLoading: false));
      return true;
    } on DioException catch (e) {
      print('error: $e');
      _emit(_state.copyWith(
        isLoading: false,
        error: _messageFor(e, 'Could not send the code. Please try again.'),
      ));
      return false;
    }
  }

  /// Step 2. Returns the reset token when the code is correct, otherwise null.
  Future<String?> verifyCode(String email, String code) async {
    _emit(_state.copyWith(isLoading: true, error: null));
    try {
      final res = await apiClient.post(
        AppConstants.passwordResetVerifyPath,
        data: {'email': email, 'code': code},
      );
      final token = (res.data as Map<String, dynamic>)['reset_token'] as String;
      _emit(_state.copyWith(isLoading: false));
      return token;
    } on DioException catch (e) {
      _emit(_state.copyWith(
        isLoading: false,
        error: _messageFor(e, 'That code is not valid. Please try again.'),
      ));
      return null;
    }
  }

  /// Step 3. Sets the new password using the token from step 2.
  Future<bool> confirmReset(String resetToken, String newPassword) async {
    _emit(_state.copyWith(isLoading: true, error: null));
    try {
      await apiClient.post(
        AppConstants.passwordResetConfirmPath,
        data: {'reset_token': resetToken, 'new_password': newPassword},
      );
      _emit(_state.copyWith(isLoading: false, passwordReset: true));
      return true;
    } on DioException catch (e) {
      _emit(_state.copyWith(
        isLoading: false,
        error: _messageFor(e, 'Could not update your password. Please try again.'),
      ));
      return false;
    }
  }

  /// Prefers the server's own one-sentence `detail`; falls back to [fallback].
  String _messageFor(DioException e, String fallback) {
    if (e.type == DioExceptionType.connectionError ||
        e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.unknown) {
      return 'No internet connection. Please check your network.';
    }
    if (e.type == DioExceptionType.receiveTimeout ||
        e.type == DioExceptionType.sendTimeout) {
      return 'The server is taking too long to respond. Please wait a moment and try again.';
    }
    final data = e.response?.data;
    if (data is Map && data['detail'] is String) {
      return data['detail'] as String;
    }
    return fallback;
  }
}
