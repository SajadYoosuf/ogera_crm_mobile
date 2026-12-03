import 'package:flutter/material.dart';
import '../../../core/theme.dart';

/// A grey block that pulses. Used while the first load is in progress, so
/// the screen keeps its shape and nothing jumps when the data arrives.
class SkeletonBlock extends StatefulWidget {
  const SkeletonBlock({super.key, required this.height, this.radius = 14});

  final double height;
  final double radius;

  @override
  State<SkeletonBlock> createState() => _SkeletonBlockState();
}

class _SkeletonBlockState extends State<SkeletonBlock>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: Tween<double>(begin: 0.45, end: 1.0).animate(_c),
      child: Container(
        height: widget.height,
        decoration: BoxDecoration(
          color: AppColors.surfaceMuted,
          borderRadius: BorderRadius.circular(widget.radius),
          border: Border.all(color: AppColors.borderDefault),
        ),
      ),
    );
  }
}

/// Loading layout for the field screen. Same heights as the real cards.
class SkeletonBody extends StatelessWidget {
  const SkeletonBody({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SkeletonBlock(height: 240, radius: 16),
        const SizedBox(height: 10),
        const Row(
          children: [
            Expanded(child: SkeletonBlock(height: 72)),
            SizedBox(width: 8),
            Expanded(child: SkeletonBlock(height: 72)),
            SizedBox(width: 8),
            Expanded(child: SkeletonBlock(height: 72)),
          ],
        ),
        const SizedBox(height: 10),
        const SkeletonBlock(height: 96, radius: 16),
      ],
    );
  }
}

/// Loading placeholder for the bottom action bar.
class SkeletonActionBar extends StatelessWidget {
  const SkeletonActionBar({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(
        14,
        12,
        14,
        12 + MediaQuery.of(context).padding.bottom,
      ),
      decoration: const BoxDecoration(
        color: AppColors.surfaceWhite,
        border: Border(top: BorderSide(color: AppColors.borderDefault)),
      ),
      child: const SkeletonBlock(height: 60, radius: 18),
    );
  }
}
