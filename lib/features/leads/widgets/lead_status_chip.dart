import 'package:flutter/material.dart';
import '../../../core/theme.dart';

class LeadStatusChip extends StatelessWidget {
  const LeadStatusChip({super.key, required this.slug, required this.name});

  final String slug;
  final String name;

  @override
  Widget build(BuildContext context) {
    final (:bg, :fg) = _colors(slug);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        name,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: fg,
          letterSpacing: 0.1,
        ),
      ),
    );
  }

  static ({Color bg, Color fg}) _colors(String slug) {
    return switch (slug) {
      'new' => (bg: const Color(0xFFE8F4FD), fg: const Color(0xFF1565C0)),
      'contacted' => (bg: const Color(0xFFFFF8E1), fg: const Color(0xFFE65100)),
      'interested' => (bg: const Color(0xFFE8F5E9), fg: const Color(0xFF2E7D32)),
      'not_interested' => (bg: AppColors.dangerBg, fg: AppColors.danger),
      'converted' => (bg: AppColors.statusDoneBg, fg: AppColors.statusDoneText),
      'follow_up' => (bg: const Color(0xFFF3E5F5), fg: const Color(0xFF6A1B9A)),
      _ => (bg: AppColors.surfaceMuted, fg: AppColors.textSecondary),
    };
  }
}
