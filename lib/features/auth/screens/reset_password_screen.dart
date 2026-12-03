import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/theme.dart';
import '../providers/password_reset_provider.dart';
import '../../../shared/widgets/app_text_field.dart';
import '../../../shared/widgets/app_button.dart';
import 'forgot_password_screen.dart';

/// Opened via a deep link: /reset-password?token=TOKEN
/// For the MVP, the token is passed as a constructor argument.
class ResetPasswordScreen extends StatefulWidget {
  final String token;
  const ResetPasswordScreen({super.key, required this.token});

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  final _newPasswordCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  bool _obscureNew = true;
  bool _obscureConfirm = true;
  String? _newPasswordError;
  String? _confirmError;

  @override
  void dispose() {
    _newPasswordCtrl.dispose();
    _confirmCtrl.dispose();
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
    final provider = context.read<PasswordResetProvider>();
    await provider.confirmReset(widget.token, _newPasswordCtrl.text);
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => PasswordResetProvider(),
      child: Consumer<PasswordResetProvider>(
        builder: (context, provider, _) {
          final state = provider.state;

          return Scaffold(
            backgroundColor: AppColors.bodyBg,
            appBar: AppBar(
              backgroundColor: AppColors.bodyBg,
              leading: IconButton(
                icon:
                    const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
                color: AppColors.textBody,
                onPressed: () => Navigator.pop(context),
              ),
              title: const Text('Set new password'),
              elevation: 0,
              surfaceTintColor: Colors.transparent,
            ),
            body: SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
                child: state.passwordReset
                    ? _SuccessView(onBackToLogin: () {
                        // Pop back to root (login)
                        Navigator.of(context)
                            .popUntil((route) => route.isFirst);
                      })
                    : _FormView(
                        newPasswordCtrl: _newPasswordCtrl,
                        confirmCtrl: _confirmCtrl,
                        obscureNew: _obscureNew,
                        obscureConfirm: _obscureConfirm,
                        newPasswordError: _newPasswordError,
                        confirmError: _confirmError,
                        isLoading: state.isLoading,
                        apiError: state.error,
                        isTokenInvalid: state.tokenInvalid,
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
                        onRequestNewLink: () => Navigator.pushReplacement(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const ForgotPasswordScreen(),
                          ),
                        ),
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
  final bool isTokenInvalid;
  final VoidCallback onToggleNew;
  final VoidCallback onToggleConfirm;
  final ValueChanged<String> onNewChanged;
  final ValueChanged<String> onConfirmChanged;
  final VoidCallback onSubmit;
  final VoidCallback onRequestNewLink;

  const _FormView({
    required this.newPasswordCtrl,
    required this.confirmCtrl,
    required this.obscureNew,
    required this.obscureConfirm,
    required this.newPasswordError,
    required this.confirmError,
    required this.isLoading,
    required this.apiError,
    required this.isTokenInvalid,
    required this.onToggleNew,
    required this.onToggleConfirm,
    required this.onNewChanged,
    required this.onConfirmChanged,
    required this.onSubmit,
    required this.onRequestNewLink,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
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

        // Invalid / expired token banner
        if (isTokenInvalid) ...[
          _TokenInvalidBanner(onRequestNewLink: onRequestNewLink),
          const SizedBox(height: 20),
        ],

        AppTextField(
          controller: newPasswordCtrl,
          label: 'New password',
          hint: '••••••••',
          obscureText: obscureNew,
          textInputAction: TextInputAction.next,
          errorText: newPasswordError,
          onChanged: onNewChanged,
          enabled: !isTokenInvalid,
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
          enabled: !isTokenInvalid,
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

        if (apiError != null && !isTokenInvalid) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: AppColors.dangerBg,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.danger.withAlpha(51)),
            ),
            child: Row(children: [
              const Icon(Icons.error_outline_rounded,
                  color: AppColors.danger, size: 18),
              const SizedBox(width: 10),
              Expanded(
                child: Text(apiError!,
                    style: GoogleFonts.dmSans(
                        fontSize: 13,
                        color: AppColors.danger,
                        fontWeight: FontWeight.w500)),
              ),
            ]),
          ),
          const SizedBox(height: 20),
        ],

        AppButton(
          label: 'Update password',
          isLoading: isLoading,
          onPressed: isTokenInvalid ? null : onSubmit,
        ),
      ],
    );
  }
}

class _TokenInvalidBanner extends StatelessWidget {
  final VoidCallback onRequestNewLink;
  const _TokenInvalidBanner({required this.onRequestNewLink});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.dangerBg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.danger.withAlpha(51)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            const Icon(Icons.link_off_rounded,
                color: AppColors.danger, size: 18),
            const SizedBox(width: 8),
            Text('This link has expired or is invalid.',
                style: GoogleFonts.dmSans(
                    fontSize: 13,
                    color: AppColors.danger,
                    fontWeight: FontWeight.w600)),
          ]),
          const SizedBox(height: 10),
          GestureDetector(
            onTap: onRequestNewLink,
            child: Text(
              'Request a new link →',
              style: GoogleFonts.dmSans(
                fontSize: 13,
                color: AppColors.accentGreen,
                fontWeight: FontWeight.w600,
                decoration: TextDecoration.underline,
                decorationColor: AppColors.accentGreen,
              ),
            ),
          ),
        ],
      ),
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

