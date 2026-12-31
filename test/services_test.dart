import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:weather_app/models/location_model.dart';
import 'package:weather_app/services/air_quality_service.dart';
import 'package:weather_app/services/api_client.dart';
import 'package:weather_app/services/geocoding_service.dart';
import 'package:weather_app/services/reverse_geocoding_service.dart';
import 'package:weather_app/services/weather_service.dart';

void main() {
  group('ApiClient', () {
    test('decodes UTF-8 responses cleanly', () async {
      final client = ApiClient(
        client: MockClient((_) async {
          return http.Response.bytes(
            utf8.encode(jsonEncode({'name': 'München'})),
            200,
          );
        }),
      );

      final result = await client.getJson(Uri.https('example.com', '/test'));
      expect(result['name'], 'München');
    });

    test('retries transient 503 and succeeds', () async {
      int attempts = 0;
      final client = ApiClient(
        maxRetries: 2,
        retryBaseDelay: const Duration(milliseconds: 1),
        client: MockClient((_) async {
          attempts++;
          if (attempts == 1) {
            return http.Response('Service unavailable', 503);
          }
          return http.Response(jsonEncode({'ok': true}), 200);
        }),
      );

      final result = await client.getJson(Uri.https('example.com', '/retry'));
      expect(attempts, 2);
      expect(result['ok'], isTrue);
    });

    test('does not retry 404 client errors', () async {
      int attempts = 0;
      final client = ApiClient(
        maxRetries: 2,
        retryBaseDelay: const Duration(milliseconds: 1),
        client: MockClient((_) async {
          attempts++;
          return http.Response('Not found', 404);
        }),
      );

      await expectLater(
        () => client.getJson(Uri.https('example.com', '/missing')),
        throwsA(
          isA<AppNetworkException>()
              .having((e) => e.type, 'type', NetworkErrorType.client)
              .having((e) => e.statusCode, 'statusCode', 404),
        ),
      );
      expect(attempts, 1);
    });

    test('converts TimeoutException into clean AppNetworkException', () async {
      final client = ApiClient(
        maxRetries: 1,
        requestTimeout: const Duration(milliseconds: 20),
        retryBaseDelay: const Duration(milliseconds: 1),
        client: MockClient((_) async {
          await Future<void>.delayed(const Duration(milliseconds: 100));
          return http.Response('{}', 200);
        }),
      );

      await expectLater(
        () => client.getJson(Uri.https('example.com', '/slow')),
        throwsA(
          isA<AppNetworkException>()
              .having((e) => e.type, 'type', NetworkErrorType.timeout)
              .having(
                (e) => e.message,
                'message',
                isNot(contains('TimeoutException')),
              ),
        ),
      );
    });

    test('handles empty and malformed JSON bodies', () async {
      final emptyClient = ApiClient(
        client: MockClient((_) async => http.Response('   ', 200)),
      );
      await expectLater(
        () => emptyClient.getJson(Uri.https('example.com', '/empty')),
        throwsA(
          isA<AppNetworkException>()
              .having((e) => e.type, 'type', NetworkErrorType.emptyResponse),
        ),
      );

      final badJsonClient = ApiClient(
        client: MockClient((_) async => http.Response('{broken', 200)),
      );
      await expectLater(
        () => badJsonClient.getJson(Uri.https('example.com', '/bad')),
        throwsA(
          isA<AppNetworkException>()
              .having((e) => e.type, 'type', NetworkErrorType.malformedResponse),
        ),
      );
    });
  });

  group('Domain API Services', () {
    test('WeatherService sends expected Open-Meteo query params', () async {
      late Uri captured;
      final api = ApiClient(
        client: MockClient((request) async {
          captured = request.url;
          return http.Response(
            jsonEncode({
              'utc_offset_seconds': 0,
              'timezone': 'Europe/London',
              'current': {
                'time': '2026-12-31T08:15',
                'temperature_2m': 4.9,
                'relative_humidity_2m': 81,
                'apparent_temperature': 0.8,
                'is_day': 1,
                'precipitation': 0.0,
                'weather_code': 1,
                'wind_speed_10m': 16.2,
                'wind_direction_10m': 243,
                'pressure_msl': 994.3,
                'cloud_cover': 39,
              },
              'daily': {
                'time': ['2026-12-31'],
                'weather_code': [51],
                'temperature_2m_max': [7.4],
                'temperature_2m_min': [4.2],
                'sunrise': ['2026-12-31T08:06'],
                'sunset': ['2026-12-31T16:00'],
                'precipitation_probability_max': [26],
              },
            }),
            200,
          );
        }),
      );

      final service = WeatherService(apiClient: api);
      const location = LocationModel(
        name: 'London',
        country: 'United Kingdom',
        latitude: 51.5074,
        longitude: -0.1278,
      );

      final weather = await service.getWeather(location);
      expect(captured.host, 'api.open-meteo.com');
      expect(captured.path, '/v1/forecast');
      expect(captured.queryParameters['forecast_days'], '7');
      expect(captured.queryParameters['models'], 'best_match');
      expect(captured.queryParameters['latitude'], '51.50740');
      expect(captured.queryParameters['current'], contains('wind_direction_10m'));
      expect(captured.queryParameters['daily'], contains('sunrise'));
      expect(weather.temperature, 4.9);
      expect(weather.windDirection, 243);
    });

    test('GeocodingService returns empty list when results key omitted', () async {
      final api = ApiClient(
        client: MockClient(
          (_) async => http.Response(jsonEncode({'generationtime_ms': 0.1}), 200),
        ),
      );
      final service = GeocodingService(apiClient: api);
      final results = await service.searchCity('zzzznotacity');
      expect(results, isEmpty);
    });

    test('ReverseGeocodingService falls back to Nominatim if primary fails',
        () async {
      final api = ApiClient(
        retryBaseDelay: const Duration(milliseconds: 1),
        client: MockClient((request) async {
          if (request.url.host.contains('bigdatacloud')) {
            return http.Response('err', 500);
          }
          return http.Response(
            jsonEncode({
              'address': {
                'city': 'Mumbai',
                'state': 'Maharashtra',
                'country': 'India',
              },
            }),
            200,
          );
        }),
      );

      final service = ReverseGeocodingService(apiClient: api);
      final location = await service.resolveLocation(
        latitude: 19.076,
        longitude: 72.8777,
      );
      expect(location.name, 'Mumbai');
      expect(location.admin1, 'Maharashtra');
      expect(location.country, 'India');
      expect(location.isCurrentLocation, isTrue);
    });

    test('ReverseGeocodingService caches nearby coordinate lookups in memory',
        () async {
      int httpCalls = 0;
      final api = ApiClient(
        client: MockClient((_) async {
          httpCalls++;
          return http.Response(
            jsonEncode({
              'city': 'Pune',
              'principalSubdivision': 'Maharashtra',
              'countryName': 'India',
            }),
            200,
          );
        }),
      );

      final service = ReverseGeocodingService(apiClient: api);
      final first = await service.resolveLocation(
        latitude: 18.52041,
        longitude: 73.85671,
      );
      final second = await service.resolveLocation(
        latitude: 18.52042,
        longitude: 73.85672,
      );

      expect(first.name, 'Pune');
      expect(second.name, 'Pune');
      expect(httpCalls, 1);
    });

    test('AirQualityService returns null on failure without throwing', () async {
      final api = ApiClient(
        retryBaseDelay: const Duration(milliseconds: 1),
        client: MockClient((_) async => http.Response('err', 500)),
      );
      final service = AirQualityService(apiClient: api);
      const location = LocationModel(
        name: 'London',
        country: 'United Kingdom',
        latitude: 51.5074,
        longitude: -0.1278,
      );

      final aqi = await service.getAirQuality(location);
      expect(aqi, isNull);
    });
  });
}
