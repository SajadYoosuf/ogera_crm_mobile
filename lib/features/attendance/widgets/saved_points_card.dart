import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/theme.dart';
import '../data/format.dart';
import '../data/location_point.dart';
import '../data/location_queue_repository.dart';

/// Shows what is stored on the phone and what has reached the server.
///
/// Collapses to one line when nothing is waiting, so it does not take space
/// on a normal day.
class SavedPointsCard extends StatelessWidget {
  const SavedPointsCard({
    super.key,
    required this.counts,
    required this.recent,
    required this.offline,
    required this.syncing,
    required this.onSync,
  });

  final QueueCounts counts;
  final List<LocationPoint> recent; // newest first
  final bool offline;
  final bool syncing;
  final VoidCallback onSync;

  @override
  Widget build(BuildContext context) {
    final waiting = counts.waiting;
    final needsAttention = waiting > 0 || counts.rejected > 0 || offline;

    if (!needsAttention) {
      return _compact();
    }

    final total = counts.sent + waiting + counts.rejected;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _IconTile(icon: Icons.save_alt_rounded),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Saved on this phone',
                  style: GoogleFonts.dmSans(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textBody,
                  ),
                ),
              ),
              _StatusPill(
                text: offline
                    ? 'Offline'
                    : waiting > 0
                        ? '$waiting waiting'
                        : '${counts.rejected} rejected',
                tone: offline || waiting > 0
                    ? _Tone.warn
                    : _Tone.danger,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            offline
                ? 'No connection. Points stay on this phone and upload automatically.'
                : 'Points upload in order. A point is removed from the phone only after the server accepts it.',
            style: GoogleFonts.dmSans(
              fontSize: 12.5,
              color: AppColors.textMuted,
              height: 1.45,
            ),
          ),
          if (total > 0) ...[
            const SizedBox(height: 12),
            _ProgressBar(
              sent: counts.sent,
              waiting: waiting,
              rejected: counts.rejected,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 12,
              children: [
                _Legend(color: AppColors.accentGreen, label: 'Uploaded ${counts.sent}'),
                _Legend(color: const Color(0xFFE0A03A), label: 'Waiting $waiting'),
                _Legend(color: const Color(0xFFC94A4A), label: 'Rejected ${counts.rejected}'),
              ],
            ),
          ],
          if (recent.isNotEmpty) ...[
            const SizedBox(height: 10),
            const Divider(height: 1),
            for (final p in recent) _PointRow(point: p),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Text(
                  counts.lastSentAt == null
                      ? 'No upload yet'
                      : 'Last upload ${formatClock(counts.lastSentAt!)}',
                  style: GoogleFonts.dmSans(
                    fontSize: 12,
                    color: AppColors.textMuted,
                  ),
                ),
              ),
              OutlinedButton.icon(
                onPressed: syncing ? null : onSync,
                icon: syncing
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.refresh_rounded, size: 16),
                label: Text(syncing ? 'Syncing' : 'Sync now'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 36),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  side: const BorderSide(color: AppColors.borderStrong),
                  textStyle: GoogleFonts.dmSans(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _compact() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: _cardDecoration(),
      child: Row(
        children: [
          const Icon(Icons.cloud_done_rounded,
              color: AppColors.accentGreen, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              counts.lastSentAt == null
                  ? 'Nothing waiting to upload'
                  : 'All points uploaded · last ${formatClock(counts.lastSentAt!)}',
              style: GoogleFonts.dmSans(
                fontSize: 12.5,
                color: AppColors.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  BoxDecoration _cardDecoration() => BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.borderDefault),
      );
}

class _IconTile extends StatelessWidget {
  const _IconTile({required this.icon});
  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          color: AppColors.accentGreenTint,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(icon, size: 16, color: AppColors.accentGreen),
      );
}

enum _Tone { warn, danger }

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.text, required this.tone});
  final String text;
  final _Tone tone;

  @override
  Widget build(BuildContext context) {
    final isWarn = tone == _Tone.warn;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: isWarn ? const Color(0xFFFFF1D6) : AppColors.dangerBg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: GoogleFonts.dmSans(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          color: isWarn ? const Color(0xFF8A5300) : AppColors.danger,
        ),
      ),
    );
  }
}

class _ProgressBar extends StatelessWidget {
  const _ProgressBar({
    required this.sent,
    required this.waiting,
    required this.rejected,
  });
  final int sent;
  final int waiting;
  final int rejected;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: SizedBox(
        height: 6,
        child: Row(
          children: [
            if (sent > 0)
              Expanded(flex: sent, child: const ColoredBox(color: AppColors.accentGreen)),
            if (waiting > 0)
              Expanded(flex: waiting, child: const ColoredBox(color: Color(0xFFE0A03A))),
            if (rejected > 0)
              Expanded(flex: rejected, child: const ColoredBox(color: Color(0xFFC94A4A))),
          ],
        ),
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.label});
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: GoogleFonts.dmSans(fontSize: 11.5, color: AppColors.textMuted),
          ),
        ],
      );
}

class _PointRow extends StatelessWidget {
  const _PointRow({required this.point});
  final LocationPoint point;

  @override
  Widget build(BuildContext context) {
    final (label, fg, bg) = switch (point.status) {
      'sent' => ('Uploaded', const Color(0xFF0E6B45), const Color(0xFFE7F3EC)),
      'rejected' => ('Rejected', const Color(0xFFA32020), AppColors.dangerBg),
      'sending' => ('Uploading', const Color(0xFF8A5300), const Color(0xFFFFF1D6)),
      _ => ('Waiting', const Color(0xFF8A5300), const Color(0xFFFFF1D6)),
    };
    final acc = point.accuracyM == null ? '' : ' · ±${point.accuracyM!.round()} m';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        children: [
          Expanded(
            child: Text(
              '${formatClock(point.recordedAt)}$acc',
              style: GoogleFonts.dmSans(
                fontSize: 12.5,
                color: AppColors.textBody,
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              label,
              style: GoogleFonts.dmSans(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: fg,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
