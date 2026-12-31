import 'air_quality_model.dart';

class WeatherModel {
  /// Temperature in Celsius (canonical storage unit).
  final double temperature;

  /// Apparent temperature in Celsius, if reported.
  final double? feelsLike;

  /// Relative humidity percentage (0-100), if reported.
  final int? humidity;

  /// Current precipitation in millimetres, if reported.
  final double? precipitation;

  /// Wind speed in km/h (canonical storage unit).
  final double windSpeed;

  /// Wind direction in meteorological degrees (0-360), if reported.
  final int? windDirection;

  /// Mean sea-level pressure in hPa, if reported.
  final double? pressureMsl;

  /// Cloud cover percentage (0-100), if reported.
  final int? cloudCover;

  /// Whether it is currently daytime at the location, if reported.
  final bool? isDay;

  /// WMO weather code.
  final int weatherCode;

  /// Offset from UTC in seconds for the location's timezone.
  final int? utcOffsetSeconds;

  /// IANA timezone name returned by Open-Meteo.
  final String timezone;

  /// Raw local timestamp string from Open-Meteo (e.g. "2026-12-31T08:15").
  final String? observedTimeLocal;

  /// Multi-day forecast entries (typically 7 days).
  final List<DailyForecast> forecast;

  /// Optional air quality reading from Open-Meteo Air Quality API.
  final AirQualityModel? airQuality;

  /// UTC/local instant when this response was fetched on the device.
  final DateTime fetchedAt;

  const WeatherModel({
    required this.temperature,
    required this.windSpeed,
    required this.weatherCode,
    required this.forecast,
    required this.fetchedAt,
    this.feelsLike,
    this.humidity,
    this.precipitation,
    this.windDirection,
    this.pressureMsl,
    this.cloudCover,
    this.isDay,
    this.utcOffsetSeconds,
    this.timezone = 'auto',
    this.observedTimeLocal,
    this.airQuality,
  });

  DailyForecast? get todayForecast =>
      forecast.isNotEmpty ? forecast.first : null;

  /// Best-effort current local wall-clock hour at the viewed location.
  int localHour({DateTime? referenceNow}) {
    final now = referenceNow ?? DateTime.now();
    if (utcOffsetSeconds != null) {
      return now.toUtc().add(Duration(seconds: utcOffsetSeconds!)).hour;
    }
    if (observedTimeLocal != null) {
      final parsed = DateTime.tryParse(observedTimeLocal!);
      if (parsed != null) return parsed.hour;
    }
    return now.hour;
  }

  WeatherModel copyWith({
    AirQualityModel? airQuality,
  }) {
    return WeatherModel(
      temperature: temperature,
      feelsLike: feelsLike,
      humidity: humidity,
      precipitation: precipitation,
      windSpeed: windSpeed,
      windDirection: windDirection,
      pressureMsl: pressureMsl,
      cloudCover: cloudCover,
      isDay: isDay,
      weatherCode: weatherCode,
      utcOffsetSeconds: utcOffsetSeconds,
      timezone: timezone,
      observedTimeLocal: observedTimeLocal,
      forecast: forecast,
      airQuality: airQuality ?? this.airQuality,
      fetchedAt: fetchedAt,
    );
  }

  factory WeatherModel.fromJson(
    Map<String, dynamic> json, {
    DateTime? fetchedAt,
  }) {
    final current = json['current'];
    final daily = json['daily'];

    if (current is! Map<String, dynamic>) {
      throw const FormatException('Weather payload is missing "current".');
    }
    if (daily is! Map<String, dynamic>) {
      throw const FormatException('Weather payload is missing "daily".');
    }

    final temperature = _readRequiredDouble(current['temperature_2m'], 'temperature_2m');
    final windSpeed = _readRequiredDouble(current['wind_speed_10m'], 'wind_speed_10m');
    final weatherCode = _readRequiredInt(current['weather_code'], 'weather_code');

    final dates = daily['time'];
    final maxTemps = daily['temperature_2m_max'];
    final minTemps = daily['temperature_2m_min'];
    final codes = daily['weather_code'];
    final sunrises = daily['sunrise'];
    final sunsets = daily['sunset'];
    final precipProbabilities = daily['precipitation_probability_max'];

    if (dates is! List || maxTemps is! List || minTemps is! List || codes is! List) {
      throw const FormatException('Daily forecast arrays are missing or malformed.');
    }

    final count = [dates.length, maxTemps.length, minTemps.length, codes.length]
        .reduce((a, b) => a < b ? a : b);

    if (count == 0) {
      throw const FormatException('Daily forecast returned no entries.');
    }

    final forecasts = <DailyForecast>[];
    for (int i = 0; i < count; i++) {
      final rawDate = dates[i];
      if (rawDate is! String) {
        throw const FormatException('Invalid forecast date entry.');
      }
      final parsedDate = DateTime.tryParse(rawDate);
      if (parsedDate == null) {
        throw const FormatException('Unparseable forecast date entry.');
      }

      final maxTemp = _readRequiredDouble(maxTemps[i], 'temperature_2m_max');
      final minTemp = _readRequiredDouble(minTemps[i], 'temperature_2m_min');
      final code = _readRequiredInt(codes[i], 'daily weather_code');

      forecasts.add(
        DailyForecast(
          date: parsedDate,
          maxTemperature: maxTemp,
          minTemperature: minTemp,
          weatherCode: code,
          sunrise: _readListString(sunrises, i),
          sunset: _readListString(sunsets, i),
          precipitationProbabilityMax: _readListInt(precipProbabilities, i),
        ),
      );
    }

    final rawIsDay = current['is_day'];
    bool? isDay;
    if (rawIsDay is num) {
      isDay = rawIsDay.toInt() == 1;
    } else if (rawIsDay is bool) {
      isDay = rawIsDay;
    }

    final rawTimezone = json['timezone'];
    final rawObserved = current['time'];

    return WeatherModel(
      temperature: temperature,
      feelsLike: _readOptionalDouble(current['apparent_temperature']),
      humidity: _readOptionalInt(current['relative_humidity_2m']),
      precipitation: _readOptionalDouble(current['precipitation']),
      windSpeed: windSpeed,
      windDirection: _readOptionalInt(current['wind_direction_10m']),
      pressureMsl: _readOptionalDouble(current['pressure_msl']),
      cloudCover: _readOptionalInt(current['cloud_cover']),
      isDay: isDay,
      weatherCode: weatherCode,
      utcOffsetSeconds: _readOptionalInt(json['utc_offset_seconds']),
      timezone: rawTimezone is String && rawTimezone.isNotEmpty
          ? rawTimezone
          : 'auto',
      observedTimeLocal: rawObserved is String && rawObserved.isNotEmpty
          ? rawObserved
          : null,
      forecast: forecasts,
      fetchedAt: fetchedAt ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toCacheJson() {
    return {
      'temperature': temperature,
      'feelsLike': feelsLike,
      'humidity': humidity,
      'precipitation': precipitation,
      'windSpeed': windSpeed,
      'windDirection': windDirection,
      'pressureMsl': pressureMsl,
      'cloudCover': cloudCover,
      'isDay': isDay,
      'weatherCode': weatherCode,
      'utcOffsetSeconds': utcOffsetSeconds,
      'timezone': timezone,
      'observedTimeLocal': observedTimeLocal,
      'forecast': forecast.map((day) => day.toJson()).toList(),
      'airQuality': airQuality?.toJson(),
      'fetchedAt': fetchedAt.toIso8601String(),
    };
  }

  factory WeatherModel.fromCacheJson(Map<String, dynamic> json) {
    final rawForecast = json['forecast'];
    if (rawForecast is! List) {
      throw const FormatException('Cached weather missing forecast list.');
    }

    final forecasts = rawForecast
        .map((day) {
          if (day is! Map<String, dynamic>) {
            throw const FormatException('Malformed cached forecast entry.');
          }
          return DailyForecast.fromJson(day);
        })
        .toList();

    final rawAirQuality = json['airQuality'];
    AirQualityModel? airQuality;
    if (rawAirQuality is Map<String, dynamic>) {
      try {
        airQuality = AirQualityModel.fromCacheJson(rawAirQuality);
      } catch (_) {
        airQuality = null;
      }
    }

    final rawFetched = json['fetchedAt'];
    final parsedFetched =
        rawFetched is String ? DateTime.tryParse(rawFetched) : null;

    return WeatherModel(
      temperature: _readRequiredDouble(json['temperature'], 'temperature'),
      feelsLike: _readOptionalDouble(json['feelsLike']),
      humidity: _readOptionalInt(json['humidity']),
      precipitation: _readOptionalDouble(json['precipitation']),
      windSpeed: _readRequiredDouble(json['windSpeed'], 'windSpeed'),
      windDirection: _readOptionalInt(json['windDirection']),
      pressureMsl: _readOptionalDouble(json['pressureMsl']),
      cloudCover: _readOptionalInt(json['cloudCover']),
      isDay: json['isDay'] is bool ? json['isDay'] as bool : null,
      weatherCode: _readRequiredInt(json['weatherCode'], 'weatherCode'),
      utcOffsetSeconds: _readOptionalInt(json['utcOffsetSeconds']),
      timezone: json['timezone'] is String ? json['timezone'] as String : 'auto',
      observedTimeLocal: json['observedTimeLocal'] is String
          ? json['observedTimeLocal'] as String
          : null,
      forecast: forecasts,
      airQuality: airQuality,
      fetchedAt: parsedFetched ?? DateTime.now(),
    );
  }

  static double _readRequiredDouble(Object? value, String field) {
    if (value is num && value.isFinite) {
      return value.toDouble();
    }
    throw FormatException('Invalid or missing numeric field "$field".');
  }

  static int _readRequiredInt(Object? value, String field) {
    if (value is num && value.isFinite) {
      return value.round();
    }
    throw FormatException('Invalid or missing integer field "$field".');
  }

  static double? _readOptionalDouble(Object? value) {
    if (value is num && value.isFinite) {
      return value.toDouble();
    }
    return null;
  }

  static int? _readOptionalInt(Object? value) {
    if (value is num && value.isFinite) {
      return value.round();
    }
    return null;
  }

  static String? _readListString(Object? list, int index) {
    if (list is List && index < list.length) {
      final item = list[index];
      if (item is String && item.isNotEmpty) return item;
    }
    return null;
  }

  static int? _readListInt(Object? list, int index) {
    if (list is List && index < list.length) {
      final item = list[index];
      if (item is num && item.isFinite) return item.round();
    }
    return null;
  }
}

class DailyForecast {
  final DateTime date;

  /// Max daily temperature in Celsius.
  final double maxTemperature;

  /// Min daily temperature in Celsius.
  final double minTemperature;

  /// WMO daily weather code.
  final int weatherCode;

  /// Sunrise timestamp in location local ISO format (e.g. "2026-12-31T08:06").
  final String? sunrise;

  /// Sunset timestamp in location local ISO format (e.g. "2026-12-31T16:00").
  final String? sunset;

  /// Maximum precipitation probability percentage (0-100), if reported.
  final int? precipitationProbabilityMax;

  const DailyForecast({
    required this.date,
    required this.maxTemperature,
    required this.minTemperature,
    required this.weatherCode,
    this.sunrise,
    this.sunset,
    this.precipitationProbabilityMax,
  });

  Map<String, dynamic> toJson() {
    return {
      'date': date.toIso8601String(),
      'maxTemperature': maxTemperature,
      'minTemperature': minTemperature,
      'weatherCode': weatherCode,
      'sunrise': sunrise,
      'sunset': sunset,
      'precipitationProbabilityMax': precipitationProbabilityMax,
    };
  }

  factory DailyForecast.fromJson(Map<String, dynamic> json) {
    final rawDate = json['date'];
    if (rawDate is! String) {
      throw const FormatException('Cached forecast entry missing date.');
    }
    final parsedDate = DateTime.tryParse(rawDate);
    if (parsedDate == null) {
      throw const FormatException('Cached forecast entry has invalid date.');
    }

    return DailyForecast(
      date: parsedDate,
      maxTemperature:
          WeatherModel._readRequiredDouble(json['maxTemperature'], 'maxTemperature'),
      minTemperature:
          WeatherModel._readRequiredDouble(json['minTemperature'], 'minTemperature'),
      weatherCode:
          WeatherModel._readRequiredInt(json['weatherCode'], 'weatherCode'),
      sunrise: json['sunrise'] is String ? json['sunrise'] as String : null,
      sunset: json['sunset'] is String ? json['sunset'] as String : null,
      precipitationProbabilityMax:
          WeatherModel._readOptionalInt(json['precipitationProbabilityMax']),
    );
  }
}
