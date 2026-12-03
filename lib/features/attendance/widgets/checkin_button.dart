import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/theme.dart';

/// Large animated check-in / check-out action button.
/// Shows a pulsing green ring when session is active.
class CheckinButton extends StatefulWidget {
  final bool isCheckedIn;
  final bool isLoading;
  final String? checkedInTimeLabel; // e.g. "09:14 AM"
  final VoidCallback onPressed;

  const CheckinButton({
    super.key,
    required this.isCheckedIn,
    required this.isLoading,
    required this.onPressed,
    this.checkedInTimeLabel,
  });

  @override
  State<CheckinButton> createState() => _CheckinButtonState();
}

class _CheckinButtonState extends State<CheckinButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseCtrl;
  late final Animation<double> _pulseAnim;

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    );
    _pulseAnim = Tween<double>(begin: 1.0, end: 1.18).animate(
      CurvedAnimation(parent: _pulseCtrl, curve: Curves.easeInOut),
    );
    if (widget.isCheckedIn) _pulseCtrl.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(CheckinButton old) {
    super.didUpdateWidget(old);
    if (widget.isCheckedIn && !old.isCheckedIn) {
      _pulseCtrl.repeat(reverse: true);
    } else if (!widget.isCheckedIn && old.isCheckedIn) {
      _pulseCtrl.stop();
      _pulseCtrl.reset();
    }
  }

  @override
  void dispose() {
    _pulseCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isActive = widget.isCheckedIn;

    return Column(
      children: [
        GestureDetector(
          onTap: widget.isLoading ? null : widget.onPressed,
          child: AnimatedBuilder(
            animation: _pulseAnim,
            builder: (_, child) {
              return Transform.scale(
                scale: isActive ? _pulseAnim.value : 1.0,
                child: child,
              );
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 400),
              curve: Curves.easeInOut,
              width: 148,
              height: 148,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isActive
                    ? Colors.white
                    : AppColors.accentGreen,
                border: Border.all(
                  color: isActive
                      ? AppColors.accentGreen
                      : Colors.transparent,
                  width: 3,
                ),
                boxShadow: [
                  BoxShadow(
                    color: isActive
                        ? AppColors.accentGreen.withAlpha(51)
                        : AppColors.accentGreen.withAlpha(77),
                    blurRadius: isActive ? 28 : 20,
                    spreadRadius: isActive ? 6 : 2,
                  ),
                ],
              ),
              child: widget.isLoading
                  ? Center(
                      child: CircularProgressIndicator(
                        strokeWidth: 3,
                        valueColor: AlwaysStoppedAnimation(
                          isActive ? AppColors.accentGreen : Colors.white,
                        ),
                      ),
                    )
                  : Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 300),
                          child: Icon(
                            isActive
                                ? Icons.stop_circle_outlined
                                : Icons.play_arrow_rounded,
                            key: ValueKey(isActive),
                            size: 44,
                            color: isActive
                                ? AppColors.accentGreen
                                : Colors.white,
                          ),
                        ),
                        const SizedBox(height: 6),
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 300),
                          child: Text(
                            isActive ? 'Check out' : 'Check in',
                            key: ValueKey(isActive),
                            style: GoogleFonts.sora(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: isActive
                                  ? AppColors.accentGreen
                                  : Colors.white,
                              letterSpacing: 0.1,
                            ),
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ),

        // "Checked in at HH:MM" label
        AnimatedOpacity(
          opacity: isActive && widget.checkedInTimeLabel != null ? 1 : 0,
          duration: const Duration(milliseconds: 300),
          child: Padding(
            padding: const EdgeInsets.only(top: 14),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.access_time_rounded,
                    size: 14, color: AppColors.textMuted),
                const SizedBox(width: 5),
                Text(
                  'Checked in at ${widget.checkedInTimeLabel ?? ''}',
                  style: GoogleFonts.dmSans(
                    fontSize: 13,
                    color: AppColors.textMuted,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
