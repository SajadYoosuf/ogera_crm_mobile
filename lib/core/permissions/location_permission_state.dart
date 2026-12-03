extension LocationPermissionLevelX on LocationPermissionLevel {
  bool get hasAnyLocation =>
      this == LocationPermissionLevel.foregroundOnly ||
      this == LocationPermissionLevel.full;
}

enum LocationPermissionLevel {
  /// Never asked yet
  unknown,

  /// User denied foreground; check-in allowed with null GPS
  denied,

  /// ACCESS_FINE_LOCATION granted; tracking while app is open only
  foregroundOnly,

  /// ACCESS_BACKGROUND_LOCATION granted; full background tracking
  full,
}

class LocationPermissionState {
  final LocationPermissionLevel level;

  /// True while we are waiting for the user to come back from Settings
  final bool awaitingSettingsReturn;

  const LocationPermissionState({
    this.level = LocationPermissionLevel.unknown,
    this.awaitingSettingsReturn = false,
  });

  bool get canTrackInBackground => level == LocationPermissionLevel.full;
  bool get hasAnyLocation =>
      level == LocationPermissionLevel.foregroundOnly ||
      level == LocationPermissionLevel.full;

  LocationPermissionState copyWith({
    LocationPermissionLevel? level,
    bool? awaitingSettingsReturn,
  }) =>
      LocationPermissionState(
        level: level ?? this.level,
        awaitingSettingsReturn:
            awaitingSettingsReturn ?? this.awaitingSettingsReturn,
      );
}
