import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:weather_app/models/air_quality_model.dart';
import 'package:weather_app/models/app_settings.dart';
import 'package:weather_app/models/location_model.dart';
import 'package:weather_app/models/weather_model.dart';
import 'package:weather_app/storage/weather_cache.dart';
import 'package:weather_app/utils/units.dart';

Map<String, dynamic> sampleOpenMeteoPayload() {
  return {
    'utc_offset_seconds': 0,
    'timezone': 'Europe/London',
    'current': {
      'time': '2026-12-31T08:15',
      'temperature_2m': 5.0,
      'relative_humidity_2m': 81,
      'apparent_temperature': 1.0,
      'is_day': 1,
      'precipitation': 0.25,
      'weather_code': 61,
      'wind_speed_10m': 16.0,
      'wind_direction_10m': 243,
      'pressure_msl': 994.3,
      'cloud_cover': 72,
    },
    'daily': {
      'time': [
        '2026-12-31',
        '2027-01-01',
        '2027-01-02',
        '2027-01-03',
        '2027-01-04',
        '2027-01-05',
        '2027-01-06',
      ],
      'weather_code': [61, 63, 3, 51, 55, 71, 0],
      'temperature_2m_max': [7.4, 4.7, 4.3, 4.8, 6.9, 2.4, 6.2],
      'temperature_2m_min': [4.2, 1.8, 1.2, -0.1, 0.7, -1.1, 1.3],
      'sunrise': [
        '2026-12-31T08:06',
        '2027-01-01T08:06',
        '2027-01-02T08:05',
        '2027-01-03T08:05',
        '2027-01-04T08:05',
        '2027-01-05T08:05',
        '2027-01-06T08:04',
      ],
      'sunset': [
        '2026-12-31T16:00',
        '2027-01-01T16:01',
        '2027-01-02T16:02',
        '2027-01-03T16:04',
        '2027-01-04T16:05',
        '2027-01-05T16:06',
        '2027-01-06T16:07',
      ],
      'precipitation_probability_max': [26, 90, 4, 12, 32, 70, 5],
    },
  };
}

void main() {
  group('LocationModel', () {
    test('parses valid JSON and formats labels', () {
      final loc = LocationModel.fromJson({
        'name': 'London',
        'admin1': 'England',
        'country': 'United Kingdom',
        'latitude': 51.5074,
        'longitude': -0.1278,
        'timezone': 'Europe/London',
      });

      expect(loc.name, 'London');
      expect(loc.regionCountry, 'England, United Kingdom');
      expect(loc.fullLabel, 'London, England, United Kingdom');
      expect(loc.coordinatesLabel, '51.51°N, 0.13°W');
    });

    test('throws FormatException on missing coordinates', () {
      expect(
        () => LocationModel.fromJson({'name': 'Nowhere'}),
        throwsFormatException,
      );
    });

    test('detects duplicate places accurately', () {
      const a = LocationModel(
        name: 'London',
        admin1: 'England',
        country: 'United Kingdom',
        latitude: 51.5074,
        longitude: -0.1278,
      );
      const b = LocationModel(
        name: 'Westminster',
        admin1: 'England',
        country: 'United Kingdom',
        latitude: 51.5085,
        longitude: -0.1257,
      );
      const londonOntario = LocationModel(
        name: 'London',
        admin1: 'Ontario',
        country: 'Canada',
        latitude: 42.9834,
        longitude: -81.2330,
      );

      expect(a.isSamePlace(b), isTrue);
      expect(a.isSamePlace(londonOntario), isFalse);
    });
  });

  group('WeatherModel & AirQualityModel', () {
    test('parses complete Open-Meteo payload and round-trips cache', () {
      final fetchedAt = DateTime(2026, 12, 31, 13, 30);
      final aqi = AirQualityModel.fromJson({
        'current': {
          'time': '2026-12-31T08:00',
          'european_aqi': 34,
          'us_aqi': 27,
          'pm10': 9.5,
          'pm2_5': 4.5,
        },
      });
      final weather = WeatherModel.fromJson(
        sampleOpenMeteoPayload(),
        fetchedAt: fetchedAt,
      ).copyWith(airQuality: aqi);

      expect(weather.temperature, 5.0);
      expect(weather.feelsLike, 1.0);
      expect(weather.humidity, 81);
      expect(weather.precipitation, 0.25);
      expect(weather.windSpeed, 16.0);
      expect(weather.windDirection, 243);
      expect(weather.pressureMsl, 994.3);
      expect(weather.cloudCover, 72);
      expect(weather.isDay, isTrue);
      expect(weather.forecast.length, 7);
      expect(weather.todayForecast?.sunrise, '2026-12-31T08:06');
      expect(weather.todayForecast?.precipitationProbabilityMax, 26);
      expect(weather.airQuality?.category, 'Good');

      final restored = WeatherModel.fromCacheJson(weather.toCacheJson());
      expect(restored.temperature, 5.0);
      expect(restored.feelsLike, 1.0);
      expect(restored.humidity, 81);
      expect(restored.windDirection, 243);
      expect(restored.forecast.length, 7);
      expect(restored.airQuality?.pm25, 4.5);
    });

    test('rejects malformed payload with FormatException', () {
      expect(
        () => WeatherModel.fromJson({'current': {}}),
        throwsFormatException,
      );
    });
  });

  group('WeatherUnits', () {
    test('converts temperature and wind speed units accurately', () {
      expect(
        WeatherUnits.formatTemperature(0, TemperatureUnit.fahrenheit, decimals: 0),
        '32°',
      );
      expect(
        WeatherUnits.formatTemperature(
          20,
          TemperatureUnit.celsius,
          decimals: 1,
          includeUnit: true,
        ),
        '20.0°C',
      );
      expect(
        WeatherUnits.formatWindSpeed(100, WindSpeedUnit.mph, decimals: 1),
        '62.1 mph',
      );
      expect(WeatherUnits.formatWindDirection(243), 'WSW · 243°');
      expect(WeatherUnits.formatIsoClockTime('2026-12-31T08:06'), '08:06');
      // Avoid displaying "-0.0°" when rounding tiny negative numbers.
      expect(
        WeatherUnits.formatTemperature(-0.04, TemperatureUnit.celsius),
        '0.0°',
      );
      expect(
        WeatherUnits.formatTemperature(-0.4, TemperatureUnit.celsius, decimals: 0),
        '0°',
      );
      expect(
        WeatherUnits.formatWindSpeed(-0.01, WindSpeedUnit.kmh),
        '0.0 km/h',
      );
    });

    test('formats relative last updated timestamps', () {
      final now = DateTime(2026, 12, 31, 14, 0);
      expect(
        WeatherUnits.formatLastUpdated(
          DateTime(2026, 12, 31, 13, 59, 30),
          now: now,
        ),
        'just now',
      );
      expect(
        WeatherUnits.formatLastUpdated(
          DateTime(2026, 12, 31, 13, 45),
          now: now,
        ),
        '15 mins ago',
      );
      expect(
        WeatherUnits.formatLastUpdated(
          DateTime(2026, 12, 31, 9, 5),
          now: now,
        ),
        'today, 09:05',
      );
    });
  });

  group('WeatherCache', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('isolates cached weather per location', () async {
      final cache = WeatherCache();
      const london = LocationModel(
        name: 'London',
        country: 'United Kingdom',
        latitude: 51.5074,
        longitude: -0.1278,
      );
      const tokyo = LocationModel(
        name: 'Tokyo',
        country: 'Japan',
        latitude: 35.6762,
        longitude: 139.6503,
      );
      final weather = WeatherModel.fromJson(sampleOpenMeteoPayload());

      await cache.save(london, weather);

      expect(await cache.loadForLocation(london), isNotNull);
      expect(await cache.loadForLocation(tokyo), isNull);
    });

    test('persists saved places and settings independently of weather cache',
        () async {
      final cache = WeatherCache();
      const paris = LocationModel(
        name: 'Paris',
        country: 'France',
        latitude: 48.8566,
        longitude: 2.3522,
      );
      final weather = WeatherModel.fromJson(sampleOpenMeteoPayload());

      await cache.saveSavedPlaces([paris]);
      await cache.saveSettings(
        const AppSettings(
          temperatureUnit: TemperatureUnit.fahrenheit,
          windSpeedUnit: WindSpeedUnit.mph,
          useGpsOnStartup: false,
        ),
      );
      await cache.save(paris, weather);

      await cache.clearWeatherCache();

      expect(await cache.loadForLocation(paris), isNull);
      final places = await cache.loadSavedPlaces();
      expect(places.length, 1);
      expect(places.first.name, 'Paris');
      final settings = await cache.loadSettings();
      expect(settings.temperatureUnit, TemperatureUnit.fahrenheit);
      expect(settings.windSpeedUnit, WindSpeedUnit.mph);
      expect(settings.useGpsOnStartup, isFalse);
    });
  });
}
