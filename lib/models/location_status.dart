enum LocationAccessState {
  unknown,
  granted,
  serviceDisabled,
  denied,
  deniedForever,
  unavailable,
}

class LocationStatusSnapshot {
  final LocationAccessState state;
  final bool serviceEnabled;
  final String summary;
  final String detail;

  const LocationStatusSnapshot({
    required this.state,
    required this.serviceEnabled,
    required this.summary,
    required this.detail,
  });

  static const LocationStatusSnapshot unknown = LocationStatusSnapshot(
    state: LocationAccessState.unknown,
    serviceEnabled: false,
    summary: 'Checking',
    detail: 'Checking location service and permission status.',
  );

  bool get canRequestPermission => state == LocationAccessState.denied;
  bool get needsAppSettings => state == LocationAccessState.deniedForever;
  bool get needsLocationSettings =>
      state == LocationAccessState.serviceDisabled;
}

class LocationFailure implements Exception {
  final LocationAccessState state;
  final String message;

  const LocationFailure({
    required this.state,
    required this.message,
  });

  @override
  String toString() => message;
}
