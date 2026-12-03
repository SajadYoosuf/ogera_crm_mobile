import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/theme.dart';
import '../models/attendance_state.dart';

/// Bottom status bar shown only while a session is active.
/// Displays: network state | movement state | last ping time.
class SessionStatusBar extends StatelessWidget {
  final NetworkState networkState;
  final MovementState movementState;
  final DateTime? lastPingSentAt;
  final bool isThrottled;

  const SessionStatusBar({
    super.key,
    required this.networkState,
    required this.movementState,
    required this.lastPingSentAt,
    required this.isThrottled,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.borderDefault),
      ),
      child: Row(
        children: [
          _StatusCell(
            icon: _networkIcon(networkState),
            iconColor: _networkColor(networkState),
            label: _networkLabel(networkState),
          ),
          _Divider(),
          _StatusCell(
            icon: _movementIcon(movementState),
            iconColor: _movementColor(movementState),
            label: _movementLabel(movementState),
          ),
          _Divider(),
          _StatusCell(
            icon: Icons.radar_rounded,
            iconColor: AppColors.accentGreen,
            label: _pingLabel(lastPingSentAt, isThrottled),
          ),
        ],
      ),
    );
  }

  // ── Network ─────────────────────────────────────────────────────────────

  IconData _networkIcon(NetworkState s) => s == NetworkState.online
      ? Icons.wifi_rounded
      : Icons.wifi_off_rounded;

  Color _networkColor(NetworkState s) =>
      s == NetworkState.online ? AppColors.statusDoneDot : AppColors.danger;

  String _networkLabel(NetworkState s) =>
      s == NetworkState.online ? 'Online' : 'Offline';

  // ── Movement ────────────────────────────────────────────────────────────

  IconData _movementIcon(MovementState s) {
    switch (s) {
      case MovementState.moving:
        return Icons.directions_run_rounded;
      case MovementState.idle:
        return Icons.pause_circle_outline_rounded;
      case MovementState.connectionLost:
        return Icons.signal_wifi_statusbar_connected_no_internet_4_rounded;
    }
  }

  Color _movementColor(MovementState s) {
    switch (s) {
      case MovementState.moving:
        return AppColors.accentGreen;
      case MovementState.idle:
        return const Color(0xFFE59A1A); // amber
      case MovementState.connectionLost:
        return AppColors.textMuted;
    }
  }

  String _movementLabel(MovementState s) {
    switch (s) {
      case MovementState.moving:
        return 'Moving';
      case MovementState.idle:
        return 'Idle';
      case MovementState.connectionLost:
        return 'Lost';
    }
  }

  // ── Last ping ───────────────────────────────────────────────────────────

  String _pingLabel(DateTime? last, bool throttled) {
    if (throttled) return 'Throttled';
    if (last == null) return 'No ping yet';
    final secs = DateTime.now().difference(last).inSeconds;
    if (secs < 60) return '${secs}s ago';
    final mins = secs ~/ 60;
    return '${mins}m ago';
  }
}

class _StatusCell extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String label;

  const _StatusCell({
    required this.icon,
    required this.iconColor,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: iconColor),
          const SizedBox(height: 4),
          Text(
            label,
            style: GoogleFonts.dmSans(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _Divider extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 32,
      margin: const EdgeInsets.symmetric(horizontal: 8),
      color: AppColors.borderDefault,
    );
  }
}
