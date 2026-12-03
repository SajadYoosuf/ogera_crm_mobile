import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../../core/theme.dart';
import '../../../core/permissions/location_permission_provider.dart';
import '../../../core/permissions/location_permission_state.dart';
import '../../auth/providers/auth_provider.dart';
import '../models/attendance_state.dart';
import '../providers/attendance_provider.dart';
import '../services/address_service.dart';
import '../services/checkin_permission_flow.dart';
import '../services/location_tracking_service.dart';
import '../widgets/checkin_button.dart';
import '../widgets/session_status_bar.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with WidgetsBindingObserver {
  final _addressService = AddressService();
  Timer? _addressTimer;
  Timer? _statusBarTimer; // 1-second tick to refresh "X s ago"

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
    _statusBarTimer?.cancel();
    super.dispose();
  }

  /// Receives messages from the GPS task isolate.
  void _onTaskData(Object data) {
    if (data is! Map) return;
    final attendance = context.read<AttendanceProvider>();
    if (data['pingSent'] == true) {
      attendance.markPingSent(throttled: false);
    } else if (data['throttled'] == true) {
      attendance.markPingSent(throttled: true);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshAttendance();
    }
  }

  Future<void> _bootstrap() async {
    final attendance = context.read<AttendanceProvider>();

    // Fetch today's session first
    await attendance.fetchToday();

    // M4: close stale session from a previous day
    final staleMsg = await attendance.closeStaleSessionIfNeeded();
    if (staleMsg != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(staleMsg)),
      );
    }

    // Start address refresh if already active
    if (attendance.state.sessionStatus == SessionStatus.active) {
      _startAddressRefresh();
    }

    // Start 1s tick for status bar
    _statusBarTimer = Timer.periodic(
      const Duration(seconds: 1),
      (_) {
        if (mounted) setState(() {});
      },
    );
  }

  Future<void> _refreshAttendance() async {
    final attendance = context.read<AttendanceProvider>();
    await attendance.fetchToday();
    if (attendance.state.sessionStatus == SessionStatus.active) {
      _startAddressRefresh();
    }
  }

  void _startAddressRefresh() {
    _addressTimer?.cancel();
    _fetchAddress(); // immediate
    _addressTimer = Timer.periodic(
      const Duration(seconds: _AppLocalConstants.addressRefreshSeconds),
      (_) => _fetchAddress(),
    );
  }

  Future<void> _fetchAddress() async {
    final permLevel =
        context.read<LocationPermissionProvider>().state.level;
    if (!permLevel.hasAnyLocation) {
      context.read<AttendanceProvider>().updateAddress(null);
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
        context.read<AttendanceProvider>().updateAddress(
              address ?? AddressService.formatCoords(pos.latitude, pos.longitude),
            );
      }
    } catch (_) {
      if (mounted) {
        context.read<AttendanceProvider>().updateAddress(null);
      }
    }
  }

  Future<void> _onCheckinTap() async {
    final attendance = context.read<AttendanceProvider>();

    // Run the full M0c permission + position flow
    final result = await runCheckinPermissionFlow(context);
    if (!mounted) return;

    final success = await attendance.checkIn(result.latitude, result.longitude);
    if (success && mounted) {
      _startAddressRefresh();
      await LocationTrackingService.start(
          canTrackBackground: result.canTrackInBackground);
    }
  }

  Future<void> _onCheckoutTap() async {
    final attendance = context.read<AttendanceProvider>();
    final confirmed = await _showCheckoutDialog();
    if (confirmed != true || !mounted) return;

    await attendance.checkOut();
    _addressTimer?.cancel();
    await LocationTrackingService.stop();
  }

  Future<bool?> _showCheckoutDialog() {
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('End field session?',
            style: GoogleFonts.sora(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppColors.textHeading)),
        content: Text(
          'This will close your session and stop location tracking.',
          style: GoogleFonts.dmSans(
              fontSize: 14, color: AppColors.textSecondary, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.danger,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
            child: const Text('Check out'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>().state;
    final attendance = context.watch<AttendanceProvider>().state;
    final perm = context.watch<LocationPermissionProvider>().state;
    final isActive = attendance.sessionStatus == SessionStatus.active;
    final isLoading = attendance.sessionStatus == SessionStatus.unknown ||
        attendance.isLoading;
    final isFieldStaff = auth.isFieldStaff;

    return Scaffold(
      backgroundColor: AppColors.bodyBg,
      body: Column(
        children: [
          // ── Green header ───────────────────────────────────────────
          _HomeHeader(
            name: auth.name,
            onLogout: () => context.read<AuthProvider>().logout(),
          ),

          // ── Scrollable body ────────────────────────────────────────
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
              child: Column(
                children: [
                  // Non-field-staff notice
                  if (!isFieldStaff)
                    _InfoCard(
                      icon: Icons.info_outline_rounded,
                      message:
                          'Check-in is only available for field staff. Contact your manager if this is incorrect.',
                    )
                  else ...[
                    // ── Main action card ─────────────────────────────
                    _ActionCard(
                      isActive: isActive,
                      isLoading: isLoading,
                      checkedInAt: attendance.checkedInAt,
                      onTap: isActive ? _onCheckoutTap : _onCheckinTap,
                    ),
                    const SizedBox(height: 16),

                    // ── Location card ────────────────────────────────
                    _LocationCard(
                      isActive: isActive,
                      address: attendance.currentAddress,
                      permLevel: perm.level,
                      awaitingSettings: perm.awaitingSettingsReturn,
                    ),

                    // ── Status bar ───────────────────────────────────
                    if (isActive) ...[
                      const SizedBox(height: 16),
                      SessionStatusBar(
                        networkState: attendance.networkState,
                        movementState: attendance.movementState,
                        lastPingSentAt: attendance.lastPingSentAt,
                        isThrottled: attendance.isThrottled,
                      ),
                    ],

                    // ── Error banner ─────────────────────────────────
                    if (attendance.error != null) ...[
                      const SizedBox(height: 16),
                      _ErrorBanner(message: attendance.error!),
                    ],
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Sub-widgets ─────────────────────────────────────────────────────────────

class _HomeHeader extends StatelessWidget {
  final String? name;
  final VoidCallback onLogout;

  const _HomeHeader({this.name, required this.onLogout});

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.deepGreen,
      padding: EdgeInsets.only(
        top: MediaQuery.of(context).padding.top + 16,
        left: 24,
        right: 16,
        bottom: 20,
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _greeting(),
                  style: GoogleFonts.dmSans(
                    fontSize: 13,
                    color: Colors.white.withAlpha(179),
                    fontWeight: FontWeight.w400,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  name ?? 'Field Staff',
                  style: GoogleFonts.sora(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _todayLabel(),
                  style: GoogleFonts.dmSans(
                    fontSize: 12,
                    color: Colors.white.withAlpha(153),
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: onLogout,
            icon: const Icon(Icons.logout_rounded, size: 20),
            color: Colors.white.withAlpha(204),
            tooltip: 'Sign out',
          ),
        ],
      ),
    );
  }

  String _todayLabel() {
    final now = DateTime.now();
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return '${days[now.weekday - 1]}, ${months[now.month - 1]} ${now.day}';
  }
}

class _ActionCard extends StatelessWidget {
  final bool isActive;
  final bool isLoading;
  final DateTime? checkedInAt;
  final VoidCallback onTap;

  const _ActionCard({
    required this.isActive,
    required this.isLoading,
    required this.onTap,
    this.checkedInAt,
  });

  String? _timeLabel() {
    if (checkedInAt == null) return null;
    final h = checkedInAt!.hour;
    final m = checkedInAt!.minute.toString().padLeft(2, '0');
    final period = h >= 12 ? 'PM' : 'AM';
    final hour12 = h % 12 == 0 ? 12 : h % 12;
    return '$hour12:$m $period';
  }

  String _durationLabel() {
    if (checkedInAt == null) return '';
    final diff = DateTime.now().difference(checkedInAt!);
    final h = diff.inHours;
    final m = diff.inMinutes % 60;
    if (h > 0) return '${h}h ${m}m in field';
    return '${m}m in field';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 24),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.borderDefault),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(8),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          CheckinButton(
            isCheckedIn: isActive,
            isLoading: isLoading,
            checkedInTimeLabel: _timeLabel(),
            onPressed: onTap,
          ),
          if (isActive && checkedInAt != null) ...[
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.statusDoneBg,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                _durationLabel(),
                style: GoogleFonts.dmSans(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.statusDoneText,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _LocationCard extends StatelessWidget {
  final bool isActive;
  final String? address;
  final LocationPermissionLevel permLevel;
  final bool awaitingSettings;

  const _LocationCard({
    required this.isActive,
    required this.address,
    required this.permLevel,
    required this.awaitingSettings,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.borderDefault),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: AppColors.accentGreenTint,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.location_on_rounded,
                color: AppColors.accentGreen, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Current location',
                  style: GoogleFonts.dmSans(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textMuted,
                    letterSpacing: 0.3,
                  ),
                ),
                const SizedBox(height: 3),
                _locationBody(context),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _locationBody(BuildContext context) {
    if (awaitingSettings) {
      return Row(children: [
        const SizedBox(
          width: 12,
          height: 12,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
        const SizedBox(width: 8),
        Text(
          'Waiting for permission…',
          style: GoogleFonts.dmSans(fontSize: 14, color: AppColors.textMuted),
        ),
      ]);
    }

    if (!permLevel.hasAnyLocation) {
      return Text(
        'Location unavailable',
        style: GoogleFonts.dmSans(
            fontSize: 14,
            color: AppColors.textMuted,
            fontStyle: FontStyle.italic),
      );
    }

    if (!isActive) {
      return Text(
        'Start a session to track location.',
        style: GoogleFonts.dmSans(fontSize: 14, color: AppColors.textMuted),
      );
    }

    if (address == null) {
      return Row(children: [
        const SizedBox(
          width: 12,
          height: 12,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
        const SizedBox(width: 8),
        Text(
          'Locating…',
          style: GoogleFonts.dmSans(fontSize: 14, color: AppColors.textMuted),
        ),
      ]);
    }

    return Text(
      address!,
      style: GoogleFonts.dmSans(
        fontSize: 15,
        fontWeight: FontWeight.w500,
        color: AppColors.textBody,
        height: 1.4,
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  final IconData icon;
  final String message;
  const _InfoCard({required this.icon, required this.message});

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
          Icon(icon, color: AppColors.accentGreen, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: GoogleFonts.dmSans(
                  fontSize: 13, color: AppColors.accentGreen, height: 1.5),
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  final String message;
  const _ErrorBanner({required this.message});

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
          const Icon(Icons.error_outline_rounded,
              color: AppColors.danger, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: GoogleFonts.dmSans(
                  fontSize: 13,
                  color: AppColors.danger,
                  fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }
}

// Local constant alias to avoid importing constants.dart just for one value
class _AppLocalConstants {
  static const int addressRefreshSeconds = 30;
}
