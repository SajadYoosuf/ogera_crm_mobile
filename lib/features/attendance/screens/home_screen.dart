import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../../core/permissions/location_permission_provider.dart';
import '../../../core/permissions/location_permission_state.dart';
import '../../../core/theme.dart';
import '../../auth/providers/auth_provider.dart';
import '../data/format.dart';
import '../models/attendance_state.dart';
import '../providers/attendance_provider.dart';
import '../providers/location_queue_provider.dart';
import '../services/address_service.dart';
import '../services/checkin_permission_flow.dart';
import '../services/location_tracking_service.dart';
import '../widgets/live_location_card.dart';
import '../widgets/saved_points_card.dart';
import '../widgets/slide_to_check_out.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  final _addressService = AddressService();
  Timer? _addressTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    FlutterForegroundTask.addTaskDataCallback(_onTaskData);
    _bootstrap();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    FlutterForegroundTask.removeTaskDataCallback(_onTaskData);
    _addressTimer?.cancel();
    super.dispose();
  }

  /// Messages from the background task isolate.
  void _onTaskData(Object data) {
    if (data is! Map || !mounted) return;
    final flush = data['flush'];
    if (flush is Map) {
      context
          .read<LocationQueueProvider>()
          .reportBackgroundFlush(offline: flush['offline'] == true);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshAttendance();
      context.read<LocationQueueProvider>().syncNow();
    }
  }

  Future<void> _bootstrap() async {
    final attendance = context.read<AttendanceProvider>();
    final queue = context.read<LocationQueueProvider>();

    await queue.start();
    await attendance.fetchToday();
    if (!mounted) return;

    final staleMsg = await attendance.closeStaleSessionIfNeeded();
    if (staleMsg != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(staleMsg)),
      );
    }

    await _ensureLiveSharing();
  }

  Future<void> _refreshAttendance() async {
    final attendance = context.read<AttendanceProvider>();
    await attendance.fetchToday();
    if (!mounted) return;
    await _ensureLiveSharing();
  }

  /// If a session is open, live sharing must be on: the address refresh runs
  /// and the background tracking service is started if it has stopped (for
  /// example after the app was killed during a session).
  Future<void> _ensureLiveSharing() async {
    final attendance = context.read<AttendanceProvider>();
    if (attendance.state.sessionStatus != SessionStatus.active) return;

    _startAddressRefresh();
    if (!await LocationTrackingService.isRunning && mounted) {
      await LocationTrackingService.start(
        canTrackBackground:
            context.read<LocationPermissionProvider>().state.canTrackInBackground,
      );
    }
  }

  void _startAddressRefresh() {
    _addressTimer?.cancel();
    _fetchAddress();
    _addressTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => _fetchAddress(),
    );
  }

  Future<void> _fetchAddress() async {
    final perm = context.read<LocationPermissionProvider>().state.level;
    final attendance = context.read<AttendanceProvider>();
    if (!perm.hasAnyLocation) {
      attendance.updateAddress(null);
      return;
    }
    try {
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: AndroidSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: const Duration(seconds: 6),
        ),
      );
      final address = await _addressService.reverseGeocode(
        pos.latitude,
        pos.longitude,
      );
      if (mounted) {
        attendance.updateAddress(
          address ?? AddressService.formatCoords(pos.latitude, pos.longitude),
        );
      }
    } catch (_) {
      if (mounted) attendance.updateAddress(null);
    }
  }

  Future<void> _onCheckinTap() async {
    final attendance = context.read<AttendanceProvider>();
    final queue = context.read<LocationQueueProvider>();
    final result = await runCheckinPermissionFlow(context);
    if (result == null || !mounted) return;

    final success = await attendance.checkIn(result.latitude, result.longitude);
    if (success && mounted) {
      _startAddressRefresh();
      await queue.recordPoint(result.latitude, result.longitude);
      await LocationTrackingService.start(canTrackBackground: true);
    }
  }

  Future<void> _onCheckoutConfirmed() async {
    final attendance = context.read<AttendanceProvider>();
    final queue = context.read<LocationQueueProvider>();

    // Upload what is already saved while the session is still open.
    await queue.syncNow();
    final ok = await attendance.checkOut();
    if (!ok || !mounted) return;

    _addressTimer?.cancel();
    await LocationTrackingService.stop();
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>().state;
    final attendance = context.watch<AttendanceProvider>().state;
    final perm = context.watch<LocationPermissionProvider>().state;
    final queue = context.watch<LocationQueueProvider>();

    final isActive = attendance.sessionStatus == SessionStatus.active;
    final isUnknown = attendance.sessionStatus == SessionStatus.unknown;
    final isFieldStaff = auth.isFieldStaff;

    return Scaffold(
      backgroundColor: AppColors.bodyBg,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _Header(
              name: auth.name,
              chip: _syncChipFor(isActive, queue),
              onLogout: () => context.read<AuthProvider>().logout(),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(14, 6, 14, 16),
                children: isFieldStaff
                    ? _fieldBody(
                        isActive: isActive,
                        attendance: attendance,
                        hasPermission: perm.level.hasAnyLocation,
                        queue: queue,
                      )
                    : const [
                        _InfoCard(
                          message:
                              'Check-in is only available for field staff. Contact your manager if this is incorrect.',
                        ),
                      ],
              ),
            ),
            if (isFieldStaff && !isUnknown)
              _ActionBar(
                isActive: isActive,
                busy: attendance.isLoading,
                onCheckIn: _onCheckinTap,
                onCheckOut: _onCheckoutConfirmed,
              ),
          ],
        ),
      ),
    );
  }

  List<Widget> _fieldBody({
    required bool isActive,
    required AttendanceState attendance,
    required bool hasPermission,
    required LocationQueueProvider queue,
  }) {
    final showQueue = isActive ||
        queue.counts.waiting > 0 ||
        queue.counts.rejected > 0 ||
        queue.offline;

    return [
      if (queue.offline) const _OfflineBanner(),
      if (queue.offline) const SizedBox(height: 10),
      LiveLocationCard(
        isLive: isActive,
        trail: queue.trail,
        placeName: attendance.currentAddress,
        hasPermission: hasPermission,
        offline: queue.offline,
      ),
      if (isActive) ...[
        const SizedBox(height: 10),
        _SessionCard(checkedInAt: attendance.checkedInAt),
        const SizedBox(height: 10),
        _MetricsRow(
          distanceM: queue.distanceTodayM,
          uploaded: queue.uploadedToday,
          checkedInAt: attendance.checkedInAt,
        ),
      ],
      if (showQueue) ...[
        const SizedBox(height: 10),
        SavedPointsCard(
          counts: queue.counts,
          recent: queue.recent,
          offline: queue.offline,
          syncing: queue.syncing,
          onSync: () => queue.syncNow(),
        ),
      ],
      if (attendance.error != null) ...[
        const SizedBox(height: 10),
        _ErrorBanner(message: attendance.error!),
      ],
    ];
  }
}

// ── Header and status ─────────────────────────────────────────────────────

class _SyncChipData {
  final String text;
  final IconData icon;
  final Color fg;
  final Color bg;
  const _SyncChipData(this.text, this.icon, this.fg, this.bg);
}

_SyncChipData _syncChipFor(bool isActive, LocationQueueProvider queue) {
  if (!isActive && queue.counts.waiting == 0) {
    return const _SyncChipData('Off duty', Icons.cloud_off_rounded,
        Color(0xFF55605B), Color(0xFFE9ECEA));
  }
  if (queue.offline) {
    return const _SyncChipData('Saved offline', Icons.wifi_off_rounded,
        Color(0xFF8A5300), Color(0xFFFFF1D6));
  }
  if (queue.counts.waiting > 0) {
    return _SyncChipData('${queue.counts.waiting} waiting',
        Icons.cloud_upload_rounded, const Color(0xFF8A5300), const Color(0xFFFFF1D6));
  }
  return const _SyncChipData('Synced', Icons.cloud_done_rounded,
      Color(0xFF0E6B45), Color(0xFFE7F3EC));
}

class _Header extends StatelessWidget {
  const _Header({
    required this.name,
    required this.chip,
    required this.onLogout,
  });

  final String? name;
  final _SyncChipData chip;
  final VoidCallback onLogout;

  String get _greeting {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  String get _date {
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final now = DateTime.now();
    return '${days[now.weekday - 1]}, ${months[now.month - 1]} ${now.day}';
  }

  @override
  Widget build(BuildContext context) {
    final initials = (name ?? 'Field executive')
        .trim()
        .split(RegExp(r'\s+'))
        .take(2)
        .map((w) => w.isEmpty ? '' : w[0].toUpperCase())
        .join();

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 10, 8),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: const BoxDecoration(
              color: AppColors.deepGreen,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Text(
              initials.isEmpty ? 'FE' : initials,
              style: GoogleFonts.dmSans(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$_greeting · $_date',
                  style: GoogleFonts.dmSans(fontSize: 12, color: AppColors.textMuted),
                ),
                Text(
                  name ?? 'Field executive',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.dmSans(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textBody,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: chip.bg,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(chip.icon, size: 14, color: chip.fg),
                const SizedBox(width: 5),
                Text(
                  chip.text,
                  style: GoogleFonts.dmSans(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: chip.fg,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: onLogout,
            tooltip: 'Sign out',
            icon: const Icon(Icons.logout_rounded, size: 20),
            color: AppColors.textMuted,
          ),
        ],
      ),
    );
  }
}

// ── Body cards ────────────────────────────────────────────────────────────

class _OfflineBanner extends StatelessWidget {
  const _OfflineBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF1D6),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFF2D9A0)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.wifi_off_rounded, size: 16, color: Color(0xFF6E4300)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'No connection. Locations are saved on this phone and will upload when the network is back.',
              style: GoogleFonts.dmSans(
                fontSize: 12.5,
                height: 1.45,
                color: const Color(0xFF6E4300),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SessionCard extends StatefulWidget {
  const _SessionCard({required this.checkedInAt});
  final DateTime? checkedInAt;

  @override
  State<_SessionCard> createState() => _SessionCardState();
}

class _SessionCardState extends State<_SessionCard> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    // Only this card rebuilds each second, not the whole screen.
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final start = widget.checkedInAt ?? DateTime.now();
    final elapsed = DateTime.now().difference(start);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.borderDefault),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('In field',
                    style: GoogleFonts.dmSans(fontSize: 11.5, color: AppColors.textMuted)),
                const SizedBox(height: 4),
                Text(
                  formatElapsed(elapsed),
                  style: GoogleFonts.dmSans(
                    fontSize: 30,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textBody,
                    fontFeatures: const [FontFeature.tabularFigures()],
                    height: 1,
                    letterSpacing: -0.5,
                  ),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text('Checked in',
                  style: GoogleFonts.dmSans(fontSize: 11.5, color: AppColors.textMuted)),
              const SizedBox(height: 4),
              Text(
                formatClock(start),
                style: GoogleFonts.dmSans(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textBody,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MetricsRow extends StatelessWidget {
  const _MetricsRow({
    required this.distanceM,
    required this.uploaded,
    required this.checkedInAt,
  });

  final double distanceM;
  final int uploaded;
  final DateTime? checkedInAt;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: _Metric(value: formatDistance(distanceM), label: 'Distance today')),
        const SizedBox(width: 8),
        Expanded(child: _Metric(value: '$uploaded', label: 'Points uploaded')),
        const SizedBox(width: 8),
        Expanded(
          child: _Metric(
            value: checkedInAt == null ? '—' : formatClock(checkedInAt!),
            label: 'Checked in',
          ),
        ),
      ],
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.value, required this.label});
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 9),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.borderDefault),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.dmSans(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: AppColors.textBody,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 2),
          Text(label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.dmSans(fontSize: 11, color: AppColors.textMuted)),
        ],
      ),
    );
  }
}

class _ActionBar extends StatelessWidget {
  const _ActionBar({
    required this.isActive,
    required this.busy,
    required this.onCheckIn,
    required this.onCheckOut,
  });

  final bool isActive;
  final bool busy;
  final VoidCallback onCheckIn;
  final Future<void> Function() onCheckOut;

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
      child: isActive
          ? SlideToCheckOut(onConfirmed: onCheckOut, enabled: !busy)
          : SizedBox(
              height: 56,
              child: ElevatedButton.icon(
                onPressed: busy ? null : onCheckIn,
                icon: busy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation(Colors.white),
                        ),
                      )
                    : const Icon(Icons.login_rounded),
                label: Text(busy ? 'Checking in…' : 'Check in'),
              ),
            ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.accentGreenTint,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.accentGreen.withAlpha(51)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline_rounded, color: AppColors.accentGreen, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: GoogleFonts.dmSans(
                fontSize: 13,
                color: AppColors.accentGreen,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.dangerBg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.danger.withAlpha(51)),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline_rounded, color: AppColors.danger, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: GoogleFonts.dmSans(
                fontSize: 13,
                color: AppColors.danger,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
