import '../models/location_model.dart';
import 'api_client.dart';

class GeocodingService {
  static const String _baseUrl =
      'https://geocoding-api.open-meteo.com/v1/search';

  final ApiClient _apiClient;

  GeocodingService({ApiClient? apiClient})
      : _apiClient = apiClient ?? ApiClient();

  Future<List<LocationModel>> searchCity(
    String city, {
    int count = 10,
  }) async {
    final query = city.trim();
    if (query.isEmpty) {
      return [];
    }

    final uri = Uri.parse(_baseUrl).replace(
      queryParameters: {
        'name': query,
        'count': count.toString(),
        'language': 'en',
        'format': 'json',
      },
    );

    final data = await _apiClient.getJson(
      uri,
      timeout: const Duration(seconds: 10),
      retries: 1,
    );

    // Open-Meteo omits "results" when no matching city exists.
    final results = data['results'];
    if (results == null || results is! List) {
      return [];
    }

    final locations = <LocationModel>[];
    for (final item in results) {
      if (item is Map<String, dynamic>) {
        try {
          locations.add(
            LocationModel.fromJson(item).copyWith(isCurrentLocation: false),
          );
        } catch (_) {
          // Ignore individual malformed entries.
        }
      }
    }

    return locations;
  }
}
