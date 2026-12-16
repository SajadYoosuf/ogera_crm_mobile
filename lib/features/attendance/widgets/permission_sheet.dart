import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/theme.dart';
import '../../../shared/widgets/app_button.dart';

/// Shown on Android 11+ after foreground is granted, before redirecting to
/// Settings. Explains in plain terms that the user must set "Allow all the
/// time" and what to look for — with a red/warning colour so the step is not
/// missed. Returns true when the user taps "Open Settings".
Future<bool?> showAndroid11BackgroundSheet(
  BuildContext context, {
  String? companyName,
}) {
  final name = companyName ?? 'Ogera';
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _Android11BackgroundSheet(appName: name),
  );
}

/// Shared bottom-sheet scaffold used for both foreground and background
/// location rationale dialogs.
Future<bool?> _showPermissionSheet(
  BuildContext context, {
  required _SheetConfig config,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _PermissionSheet(config: config),
  );
}

/// Step 1: foreground location ("while using the app")
Future<bool?> showForegroundPermissionSheet(
  BuildContext context, {
  String? companyName,
}) {
  final name = companyName ?? 'Ogera';
  return _showPermissionSheet(
    context,
    config: _SheetConfig(
      icon: Icons.location_on_rounded,
      title: 'Allow location access',
      body:
          '$name needs your location while you use the app to record your check-in and track your field session accurately.',
      primaryLabel: 'Allow location',
      secondaryLabel: 'Not now',
      isBackground: false,
      appName: name,
    ),
  );
}

/// Shown when check-in is blocked because location is not "Allow all the
/// time". Green warning popup. Returns true when the user taps "Open Settings".
Future<bool?> showAllTheTimeRequiredPopup(
  BuildContext context, {
  required bool notGrantedAtAll,
  String? companyName,
}) {
  final appName = companyName ?? 'Ogera';
  return showDialog<bool>(
    context: context,
    barrierDismissible: true,
    builder: (ctx) => Dialog(
      backgroundColor: AppColors.surfaceWhite,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: double.infinity,
            color: const Color(0xFFD32F2F),
            padding: const EdgeInsets.symmetric(vertical: 22),
            child: const Column(
              children: [
                Icon(Icons.warning_amber_rounded, color: Colors.white, size: 40),
                SizedBox(height: 8),
                Text(
                  'Check-in is blocked',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 20, 22, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  notGrantedAtAll
                      ? 'Location access is needed to check in.'
                      : 'Location must be set to "Allow all the time" to check in.',
                  style: GoogleFonts.dmSans(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textHeading,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '$appName records your live location during the field session, including when the screen is off. Without it, check-in is not allowed.',
                  style: GoogleFonts.dmSans(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 16),
                const _SettingsStepRow(step: '1', text: 'Tap "Open Settings" below'),
                const SizedBox(height: 8),
                const _SettingsStepRow(
                    step: '2', text: 'Choose "Location" → "Allow all the time"'),
                const SizedBox(height: 8),
                _SettingsStepRow(
                    step: '3', text: 'Come back to $appName and tap Check in again'),
                const SizedBox(height: 20),
                AppButton(
                  label: 'Open Settings',
                  icon: Icons.settings_rounded,
                  onPressed: () => Navigator.pop(ctx, true),
                ),
                const SizedBox(height: 6),
                Center(
                  child: TextButton(
                    onPressed: () => Navigator.pop(ctx, false),
                    child: Text(
                      'Cancel',
                      style: GoogleFonts.dmSans(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

// ── Internal ────────────────────────────────────────────────────────────────

class _SheetConfig {
  final IconData icon;
  final String title;
  final String body;
  final String primaryLabel;
  final String secondaryLabel;
  final bool isBackground;
  final String appName;

  const _SheetConfig({
    required this.icon,
    required this.title,
    required this.body,
    required this.primaryLabel,
    required this.secondaryLabel,
    required this.isBackground,
    this.appName = 'Ogera',
  });
}

class _PermissionSheet extends StatelessWidget {
  final _SheetConfig config;
  const _PermissionSheet({required this.config});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.fromLTRB(
        24,
        8,
        24,
        24 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Handle bar
          Container(
            width: 36,
            height: 4,
            margin: const EdgeInsets.only(bottom: 24),
            decoration: BoxDecoration(
              color: AppColors.borderStrong,
              borderRadius: BorderRadius.circular(2),
            ),
          ),

          // Icon
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: AppColors.accentGreenTint,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Icon(
              config.icon,
              color: AppColors.accentGreen,
              size: 32,
            ),
          ),
          const SizedBox(height: 20),

          // Title
          Text(
            config.title,
            textAlign: TextAlign.center,
            style: GoogleFonts.sora(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: AppColors.textHeading,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 12),

          // Body
          Text(
            config.body,
            textAlign: TextAlign.center,
            style: GoogleFonts.dmSans(
              fontSize: 14,
              color: AppColors.textSecondary,
              height: 1.6,
            ),
          ),
          const SizedBox(height: 28),

          // Background-only: waiting badge
          if (config.isBackground) ...[
            _SettingsStepRow(
              step: '1',
              text: 'Tap "Open Settings" below',
            ),
            const SizedBox(height: 8),
            _SettingsStepRow(
              step: '2',
              text: 'Choose "Location" → "Allow all the time"',
            ),
            const SizedBox(height: 8),
            _SettingsStepRow(
              step: '3',
              text: 'Return to ${config.appName} — it will update automatically',
            ),
            const SizedBox(height: 24),
          ],

          // Primary action
          AppButton(
            label: config.primaryLabel,
            onPressed: () => Navigator.pop(context, true),
            icon: config.isBackground ? Icons.settings_rounded : null,
          ),
          const SizedBox(height: 12),

          // Secondary action
          SizedBox(
            width: double.infinity,
            child: TextButton(
              onPressed: () => Navigator.pop(context, false),
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
                foregroundColor: AppColors.textSecondary,
              ),
              child: Text(
                config.secondaryLabel,
                style: GoogleFonts.dmSans(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Android 11+ background sheet ───────────────────────────────────────────

class _Android11BackgroundSheet extends StatelessWidget {
  final String appName;
  const _Android11BackgroundSheet({required this.appName});

  static const _red = Color(0xFFD32F2F);
  static const _redTint = Color(0xFFFDEDED);

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.fromLTRB(
        24,
        8,
        24,
        24 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Handle bar
          Container(
            width: 36,
            height: 4,
            margin: const EdgeInsets.only(bottom: 24),
            decoration: BoxDecoration(
              color: AppColors.borderStrong,
              borderRadius: BorderRadius.circular(2),
            ),
          ),

          // Red warning icon
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: _redTint,
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Icon(
              Icons.location_off_rounded,
              color: _red,
              size: 32,
            ),
          ),
          const SizedBox(height: 20),

          Text(
            'One more step needed',
            textAlign: TextAlign.center,
            style: GoogleFonts.sora(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: AppColors.textHeading,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 10),

          // Red callout banner
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: _redTint,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _red.withAlpha(80)),
            ),
            child: Row(
              children: [
                const Icon(Icons.warning_rounded, color: _red, size: 18),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Check-in is blocked without "Allow all the time" location access.',
                    style: GoogleFonts.dmSans(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: _red,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          Text(
            'Your Android version requires you to turn this on manually in Settings. Follow these steps:',
            textAlign: TextAlign.center,
            style: GoogleFonts.dmSans(
              fontSize: 13,
              color: AppColors.textSecondary,
              height: 1.6,
            ),
          ),
          const SizedBox(height: 16),

          _StepRow(step: '1', text: 'Tap "Open Settings" below', accent: _red),
          const SizedBox(height: 10),
          _StepRow(
              step: '2',
              text: 'Tap "Location" in the app settings',
              accent: _red),
          const SizedBox(height: 10),
          _StepRow(
              step: '3',
              text: 'Select "Allow all the time"',
              accent: _red),
          const SizedBox(height: 10),
          _StepRow(
              step: '4',
              text: 'Return to $appName and tap Check in again',
              accent: _red),
          const SizedBox(height: 24),

          // Open Settings button — red to reinforce urgency
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () => Navigator.pop(context, true),
              icon: const Icon(Icons.settings_rounded, size: 18),
              label: Text(
                'Open Settings',
                style: GoogleFonts.dmSans(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: _red,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                elevation: 0,
              ),
            ),
          ),
          const SizedBox(height: 10),

          SizedBox(
            width: double.infinity,
            child: TextButton(
              onPressed: () => Navigator.pop(context, false),
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
                foregroundColor: AppColors.textSecondary,
              ),
              child: Text(
                'Not now',
                style: GoogleFonts.dmSans(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StepRow extends StatelessWidget {
  final String step;
  final String text;
  final Color accent;
  const _StepRow({required this.step, required this.text, required this.accent});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 24,
          height: 24,
          decoration: BoxDecoration(
            color: accent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Center(
            child: Text(
              step,
              style: GoogleFonts.dmSans(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Text(
              text,
              style: GoogleFonts.dmSans(
                fontSize: 13,
                color: AppColors.textBody,
                height: 1.4,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _SettingsStepRow extends StatelessWidget {
  final String step;
  final String text;
  const _SettingsStepRow({required this.step, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 22,
          height: 22,
          decoration: BoxDecoration(
            color: AppColors.accentGreen,
            borderRadius: BorderRadius.circular(11),
          ),
          child: Center(
            child: Text(
              step,
              style: GoogleFonts.dmSans(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              text,
              style: GoogleFonts.dmSans(
                fontSize: 13,
                color: AppColors.textBody,
                height: 1.4,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
