import '../models/location_model.dart';
import '../models/weather_model.dart';
import 'api_client.dart';

class WeatherService {
  static const String _baseUrl = 'https://api.open-meteo.com/v1/forecast';

  final ApiClient _apiClient;

  WeatherService({ApiClient? apiClient}) : _apiClient = apiClient ?? ApiClient();

  Future<WeatherModel> getWeather(LocationModel location) async {
    final uri = Uri.parse(_baseUrl).replace(
      queryParameters: {
        'latitude': location.latitude.toStringAsFixed(5),
        'longitude': location.longitude.toStringAsFixed(5),
        'current': 'temperature_2m,relative_humidity_2m,apparent_temperature,'
            'is_day,precipitation,weather_code,wind_speed_10m,'
            'wind_direction_10m,pressure_msl,cloud_cover',
        'daily': 'weather_code,temperature_2m_max,temperature_2m_min,'
            'sunrise,sunset,precipitation_probability_max',
        'forecast_days': '7',
        'models': 'best_match',
        'timezone': 'auto',
        'wind_speed_unit': 'kmh',
        'temperature_unit': 'celsius',
      },
    );

    final data = await _apiClient.getJson(uri);

    if (data['error'] == true) {
      final reason = data['reason'];
      throw AppNetworkException(
        type: NetworkErrorType.server,
        message: reason is String && reason.isNotEmpty
            ? reason
            : 'Weather service could not serve this location.',
      );
    }

    try {
      return WeatherModel.fromJson(data, fetchedAt: DateTime.now());
    } on FormatException catch (error) {
      throw AppNetworkException(
        type: NetworkErrorType.malformedResponse,
        message: error.message,
      );
    }
  }
}
