import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../../core/theme.dart';
import '../../attendance/data/format.dart';
import '../../attendance/data/month_attendance.dart';
import '../../attendance/models/attendance_state.dart';
import '../../attendance/providers/attendance_provider.dart';
import '../../attendance/providers/month_attendance_provider.dart';
import '../../auth/providers/auth_provider.dart';

const _monthNames = [
  'January', 'February', 'March', 'April', 'May', 'June',
  'July', 'August', 'September', 'October', 'November', 'December',
];
const _weekdayLabels = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => MonthAttendanceProvider()..load(),
      child: const _ProfileBody(),
    );
  }
}

class _ProfileBody extends StatelessWidget {
  const _ProfileBody();

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>().state;
    final month = context.watch<MonthAttendanceProvider>();

    return Scaffold(
      backgroundColor: AppColors.bodyBg,
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: month.load,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
            children: [
              Text('Profile',
                  style: GoogleFonts.sora(
                    fontSize: 22,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textHeading,
                  )),
              const SizedBox(height: 14),
              _IdentityCard(
                name: auth.name,
                email: auth.email,
                company: auth.companyName,
                role: _roleLabel(auth.roleSlug),
              ),
              const SizedBox(height: 12),
              _MonthCard(month: month),
              const SizedBox(height: 12),
              _LogoutButton(onPressed: () => _confirmLogout(context)),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> _confirmLogout(BuildContext context) async {
  final onDuty = context.read<AttendanceProvider>().state.sessionStatus == SessionStatus.active;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Log out?'),
      content: Text(onDuty
          ? 'You are still on duty. Logging out does not check you out or stop location sharing.'
          : 'You will need to sign in again to use the app.'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Log out'),
        ),
      ],
    ),
  );
  if (confirmed == true && context.mounted) {
    await context.read<AuthProvider>().logout();
  }
}

class _IdentityCard extends StatelessWidget {
  const _IdentityCard({
    required this.name,
    required this.email,
    required this.company,
    required this.role,
  });

  final String? name;
  final String? email;
  final String? company;
  final String? role;

  @override
  Widget build(BuildContext context) {
    final initials = (name ?? '')
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .take(2)
        .map((w) => w[0].toUpperCase())
        .join();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: _cardDecoration(),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: const BoxDecoration(color: AppColors.deepGreen, shape: BoxShape.circle),
            alignment: Alignment.center,
            child: Text(
              initials.isEmpty ? '?' : initials,
              style: GoogleFonts.dmSans(fontSize: 20, fontWeight: FontWeight.w600, color: Colors.white),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name ?? 'Field executive',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.sora(
                      fontSize: 17, fontWeight: FontWeight.w600, color: AppColors.textHeading),
                ),
                if (role != null) ...[
                  const SizedBox(height: 2),
                  Text(role!,
                      style: GoogleFonts.dmSans(
                          fontSize: 12.5, fontWeight: FontWeight.w600, color: AppColors.accentGreen)),
                ],
                if (company != null) ...[
                  const SizedBox(height: 6),
                  _IdentityLine(icon: Icons.business_outlined, text: company!),
                ],
                if (email != null) ...[
                  const SizedBox(height: 4),
                  _IdentityLine(icon: Icons.mail_outline_rounded, text: email!),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _IdentityLine extends StatelessWidget {
  const _IdentityLine({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 14, color: AppColors.textMuted),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.dmSans(fontSize: 12.5, color: AppColors.textBody),
          ),
        ),
      ],
    );
  }
}

String? _roleLabel(String? slug) {
  if (slug == null || slug.isEmpty) return null;
  return slug
      .split('_')
      .where((w) => w.isNotEmpty)
      .map((w) => '${w[0].toUpperCase()}${w.substring(1)}')
      .join(' ');
}

class _MonthCard extends StatelessWidget {
  const _MonthCard({required this.month});

  final MonthAttendanceProvider month;

  @override
  Widget build(BuildContext context) {
    final data = month.data;
    final today = DateTime.now();
    final label = '${_monthNames[month.month.month - 1]} ${month.month.year}';

    return Container(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 14),
      decoration: _cardDecoration(),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                tooltip: 'Previous month',
                onPressed: month.loading ? null : () => month.shift(-1),
                icon: const Icon(Icons.chevron_left_rounded),
              ),
              Expanded(
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.sora(
                      fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.textHeading),
                ),
              ),
              IconButton(
                tooltip: 'Next month',
                onPressed: month.loading || !month.canGoForward ? null : () => month.shift(1),
                icon: const Icon(Icons.chevron_right_rounded),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              _MiniStat(value: '${data?.summary.presentDays ?? '—'}', label: 'Present'),
              _MiniStat(value: '${data?.summary.absentDays ?? '—'}', label: 'Absent'),
              _MiniStat(
                  value: data == null ? '—' : '${data.summary.totalHours.toStringAsFixed(1)}h',
                  label: 'Hours'),
              _MiniStat(
                  value: data == null ? '—' : data.summary.totalKm.toStringAsFixed(1),
                  label: 'Km'),
            ],
          ),
          if (data?.summary.avgCheckinTime != null) ...[
            const SizedBox(height: 8),
            Text('Avg check-in ${data!.summary.avgCheckinTime}',
                style: GoogleFonts.dmSans(fontSize: 12, color: AppColors.textMuted)),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              for (final w in _weekdayLabels)
                Expanded(
                  child: Text(w,
                      textAlign: TextAlign.center,
                      style: GoogleFonts.dmSans(
                          fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.textMuted)),
                ),
            ],
          ),
          const SizedBox(height: 4),
          _buildGrid(context, data, today),
          const SizedBox(height: 12),
          const _Legend(),
          if (month.failed) ...[
            const SizedBox(height: 8),
            TextButton(onPressed: month.load, child: const Text('Could not load. Try again')),
          ],
        ],
      ),
    );
  }

  Widget _buildGrid(BuildContext context, MonthAttendance? data, DateTime today) {
    if (data == null) {
      return const SizedBox(
        height: 240,
        child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
      );
    }
    final leading = data.days.first.date.weekday - 1;
    return GridView.count(
      crossAxisCount: 7,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      children: [
        for (var i = 0; i < leading; i++) const SizedBox.shrink(),
        for (final day in data.days)
          _DayCell(
            day: day,
            isToday: day.date.year == today.year &&
                day.date.month == today.month &&
                day.date.day == today.day,
            onTap: day.status == 'future' ? null : () => _showDay(context, day),
          ),
      ],
    );
  }

  void _showDay(BuildContext context, DayRecord day) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: AppColors.surfaceWhite,
      builder: (_) => _DaySheet(day: day),
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.dmSans(
                  fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.textBody)),
          const SizedBox(height: 2),
          Text(label, style: GoogleFonts.dmSans(fontSize: 11, color: AppColors.textMuted)),
        ],
      ),
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({required this.day, required this.isToday, required this.onTap});

  final DayRecord day;
  final bool isToday;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final s = _statusStyle(day.status);
    return Padding(
      padding: const EdgeInsets.all(3),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            color: s.bg,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isToday ? AppColors.deepGreen : Colors.transparent,
              width: 1.5,
            ),
          ),
          alignment: Alignment.center,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                '${day.date.day}',
                style: GoogleFonts.dmSans(
                  fontSize: 13,
                  fontWeight: isToday ? FontWeight.w700 : FontWeight.w500,
                  color: s.fg,
                ),
              ),
              const SizedBox(height: 3),
              Container(
                width: 5,
                height: 5,
                decoration: BoxDecoration(color: s.dot, shape: BoxShape.circle),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 14,
      runSpacing: 6,
      alignment: WrapAlignment.center,
      children: [
        _LegendItem(color: AppColors.statusDoneDot, label: 'Present'),
        _LegendItem(color: AppColors.accentGreen, label: 'Active'),
        _LegendItem(color: AppColors.danger, label: 'Absent'),
        _LegendItem(color: AppColors.textFaint, label: 'Day off'),
      ],
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 5),
        Text(label, style: GoogleFonts.dmSans(fontSize: 11.5, color: AppColors.textMuted)),
      ],
    );
  }
}

class _DaySheet extends StatelessWidget {
  const _DaySheet({required this.day});

  final DayRecord day;

  @override
  Widget build(BuildContext context) {
    final s = _statusStyle(day.status);
    final label = switch (day.status) {
      'present' => 'Present',
      'active' => 'Active now',
      'absent' => 'Absent',
      'off' => 'Day off',
      _ => 'Upcoming',
    };

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(formatLongDate(day.date),
                style: GoogleFonts.sora(
                    fontSize: 18, fontWeight: FontWeight.w600, color: AppColors.textHeading)),
            const SizedBox(height: 4),
            Text(label,
                style: GoogleFonts.dmSans(
                    fontSize: 13, fontWeight: FontWeight.w600, color: s.fg)),
            const SizedBox(height: 14),
            _SheetRow(
              label: 'Check-in',
              value: day.checkinAt == null ? '—' : formatClock(day.checkinAt!),
            ),
            _SheetRow(
              label: 'Check-out',
              value: day.checkoutAt == null ? '—' : formatClock(day.checkoutAt!),
            ),
            _SheetRow(label: 'Duration', value: formatDuration(day.durationMinutes)),
            _SheetRow(
              label: 'Distance',
              value: day.distanceKm == null ? '—' : formatDistance(day.distanceKm! * 1000),
            ),
          ],
        ),
      ),
    );
  }
}

class _SheetRow extends StatelessWidget {
  const _SheetRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(label,
                style: GoogleFonts.dmSans(fontSize: 13, color: AppColors.textMuted)),
          ),
          Text(value,
              style: GoogleFonts.dmSans(
                  fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.textBody)),
        ],
      ),
    );
  }
}

class _LogoutButton extends StatelessWidget {
  const _LogoutButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: onPressed,
        icon: const Icon(Icons.logout_rounded, size: 18),
        label: const Text('Log out'),
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.danger,
          side: BorderSide(color: AppColors.danger.withAlpha(100)),
          padding: const EdgeInsets.symmetric(vertical: 14),
        ),
      ),
    );
  }
}

({Color bg, Color fg, Color dot}) _statusStyle(String status) {
  return switch (status) {
    'present' => (
        bg: AppColors.statusDoneBg,
        fg: AppColors.statusDoneText,
        dot: AppColors.statusDoneDot,
      ),
    'active' => (
        bg: AppColors.accentGreenTint,
        fg: AppColors.accentGreen,
        dot: AppColors.accentGreen,
      ),
    'absent' => (bg: AppColors.dangerBg, fg: AppColors.danger, dot: AppColors.danger),
    'off' => (bg: AppColors.surfaceMuted, fg: AppColors.textMuted, dot: AppColors.textFaint),
    _ => (bg: Colors.transparent, fg: AppColors.textFaint, dot: Colors.transparent),
  };
}

BoxDecoration _cardDecoration() => BoxDecoration(
      color: AppColors.surfaceWhite,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: AppColors.borderDefault),
    );
