class AirQualityModel {
  final int? europeanAqi;
  final int? usAqi;
  final double? pm25;
  final double? pm10;
  final DateTime? observedAt;

  const AirQualityModel({
    this.europeanAqi,
    this.usAqi,
    this.pm25,
    this.pm10,
    this.observedAt,
  });

  bool get hasAnyData =>
      europeanAqi != null || usAqi != null || pm25 != null || pm10 != null;

  /// Primary index value preferring US AQI when available.
  int? get primaryAqi => usAqi ?? europeanAqi;

  String get primaryScaleLabel => usAqi != null ? 'US AQI' : 'EU AQI';

  /// Official category label matching the available AQI scale.
  String get category {
    if (usAqi != null) {
      final value = usAqi!;
      if (value <= 50) return 'Good';
      if (value <= 100) return 'Moderate';
      if (value <= 150) return 'Sensitive';
      if (value <= 200) return 'Unhealthy';
      if (value <= 300) return 'Very Unhealthy';
      return 'Hazardous';
    }
    if (europeanAqi != null) {
      final value = europeanAqi!;
      if (value <= 20) return 'Good';
      if (value <= 40) return 'Fair';
      if (value <= 60) return 'Moderate';
      if (value <= 80) return 'Poor';
      if (value <= 100) return 'Very Poor';
      return 'Extremely Poor';
    }
    return 'Unavailable';
  }

  factory AirQualityModel.fromJson(Map<String, dynamic> json) {
    final current = json['current'];
    if (current is! Map<String, dynamic>) {
      throw const FormatException('Air quality payload is missing "current".');
    }

    final rawTime = current['time'];
    DateTime? parsedTime;
    if (rawTime is String && rawTime.isNotEmpty) {
      parsedTime = DateTime.tryParse(rawTime);
    }

    return AirQualityModel(
      europeanAqi: _readOptionalInt(current['european_aqi']),
      usAqi: _readOptionalInt(current['us_aqi']),
      pm25: _readOptionalDouble(current['pm2_5']),
      pm10: _readOptionalDouble(current['pm10']),
      observedAt: parsedTime,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'europeanAqi': europeanAqi,
      'usAqi': usAqi,
      'pm25': pm25,
      'pm10': pm10,
      'observedAt': observedAt?.toIso8601String(),
    };
  }

  factory AirQualityModel.fromCacheJson(Map<String, dynamic> json) {
    final rawObserved = json['observedAt'];
    return AirQualityModel(
      europeanAqi: _readOptionalInt(json['europeanAqi']),
      usAqi: _readOptionalInt(json['usAqi']),
      pm25: _readOptionalDouble(json['pm25']),
      pm10: _readOptionalDouble(json['pm10']),
      observedAt: rawObserved is String ? DateTime.tryParse(rawObserved) : null,
    );
  }

  static int? _readOptionalInt(Object? value) {
    if (value is num && value.isFinite) {
      return value.round();
    }
    return null;
  }

  static double? _readOptionalDouble(Object? value) {
    if (value is num && value.isFinite) {
      return value.toDouble();
    }
    return null;
  }
}
