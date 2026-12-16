import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:ogera_crm_mobile/features/attendance/models/attendance_state.dart';
import 'package:provider/provider.dart';
import '../../../core/permissions/location_permission_provider.dart';
import '../../../core/permissions/location_permission_state.dart';
import '../../../core/theme.dart';
import '../../auth/providers/auth_provider.dart';
import '../data/format.dart';
import '../data/location_point.dart';
import '../providers/attendance_provider.dart';
import '../providers/location_queue_provider.dart';
import '../services/checkin_permission_flow.dart';
import '../services/location_tracking_service.dart';
import '../widgets/live_location_card.dart';
import '../widgets/sharing_stopped_view.dart';
import '../widgets/skeleton.dart';
import '../widgets/slide_to_confirm.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  bool _checkingIn = false;
  // Location is still being shared although the server shows no open session.
  bool _sharingLeftOn = false;
  // Held so we can call reset() in dispose() without needing context.
  LocationQueueProvider? _queue;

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
    // Reset the queue so the next login opens the correct per-employee DB.
    _queue?.reset();
    super.dispose();
  }

  void _onTaskData(Object data) {
    if (data is! Map || !mounted) return;
    final flush = data['flush'];
    if (flush is Map) {
      context.read<LocationQueueProvider>().reportBackgroundFlush(offline: flush['offline'] == true);
      if (flush['unauthorized'] == true) {
        // JWT expired while tracking — log out so the user is taken to login.
        context.read<AuthProvider>().logout(
          reason: 'Your session expired. Please sign in again.',
        );
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshAttendance();
      context.read<LocationQueueProvider>().syncNow();
      // Re-check permission only if the user just returned from Settings
      // (they tapped "Open Settings" in the check-in flow).
      Future.delayed(const Duration(milliseconds: 600), () {
        if (mounted) _promptIfAwaitingSettings();
      });
    }
  }

  Future<void> _bootstrap() async {
    final auth = context.read<AuthProvider>().state;
    final attendance = context.read<AttendanceProvider>();
    final queue = context.read<LocationQueueProvider>();
    _queue = queue;
    // Run in parallel to cut skeleton display time.
    await Future.wait([
      queue.start(auth.employeeId ?? 'unknown'),
      attendance.fetchToday(),
    ]);
    if (!mounted) return;
    await _ensureLiveSharing();
  }

  /// Only re-shows the blocked dialog if the user had previously tapped
  /// "Open Settings" and just returned without granting full permission.
  void _promptIfAwaitingSettings() {
    final perm = context.read<LocationPermissionProvider>();
    if (!perm.state.awaitingSettingsReturn) return;
    if (perm.state.level == LocationPermissionLevel.full) return;
    final status = context.read<AttendanceProvider>().state.sessionStatus;
    if (status == SessionStatus.active || _sharingLeftOn) return;
    // If the check-in flow is still running (e.g. awaiting the Settings
    // return for background location), the permission future hasn't resolved
    // yet and awaitingSettingsReturn is still true. Don't interrupt it with
    // a second "permission blocked" dialog — the flow will handle the result.
    if (_checkingIn) return;
    runStartupPermissionCheck(context);
  }

  Future<void> _refreshAttendance() async {
    await context.read<AttendanceProvider>().fetchToday();
    if (!mounted) return;
    await _ensureLiveSharing();
  }

  Future<void> _ensureLiveSharing() async {
    final attendance = context.read<AttendanceProvider>();
    final employeeId = context.read<AuthProvider>().state.employeeId ?? 'unknown';
    final status = attendance.state.sessionStatus;
    var leftOn = false;
    if (status == SessionStatus.active) {
      if (await LocationTrackingService.isRunning) {
        await LocationTrackingService.refreshToken(employeeId);
      } else {
        await LocationTrackingService.start(employeeId: employeeId);
      }
    } else {
      await LocationTrackingService.refreshToken(employeeId);
      leftOn = await LocationTrackingService.isRunningFor(employeeId);
    }
    if (mounted) setState(() => _sharingLeftOn = leftOn);
  }

  Future<void> _onCheckinTap() async {
    if (_checkingIn) return;
    setState(() => _checkingIn = true);
    try {
      await _checkinFlow();
    } finally {
      if (mounted) setState(() => _checkingIn = false);
    }
  }

  Future<void> _checkinFlow() async {
    final attendance = context.read<AttendanceProvider>();
    final queue = context.read<LocationQueueProvider>();
    await attendance.fetchToday();
    if (!mounted) return;
    if (attendance.state.sessionStatus == SessionStatus.active) {
      await _ensureLiveSharing();
      return;
    }
    if (attendance.state.sessionStatus == SessionStatus.closedToday) {
      _showInfo('You have already checked out today. Check in again tomorrow.');
      return;
    }
    final result = await runCheckinPermissionFlow(context);
    if (result == null || !mounted) return;
    final outcome = await attendance.checkIn(result.latitude, result.longitude);
    if (!mounted) return;
    switch (outcome) {
      case CheckinOutcome.created:
        await queue.recordPoint(result.latitude, result.longitude);
        await LocationTrackingService.start(
          employeeId: context.read<AuthProvider>().state.employeeId ?? 'unknown',
        );
        await LocationTrackingService.requestKeepAlivePermissions();
      case CheckinOutcome.resumed:
        await _ensureLiveSharing();
      case CheckinOutcome.alreadyClosed:
        _showInfo('You have already checked out today. Check in again tomorrow.');
      case CheckinOutcome.failed:
        break;
    }
  }

  void _showInfo(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _onCheckoutConfirmed() async {
    final attendance = context.read<AttendanceProvider>();
    final queue = context.read<LocationQueueProvider>();
    await queue.syncNow();
    final outcome = await attendance.checkOut();
    if (outcome == CheckoutOutcome.failed) return;
    await LocationTrackingService.stop();
    if (!mounted) return;
    setState(() => _sharingLeftOn = false);
    if (outcome == CheckoutOutcome.noOpenSession) {
      _showInfo('No open session for today on the server. Location sharing stopped.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final authName = context.select<AuthProvider, String?>((p) => p.state.name);
    final att = context.select<AttendanceProvider, ({
      SessionStatus sessionStatus,
      bool checkinForbidden,
      bool isLoading,
      String? error,
      String? currentAddress,
      DateTime? checkedInAt,
      DateTime? lastPingSentAt,
    })>((p) => (
      sessionStatus: p.state.sessionStatus,
      checkinForbidden: p.state.checkinForbidden,
      isLoading: p.state.isLoading,
      error: p.state.error,
      currentAddress: p.state.currentAddress,
      checkedInAt: p.state.checkedInAt,
      lastPingSentAt: p.state.lastPingSentAt,
    ));
    final perm = context.select<LocationPermissionProvider, ({
      LocationPermissionLevel level,
      bool hasAnyLocation,
    })>((p) => (
      level: p.state.level,
      hasAnyLocation: p.state.hasAnyLocation,
    ));
    final q = context.select<LocationQueueProvider, ({
      bool offline,
      bool syncing,
      int waiting,
      int uploaded,
      double distance,
      List<LocationPoint> trail,
    })>((p) => (
      offline: p.offline,
      syncing: p.syncing,
      waiting: p.counts.waiting,
      uploaded: p.uploadedToday,
      distance: p.distanceTodayM,
      trail: p.trail,
    ));

    final isActive = att.sessionStatus == SessionStatus.active;
    final stopped = isSharingStopped(
      status: att.sessionStatus,
      sharingLeftOn: _sharingLeftOn,
      level: perm.level,
    );
    final isUnknown = att.sessionStatus == SessionStatus.unknown;
    final isOffDuty = att.sessionStatus == SessionStatus.noSession &&
        !isActive &&
        !_sharingLeftOn &&
        !att.checkinForbidden &&
        !isUnknown;

    return Scaffold(
      backgroundColor: AppColors.bodyBg,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _HomeHeader(
              name: authName,
              isActive: isActive || _sharingLeftOn,
              isUnknown: isUnknown,
              isDoneToday: att.sessionStatus == SessionStatus.closedToday,
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(14, 6, 14, 24),
                children: stopped ? [
                  SharingStoppedView(
                    onOpenSettings: context.read<LocationPermissionProvider>().openSettings,
                    checkoutSlider: SlideToConfirm(
                      key: const ValueKey('slide-checkout-stopped'),
                      label: 'Slide to check out',
                      busyLabel: 'Checking out…',
                      icon: Icons.logout_rounded,
                      onConfirmed: _onCheckoutConfirmed,
                      enabled: !att.isLoading,
                    ),
                  ),
                  if (att.error != null) ...[const SizedBox(height: 10), _ErrorBanner(message: att.error!)],
                ] : [
                  LiveLocationCard(
                    isLive: isActive || _sharingLeftOn,
                    trail: q.trail,
                    placeName: att.currentAddress,
                    hasPermission: perm.hasAnyLocation,
                    offline: q.offline,
                    isDoneToday: att.sessionStatus == SessionStatus.closedToday,
                    footer: isOffDuty
                        ? _CheckinFooter(
                            onCheckIn: _onCheckinTap,
                            isLoading: att.isLoading || _checkingIn,
                          )
                        : isUnknown
                            ? const _LoadingFooter()
                            : null,
                  ),
                  const SizedBox(height: 10),
                  if (isActive) ...[
                    _SyncCard(
                      waiting: q.waiting,
                      uploadedToday: q.uploaded,
                      offline: q.offline,
                      syncing: q.syncing,
                      onSync: context.read<LocationQueueProvider>().syncNow,
                    ),
                    const SizedBox(height: 10),
                  ],
                  ..._buildBody(
                    att: att,
                    qOffline: q.offline,
                    qDistance: q.distance,
                    qUploaded: q.uploaded,
                    qWaiting: q.waiting,
                    isActive: isActive,
                    isUnknown: isUnknown,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildBody({
    required ({
      SessionStatus sessionStatus,
      bool checkinForbidden,
      bool isLoading,
      String? error,
      String? currentAddress,
      DateTime? checkedInAt,
      DateTime? lastPingSentAt,
    }) att,
    required bool qOffline,
    required double qDistance,
    required int qUploaded,
    required int qWaiting,
    required bool isActive,
    required bool isUnknown,
  }) {
    // 403: check-in not enabled for this account (M5)
    if (att.checkinForbidden) {
      return const [_CheckinUnavailableCard()];
    }
    if (isUnknown) return const [SkeletonBody()];
    if (_sharingLeftOn &&
        (att.sessionStatus == SessionStatus.noSession ||
            att.sessionStatus == SessionStatus.closedToday)) {
      return [
        const _SharingLeftOnCard(),
        const SizedBox(height: 10),
        SlideToConfirm(
          key: const ValueKey('slide-stop-sharing'),
          label: 'Slide to check out',
          busyLabel: 'Checking out…',
          icon: Icons.logout_rounded,
          onConfirmed: _onCheckoutConfirmed,
          enabled: !att.isLoading,
        ),
        if (att.error != null) ...[const SizedBox(height: 10), _ErrorBanner(message: att.error!)],
      ];
    }
    if (att.sessionStatus == SessionStatus.unavailable) {
      return [_RetryCard(onRetry: _refreshAttendance)];
    }
    if (att.sessionStatus == SessionStatus.closedToday) {
      return const [_SessionCompleteCard()];
    }
    if (isActive) {
      return [
        if (qOffline) ...[const _OfflineBanner(), const SizedBox(height: 10)],
        _OnDutyCard(
          checkedInAt: att.checkedInAt,
          distanceM: qDistance,
          uploaded: qUploaded,
          queued: qWaiting,
          address: att.currentAddress,
          lastSync: att.lastPingSentAt,
        ),
        const SizedBox(height: 10),
        SlideToConfirm(
          key: const ValueKey('slide-checkout'),
          label: 'Slide to check out',
          busyLabel: 'Checking out…',
          icon: Icons.logout_rounded,
          onConfirmed: _onCheckoutConfirmed,
          enabled: !att.isLoading,
        ),
        if (att.error != null) ...[const SizedBox(height: 10), _ErrorBanner(message: att.error!)],
      ];
    }
    // Off duty — noSession (M4): check-in content is embedded in LiveLocationCard footer
    return [
      if (att.error != null) ...[const SizedBox(height: 10), _ErrorBanner(message: att.error!)],
    ];
  }
}

// ── Header ────────────────────────────────────────────────────────────────

class _HomeHeader extends StatelessWidget {
  const _HomeHeader({
    required this.name,
    required this.isActive,
    required this.isUnknown,
    required this.isDoneToday,
  });

  final String? name;
  final bool isActive;
  final bool isUnknown;
  final bool isDoneToday;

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
    final initials = (name ?? '')
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .take(2)
        .map((w) => w[0].toUpperCase())
        .join();

    // Duty chip
    final Color chipBg;
    final Color chipFg;
    final IconData chipIcon;
    final String chipText;
    if (isUnknown) {
      chipBg = const Color(0xFFE9ECEA);
      chipFg = const Color(0xFF55605B);
      chipIcon = Icons.sync_rounded;
      chipText = 'Checking…';
    } else if (isActive) {
      chipBg = AppColors.accentGreenTint;
      chipFg = AppColors.accentGreen;
      chipIcon = Icons.radio_button_checked_rounded;
      chipText = 'On duty';
    } else if (isDoneToday) {
      chipBg = AppColors.statusDoneBg;
      chipFg = AppColors.statusDoneText;
      chipIcon = Icons.check_circle_outline_rounded;
      chipText = 'Done today';
    } else {
      chipBg = const Color(0xFFE9ECEA);
      chipFg = const Color(0xFF55605B);
      chipIcon = Icons.radio_button_unchecked_rounded;
      chipText = 'Off duty';
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: const BoxDecoration(color: AppColors.deepGreen, shape: BoxShape.circle),
            alignment: Alignment.center,
            child: Text(
              initials.isEmpty ? '?' : initials,
              style: GoogleFonts.dmSans(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.white),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('$_greeting · $_date',
                    style: GoogleFonts.dmSans(fontSize: 12, color: AppColors.textMuted)),
                Text(
                  name ?? 'Field executive',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.dmSans(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.textBody),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(color: chipBg, borderRadius: BorderRadius.circular(999)),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(chipIcon, size: 14, color: chipFg),
                const SizedBox(width: 5),
                Text(chipText,
                    style: GoogleFonts.dmSans(fontSize: 12, fontWeight: FontWeight.w600, color: chipFg)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Sync status ───────────────────────────────────────────────────────────

class _SyncCard extends StatelessWidget {
  const _SyncCard({
    required this.waiting,
    required this.uploadedToday,
    required this.offline,
    required this.syncing,
    required this.onSync,
  });

  final int waiting;
  final int uploadedToday;
  final bool offline;
  final bool syncing;
  final Future<void> Function() onSync;

  @override
  Widget build(BuildContext context) {
    final hasWaiting = waiting > 0;
    final Color tone = offline
        ? const Color(0xFF8A5300)
        : hasWaiting
            ? AppColors.accentGreen
            : AppColors.statusDoneText;
    final IconData icon = offline
        ? Icons.cloud_off_rounded
        : hasWaiting
            ? Icons.cloud_upload_outlined
            : Icons.cloud_done_outlined;
    final String title = hasWaiting
        ? '$waiting location${waiting == 1 ? '' : 's'} pending'
        : 'All locations uploaded';
    final String subtitle = offline
        ? 'No connection. Saved on this phone.'
        : '$uploadedToday uploaded today';

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.borderDefault),
      ),
      child: Row(
        children: [
          Icon(icon, color: tone, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: GoogleFonts.dmSans(
                        fontSize: 13.5, fontWeight: FontWeight.w600, color: AppColors.textBody)),
                const SizedBox(height: 2),
                Text(subtitle,
                    style: GoogleFonts.dmSans(fontSize: 12, color: AppColors.textMuted)),
              ],
            ),
          ),
          TextButton(
            onPressed: hasWaiting && !syncing ? () => onSync() : null,
            child: syncing
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text('Sync now',
                    style: GoogleFonts.dmSans(fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }
}

// ── Check-in footer (embedded inside LiveLocationCard when off duty) ──────

class _CheckinFooter extends StatelessWidget {
  const _CheckinFooter({required this.onCheckIn, required this.isLoading});

  final Future<void> Function() onCheckIn;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
      child: Column(
        children: [
          Text('Start your field day',
              style: GoogleFonts.sora(fontSize: 20, fontWeight: FontWeight.w600, color: AppColors.textHeading)),
          const SizedBox(height: 6),
          Text('Slide right below to begin tracking',
              style: GoogleFonts.dmSans(fontSize: 13, color: AppColors.textMuted)),
          const SizedBox(height: 20),
          SlideToConfirm(
            key: const ValueKey('slide-checkin'),
            label: 'Slide to check in',
            busyLabel: 'Checking in…',
            icon: Icons.login_rounded,
            color: AppColors.accentGreen,
            onConfirmed: onCheckIn,
            enabled: !isLoading,
          ),
        ],
      ),
    );
  }
}

// ── Loading footer (shown while session status is still unknown) ──────────

class _LoadingFooter extends StatelessWidget {
  const _LoadingFooter();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 28),
      child: Column(
        children: [
          const RepaintBoundary(
            child: SizedBox(
              width: 26,
              height: 26,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                color: AppColors.accentGreen,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Loading your session…',
            style: GoogleFonts.dmSans(fontSize: 13, color: AppColors.textMuted),
          ),
        ],
      ),
    );
  }
}

// ── On duty card (M6) ─────────────────────────────────────────────────────

class _OnDutyCard extends StatelessWidget {
  const _OnDutyCard({
    required this.checkedInAt,
    required this.distanceM,
    required this.uploaded,
    required this.queued,
    required this.address,
    required this.lastSync,
  });

  final DateTime? checkedInAt;
  final double distanceM;
  final int uploaded;
  final int queued;
  final String? address;
  final DateTime? lastSync;

  @override
  Widget build(BuildContext context) {
    final start = checkedInAt ?? DateTime.now();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.borderDefault),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: const BoxDecoration(color: AppColors.accentGreen, shape: BoxShape.circle),
              ),
              const SizedBox(width: 6),
              Text('In field',
                  style: GoogleFonts.dmSans(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.accentGreen)),
              const Spacer(),
              Text('Since ${formatClock(start)}',
                  style: GoogleFonts.dmSans(fontSize: 12, color: AppColors.textMuted)),
            ],
          ),
          const SizedBox(height: 10),
          _ElapsedClock(start: start),
          if (address != null) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                const Icon(Icons.location_on_outlined, size: 13, color: AppColors.textMuted),
                const SizedBox(width: 3),
                Expanded(
                  child: Text(address!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.dmSans(fontSize: 12, color: AppColors.textMuted)),
                ),
              ],
            ),
          ],
          const SizedBox(height: 14),
          const Divider(height: 1),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(child: _Stat(value: formatDistance(distanceM), label: 'Distance')),
              Expanded(child: _AgoStat(since: lastSync, label: 'Last sync')),
              Expanded(child: _Stat(value: '$queued', label: 'Queued')),
            ],
          ),
        ],
      ),
    );
  }
}

// Rebuilds only the elapsed-time text once per second.
class _ElapsedClock extends StatefulWidget {
  const _ElapsedClock({required this.start});
  final DateTime start;

  @override
  State<_ElapsedClock> createState() => _ElapsedClockState();
}

class _ElapsedClockState extends State<_ElapsedClock> with WidgetsBindingObserver {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _startTick();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tick?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _startTick();
    } else if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive) {
      _tick?.cancel();
      _tick = null;
    }
  }

  void _startTick() {
    _tick ??= Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    return Text(
      formatElapsed(DateTime.now().difference(widget.start)),
      style: GoogleFonts.dmSans(
        fontSize: 38,
        fontWeight: FontWeight.w600,
        color: AppColors.textBody,
        fontFeatures: const [FontFeature.tabularFigures()],
        height: 1,
        letterSpacing: -1,
      ),
    );
  }
}

// Rebuilds only the "X ago" text once per second, in a _Stat-shaped column.
class _AgoStat extends StatefulWidget {
  const _AgoStat({required this.since, required this.label});
  final DateTime? since;
  final String label;

  @override
  State<_AgoStat> createState() => _AgoStatState();
}

class _AgoStatState extends State<_AgoStat> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  String get _value {
    final since = widget.since;
    if (since == null) return '—';
    final ago = DateTime.now().difference(since);
    return ago.inSeconds < 60 ? '${ago.inSeconds}s ago' : '${ago.inMinutes}m ago';
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.dmSans(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: AppColors.textBody,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 2),
        Text(widget.label, style: GoogleFonts.dmSans(fontSize: 11, color: AppColors.textMuted)),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label});
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.dmSans(
                fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.textBody,
                fontFeatures: const [FontFeature.tabularFigures()])),
        const SizedBox(height: 2),
        Text(label,
            style: GoogleFonts.dmSans(fontSize: 11, color: AppColors.textMuted)),
      ],
    );
  }
}

// ── Shared body cards ─────────────────────────────────────────────────────

class _CheckinUnavailableCard extends StatelessWidget {
  const _CheckinUnavailableCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.accentGreenTint,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.accentGreen.withAlpha(51)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.info_outline_rounded, color: AppColors.accentGreen, size: 20),
              const SizedBox(width: 10),
              Text('Check-in not enabled',
                  style: GoogleFonts.dmSans(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.accentGreen)),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            "Check-in tracking isn't enabled for your account. Contact your manager if you think this is a mistake.",
            style: GoogleFonts.dmSans(fontSize: 13, color: AppColors.accentGreen, height: 1.5),
          ),
        ],
      ),
    );
  }
}

class _SessionCompleteCard extends StatelessWidget {
  const _SessionCompleteCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.statusDoneBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.statusDoneDot.withAlpha(51)),
      ),
      child: Row(
        children: [
          const Icon(Icons.check_circle_outline_rounded, color: AppColors.statusDoneText, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              "Today's session is complete. Check in again tomorrow.",
              style: GoogleFonts.dmSans(fontSize: 13, color: AppColors.statusDoneText, height: 1.45),
            ),
          ),
        ],
      ),
    );
  }
}

class _SharingLeftOnCard extends StatelessWidget {
  const _SharingLeftOnCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF1D6),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFF2D9A0)),
      ),
      child: Text(
        'Your location is still being shared. Slide to check out to stop it.',
        style: GoogleFonts.dmSans(fontSize: 13, height: 1.45, color: const Color(0xFF6E4300)),
      ),
    );
  }
}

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
              style: GoogleFonts.dmSans(fontSize: 12.5, height: 1.45, color: const Color(0xFF6E4300)),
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
            child: Text(message,
                style: GoogleFonts.dmSans(fontSize: 13, color: AppColors.danger, fontWeight: FontWeight.w500)),
          ),
        ],
      ),
    );
  }
}

class _RetryCard extends StatelessWidget {
  const _RetryCard({required this.onRetry});
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.borderDefault),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.cloud_off_rounded, color: AppColors.textMuted),
          const SizedBox(height: 8),
          Text("Can't reach the server",
              style: GoogleFonts.dmSans(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.textBody)),
          const SizedBox(height: 4),
          Text('Check your connection and try again.',
              style: GoogleFonts.dmSans(fontSize: 12.5, color: AppColors.textMuted)),
          const SizedBox(height: 12),
          OutlinedButton(onPressed: () => onRetry(), child: const Text('Try again')),
        ],
      ),
    );
  }
}
