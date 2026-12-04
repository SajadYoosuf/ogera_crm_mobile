import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/permissions/location_permission_state.dart';
import '../../../core/theme.dart';
import '../../../shared/widgets/app_button.dart';
import '../models/attendance_state.dart';

/// True when the user should be sharing location but the permission is gone.
bool isSharingStopped({
  required SessionStatus status,
  required bool sharingLeftOn,
  required LocationPermissionLevel level,
}) {
  final onDuty = status == SessionStatus.active || sharingLeftOn;
  // Unknown means the permission has not been read yet.
  return onDuty &&
      level != LocationPermissionLevel.full &&
      level != LocationPermissionLevel.unknown;
}

/// Replaces the home content until "Allow all the time" is back. The check-out
/// slider stays, so the user can always end the session.
class SharingStoppedView extends StatelessWidget {
  const SharingStoppedView({
    super.key,
    required this.onOpenSettings,
    required this.checkoutSlider,
  });

  final VoidCallback onOpenSettings;
  final Widget checkoutSlider;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppColors.dangerBg,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.danger.withAlpha(51)),
          ),
          child: Column(
            children: [
              const Icon(Icons.location_off_rounded,
                  size: 40, color: AppColors.danger),
              const SizedBox(height: 10),
              Text(
                'Location sharing stopped',
                textAlign: TextAlign.center,
                style: GoogleFonts.sora(
                  fontSize: 19,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textHeading,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'You are still checked in. Open Settings, then choose '
                'Permissions, Location, "Allow all the time". Sharing starts '
                'again when you come back.',
                textAlign: TextAlign.center,
                style: GoogleFonts.dmSans(
                  fontSize: 13.5,
                  height: 1.5,
                  color: AppColors.textBody,
                ),
              ),
              const SizedBox(height: 18),
              AppButton(
                label: 'Open Settings',
                icon: Icons.settings_rounded,
                onPressed: onOpenSettings,
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        checkoutSlider,
      ],
    );
  }
}
