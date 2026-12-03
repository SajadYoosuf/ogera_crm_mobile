import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/theme.dart';
import '../providers/password_reset_provider.dart';
import '../../../shared/widgets/app_text_field.dart';
import '../../../shared/widgets/app_button.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _emailCtrl = TextEditingController();
  String? _emailError;

  @override
  void dispose() {
    _emailCtrl.dispose();
    super.dispose();
  }

  bool _validate() {
    final email = _emailCtrl.text.trim();
    if (email.isEmpty) {
      setState(() => _emailError = 'Email is required.');
      return false;
    }
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      setState(() => _emailError = 'Enter a valid email address.');
      return false;
    }
    setState(() => _emailError = null);
    return true;
  }

  Future<void> _submit() async {
    if (!_validate()) return;
    final provider = context.read<PasswordResetProvider>();
    await provider.requestReset(_emailCtrl.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => PasswordResetProvider(),
      child: _ForgotPasswordBody(
        emailCtrl: _emailCtrl,
        emailError: _emailError,
        onEmailChanged: (_) {
          if (_emailError != null) setState(() => _emailError = null);
        },
        onSubmit: _submit,
      ),
    );
  }
}

class _ForgotPasswordBody extends StatelessWidget {
  final TextEditingController emailCtrl;
  final String? emailError;
  final ValueChanged<String> onEmailChanged;
  final VoidCallback onSubmit;

  const _ForgotPasswordBody({
    required this.emailCtrl,
    required this.emailError,
    required this.onEmailChanged,
    required this.onSubmit,
  });

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PasswordResetProvider>();
    final state = provider.state;

    return Scaffold(
      backgroundColor: AppColors.bodyBg,
      appBar: AppBar(
        backgroundColor: AppColors.bodyBg,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
          color: AppColors.textBody,
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text('Reset password'),
        elevation: 0,
        surfaceTintColor: Colors.transparent,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
          child: state.emailSent
              ? _SuccessView(email: emailCtrl.text.trim())
              : _FormView(
                  emailCtrl: emailCtrl,
                  emailError: emailError,
                  onEmailChanged: onEmailChanged,
                  onSubmit: onSubmit,
                  isLoading: state.isLoading,
                  apiError: state.error,
                ),
        ),
      ),
    );
  }
}

class _FormView extends StatelessWidget {
  final TextEditingController emailCtrl;
  final String? emailError;
  final ValueChanged<String> onEmailChanged;
  final VoidCallback onSubmit;
  final bool isLoading;
  final String? apiError;

  const _FormView({
    required this.emailCtrl,
    required this.emailError,
    required this.onEmailChanged,
    required this.onSubmit,
    required this.isLoading,
    required this.apiError,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Icon
        Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            color: AppColors.accentGreenTint,
            borderRadius: BorderRadius.circular(16),
          ),
          child: const Icon(
            Icons.lock_reset_rounded,
            color: AppColors.accentGreen,
            size: 28,
          ),
        ),
        const SizedBox(height: 20),

        Text(
          'Forgot your password?',
          style: Theme.of(context).textTheme.headlineLarge,
        ),
        const SizedBox(height: 8),
        Text(
          "Enter your work email and we'll send you a link to reset your password.",
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: AppColors.textMuted,
                height: 1.5,
              ),
        ),
        const SizedBox(height: 32),

        AppTextField(
          controller: emailCtrl,
          label: 'Work email',
          hint: 'you@company.com',
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.done,
          errorText: emailError,
          onChanged: onEmailChanged,
          onEditingComplete: onSubmit,
          autofocus: true,
        ),
        const SizedBox(height: 24),

        if (apiError != null) ...[
          _Banner(
            message: apiError!,
            isError: true,
          ),
          const SizedBox(height: 20),
        ],

        AppButton(
          label: 'Send reset link',
          isLoading: isLoading,
          onPressed: onSubmit,
        ),
      ],
    );
  }
}

class _SuccessView extends StatelessWidget {
  final String email;
  const _SuccessView({required this.email});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 16),
        // Success icon
        Container(
          width: 64,
          height: 64,
          decoration: BoxDecoration(
            color: AppColors.statusDoneBg,
            borderRadius: BorderRadius.circular(20),
          ),
          child: const Icon(
            Icons.mark_email_read_rounded,
            color: AppColors.statusDoneText,
            size: 32,
          ),
        ),
        const SizedBox(height: 24),

        Text(
          'Check your email',
          style: Theme.of(context).textTheme.headlineLarge,
        ),
        const SizedBox(height: 10),
        RichText(
          text: TextSpan(
            style: GoogleFonts.dmSans(
              fontSize: 15,
              color: AppColors.textMuted,
              height: 1.6,
            ),
            children: [
              const TextSpan(text: "We've sent a reset link to\n"),
              TextSpan(
                text: email,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  color: AppColors.textBody,
                ),
              ),
              const TextSpan(
                  text: '.\n\nCheck your inbox and follow the link to set a new password.'),
            ],
          ),
        ),
        const SizedBox(height: 36),

        _Banner(
          message: "Didn't receive it? Check your spam folder or wait a few minutes.",
          isError: false,
        ),
        const SizedBox(height: 28),

        OutlinedButton(
          onPressed: () => Navigator.pop(context),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(52),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
          child: Text(
            'Back to sign in',
            style: GoogleFonts.dmSans(fontWeight: FontWeight.w600, fontSize: 15),
          ),
        ),
      ],
    );
  }
}

class _Banner extends StatelessWidget {
  final String message;
  final bool isError;
  const _Banner({required this.message, required this.isError});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: isError ? AppColors.dangerBg : AppColors.accentGreenTint,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isError
              ? AppColors.danger.withAlpha(51)
              : AppColors.accentGreen.withAlpha(51),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            isError ? Icons.error_outline_rounded : Icons.info_outline_rounded,
            color: isError ? AppColors.danger : AppColors.accentGreen,
            size: 18,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: GoogleFonts.dmSans(
                fontSize: 13,
                color: isError ? AppColors.danger : AppColors.accentGreen,
                fontWeight: FontWeight.w500,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
