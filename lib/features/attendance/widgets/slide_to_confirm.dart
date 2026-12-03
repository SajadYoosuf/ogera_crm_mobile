import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/theme.dart';

/// Slide-to-confirm control. A slide, not a tap, so nobody starts or ends a
/// field session by accident. Used for both check-in and check-out.
class SlideToConfirm extends StatefulWidget {
  const SlideToConfirm({
    super.key,
    required this.label,
    required this.busyLabel,
    required this.onConfirmed,
    this.color = AppColors.deepGreen,
    this.icon = Icons.chevron_right_rounded,
    this.enabled = true,
  });

  final String label;
  final String busyLabel;
  final Color color;
  final IconData icon;
  final Future<void> Function() onConfirmed;
  final bool enabled;

  @override
  State<SlideToConfirm> createState() => _SlideToConfirmState();
}

class _SlideToConfirmState extends State<SlideToConfirm> {
  static const _knob = 48.0;
  static const _inset = 6.0;
  static const _confirmAt = 0.85;

  double _dx = 0;
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxDx = constraints.maxWidth - _knob - _inset * 2;
        final progress = maxDx <= 0 ? 0.0 : (_dx / maxDx).clamp(0.0, 1.0);
        final active = widget.enabled && !_busy;

        return GestureDetector(
          onHorizontalDragUpdate: active
              ? (d) => setState(() {
                    _dx = (_dx + d.delta.dx).clamp(0.0, maxDx).toDouble();
                  })
              : null,
          onHorizontalDragEnd: active
              ? (_) async {
                  if (progress >= _confirmAt) {
                    setState(() {
                      _busy = true;
                      _dx = maxDx;
                    });
                    await widget.onConfirmed();
                    if (!mounted) return;
                    setState(() {
                      _busy = false;
                      _dx = 0;
                    });
                  } else {
                    setState(() => _dx = 0);
                  }
                }
              : null,
          child: Container(
            height: 60,
            decoration: BoxDecoration(
              color: widget.color.withValues(alpha: active ? 1 : 0.5),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Stack(
              children: [
                Center(
                  child: Opacity(
                    opacity: 1 - progress,
                    child: Text(
                      _busy ? widget.busyLabel : widget.label,
                      style: GoogleFonts.dmSans(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: _inset + _dx,
                  top: _inset,
                  child: Container(
                    width: _knob,
                    height: _knob,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      _busy ? Icons.hourglass_top_rounded : widget.icon,
                      color: widget.color,
                      size: 24,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
