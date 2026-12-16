import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import '../../../core/theme.dart';
import '../data/format.dart';
import '../data/location_point.dart';
import '../providers/attendance_provider.dart';
import '../services/address_service.dart';

/// The hero card: a street map (OpenStreetMap tiles) with today's route, a
/// direction arrow route, the current position and a recenter button.
///
/// The current position comes from a fresh high-accuracy GPS fix (taken now
/// and every 15 s while live), not from the last saved point. Saved points
/// are only written after the phone moves 50 m, so they can be far behind.
///
/// When not checked in, with no points today, the card shows an empty state
/// with no map and no coordinates.
class LiveLocationCard extends StatefulWidget {
  const LiveLocationCard({
    super.key,
    required this.isLive,
    required this.trail,
    this.placeName,
    this.hasPermission = true,
    this.offline = false,
    this.isDoneToday = false,
    this.footer,
  });

  final bool isLive;
  final List<LocationPoint> trail; // today only, oldest first
  final String? placeName;
  final bool hasPermission;
  final bool offline;
  /// True when today's session is closed (checked in and out). Used to show
  /// "Session complete" instead of "Not checked in" when the trail is empty.
  final bool isDoneToday;
  /// Optional footer replacing the standard location text. Used to embed
  /// the check-in slider directly in this card when the user is off duty.
  final Widget? footer;

  @override
  State<LiveLocationCard> createState() => _LiveLocationCardState();
}

class _LiveLocationCardState extends State<LiveLocationCard> {
  static const _defaultCenter = LatLng(11.2588, 75.7804); // Kozhikode fallback
  static const _followZoom = 16.0;
  static const _directionSegments = 40; // arrows drawn on the last N segments
  static const _pollEvery = Duration(seconds: 15);
  static const _cardHeight = 200.0;

  final MapController _map = MapController();
  final AddressService _addressService = AddressService();
  bool _mapReady = false;
  bool _locating = false;
  Position? _fix; // latest GPS fix taken on this screen
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    if (widget.isLive) _startPolling();
  }

  @override
  void didUpdateWidget(covariant LiveLocationCard old) {
    super.didUpdateWidget(old);
    if (widget.isLive && _poll == null) {
      _startPolling();
    } else if (!widget.isLive) {
      _stopPolling();
    }

    final newest = widget.trail.isEmpty ? null : widget.trail.last;
    final prev = old.trail.isEmpty ? null : old.trail.last;
    final moved = newest != null &&
        (prev == null ||
            prev.latitude != newest.latitude ||
            prev.longitude != newest.longitude);
    final target = _current?.at;
    if (_mapReady && moved && widget.isLive && target != null) {
      // Keep the current position centred as new points arrive.
      _map.move(target, _map.camera.zoom);
    }
  }

  @override
  void dispose() {
    _poll?.cancel();
    _map.dispose();
    super.dispose();
  }

  // ── Position ───────────────────────────────────────────────────────────

  void _startPolling() {
    _refreshFix();
    _poll = Timer.periodic(_pollEvery, (_) => _refreshFix());
  }

  void _stopPolling() {
    _poll?.cancel();
    _poll = null;
    _fix = null;
    if (mounted) context.read<AttendanceProvider>().updateAddress(null);
  }

  /// One high-accuracy GPS reading. Null when GPS is off, not permitted or
  /// too slow. The caller decides what to show then.
  Future<Position?> _readFix() async {
    try {
      return await Geolocator.getCurrentPosition(
        locationSettings: AndroidSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: const Duration(seconds: 10),
        ),
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> _refreshFix() async {
    final p = await _readFix();
    if (p == null || !mounted) return;
    // Resolve the address before touching state so both updates land in the
    // same synchronous block — Flutter batches them into one frame build
    // instead of two (one for the GPS fix, one after geocoding).
    final address = await _addressService.reverseGeocode(p.latitude, p.longitude);
    if (!mounted) return;
    setState(() => _fix = p);
    context.read<AttendanceProvider>().updateAddress(
      address ?? AddressService.formatCoords(p.latitude, p.longitude),
    );
  }

  /// The newest known position: the GPS fix, or the last saved point if that
  /// is newer. This is what the marker, the text and recenter all use.
  ({LatLng at, double? accuracyM, DateTime time})? get _current {
    final last = widget.trail.isEmpty ? null : widget.trail.last;
    final fix = _fix;
    if (fix != null && (last == null || fix.timestamp.isAfter(last.recordedAt))) {
      return (
        at: LatLng(fix.latitude, fix.longitude),
        accuracyM: fix.accuracy,
        time: fix.timestamp,
      );
    }
    if (last == null) return null;
    return (
      at: LatLng(last.latitude, last.longitude),
      accuracyM: last.accuracyM,
      time: last.recordedAt,
    );
  }

  Future<void> _recenter() async {
    if (_locating || !_mapReady) return;
    setState(() => _locating = true);
    final p = await _readFix();
    if (!mounted) return;
    final target = p != null ? LatLng(p.latitude, p.longitude) : _current?.at;
    setState(() {
      _locating = false;
      if (p != null) _fix = p;
    });
    if (target != null) _map.move(target, _followZoom);
    if (p == null && mounted) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(const SnackBar(
        content: Text('GPS not ready. Showing your last saved point.'),
      ));
    }
  }

  // ── Drawing helpers ────────────────────────────────────────────────────

  Color get _routeColor =>
      widget.isLive ? AppColors.accentGreen : AppColors.textMuted;

  /// Compass bearing in degrees (0 = north, clockwise) from [a] to [b].
  static double _bearing(LatLng a, LatLng b) {
    final lat1 = a.latitude * math.pi / 180;
    final lat2 = b.latitude * math.pi / 180;
    final dLon = (b.longitude - a.longitude) * math.pi / 180;
    final y = math.sin(dLon) * math.cos(lat2);
    final x = math.cos(lat1) * math.sin(lat2) -
        math.sin(lat1) * math.cos(lat2) * math.cos(dLon);
    return (math.atan2(y, x) * 180 / math.pi + 360) % 360;
  }

  /// Direction of travel, from the last two different saved points.
  double? get _heading {
    final pts = widget.trail;
    if (pts.length < 2) return null;
    final last = LatLng(pts.last.latitude, pts.last.longitude);
    for (var i = pts.length - 2; i >= 0; i--) {
      final p = LatLng(pts[i].latitude, pts[i].longitude);
      if (p.latitude != last.latitude || p.longitude != last.longitude) {
        return _bearing(p, last);
      }
    }
    return null;
  }

  List<Marker> _buildMarkers() {
    final markers = <Marker>[];
    final pts = [
      for (final p in widget.trail) LatLng(p.latitude, p.longitude),
    ];

    // Direction arrows at the middle of recent segments.
    final start = math.max(1, pts.length - _directionSegments);
    for (var i = start; i < pts.length; i++) {
      if (i.isOdd && i != pts.length - 1) continue; // thin them out
      final a = pts[i - 1];
      final b = pts[i];
      if (a.latitude == b.latitude && a.longitude == b.longitude) continue;
      final mid = LatLng(
        (a.latitude + b.latitude) / 2,
        (a.longitude + b.longitude) / 2,
      );
      markers.add(Marker(
        point: mid,
        width: 22,
        height: 22,
        child: Transform.rotate(
          angle: _bearing(a, b) * math.pi / 180,
          child: Icon(Icons.arrow_upward_rounded,
              size: 18, color: _routeColor.withValues(alpha: 0.85)),
        ),
      ));
    }

    // Large current-position marker with a heading arrow.
    final current = _current;
    if (current != null) {
      final heading = _heading;
      markers.add(Marker(
        point: current.at,
        width: 64,
        height: 64,
        child: Container(
          decoration: BoxDecoration(
            color: _routeColor,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 4),
            boxShadow: const [
              BoxShadow(blurRadius: 8, color: Colors.black38),
            ],
          ),
          child: Center(
            child: heading == null
                ? const Icon(Icons.my_location, color: Colors.white, size: 30)
                : Transform.rotate(
                    angle: heading * math.pi / 180,
                    child: const Icon(Icons.arrow_upward_rounded,
                        color: Colors.white, size: 34),
                  ),
          ),
        ),
      ));
    }
    return markers;
  }

  String get _title {
    if (!widget.isLive) {
      if (widget.isDoneToday) return 'Session complete';
      return widget.trail.isEmpty ? 'Not checked in' : 'Checked out for today';
    }
    if (!widget.hasPermission) return 'Location permission is off';
    return widget.placeName ?? 'Finding your area…';
  }

  @override
  Widget build(BuildContext context) {
    final current = _current;
    final empty = !widget.isLive && widget.trail.isEmpty;
    final trailPoints = [
      for (final p in widget.trail) LatLng(p.latitude, p.longitude),
    ];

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
            height: _cardHeight,
            child: empty
                ? const _EmptyMap()
                : Stack(
                    children: [
                      Positioned.fill(
                        // RepaintBoundary promotes the map to its own
                        // compositing layer. Async tile-load repaints stay
                        // inside that layer; the rest of the screen reuses
                        // its cached raster instead of re-rastering.
                        child: RepaintBoundary(
                          child: FlutterMap(
                            mapController: _map,
                            options: MapOptions(
                              initialCenter: current?.at ?? _defaultCenter,
                              initialZoom: _followZoom,
                              backgroundColor: const Color(0xFFE4EBE6),
                              interactionOptions: const InteractionOptions(
                                flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                              ),
                              onMapReady: () {
                                _mapReady = true;
                                _recenter();
                              },
                            ),
                            children: [
                              TileLayer(
                                urlTemplate:
                                    'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                                userAgentPackageName: 'com.ogera.ogera_crm_mobile',
                                // keepBuffer 0: don't pre-load tiles outside
                                // the visible viewport — reduces the burst of
                                // concurrent tile fetches that all complete and
                                // repaint at once.
                                keepBuffer: 0,
                              ),
                              if (trailPoints.length > 1)
                                PolylineLayer(
                                  polylines: [
                                    Polyline(
                                      points: trailPoints,
                                      color: _routeColor.withValues(alpha: 0.8),
                                      strokeWidth: 5,
                                    ),
                                  ],
                                ),
                              MarkerLayer(markers: _buildMarkers()),
                            ],
                          ),
                        ),
                      ),
                      Positioned(
                        left: 10,
                        top: 10,
                        child: _MapChip(isLive: widget.isLive, offline: widget.offline),
                      ),
                      Positioned(
                        right: 10,
                        top: 10,
                        child: Material(
                          color: Colors.white,
                          shape: const CircleBorder(),
                          elevation: 3,
                          child: IconButton(
                            tooltip: 'Recenter on my location',
                            onPressed: widget.isLive ? _recenter : null,
                            icon: _locating
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(strokeWidth: 2),
                                  )
                                : const Icon(Icons.my_location,
                                    color: AppColors.textBody),
                          ),
                        ),
                      ),
                      Positioned(
                        right: 6,
                        bottom: 4,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                          color: Colors.white70,
                          child: Text(
                            '© OpenStreetMap',
                            style: GoogleFonts.dmSans(
                                fontSize: 9, color: AppColors.textMuted),
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
          if (widget.footer != null)
            widget.footer!
          else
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
                    current == null
                        ? (widget.isLive
                            ? 'Getting your GPS position…'
                            : widget.isDoneToday
                                ? "Today's session is done."
                                : 'Live location starts when you check in.')
                        : '${current.at.latitude.toStringAsFixed(5)}, '
                            '${current.at.longitude.toStringAsFixed(5)}'
                            '${current.accuracyM == null ? '' : ' · ±${current.accuracyM!.round()} m'}'
                            ' · ${formatClock(current.time)}',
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

/// Shown when not checked in and no points today. No map, no coordinates.
class _EmptyMap extends StatelessWidget {
  const _EmptyMap();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 100,
      color: AppColors.surfaceMuted,
      alignment: Alignment.center,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.location_off_outlined,
              size: 34, color: AppColors.textFaint),
          const SizedBox(height: 8),
          Text(
            'Your live map appears after check-in',
            style: GoogleFonts.dmSans(fontSize: 12.5, color: AppColors.textMuted),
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
            label,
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
