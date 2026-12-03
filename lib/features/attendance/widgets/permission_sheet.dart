import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/theme.dart';
import '../../../shared/widgets/app_button.dart';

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
Future<bool?> showForegroundPermissionSheet(BuildContext context) =>
    _showPermissionSheet(
      context,
      config: const _SheetConfig(
        icon: Icons.location_on_rounded,
        title: 'Allow location access',
        body:
            'Ogera needs your location while you use the app to record your check-in and track your field session accurately.',
        primaryLabel: 'Allow location',
        secondaryLabel: 'Skip — check in without GPS',
        isBackground: false,
      ),
    );

/// Step 2: background location ("all the time")
Future<bool?> showBackgroundPermissionSheet(BuildContext context) =>
    _showPermissionSheet(
      context,
      config: const _SheetConfig(
        icon: Icons.location_searching_rounded,
        title: 'Allow background location',
        body:
            'To track your route while your screen is off or when you switch apps, Ogera needs "Allow all the time" access in Settings.\n\nYour battery is protected — only position changes over 50 m trigger an update.',
        primaryLabel: 'Open Settings',
        secondaryLabel: 'Not now — track while app is open only',
        isBackground: true,
      ),
    );

// ── Internal ────────────────────────────────────────────────────────────────

class _SheetConfig {
  final IconData icon;
  final String title;
  final String body;
  final String primaryLabel;
  final String secondaryLabel;
  final bool isBackground;

  const _SheetConfig({
    required this.icon,
    required this.title,
    required this.body,
    required this.primaryLabel,
    required this.secondaryLabel,
    required this.isBackground,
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
              text: 'Return to Ogera — it will update automatically',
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
