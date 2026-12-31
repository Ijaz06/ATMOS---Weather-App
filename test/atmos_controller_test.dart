import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:weather_app/controllers/atmos_controller.dart';
import 'package:weather_app/models/air_quality_model.dart';
import 'package:weather_app/models/app_settings.dart';
import 'package:weather_app/models/location_model.dart';
import 'package:weather_app/models/location_status.dart';
import 'package:weather_app/models/weather_model.dart';
import 'package:weather_app/services/air_quality_service.dart';
import 'package:weather_app/services/api_client.dart';
import 'package:weather_app/services/connectivity_service.dart';
import 'package:weather_app/services/geocoding_service.dart';
import 'package:weather_app/services/location_service.dart';
import 'package:weather_app/services/reverse_geocoding_service.dart';
import 'package:weather_app/services/weather_service.dart';
import 'package:weather_app/storage/weather_cache.dart';

class _FakeLocationService extends LocationService {
  Position? positionToReturn;
  Position? refinedPositionToReturn;
  LocationFailure? failureToThrow;
  LocationStatusSnapshot status = const LocationStatusSnapshot(
    state: LocationAccessState.granted,
    serviceEnabled: true,
    summary: 'Allowed',
    detail: 'Ready.',
  );

  @override
  Future<LocationStatusSnapshot> checkStatus() async => status;

  @override
  Future<Position> detectCurrentPosition({
    bool requestPermissionIfDenied = true,
  }) async {
    if (failureToThrow != null) throw failureToThrow!;
    return positionToReturn!;
  }

  @override
  Future<Position?> refinePosition() async => refinedPositionToReturn;
}

class _FakeReverseGeocodingService extends ReverseGeocodingService {
  LocationModel? result;
  bool shouldFail = false;

  _FakeReverseGeocodingService(ApiClient api) : super(apiClient: api);

  @override
  Future<LocationModel> resolveLocation({
    required double latitude,
    required double longitude,
  }) async {
    if (shouldFail) {
      throw const AppNetworkException(
        type: NetworkErrorType.offline,
        message: 'Reverse geocoding failed',
      );
    }
    return result!;
  }
}

class _FakeWeatherService extends WeatherService {
  WeatherModel? nextWeather;
  AppNetworkException? nextError;
  int calls = 0;

  _FakeWeatherService(ApiClient api) : super(apiClient: api);

  @override
  Future<WeatherModel> getWeather(LocationModel location) async {
    calls++;
    if (nextError != null) throw nextError!;
    return nextWeather!;
  }
}

class _FakeAirQualityService extends AirQualityService {
  _FakeAirQualityService(ApiClient api) : super(apiClient: api);

  @override
  Future<AirQualityModel?> getAirQuality(LocationModel location) async => null;
}

class _FakeGeocodingService extends GeocodingService {
  List<LocationModel> results = [];

  _FakeGeocodingService(ApiClient api) : super(apiClient: api);

  @override
  Future<List<LocationModel>> searchCity(String city, {int count = 10}) async =>
      results;
}

class _FakeConnectivityService extends ConnectivityService {
  final StreamController<bool> _stream = StreamController<bool>.broadcast();
  bool online = true;

  @override
  Stream<bool> get onOnlineChanged => _stream.stream;

  @override
  Future<bool> isOnline() async => online;

  void emit(bool value) {
    online = value;
    _stream.add(value);
  }

  Future<void> close() => _stream.close();
}

Position _position(double lat, double lon, {double accuracy = 25}) => Position(
      longitude: lon,
      latitude: lat,
      timestamp: DateTime(2026, 12, 31, 13, 0),
      accuracy: accuracy,
      altitude: 0,
      altitudeAccuracy: 0,
      heading: 0,
      headingAccuracy: 0,
      speed: 0,
      speedAccuracy: 0,
    );

WeatherModel _sampleWeather({double temp = 22.5}) => WeatherModel(
      temperature: temp,
      feelsLike: temp - 1,
      humidity: 58,
      precipitation: 0,
      windSpeed: 12,
      windDirection: 90,
      pressureMsl: 1013,
      cloudCover: 20,
      isDay: true,
      weatherCode: 1,
      utcOffsetSeconds: 0,
      timezone: 'UTC',
      fetchedAt: DateTime(2026, 12, 31, 13, 0),
      forecast: [
        DailyForecast(
          date: DateTime(2026, 12, 31),
          maxTemperature: temp + 3,
          minTemperature: temp - 4,
          weatherCode: 1,
          sunrise: '2026-12-31T06:45',
          sunset: '2026-12-31T18:10',
          precipitationProbabilityMax: 10,
        ),
      ],
    );

void main() {
  late ApiClient api;
  late _FakeLocationService locationService;
  late _FakeReverseGeocodingService reverseService;
  late _FakeWeatherService weatherService;
  late _FakeGeocodingService geocodingService;
  late _FakeConnectivityService connectivityService;
  late WeatherCache cache;
  late AtmosController controller;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    api = ApiClient(client: MockClient((_) async => http.Response('{}', 200)));
    locationService = _FakeLocationService();
    reverseService = _FakeReverseGeocodingService(api);
    weatherService = _FakeWeatherService(api);
    geocodingService = _FakeGeocodingService(api);
    connectivityService = _FakeConnectivityService();
    cache = WeatherCache();
    controller = AtmosController(
      apiClient: api,
      weatherService: weatherService,
      airQualityService: _FakeAirQualityService(api),
      geocodingService: geocodingService,
      reverseGeocodingService: reverseService,
      locationService: locationService,
      connectivityService: connectivityService,
      cache: cache,
      ownsApiClient: true,
    );
  });

  tearDown(() async {
    controller.dispose();
    await connectivityService.close();
  });

  test('updates GPS location even when weather API fails', () async {
    locationService.positionToReturn = _position(19.076, 72.8777);
    reverseService.result = const LocationModel(
      name: 'Mumbai',
      admin1: 'Maharashtra',
      country: 'India',
      latitude: 19.076,
      longitude: 72.8777,
      isCurrentLocation: true,
    );
    weatherService.nextError = const AppNetworkException(
      type: NetworkErrorType.timeout,
      message: 'Connection timed out.',
    );

    await controller.initialize();

    expect(controller.activeLocation?.name, 'Mumbai');
    expect(controller.activeLocation?.isCurrentLocation, isTrue);
    expect(controller.activeWeather, isNull);
    expect(controller.weatherError, 'Connection timed out.');
  });

  test('still fetches weather if reverse geocoding fails', () async {
    locationService.positionToReturn = _position(48.8566, 2.3522);
    reverseService.shouldFail = true;
    weatherService.nextWeather = _sampleWeather(temp: 9.0);

    await controller.initialize();

    expect(controller.activeLocation?.name, 'Current location');
    expect(controller.activeLocation?.isCurrentLocation, isTrue);
    expect(controller.activeWeather?.temperature, 9.0);
  });

  test('never displays previously searched city as current GPS location',
      () async {
    const previousCity = LocationModel(
      name: 'Tokyo',
      country: 'Japan',
      latitude: 35.6762,
      longitude: 139.6503,
      isCurrentLocation: false,
    );
    await cache.save(previousCity, _sampleWeather(temp: 14.0));

    locationService.failureToThrow = const LocationFailure(
      state: LocationAccessState.serviceDisabled,
      message: 'GPS is off.',
    );

    await controller.initialize();

    expect(controller.activeLocation, isNull);
    expect(controller.activeWeather, isNull);
    expect(controller.locationErrorState, LocationAccessState.serviceDisabled);
    expect(controller.lastCachedFallback?.location.name, 'Tokyo');

    // User can explicitly view the saved city (marked NOT current GPS).
    controller.showLastCachedObservation();
    expect(controller.activeLocation?.name, 'Tokyo');
    expect(controller.activeLocation?.isCurrentLocation, isFalse);
    expect(controller.isShowingCached, isTrue);
  });

  test('switching city clears previous city weather when new city has no cache',
      () async {
    locationService.positionToReturn = _position(19.076, 72.8777);
    reverseService.result = const LocationModel(
      name: 'Mumbai',
      country: 'India',
      latitude: 19.076,
      longitude: 72.8777,
      isCurrentLocation: true,
    );
    weatherService.nextWeather = _sampleWeather(temp: 30.0);
    await controller.initialize();
    expect(controller.activeWeather?.temperature, 30.0);

    weatherService.nextError = const AppNetworkException(
      type: NetworkErrorType.offline,
      message: 'Offline',
    );
    await controller.selectLocation(
      const LocationModel(
        name: 'Reykjavik',
        country: 'Iceland',
        latitude: 64.1466,
        longitude: -21.9426,
      ),
    );

    expect(controller.activeLocation?.name, 'Reykjavik');
    expect(controller.activeLocation?.isCurrentLocation, isFalse);
    expect(controller.activeWeather, isNull);
  });

  test('deduplicates saved places and persists settings', () async {
    const city = LocationModel(
      name: 'Berlin',
      country: 'Germany',
      latitude: 52.52,
      longitude: 13.405,
    );
    weatherService.nextWeather = _sampleWeather(temp: 6.0);

    expect(await controller.addSavedPlace(city), isTrue);
    expect(await controller.addSavedPlace(city), isFalse);
    expect(controller.savedPlaces.length, 1);

    await controller.setTemperatureUnit(TemperatureUnit.fahrenheit);
    await controller.setWindSpeedUnit(WindSpeedUnit.mph);
    await controller.setUseGpsOnStartup(false);

    final reloadedSettings = await cache.loadSettings();
    final reloadedPlaces = await cache.loadSavedPlaces();
    expect(reloadedSettings.useCelsius, isFalse);
    expect(reloadedSettings.useKmh, isFalse);
    expect(reloadedSettings.useGpsOnStartup, isFalse);
    expect(reloadedPlaces.length, 1);
  });

  test('auto-refreshes when connectivity returns from offline', () async {
    locationService.positionToReturn = _position(51.5074, -0.1278);
    reverseService.result = const LocationModel(
      name: 'London',
      country: 'United Kingdom',
      latitude: 51.5074,
      longitude: -0.1278,
      isCurrentLocation: true,
    );
    weatherService.nextError = const AppNetworkException(
      type: NetworkErrorType.offline,
      message: 'No connection',
    );
    await controller.initialize();
    final initialCalls = weatherService.calls;

    weatherService.nextError = null;
    weatherService.nextWeather = _sampleWeather(temp: 8.5);
    connectivityService.emit(false);
    connectivityService.emit(true);
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(weatherService.calls, greaterThan(initialCalls));
    expect(controller.activeWeather?.temperature, 8.5);
  });

  test('silently refines coarse GPS fix when device is meaningfully farther',
      () async {
    locationService.positionToReturn =
        _position(19.0760, 72.8777, accuracy: 850);
    locationService.refinedPositionToReturn =
        _position(19.1136, 72.8697, accuracy: 18); // ~4.2 km away
    reverseService.result = const LocationModel(
      name: 'Mumbai',
      admin1: 'Maharashtra',
      country: 'India',
      latitude: 19.1136,
      longitude: 72.8697,
      isCurrentLocation: true,
    );
    weatherService.nextWeather = _sampleWeather(temp: 29.0);

    await controller.initialize();
    await Future<void>.delayed(const Duration(milliseconds: 25));

    expect(controller.activeLocation?.latitude, closeTo(19.1136, 0.001));
    expect(weatherService.calls, greaterThanOrEqualTo(2));
  });
}
