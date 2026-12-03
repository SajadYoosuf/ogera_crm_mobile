import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/theme.dart';
import '../providers/password_reset_provider.dart';
import '../../../shared/widgets/app_text_field.dart';
import '../../../shared/widgets/app_button.dart';
import '../widgets/password_reset_widgets.dart';
import 'verify_code_screen.dart';

/// Step 1 of 3 — enter the work email and request a 6-digit code.
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _emailCtrl = TextEditingController();
  // Owned here so _submit (which runs on this State's context) can reach it.
  final _resetProvider = PasswordResetProvider();
  String? _emailError;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _resetProvider.dispose();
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
    final email = _emailCtrl.text.trim();
    final sent = await _resetProvider.requestCode(email);
    print('sent: $sent');
    if (!sent || !mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => VerifyCodeScreen(email: email)),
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
              title: const Text('Reset password'),
              elevation: 0,
              surfaceTintColor: Colors.transparent,
            ),
            body: SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const PasswordResetStepLabel(step: 1),
                    const SizedBox(height: 12),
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
                      "Enter your work email and we'll send you a 6-digit code.",
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: AppColors.textMuted,
                            height: 1.5,
                          ),
                    ),
                    const SizedBox(height: 32),
                    AppTextField(
                      controller: _emailCtrl,
                      label: 'Work email',
                      hint: 'you@company.com',
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.done,
                      errorText: _emailError,
                      onChanged: (_) {
                        if (_emailError != null) {
                          setState(() => _emailError = null);
                        }
                      },
                      onEditingComplete: _submit,
                      autofocus: true,
                    ),
                    const SizedBox(height: 24),
                    if (state.error != null) ...[
                      PasswordResetBanner(message: state.error!),
                      const SizedBox(height: 20),
                    ],
                    AppButton(
                      label: 'Send code',
                      isLoading: state.isLoading,
                      onPressed: _submit,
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

