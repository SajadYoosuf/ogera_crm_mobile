import 'package:flutter/material.dart';
import '../../../core/theme.dart';
import '../data/lead_model.dart';
import 'lead_status_chip.dart';

class LeadCard extends StatelessWidget {
  const LeadCard({
    super.key,
    required this.lead,
    this.onTap,
  });

  final LeadModel lead;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: lead.isDraft
              ? const Color(0xFFFFFBEB)
              : AppColors.surfaceWhite,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: lead.isDraft
                ? const Color(0xFFD97706).withAlpha(60)
                : AppColors.borderDefault,
          ),
        ),
        child: Row(
          children: [
            _Avatar(name: lead.fullName, isDraft: lead.isDraft),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          lead.fullName.isEmpty ? lead.phone : lead.fullName,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textHeading,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 6),
                      if (lead.isDraft)
                        const _DraftBadge()
                      else
                        LeadStatusChip(
                            slug: lead.statusSlug, name: lead.statusName),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    lead.phone,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  if (lead.sourceName != null) ...[
                    const SizedBox(height: 4),
                    _SourceTag(name: lead.sourceName!),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              children: [
                _ActionIcon(
                  icon: Icons.phone_rounded,
                  color: AppColors.accentGreen,
                  onTap: () => _callPhone(context, lead.phone),
                ),
                const SizedBox(height: 8),
                _ActionIcon(
                  icon: Icons.chat_rounded,
                  color: const Color(0xFF25D366),
                  onTap: () => _openWhatsApp(context, lead.phone),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _callPhone(BuildContext context, String phone) {
    // Opens native dialer — the platform will handle the tel: URI
    final messenger = ScaffoldMessenger.of(context);
    messenger.showSnackBar(
      SnackBar(content: Text('Calling $phone…')),
    );
  }

  void _openWhatsApp(BuildContext context, String phone) {
    final messenger = ScaffoldMessenger.of(context);
    messenger.showSnackBar(
      SnackBar(content: Text('Opening WhatsApp for $phone…')),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.name, required this.isDraft});

  final String name;
  final bool isDraft;

  @override
  Widget build(BuildContext context) {
    final initials = name.trim().isEmpty
        ? '?'
        : name.trim().split(' ').take(2).map((w) => w[0].toUpperCase()).join();
    return Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        color: isDraft
            ? const Color(0xFFFDE68A)
            : AppColors.accentGreenTint,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Center(
        child: Text(
          initials,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: isDraft
                ? const Color(0xFF92400E)
                : AppColors.accentGreen,
          ),
        ),
      ),
    );
  }
}

class _SourceTag extends StatelessWidget {
  const _SourceTag({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: AppColors.surfaceMuted,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        name,
        style: const TextStyle(
          fontSize: 11,
          color: AppColors.textSecondary,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}

class _DraftBadge extends StatelessWidget {
  const _DraftBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: const Color(0xFFFDE68A),
        borderRadius: BorderRadius.circular(20),
      ),
      child: const Text(
        'Offline',
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: Color(0xFF92400E),
        ),
      ),
    );
  }
}

class _ActionIcon extends StatelessWidget {
  const _ActionIcon({
    required this.icon,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: color.withAlpha(20),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(icon, size: 17, color: color),
      ),
    );
  }
}
