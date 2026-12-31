import '../models/air_quality_model.dart';
import '../models/location_model.dart';
import 'api_client.dart';

class AirQualityService {
  static const String _baseUrl =
      'https://air-quality-api.open-meteo.com/v1/air-quality';

  final ApiClient _apiClient;

  AirQualityService({ApiClient? apiClient})
      : _apiClient = apiClient ?? ApiClient();

  /// Fetches current air quality indices and particulate matter for [location].
  /// Returns null on failure so missing AQI never blocks weather display.
  Future<AirQualityModel?> getAirQuality(LocationModel location) async {
    final uri = Uri.parse(_baseUrl).replace(
      queryParameters: {
        'latitude': location.latitude.toStringAsFixed(4),
        'longitude': location.longitude.toStringAsFixed(4),
        'current': 'european_aqi,us_aqi,pm10,pm2_5',
        'timezone': 'auto',
      },
    );

    try {
      final data = await _apiClient.getJson(
        uri,
        timeout: const Duration(seconds: 9),
        retries: 1,
      );

      if (data['error'] == true) {
        return null;
      }

      final model = AirQualityModel.fromJson(data);
      return model.hasAnyData ? model : null;
    } catch (_) {
      return null;
    }
  }
}
