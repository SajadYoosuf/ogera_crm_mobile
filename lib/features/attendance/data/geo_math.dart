import 'dart:math' as math;

/// Great-circle distance between two points, in metres.
double haversineMeters(double lat1, double lng1, double lat2, double lng2) {
  const earthRadiusM = 6371000.0;
  final dLat = _rad(lat2 - lat1);
  final dLng = _rad(lng2 - lng1);
  final sLat = math.sin(dLat / 2);
  final sLng = math.sin(dLng / 2);
  final a = sLat * sLat +
      math.cos(_rad(lat1)) * math.cos(_rad(lat2)) * sLng * sLng;
  return 2 * earthRadiusM * math.asin(math.min(1.0, math.sqrt(a)));
}

double _rad(double deg) => deg * math.pi / 180;
