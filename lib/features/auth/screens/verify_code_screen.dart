import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/theme.dart';
import '../providers/password_reset_provider.dart';
import '../../../shared/widgets/app_text_field.dart';
import '../../../shared/widgets/app_button.dart';
import '../widgets/password_reset_widgets.dart';
import 'reset_password_screen.dart';

/// Step 2 of 3 — enter the 6-digit code sent to [email].
/// On success, opens step 3 with the reset token from the server.
class VerifyCodeScreen extends StatefulWidget {
  final String email;
  const VerifyCodeScreen({super.key, required this.email});

  @override
  State<VerifyCodeScreen> createState() => _VerifyCodeScreenState();
}

class _VerifyCodeScreenState extends State<VerifyCodeScreen> {
  final _codeCtrl = TextEditingController();
  // Owned here so _submit and _resend (which run on this State's context) can reach it.
  final _resetProvider = PasswordResetProvider();
  String? _codeError;

  @override
  void dispose() {
    _codeCtrl.dispose();
    _resetProvider.dispose();
    super.dispose();
  }

  bool _validate() {
    final code = _codeCtrl.text.trim();
    if (!RegExp(r'^\d{6}$').hasMatch(code)) {
      setState(() => _codeError = 'Enter the 6-digit code from your email.');
      return false;
    }
    setState(() => _codeError = null);
    return true;
  }

  Future<void> _submit() async {
    if (!_validate()) return;
    final token = await _resetProvider.verifyCode(
      widget.email,
      _codeCtrl.text.trim(),
    );
    if (token == null || !mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ResetPasswordScreen(resetToken: token)),
    );
  }

  Future<void> _resend() async {
    final sent = await _resetProvider.requestCode(widget.email);
    if (!sent || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('A new code was sent to your email.')),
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
              leading: IconButton(
                icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
                color: AppColors.textBody,
                onPressed: () => Navigator.pop(context),
              ),
              title: const Text('Enter code'),
              elevation: 0,
              surfaceTintColor: Colors.transparent,
            ),
            body: SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const PasswordResetStepLabel(step: 2),
                    const SizedBox(height: 12),
                    Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        color: AppColors.accentGreenTint,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const Icon(
                        Icons.mark_email_unread_rounded,
                        color: AppColors.accentGreen,
                        size: 28,
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      'Check your email',
                      style: Theme.of(context).textTheme.headlineLarge,
                    ),
                    const SizedBox(height: 8),
                    Text.rich(
                      TextSpan(
                        style: GoogleFonts.dmSans(
                          fontSize: 14,
                          height: 1.5,
                          color: AppColors.textMuted,
                        ),
                        children: [
                          const TextSpan(text: 'We sent a 6-digit code to '),
                          TextSpan(
                            text: widget.email,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              color: AppColors.textBody,
                            ),
                          ),
                          const TextSpan(text: '.'),
                        ],
                      ),
                    ),
                    const SizedBox(height: 32),
                    AppTextField(
                      controller: _codeCtrl,
                      label: 'Verification code',
                      hint: '000000',
                      keyboardType: TextInputType.number,
                      textInputAction: TextInputAction.done,
                      errorText: _codeError,
                      autofocus: true,
                      onChanged: (_) {
                        if (_codeError != null) {
                          setState(() => _codeError = null);
                        }
                      },
                      onEditingComplete: _submit,
                    ),
                    const SizedBox(height: 24),
                    if (state.error != null) ...[
                      PasswordResetBanner(message: state.error!),
                      const SizedBox(height: 20),
                    ],
                    AppButton(
                      label: 'Verify code',
                      isLoading: state.isLoading,
                      onPressed: _submit,
                    ),
                    const SizedBox(height: 12),
                    Center(
                      child: TextButton(
                        onPressed: state.isLoading ? null : _resend,
                        child: const Text('Resend code'),
                      ),
                    ),
                    Center(
                      child: TextButton(
                        onPressed: state.isLoading
                            ? null
                            : () => Navigator.pop(context),
                        style: TextButton.styleFrom(
                          foregroundColor: AppColors.textMuted,
                        ),
                        child: const Text('Use a different email'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
