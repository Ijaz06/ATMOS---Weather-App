import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import '../models/location_status.dart';

class LocationService {
  final Duration highAccuracyTimeout;
  final Duration fallbackAccuracyTimeout;
  Future<Position>? _inFlightPosition;

  /// Maximum age allowed for an instant cached GPS fix.
  static const Duration freshLastKnownMaxAge = Duration(minutes: 2);

  /// Maximum horizontal uncertainty (meters) allowed for an instant cached fix.
  static const double freshLastKnownMaxAccuracyMeters = 500;

  /// Absolute maximum age for a degraded timeout fallback fix so the app never
  /// reports yesterday's city as today's current location.
  static const Duration fallbackLastKnownMaxAge = Duration(minutes: 30);

  LocationService({
    Duration positionTimeout = const Duration(seconds: 10),
    this.fallbackAccuracyTimeout = const Duration(seconds: 6),
  }) : highAccuracyTimeout = positionTimeout;

  Future<LocationStatusSnapshot> checkStatus() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        return const LocationStatusSnapshot(
          state: LocationAccessState.serviceDisabled,
          serviceEnabled: false,
          summary: 'Location off',
          detail: 'Device GPS/location services are turned off.',
        );
      }

      final permission = await Geolocator.checkPermission();
      return _snapshotFromPermission(permission, serviceEnabled: true);
    } catch (_) {
      return const LocationStatusSnapshot(
        state: LocationAccessState.unavailable,
        serviceEnabled: false,
        summary: 'Unavailable',
        detail: 'Location services are not available on this device.',
      );
    }
  }

  Future<LocationStatusSnapshot> requestPermission() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        return const LocationStatusSnapshot(
          state: LocationAccessState.serviceDisabled,
          serviceEnabled: false,
          summary: 'Location off',
          detail: 'Turn on device location services to detect your city.',
        );
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      return _snapshotFromPermission(permission, serviceEnabled: true);
    } catch (_) {
      return const LocationStatusSnapshot(
        state: LocationAccessState.unavailable,
        serviceEnabled: false,
        summary: 'Unavailable',
        detail: 'Could not request location permission on this device.',
      );
    }
  }

  /// Returns a cached OS position immediately ONLY if it is both fresh and
  /// accurate enough to avoid showing the wrong city.
  Future<Position?> getFreshLastKnownPosition() async {
    return _tryLastKnown(
      maxAge: freshLastKnownMaxAge,
      maxAccuracyMeters: freshLastKnownMaxAccuracyMeters,
    );
  }

  /// Attempts a live high-accuracy GPS fix (Wi-Fi + cell + GNSS fusion on
  /// Android), falling back to a fresh medium-accuracy fix indoors and finally
  /// a reasonably recent cached fix (never older than 30 minutes).
  Future<Position> detectCurrentPosition({
    bool requestPermissionIfDenied = true,
  }) async {
    final existing = _inFlightPosition;
    if (existing != null) {
      return existing;
    }

    final future = _resolvePosition(
      requestPermissionIfDenied: requestPermissionIfDenied,
    );
    _inFlightPosition = future;
    try {
      return await future;
    } finally {
      _inFlightPosition = null;
    }
  }

  /// Non-blocking refinement attempt used when the initial displayed location
  /// came from a coarse or cached fix (`accuracy > 200 m`). Returns null on
  /// failure without surfacing errors to the user.
  Future<Position?> refinePosition() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) return null;

      final permission = await Geolocator.checkPermission();
      if (permission != LocationPermission.always &&
          permission != LocationPermission.whileInUse) {
        return null;
      }

      return await Geolocator.getCurrentPosition(
        locationSettings: _buildSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: highAccuracyTimeout,
        ),
      );
    } catch (_) {
      return null;
    }
  }

  Future<Position> _resolvePosition({
    required bool requestPermissionIfDenied,
  }) async {
    bool serviceEnabled;
    try {
      serviceEnabled = await Geolocator.isLocationServiceEnabled();
    } catch (_) {
      throw const LocationFailure(
        state: LocationAccessState.unavailable,
        message: 'Location services are unavailable on this device. '
            'Select a city manually.',
      );
    }

    if (!serviceEnabled) {
      throw const LocationFailure(
        state: LocationAccessState.serviceDisabled,
        message: 'Location services are turned off. Enable GPS or select '
            'a city manually.',
      );
    }

    LocationPermission permission;
    try {
      permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied &&
          requestPermissionIfDenied) {
        permission = await Geolocator.requestPermission();
      }
    } catch (_) {
      throw const LocationFailure(
        state: LocationAccessState.unavailable,
        message: 'Unable to verify location permissions. Select a city manually.',
      );
    }

    if (permission == LocationPermission.denied) {
      throw const LocationFailure(
        state: LocationAccessState.denied,
        message: 'Location permission was denied. Allow access or search '
            'for a city manually.',
      );
    }

    if (permission == LocationPermission.deniedForever) {
      throw const LocationFailure(
        state: LocationAccessState.deniedForever,
        message: 'Location permission is permanently denied. Open app settings '
            'to enable it, or select a city manually.',
      );
    }

    // Primary: high-accuracy live fix (GNSS + Wi-Fi + cell fusion).
    try {
      return await Geolocator.getCurrentPosition(
        locationSettings: _buildSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: highAccuracyTimeout,
        ),
      );
    } on LocationServiceDisabledException {
      throw const LocationFailure(
        state: LocationAccessState.serviceDisabled,
        message: 'Location services are turned off. Enable GPS to continue.',
      );
    } on PermissionDeniedException {
      throw const LocationFailure(
        state: LocationAccessState.denied,
        message: 'Location permission was denied.',
      );
    } on TimeoutException {
      // Secondary: indoors or weak sky view — try a fast medium-accuracy fix.
      try {
        return await Geolocator.getCurrentPosition(
          locationSettings: _buildSettings(
            accuracy: LocationAccuracy.medium,
            timeLimit: fallbackAccuracyTimeout,
          ),
        );
      } catch (_) {
        final fallback = await _tryLastKnown(maxAge: fallbackLastKnownMaxAge);
        if (fallback != null) return fallback;
        throw const LocationFailure(
          state: LocationAccessState.unavailable,
          message: 'GPS timed out while finding your location. Try again or '
              'search for a city manually.',
        );
      }
    } catch (_) {
      final fallback = await _tryLastKnown(maxAge: fallbackLastKnownMaxAge);
      if (fallback != null) return fallback;
      throw const LocationFailure(
        state: LocationAccessState.unavailable,
        message: 'Could not detect your current location. Search for a city '
            'manually.',
      );
    }
  }

  LocationSettings _buildSettings({
    required LocationAccuracy accuracy,
    required Duration timeLimit,
  }) {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return AndroidSettings(
        accuracy: accuracy,
        distanceFilter: 0,
        timeLimit: timeLimit,
      );
    }
    return LocationSettings(
      accuracy: accuracy,
      timeLimit: timeLimit,
    );
  }

  Future<Position?> _tryLastKnown({
    required Duration maxAge,
    double? maxAccuracyMeters,
  }) async {
    try {
      final position = await Geolocator.getLastKnownPosition();
      if (position == null) return null;

      final age = DateTime.now().difference(position.timestamp);
      if (age.isNegative == false && age > maxAge) {
        return null;
      }

      if (maxAccuracyMeters != null &&
          position.accuracy > 0 &&
          position.accuracy > maxAccuracyMeters) {
        return null;
      }

      return position;
    } catch (_) {
      return null;
    }
  }

  Future<bool> openAppSettings() async {
    try {
      return await Geolocator.openAppSettings();
    } catch (_) {
      return false;
    }
  }

  Future<bool> openLocationSettings() async {
    try {
      return await Geolocator.openLocationSettings();
    } catch (_) {
      return false;
    }
  }

  LocationStatusSnapshot _snapshotFromPermission(
    LocationPermission permission, {
    required bool serviceEnabled,
  }) {
    switch (permission) {
      case LocationPermission.always:
      case LocationPermission.whileInUse:
        return const LocationStatusSnapshot(
          state: LocationAccessState.granted,
          serviceEnabled: true,
          summary: 'Allowed',
          detail: 'Ready to detect your current location.',
        );
      case LocationPermission.denied:
        return const LocationStatusSnapshot(
          state: LocationAccessState.denied,
          serviceEnabled: true,
          summary: 'Permission needed',
          detail: 'Grant location access to fetch local weather automatically.',
        );
      case LocationPermission.deniedForever:
        return const LocationStatusSnapshot(
          state: LocationAccessState.deniedForever,
          serviceEnabled: true,
          summary: 'Blocked',
          detail: 'Permanently denied. Enable location in app settings.',
        );
      case LocationPermission.unableToDetermine:
        return LocationStatusSnapshot(
          state: LocationAccessState.unavailable,
          serviceEnabled: serviceEnabled,
          summary: 'Unavailable',
          detail: 'Unable to determine location permission status.',
        );
    }
  }
}
