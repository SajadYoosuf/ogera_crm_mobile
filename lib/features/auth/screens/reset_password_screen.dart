import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/theme.dart';
import '../providers/password_reset_provider.dart';
import '../../../shared/widgets/app_text_field.dart';
import '../../../shared/widgets/app_button.dart';
import '../widgets/password_reset_widgets.dart';
import 'forgot_password_screen.dart';

/// Step 3 of 3 — set the new password. [resetToken] comes from step 2.
class ResetPasswordScreen extends StatefulWidget {
  final String resetToken;
  const ResetPasswordScreen({super.key, required this.resetToken});

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  final _newPasswordCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  // Owned here so _submit (which runs on this State's context) can reach it.
  final _resetProvider = PasswordResetProvider();
  bool _obscureNew = true;
  bool _obscureConfirm = true;
  String? _newPasswordError;
  String? _confirmError;

  @override
  void dispose() {
    _newPasswordCtrl.dispose();
    _confirmCtrl.dispose();
    _resetProvider.dispose();
    super.dispose();
  }

  bool _validate() {
    bool ok = true;
    setState(() {
      _newPasswordError = null;
      _confirmError = null;

      if (_newPasswordCtrl.text.length < 8) {
        _newPasswordError = 'Password must be at least 8 characters.';
        ok = false;
      }
      if (_confirmCtrl.text != _newPasswordCtrl.text) {
        _confirmError = 'Passwords do not match.';
        ok = false;
      }
    });
    return ok;
  }

  Future<void> _submit() async {
    if (!_validate()) return;
    await _resetProvider.confirmReset(
      widget.resetToken,
      _newPasswordCtrl.text,
    );
  }

  /// "Start over" — back to login, then straight to step 1 again.
  void _startOver() {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const ForgotPasswordScreen()),
      (route) => route.isFirst,
    );
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider.value(
      value: _resetProvider,
      child: Consumer<PasswordResetProvider>(
        builder: (context, provider, _) {
          final state = provider.state;

          return Scaffold(
            backgroundColor: AppColors.bodyBg,
            appBar: AppBar(
              backgroundColor: AppColors.bodyBg,
              leading: state.passwordReset
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.arrow_back_ios_new_rounded,
                          size: 18),
                      color: AppColors.textBody,
                      onPressed: () => Navigator.pop(context),
                    ),
              automaticallyImplyLeading: false,
              title: const Text('Set new password'),
              elevation: 0,
              surfaceTintColor: Colors.transparent,
            ),
            body: SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
                child: state.passwordReset
                    ? _SuccessView(
                        onBackToLogin: () => Navigator.of(context)
                            .popUntil((route) => route.isFirst),
                      )
                    : _FormView(
                        newPasswordCtrl: _newPasswordCtrl,
                        confirmCtrl: _confirmCtrl,
                        obscureNew: _obscureNew,
                        obscureConfirm: _obscureConfirm,
                        newPasswordError: _newPasswordError,
                        confirmError: _confirmError,
                        isLoading: state.isLoading,
                        apiError: state.error,
                        onToggleNew: () =>
                            setState(() => _obscureNew = !_obscureNew),
                        onToggleConfirm: () =>
                            setState(() => _obscureConfirm = !_obscureConfirm),
                        onNewChanged: (_) {
                          if (_newPasswordError != null) {
                            setState(() => _newPasswordError = null);
                          }
                        },
                        onConfirmChanged: (_) {
                          if (_confirmError != null) {
                            setState(() => _confirmError = null);
                          }
                        },
                        onSubmit: _submit,
                        onStartOver: _startOver,
                      ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _FormView extends StatelessWidget {
  final TextEditingController newPasswordCtrl;
  final TextEditingController confirmCtrl;
  final bool obscureNew;
  final bool obscureConfirm;
  final String? newPasswordError;
  final String? confirmError;
  final bool isLoading;
  final String? apiError;
  final VoidCallback onToggleNew;
  final VoidCallback onToggleConfirm;
  final ValueChanged<String> onNewChanged;
  final ValueChanged<String> onConfirmChanged;
  final VoidCallback onSubmit;
  final VoidCallback onStartOver;

  const _FormView({
    required this.newPasswordCtrl,
    required this.confirmCtrl,
    required this.obscureNew,
    required this.obscureConfirm,
    required this.newPasswordError,
    required this.confirmError,
    required this.isLoading,
    required this.apiError,
    required this.onToggleNew,
    required this.onToggleConfirm,
    required this.onNewChanged,
    required this.onConfirmChanged,
    required this.onSubmit,
    required this.onStartOver,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const PasswordResetStepLabel(step: 3),
        const SizedBox(height: 12),
        Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            color: AppColors.accentGreenTint,
            borderRadius: BorderRadius.circular(16),
          ),
          child: const Icon(Icons.key_rounded,
              color: AppColors.accentGreen, size: 28),
        ),
        const SizedBox(height: 20),
        Text('Set new password',
            style: Theme.of(context).textTheme.headlineLarge),
        const SizedBox(height: 8),
        Text(
          'Choose a strong password of at least 8 characters.',
          style: Theme.of(context)
              .textTheme
              .bodyMedium
              ?.copyWith(color: AppColors.textMuted, height: 1.5),
        ),
        const SizedBox(height: 32),

        AppTextField(
          controller: newPasswordCtrl,
          label: 'New password',
          hint: '••••••••',
          obscureText: obscureNew,
          textInputAction: TextInputAction.next,
          errorText: newPasswordError,
          onChanged: onNewChanged,
          suffixIcon: IconButton(
            onPressed: onToggleNew,
            icon: Icon(
              obscureNew
                  ? Icons.visibility_off_outlined
                  : Icons.visibility_outlined,
              color: AppColors.textMuted,
              size: 20,
            ),
          ),
        ),
        const SizedBox(height: 20),

        AppTextField(
          controller: confirmCtrl,
          label: 'Confirm password',
          hint: '••••••••',
          obscureText: obscureConfirm,
          textInputAction: TextInputAction.done,
          errorText: confirmError,
          onChanged: onConfirmChanged,
          onEditingComplete: onSubmit,
          suffixIcon: IconButton(
            onPressed: onToggleConfirm,
            icon: Icon(
              obscureConfirm
                  ? Icons.visibility_off_outlined
                  : Icons.visibility_outlined,
              color: AppColors.textMuted,
              size: 20,
            ),
          ),
        ),
        const SizedBox(height: 24),

        if (apiError != null) ...[
          PasswordResetBanner(message: apiError!),
          const SizedBox(height: 20),
        ],

        AppButton(
          label: 'Update password',
          isLoading: isLoading,
          onPressed: onSubmit,
        ),
        const SizedBox(height: 12),
        Center(
          child: TextButton(
            onPressed: isLoading ? null : onStartOver,
            style: TextButton.styleFrom(foregroundColor: AppColors.textMuted),
            child: const Text('Start over'),
          ),
        ),
      ],
    );
  }
}

class _SuccessView extends StatelessWidget {
  final VoidCallback onBackToLogin;
  const _SuccessView({required this.onBackToLogin});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 16),
        Container(
          width: 64,
          height: 64,
          decoration: BoxDecoration(
            color: AppColors.statusDoneBg,
            borderRadius: BorderRadius.circular(20),
          ),
          child: const Icon(Icons.check_circle_rounded,
              color: AppColors.statusDoneText, size: 34),
        ),
        const SizedBox(height: 24),
        Text('Password updated',
            style: Theme.of(context).textTheme.headlineLarge),
        const SizedBox(height: 10),
        Text(
          'Your password has been changed successfully. You can now sign in with your new password.',
          style: Theme.of(context)
              .textTheme
              .bodyMedium
              ?.copyWith(color: AppColors.textMuted, height: 1.6),
        ),
        const SizedBox(height: 36),
        AppButton(label: 'Sign in', onPressed: onBackToLogin),
      ],
    );
  }
}
