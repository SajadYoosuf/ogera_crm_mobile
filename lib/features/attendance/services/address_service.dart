import 'package:geocoding/geocoding.dart';

class AddressService {
  /// Convert coordinates to a human-readable "Street, Locality" string.
  /// Returns null if geocoding fails — callers fall back to coordinates.
  Future<String?> reverseGeocode(double lat, double lng) async {
    try {
      final placemarks = await placemarkFromCoordinates(lat, lng);
      if (placemarks.isEmpty) return null;

      final p = placemarks.first;

      // Build "Street, Locality" — skip empty parts
      final parts = <String>[
        if ((p.thoroughfare ?? '').isNotEmpty) p.thoroughfare!,
        if ((p.subLocality ?? '').isNotEmpty) p.subLocality!,
        if ((p.locality ?? '').isNotEmpty) p.locality!,
      ];

      if (parts.isEmpty) return null;
      return parts.take(2).join(', ');
    } catch (_) {
      return null;
    }
  }

  /// Format raw coordinates as a fallback string.
  static String formatCoords(double lat, double lng) =>
      '${lat.toStringAsFixed(5)}, ${lng.toStringAsFixed(5)}';
}
