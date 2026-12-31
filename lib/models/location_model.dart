import 'dart:math' as math;

class LocationModel {
  final String name;
  final String country;
  final String? admin1;
  final double latitude;
  final double longitude;
  final String timezone;
  final bool isCurrentLocation;

  const LocationModel({
    required this.name,
    required this.country,
    this.admin1,
    required this.latitude,
    required this.longitude,
    this.timezone = 'auto',
    this.isCurrentLocation = false,
  });

  /// Stable cache identifier derived from coordinates rounded to ~100 m.
  String get cacheKey =>
      '${latitude.toStringAsFixed(3)}_${longitude.toStringAsFixed(3)}';

  /// Region and country joined for display (e.g. "England, United Kingdom").
  String get regionCountry {
    final parts = <String>[
      if (admin1 != null && admin1!.trim().isNotEmpty) admin1!.trim(),
      if (country.trim().isNotEmpty) country.trim(),
    ];
    return parts.join(', ');
  }

  /// Full human-readable label including city name.
  String get fullLabel {
    final parts = <String>[
      name.trim(),
      if (admin1 != null &&
          admin1!.trim().isNotEmpty &&
          admin1!.trim().toLowerCase() != name.trim().toLowerCase())
        admin1!.trim(),
      if (country.trim().isNotEmpty) country.trim(),
    ];
    return parts.where((part) => part.isNotEmpty).join(', ');
  }

  /// Fallback coordinate string when reverse geocoding is unavailable.
  String get coordinatesLabel {
    final latDir = latitude >= 0 ? 'N' : 'S';
    final lonDir = longitude >= 0 ? 'E' : 'W';
    return '${latitude.abs().toStringAsFixed(2)}°$latDir, '
        '${longitude.abs().toStringAsFixed(2)}°$lonDir';
  }

  /// True when [other] refers to effectively the same city/place.
  bool isSamePlace(LocationModel other) {
    final sameCoords = _distanceMeters(other) < 2500;
    if (sameCoords) return true;

    final thisName = name.trim().toLowerCase();
    final otherName = other.name.trim().toLowerCase();
    final thisCountry = country.trim().toLowerCase();
    final otherCountry = other.country.trim().toLowerCase();
    final thisAdmin = (admin1 ?? '').trim().toLowerCase();
    final otherAdmin = (other.admin1 ?? '').trim().toLowerCase();

    return thisName.isNotEmpty &&
        thisName == otherName &&
        thisCountry.isNotEmpty &&
        thisCountry == otherCountry &&
        thisAdmin == otherAdmin;
  }

  double _distanceMeters(LocationModel other) {
    const earthRadius = 6371000.0;
    final dLat = _toRadians(other.latitude - latitude);
    final dLon = _toRadians(other.longitude - longitude);
    final lat1 = _toRadians(latitude);
    final lat2 = _toRadians(other.latitude);

    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(lat1) *
            math.cos(lat2) *
            math.sin(dLon / 2) *
            math.sin(dLon / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return earthRadius * c;
  }

  static double _toRadians(double degrees) => degrees * math.pi / 180.0;

  LocationModel copyWith({
    String? name,
    String? country,
    String? admin1,
    double? latitude,
    double? longitude,
    String? timezone,
    bool? isCurrentLocation,
  }) {
    return LocationModel(
      name: name ?? this.name,
      country: country ?? this.country,
      admin1: admin1 ?? this.admin1,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      timezone: timezone ?? this.timezone,
      isCurrentLocation: isCurrentLocation ?? this.isCurrentLocation,
    );
  }

  factory LocationModel.fromJson(Map<String, dynamic> json) {
    final rawName = json['name'];
    final rawLat = json['latitude'];
    final rawLon = json['longitude'];

    if (rawName is! String || rawName.trim().isEmpty) {
      throw const FormatException('Location is missing a valid name.');
    }
    if (rawLat is! num || !rawLat.isFinite) {
      throw const FormatException('Location is missing a valid latitude.');
    }
    if (rawLon is! num || !rawLon.isFinite) {
      throw const FormatException('Location is missing a valid longitude.');
    }

    final rawAdmin1 = json['admin1'];
    final rawCountry = json['country'];
    final rawTimezone = json['timezone'];

    return LocationModel(
      name: rawName.trim(),
      country: rawCountry is String ? rawCountry.trim() : '',
      admin1: rawAdmin1 is String && rawAdmin1.trim().isNotEmpty
          ? rawAdmin1.trim()
          : null,
      latitude: rawLat.toDouble(),
      longitude: rawLon.toDouble(),
      timezone: rawTimezone is String && rawTimezone.trim().isNotEmpty
          ? rawTimezone.trim()
          : 'auto',
      isCurrentLocation: json['isCurrentLocation'] == true,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'country': country,
      'admin1': admin1,
      'latitude': latitude,
      'longitude': longitude,
      'timezone': timezone,
      'isCurrentLocation': isCurrentLocation,
    };
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is LocationModel &&
        other.name == name &&
        other.country == country &&
        other.admin1 == admin1 &&
        other.latitude == latitude &&
        other.longitude == longitude &&
        other.timezone == timezone &&
        other.isCurrentLocation == isCurrentLocation;
  }

  @override
  int get hashCode => Object.hash(
        name,
        country,
        admin1,
        latitude,
        longitude,
        timezone,
        isCurrentLocation,
      );
}
