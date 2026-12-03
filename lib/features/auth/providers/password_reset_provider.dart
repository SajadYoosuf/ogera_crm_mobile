import 'package:flutter/foundation.dart';
import 'package:dio/dio.dart';
import '../../../core/api_client.dart';
import '../../../core/constants.dart';

class PasswordResetState {
  final bool isLoading;
  final bool emailSent;
  final bool passwordReset;
  final bool tokenInvalid;
  final String? error;

  const PasswordResetState({
    this.isLoading = false,
    this.emailSent = false,
    this.passwordReset = false,
    this.tokenInvalid = false,
    this.error,
  });

  PasswordResetState copyWith({
    bool? isLoading,
    bool? emailSent,
    bool? passwordReset,
    bool? tokenInvalid,
    String? error,
  }) =>
      PasswordResetState(
        isLoading: isLoading ?? this.isLoading,
        emailSent: emailSent ?? this.emailSent,
        passwordReset: passwordReset ?? this.passwordReset,
        tokenInvalid: tokenInvalid ?? this.tokenInvalid,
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

  Future<void> requestReset(String email) async {
    _emit(_state.copyWith(isLoading: true, error: null));
    try {
      await apiClient.post(
        AppConstants.passwordResetRequestPath,
        data: {'email': email},
      );
      // Always show "check your email" — never reveal if the email exists
      _emit(_state.copyWith(isLoading: false, emailSent: true));
    } on DioException catch (e) {
      if (e.type == DioExceptionType.connectionError ||
          e.type == DioExceptionType.unknown) {
        _emit(_state.copyWith(
          isLoading: false,
          error: 'No internet connection. Please check your network.',
        ));
      } else {
        // For any server error, still show success to avoid email enumeration
        _emit(_state.copyWith(isLoading: false, emailSent: true));
      }
    }
  }

  Future<void> confirmReset(String token, String newPassword) async {
    _emit(_state.copyWith(isLoading: true, error: null));
    try {
      await apiClient.post(
        AppConstants.passwordResetConfirmPath,
        data: {'token': token, 'new_password': newPassword},
      );
      _emit(_state.copyWith(isLoading: false, passwordReset: true));
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      if (status == 400 || status == 404 || status == 410) {
        _emit(_state.copyWith(isLoading: false, tokenInvalid: true));
      } else if (e.type == DioExceptionType.connectionError ||
          e.type == DioExceptionType.unknown) {
        _emit(_state.copyWith(
          isLoading: false,
          error: 'No internet connection. Please check your network.',
        ));
      } else {
        _emit(_state.copyWith(
          isLoading: false,
          error: 'Something went wrong. Please try again.',
        ));
      }
    }
  }
}
