import '../models/location_model.dart';
import 'api_client.dart';

class ReverseGeocodingService {
  static const Map<String, String> _countryAliases = {
    'United Kingdom of Great Britain and Northern Ireland': 'United Kingdom',
    'United States of America': 'United States',
    'Russian Federation': 'Russia',
    'Republic of Korea': 'South Korea',
    "Democratic People's Republic of Korea": 'North Korea',
    'Islamic Republic of Iran': 'Iran',
    'Bolivarian Republic of Venezuela': 'Venezuela',
    'Czechia': 'Czech Republic',
  };

  final ApiClient _apiClient;
  final Map<String, LocationModel> _memoryCache = {};

  ReverseGeocodingService({ApiClient? apiClient})
      : _apiClient = apiClient ?? ApiClient();

  /// Resolves GPS coordinates into a [LocationModel] with city, state/region,
  /// and country using BigDataCloud as primary and OpenStreetMap Nominatim as
  /// fallback. Caches results in memory at ~100 m precision to eliminate
  /// redundant lookups.
  Future<LocationModel> resolveLocation({
    required double latitude,
    required double longitude,
  }) async {
    final key =
        '${latitude.toStringAsFixed(3)}_${longitude.toStringAsFixed(3)}';
    final cached = _memoryCache[key];
    if (cached != null) {
      return cached.copyWith(latitude: latitude, longitude: longitude);
    }

    LocationModel resolved;
    try {
      resolved = await _fromBigDataCloud(latitude, longitude);
    } catch (_) {
      resolved = await _fromNominatim(latitude, longitude);
    }

    if (_memoryCache.length > 32) {
      _memoryCache.remove(_memoryCache.keys.first);
    }
    _memoryCache[key] = resolved;
    return resolved;
  }

  Future<LocationModel> _fromBigDataCloud(
    double latitude,
    double longitude,
  ) async {
    final uri = Uri.https(
      'api.bigdatacloud.net',
      '/data/reverse-geocode-client',
      {
        'latitude': latitude.toStringAsFixed(5),
        'longitude': longitude.toStringAsFixed(5),
        'localityLanguage': 'en',
      },
    );

    final data = await _apiClient.getJson(
      uri,
      timeout: const Duration(seconds: 7),
      retries: 1,
    );

    final city = _firstNonEmpty([
      data['city'],
      data['locality'],
      data['principalSubdivision'],
    ]);

    if (city == null) {
      throw const AppNetworkException(
        type: NetworkErrorType.emptyResponse,
        message: 'Could not determine city name from coordinates.',
      );
    }

    final region = _firstNonEmpty([data['principalSubdivision']]);
    final rawCountry = _firstNonEmpty([data['countryName']]) ?? '';
    final country = _countryAliases[rawCountry] ?? rawCountry;

    return LocationModel(
      name: city,
      admin1: region != null && region.toLowerCase() != city.toLowerCase()
          ? region
          : null,
      country: country,
      latitude: latitude,
      longitude: longitude,
      timezone: 'auto',
      isCurrentLocation: true,
    );
  }

  Future<LocationModel> _fromNominatim(
    double latitude,
    double longitude,
  ) async {
    final uri = Uri.https(
      'nominatim.openstreetmap.org',
      '/reverse',
      {
        'lat': latitude.toStringAsFixed(5),
        'lon': longitude.toStringAsFixed(5),
        'format': 'jsonv2',
        'zoom': '12',
        'accept-language': 'en',
      },
    );

    final data = await _apiClient.getJson(
      uri,
      headers: const {
        'User-Agent': 'ATMOSWeatherApp/1.0 (flutter-weather-client)',
      },
      timeout: const Duration(seconds: 8),
      retries: 0,
    );

    final address = data['address'];
    if (address is! Map<String, dynamic>) {
      throw const AppNetworkException(
        type: NetworkErrorType.emptyResponse,
        message: 'Reverse geocoding returned no address.',
      );
    }

    final city = _firstNonEmpty([
      address['city'],
      address['town'],
      address['village'],
      address['municipality'],
      address['county'],
      address['state_district'],
    ]);

    if (city == null) {
      throw const AppNetworkException(
        type: NetworkErrorType.emptyResponse,
        message: 'Could not identify a city for these coordinates.',
      );
    }

    final state = _firstNonEmpty([
      address['state'],
      address['region'],
    ]);
    final country = _firstNonEmpty([address['country']]) ?? '';

    return LocationModel(
      name: city,
      admin1: state != null && state.toLowerCase() != city.toLowerCase()
          ? state
          : null,
      country: country,
      latitude: latitude,
      longitude: longitude,
      timezone: 'auto',
      isCurrentLocation: true,
    );
  }

  String? _firstNonEmpty(List<Object?> candidates) {
    for (final value in candidates) {
      if (value is String) {
        final trimmed = value.trim();
        if (trimmed.isNotEmpty) return trimmed;
      }
    }
    return null;
  }
}
