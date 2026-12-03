import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/theme.dart';
import '../data/format.dart';
import '../data/location_point.dart';

/// The hero card: a schematic map with the saved trail and the current
/// position, then the area name and accuracy.
///
/// The map is drawn locally (no tiles), so it costs no network and loads
/// instantly on a weak connection.
class LiveLocationCard extends StatefulWidget {
  const LiveLocationCard({
    super.key,
    required this.isLive,
    required this.trail,
    this.placeName,
    this.hasPermission = true,
    this.offline = false,
  });

  final bool isLive;
  final List<LocationPoint> trail; // oldest first
  final String? placeName;
  final bool hasPermission;
  final bool offline;

  @override
  State<LiveLocationCard> createState() => _LiveLocationCardState();
}

class _LiveLocationCardState extends State<LiveLocationCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  );

  @override
  void initState() {
    super.initState();
    if (widget.isLive) _pulse.repeat();
  }

  @override
  void didUpdateWidget(covariant LiveLocationCard old) {
    super.didUpdateWidget(old);
    if (widget.isLive && !_pulse.isAnimating) {
      _pulse.repeat();
    } else if (!widget.isLive && _pulse.isAnimating) {
      _pulse.stop();
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  String get _title {
    if (!widget.isLive) return 'Not tracked yet';
    if (!widget.hasPermission) return 'Location permission is off';
    return widget.placeName ?? 'Finding your area…';
  }

  @override
  Widget build(BuildContext context) {
    final last = widget.trail.isEmpty ? null : widget.trail.last;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.borderDefault),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 170,
            child: Stack(
              children: [
                Positioned.fill(
                  child: AnimatedBuilder(
                    animation: _pulse,
                    builder: (_, _) => CustomPaint(
                      painter: _TrailPainter(
                        points: widget.trail,
                        live: widget.isLive,
                        t: _pulse.value,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 10,
                  top: 10,
                  child: _MapChip(isLive: widget.isLive, offline: widget.offline),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.isLive ? 'You are at' : 'Location',
                  style: GoogleFonts.dmSans(
                    fontSize: 11.5,
                    color: AppColors.textMuted,
                    letterSpacing: 0.2,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  _title,
                  style: GoogleFonts.dmSans(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textBody,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  last == null
                      ? 'Live location starts when you check in.'
                      : '${last.latitude.toStringAsFixed(5)}, '
                          '${last.longitude.toStringAsFixed(5)}'
                          '${last.accuracyM == null ? '' : ' · ±${last.accuracyM!.round()} m'}'
                          ' · ${formatClock(last.recordedAt)}',
                  style: GoogleFonts.dmSans(
                    fontSize: 12.5,
                    color: AppColors.textMuted,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MapChip extends StatelessWidget {
  const _MapChip({required this.isLive, required this.offline});
  final bool isLive;
  final bool offline;

  @override
  Widget build(BuildContext context) {
    final live = isLive && !offline;
    final color = !isLive
        ? AppColors.textMuted
        : offline
            ? const Color(0xFF8A5300)
            : AppColors.accentGreen;
    final label = !isLive
        ? 'Not tracking'
        : offline
            ? 'Saving offline'
            : 'Live';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            live ? 'Live' : label,
            style: GoogleFonts.dmSans(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _TrailPainter extends CustomPainter {
  _TrailPainter({
    required this.points,
    required this.live,
    required this.t,
  });

  final List<LocationPoint> points;
  final bool live;
  final double t; // 0..1 pulse phase

  static const _bg = Color(0xFFE4EBE6);
  static const _bgOff = Color(0xFFECEEED);
  static const _green = Color(0xFF0E7A4F);
  static const _amber = Color(0xFFE0A03A);
  static const _red = Color(0xFFC94A4A);
  static const _grey = Color(0xFF9AA0A6);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = live ? _bg : _bgOff);

    // Schematic street grid. Not real roads.
    final grid = Paint()
      ..color = Colors.white
      ..strokeWidth = 6;
    for (double x = 30; x < size.width; x += 88) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
    }
    for (double y = 24; y < size.height; y += 56) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }

    if (points.isEmpty) return;

    var minLat = points.first.latitude, maxLat = minLat;
    var minLng = points.first.longitude, maxLng = minLng;
    for (final p in points) {
      minLat = math.min(minLat, p.latitude);
      maxLat = math.max(maxLat, p.latitude);
      minLng = math.min(minLng, p.longitude);
      maxLng = math.max(maxLng, p.longitude);
    }
    const pad = 30.0;
    final spanLat = math.max(maxLat - minLat, 0.0004);
    final spanLng = math.max(maxLng - minLng, 0.0004);
    final scale = math.min(
      (size.width - 2 * pad) / spanLng,
      (size.height - 2 * pad) / spanLat,
    );
    final dx = (size.width - spanLng * scale) / 2;
    final dy = (size.height - spanLat * scale) / 2;

    Offset project(LocationPoint p) => Offset(
          dx + (p.longitude - minLng) * scale,
          size.height - (dy + (p.latitude - minLat) * scale),
        );

    if (points.length > 1) {
      final path = Path()..moveTo(project(points.first).dx, project(points.first).dy);
      for (final p in points.skip(1)) {
        final o = project(p);
        path.lineTo(o.dx, o.dy);
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = (live ? _green : _grey).withValues(alpha: 0.6)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round,
      );
    }

    // Each saved point, coloured by its upload status.
    for (final p in points.take(points.length - 1)) {
      final o = project(p);
      canvas.drawCircle(o, 3.5, Paint()..color = _statusColor(p));
    }

    final current = project(points.last);
    if (live) {
      canvas.drawCircle(
        current,
        8 + 16 * t,
        Paint()..color = _green.withValues(alpha: (1 - t) * 0.35),
      );
    }
    canvas.drawCircle(current, 6, Paint()..color = live ? _green : _grey);
    canvas.drawCircle(
      current,
      6,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );
  }

  Color _statusColor(LocationPoint p) {
    if (!live) return _grey;
    switch (p.status) {
      case 'sent':
        return _green;
      case 'rejected':
        return _red;
      default:
        return _amber;
    }
  }

  @override
  bool shouldRepaint(covariant _TrailPainter old) =>
      old.t != t || old.live != live || !identical(old.points, points);
}
