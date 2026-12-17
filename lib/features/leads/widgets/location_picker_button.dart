import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import '../../../core/theme.dart';
import '../../../core/permissions/location_permission_service.dart';
import '../../../core/permissions/location_permission_state.dart';
import '../../attendance/services/address_service.dart';

enum _PickState { idle, loading, resolved, gpsOnly }

class LocationPickerButton extends StatefulWidget {
  const LocationPickerButton({
    super.key,
    this.onAddressResolved,
    this.onCoordsStored,
    this.initialAddress,
  });

  final void Function(String address)? onAddressResolved;
  final void Function(double lat, double lng)? onCoordsStored;
  final String? initialAddress;

  @override
  State<LocationPickerButton> createState() => _LocationPickerButtonState();
}

class _LocationPickerButtonState extends State<LocationPickerButton> {
  _PickState _state = _PickState.idle;
  String? _label;
  final _permService = LocationPermissionService();
  final _addrService = AddressService();

  @override
  void initState() {
    super.initState();
    if (widget.initialAddress != null) {
      _label = widget.initialAddress;
      _state = widget.initialAddress!.startsWith('GPS:')
          ? _PickState.gpsOnly
          : _PickState.resolved;
    }
  }

  Future<void> _pick() async {
    // 1. Check/request permission
    var level = await _permService.currentLevel();
    if (level == LocationPermissionLevel.denied) {
      level = await _permService.requestForeground();
    }
    if (level == LocationPermissionLevel.denied) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Location permission is required.')),
        );
      }
      return;
    }

    setState(() => _state = _PickState.loading);

    // 2. All async work before setState (plan rule A4)
    Position? position;
    String? address;

    // GPS works offline (satellite signal). Keep these two steps separate so
    // a reverse-geocode failure never hides a valid GPS fix.
    try {
      position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 20),
        ),
      );
    } catch (_) {
      // getCurrentPosition failed (cold start timeout, etc.).
      // Fall back to the last cached position — works fully offline.
      try {
        position = await Geolocator.getLastKnownPosition();
      } catch (_) {
        // no cached position either
      }
    }

    // Try reverse geocode only if we have coords (may fail offline).
    if (position != null) {
      try {
        address = await _addrService.reverseGeocode(
            position.latitude, position.longitude);
      } catch (_) {
        // offline — address remains null; GPS fallback label is used below
      }
    }

    if (!mounted) return;

    // 3. Single setState after all async is done
    if (position == null) {
      setState(() => _state = _PickState.idle);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not get location. Try again.')),
      );
      return;
    }

    final lat = position.latitude;
    final lng = position.longitude;

    if (address != null) {
      setState(() {
        _state = _PickState.resolved;
        _label = address;
      });
      widget.onAddressResolved?.call(address);
      widget.onCoordsStored?.call(lat, lng);
    } else {
      final fallback = 'GPS: ${lat.toStringAsFixed(5)}, ${lng.toStringAsFixed(5)}';
      setState(() {
        _state = _PickState.gpsOnly;
        _label = fallback;
      });
      widget.onCoordsStored?.call(lat, lng);
    }
  }

  @override
  Widget build(BuildContext context) {
    return switch (_state) {
      _PickState.idle => _Btn(
          icon: Icons.my_location_rounded,
          label: 'Pick location',
          color: AppColors.accentGreen,
          onTap: _pick,
        ),
      _PickState.loading => const SizedBox(
          width: 36,
          height: 36,
          child: Center(
            child: SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                valueColor: AlwaysStoppedAnimation(AppColors.accentGreen),
              ),
            ),
          ),
        ),
      _PickState.resolved => _Btn(
          icon: Icons.check_circle_rounded,
          label: _label ?? 'Location set',
          color: AppColors.statusDoneText,
          onTap: _pick,
          subtitle: 'Tap to repick',
        ),
      _PickState.gpsOnly => _Btn(
          icon: Icons.gps_fixed_rounded,
          label: 'GPS saved',
          color: const Color(0xFFD97706),
          onTap: _pick,
          subtitle: 'Address pending sync',
        ),
    };
  }
}

class _Btn extends StatelessWidget {
  const _Btn({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
    this.subtitle,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: color.withAlpha(18),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withAlpha(60)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(width: 6),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: color,
                  ),
                ),
                if (subtitle != null)
                  Text(
                    subtitle!,
                    style: TextStyle(
                      fontSize: 11,
                      color: color.withAlpha(160),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
