import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import '../models/air_quality_model.dart';

import '../models/app_settings.dart';
import '../models/location_model.dart';
import '../models/location_status.dart';
import '../models/weather_model.dart';
import '../services/air_quality_service.dart';
import '../services/api_client.dart';
import '../services/connectivity_service.dart';
import '../services/geocoding_service.dart';
import '../services/location_service.dart';
import '../services/reverse_geocoding_service.dart';
import '../services/weather_service.dart';
import '../storage/weather_cache.dart';

class PlaceWeatherState {
  final WeatherModel? weather;
  final DateTime? savedAt;
  final bool isLoading;
  final bool isCached;
  final String? errorMessage;

  const PlaceWeatherState({
    this.weather,
    this.savedAt,
    this.isLoading = false,
    this.isCached = false,
    this.errorMessage,
  });

  PlaceWeatherState copyWith({
    WeatherModel? weather,
    DateTime? savedAt,
    bool? isLoading,
    bool? isCached,
    String? errorMessage,
    bool clearError = false,
  }) {
    return PlaceWeatherState(
      weather: weather ?? this.weather,
      savedAt: savedAt ?? this.savedAt,
      isLoading: isLoading ?? this.isLoading,
      isCached: isCached ?? this.isCached,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class AtmosController extends ChangeNotifier {
  final ApiClient _apiClient;
  final WeatherService _weatherService;
  final AirQualityService _airQualityService;
  final GeocodingService _geocodingService;
  final ReverseGeocodingService _reverseGeocodingService;
  final LocationService _locationService;
  final ConnectivityService _connectivityService;
  final WeatherCache _cache;
  final bool _ownsApiClient;

  AppSettings _settings = const AppSettings();
  LocationStatusSnapshot _locationStatus = LocationStatusSnapshot.unknown;

  LocationModel? _activeLocation;
  WeatherModel? _activeWeather;
  DateTime? _activeWeatherSavedAt;
  CachedWeather? _lastCachedFallback;

  List<LocationModel> _savedPlaces = [];
  final Map<String, PlaceWeatherState> _placeWeather = {};

  bool _isInitialized = false;
  bool _isDetectingLocation = false;
  bool _isLoadingWeather = false;
  bool _isShowingCached = false;
  bool _isOffline = false;
  bool _isRefreshingPlaces = false;
  bool _disposed = false;

  String? _locationError;
  LocationAccessState? _locationErrorState;
  String? _weatherError;
  String? _activeSearchQuery;

  int _requestToken = 0;
  DateTime? _lastAutoRefreshAt;
  DateTime? _lastPlacesRefreshAt;
  StreamSubscription<bool>? _connectivitySubscription;

  AtmosController({
    required ApiClient apiClient,
    WeatherService? weatherService,
    AirQualityService? airQualityService,
    GeocodingService? geocodingService,
    ReverseGeocodingService? reverseGeocodingService,
    LocationService? locationService,
    ConnectivityService? connectivityService,
    WeatherCache? cache,
    this._ownsApiClient = false,
  })  : _apiClient = apiClient,
        _weatherService = weatherService ?? WeatherService(apiClient: apiClient),
        _airQualityService =
            airQualityService ?? AirQualityService(apiClient: apiClient),
        _geocodingService =
            geocodingService ?? GeocodingService(apiClient: apiClient),
        _reverseGeocodingService = reverseGeocodingService ??
            ReverseGeocodingService(apiClient: apiClient),
        _locationService = locationService ?? LocationService(),
        _connectivityService = connectivityService ?? ConnectivityService(),
        _cache = cache ?? WeatherCache();

  // Factory that shares a single ApiClient across all services cleanly.
  factory AtmosController.standard({
    WeatherCache? cache,
    LocationService? locationService,
    ConnectivityService? connectivityService,
  }) {
    final apiClient = ApiClient();
    return AtmosController(
      apiClient: apiClient,
      cache: cache ?? WeatherCache(),
      locationService: locationService ?? LocationService(),
      connectivityService: connectivityService ?? ConnectivityService(),
      ownsApiClient: true,
    );
  }

  // Read-only state getters
  AppSettings get settings => _settings;
  LocationStatusSnapshot get locationStatus => _locationStatus;
  LocationModel? get activeLocation => _activeLocation;
  WeatherModel? get activeWeather => _activeWeather;
  DateTime? get activeWeatherSavedAt => _activeWeatherSavedAt;
  CachedWeather? get lastCachedFallback => _lastCachedFallback;

  List<LocationModel> get savedPlaces => List.unmodifiable(_savedPlaces);
  PlaceWeatherState placeStateFor(LocationModel place) =>
      _placeWeather[place.cacheKey] ?? const PlaceWeatherState();

  bool get isInitialized => _isInitialized;
  bool get isDetectingLocation => _isDetectingLocation;
  bool get isLoadingWeather => _isLoadingWeather;
  bool get isBusy => _isDetectingLocation || _isLoadingWeather;
  bool get isShowingCached => _isShowingCached;
  bool get isOffline => _isOffline;
  bool get isRefreshingPlaces => _isRefreshingPlaces;

  String? get locationError => _locationError;
  LocationAccessState? get locationErrorState => _locationErrorState;
  String? get weatherError => _weatherError;

  /// Bootstraps settings, saved places, cached observations, connectivity
  /// monitoring, and initial location detection in parallel where possible.
  Future<void> initialize() async {
    if (_isInitialized) return;

    try {
      final results = await Future.wait<Object?>([
        _cache.loadSettings(),
        _cache.loadSavedPlaces(),
        _cache.loadLastCached(),
        _connectivityService.isOnline(),
      ]);

      _settings = results[0]! as AppSettings;
      _savedPlaces = results[1]! as List<LocationModel>;
      _lastCachedFallback = results[2] as CachedWeather?;
      _isOffline = !(results[3]! as bool);

      final cachedPlaceMap = await _cache.loadAllForPlaces(_savedPlaces);
      for (final entry in cachedPlaceMap.entries) {
        _placeWeather[entry.key] = PlaceWeatherState(
          weather: entry.value.weather,
          savedAt: entry.value.savedAt,
          isCached: true,
        );
      }

      _subscribeConnectivity();
    } catch (_) {
      // Proceed cleanly with defaults if storage/connectivity fails.
    }

    _isInitialized = true;
    _notify();

    unawaited(refreshLocationStatus());

    if (_settings.useGpsOnStartup) {
      await useCurrentLocation(isAutoStart: true);
    } else {
      final lastLocation = await _cache.loadLastLocation();
      if (lastLocation != null) {
        await selectLocation(
          lastLocation,
          persistAsLast: false,
          asCurrentGps: lastLocation.isCurrentLocation,
        );
      } else {
        await useCurrentLocation(isAutoStart: true);
      }
    }
  }

  void _subscribeConnectivity() {
    _connectivitySubscription?.cancel();
    try {
      _connectivitySubscription =
          _connectivityService.onOnlineChanged.listen((online) {
        final wasOffline = _isOffline;
        _isOffline = !online;
        _notify();

        if (online && wasOffline) {
          _handleConnectivityRestored();
        }
      });
    } catch (_) {
      // Ignore if connectivity stream is unavailable on the current platform.
    }
  }

  void _handleConnectivityRestored() {
    final now = DateTime.now();
    if (_lastAutoRefreshAt != null &&
        now.difference(_lastAutoRefreshAt!) < const Duration(seconds: 10)) {
      return;
    }

    final location = _activeLocation;
    if (location != null &&
        (_isShowingCached || _weatherError != null || _activeWeather == null)) {
      _lastAutoRefreshAt = now;
      unawaited(refreshActiveWeather());
    }
  }

  /// Detects device GPS coordinates, reverse-geocodes them, updates the active
  /// location independently of weather success, and fetches weather.
  Future<void> useCurrentLocation({bool isAutoStart = false}) async {
    if (_isDetectingLocation) return;

    final token = ++_requestToken;
    _isDetectingLocation = true;
    _locationError = null;
    _locationErrorState = null;
    _weatherError = null;
    _notify();

    try {
      final position = await _locationService.detectCurrentPosition(
        requestPermissionIfDenied: true,
      );

      if (_disposed || token != _requestToken) return;

      unawaited(refreshLocationStatus());

      // Construct an immediate GPS location so the UI never displays a
      // previously searched city as the current location.
      LocationModel detectedLocation = LocationModel(
        name: 'Current location',
        country: '',
        latitude: position.latitude,
        longitude: position.longitude,
        timezone: 'auto',
        isCurrentLocation: true,
      );

      try {
        detectedLocation = await _reverseGeocodingService.resolveLocation(
          latitude: position.latitude,
          longitude: position.longitude,
        );
      } catch (_) {
        // Reverse geocoding failure must never block weather retrieval.
        detectedLocation = detectedLocation.copyWith(
          admin1: detectedLocation.coordinatesLabel,
        );
      }

      if (_disposed || token != _requestToken) return;

      _isDetectingLocation = false;
      await _activateAndFetch(
        detectedLocation,
        token: token,
        persistAsLast: true,
      );

      // If the fix came back coarse (>200 m), silently refine via high-accuracy
      // GPS and update only if the device is meaningfully farther away.
      if (position.accuracy > 200) {
        unawaited(
          _maybeRefineGps(
            token: token,
            initialLat: position.latitude,
            initialLon: position.longitude,
          ),
        );
      }
    } on LocationFailure catch (failure) {
      if (_disposed || token != _requestToken) return;
      _isDetectingLocation = false;
      _locationError = failure.message;
      _locationErrorState = failure.state;
      unawaited(refreshLocationStatus());

      // On startup only, keep lastCachedFallback available as an explicit
      // button/banner rather than silently displaying a searched city as GPS.
      if (isAutoStart) {
        _lastCachedFallback = await _cache.loadLastCached();
      }
      _notify();
    } catch (_) {
      if (_disposed || token != _requestToken) return;
      _isDetectingLocation = false;
      _locationError = 'Unable to detect your current location. '
          'Please search for a city manually.';
      _locationErrorState = LocationAccessState.unavailable;
      _notify();
    }
  }

  /// Selects a manually searched or saved location and fetches its weather.
  Future<void> selectLocation(
    LocationModel location, {
    bool persistAsLast = true,
    bool asCurrentGps = false,
  }) async {
    final token = ++_requestToken;
    _isDetectingLocation = false;
    _locationError = null;
    _locationErrorState = null;
    _weatherError = null;

    final target = location.copyWith(isCurrentLocation: asCurrentGps);
    await _activateAndFetch(
      target,
      token: token,
      persistAsLast: persistAsLast,
    );
  }

  /// Explicitly loads the last cached observation (for offline viewing when
  /// GPS is unavailable), clearly labeled as cached and NOT current GPS.
  void showLastCachedObservation() {
    final fallback = _lastCachedFallback;
    if (fallback == null) return;

    _requestToken++;
    _isDetectingLocation = false;
    _isLoadingWeather = false;
    _activeLocation = fallback.location.copyWith(isCurrentLocation: false);
    _activeWeather = fallback.weather;
    _activeWeatherSavedAt = fallback.savedAt;
    _isShowingCached = true;
    _locationError = null;
    _locationErrorState = null;
    _weatherError = null;
    _notify();
  }

  Future<void> _activateAndFetch(
    LocationModel location, {
    required int token,
    required bool persistAsLast,
  }) async {
    // Update displayed location immediately, independent of weather success.
    final changedPlace = _activeLocation == null ||
        !_activeLocation!.isSamePlace(location);
    _activeLocation = location;
    _weatherError = null;

    if (changedPlace) {
      _activeWeather = null;
      _activeWeatherSavedAt = null;
      _isShowingCached = false;
    }

    _isLoadingWeather = true;
    _notify();

    if (persistAsLast) {
      unawaited(_cache.saveLastLocation(location));
    }

    // Hydrate cache only for THIS exact location.
    final cachedForTarget = await _cache.loadForLocation(location);
    if (_disposed || token != _requestToken) return;

    if (cachedForTarget != null && _activeWeather == null) {
      _activeWeather = cachedForTarget.weather;
      _activeWeatherSavedAt = cachedForTarget.savedAt;
      _isShowingCached = true;
      _notify();
    }

    await _fetchWeatherForActive(location, token: token);
  }

  Future<void> refreshActiveWeather() async {
    final location = _activeLocation;
    if (location == null) {
      await useCurrentLocation();
      return;
    }

    final token = ++_requestToken;
    _isLoadingWeather = true;
    _weatherError = null;
    _notify();

    await _fetchWeatherForActive(location, token: token);
  }

  Future<void> _maybeRefineGps({
    required int token,
    required double initialLat,
    required double initialLon,
  }) async {
    final refined = await _locationService.refinePosition();
    if (_disposed || token != _requestToken || refined == null) return;

    final movedMeters = Geolocator.distanceBetween(
      initialLat,
      initialLon,
      refined.latitude,
      refined.longitude,
    );
    if (movedMeters < 250) return;

    LocationModel refinedLocation = LocationModel(
      name: _activeLocation?.name ?? 'Current location',
      country: _activeLocation?.country ?? '',
      admin1: _activeLocation?.admin1,
      latitude: refined.latitude,
      longitude: refined.longitude,
      timezone: 'auto',
      isCurrentLocation: true,
    );
    try {
      refinedLocation = await _reverseGeocodingService.resolveLocation(
        latitude: refined.latitude,
        longitude: refined.longitude,
      );
    } catch (_) {
      refinedLocation = refinedLocation.copyWith(
        admin1: refinedLocation.coordinatesLabel,
      );
    }

    if (_disposed || token != _requestToken) return;
    await _activateAndFetch(
      refinedLocation,
      token: token,
      persistAsLast: true,
    );
  }

  Future<void> _fetchWeatherForActive(
    LocationModel location, {
    required int token,
  }) async {
    // Launch air quality in parallel so both resolve in a single RTT,
    // without ever delaying the main weather render on AQI latency or failure.
    final aqiFuture = _airQualityService
        .getAirQuality(location)
        .then<AirQualityModel?>((value) => value, onError: (_) => null);

    try {
      final weather = await _weatherService.getWeather(location);
      if (_disposed || token != _requestToken) return;

      _activeWeather = weather;
      _activeWeatherSavedAt = weather.fetchedAt;
      _isShowingCached = false;
      _isOffline = false;
      _isLoadingWeather = false;
      _weatherError = null;
      _lastCachedFallback = CachedWeather(
        location: location,
        weather: weather,
        savedAt: weather.fetchedAt,
      );

      // Update saved place card immediately if this location is also saved.
      final savedIndex =
          _savedPlaces.indexWhere((p) => p.isSamePlace(location));
      if (savedIndex != -1) {
        final saved = _savedPlaces[savedIndex];
        _placeWeather[saved.cacheKey] = PlaceWeatherState(
          weather: weather,
          savedAt: weather.fetchedAt,
          isCached: false,
        );
      }

      _notify();
      unawaited(_cache.save(location, weather, setAsLastActive: true));

      final airQuality = await aqiFuture;
      if (_disposed || token != _requestToken || airQuality == null) return;

      final enriched = weather.copyWith(airQuality: airQuality);
      _activeWeather = enriched;
      _lastCachedFallback = CachedWeather(
        location: location,
        weather: enriched,
        savedAt: enriched.fetchedAt,
      );
      final updatedSavedIndex =
          _savedPlaces.indexWhere((p) => p.isSamePlace(location));
      if (updatedSavedIndex != -1) {
        final saved = _savedPlaces[updatedSavedIndex];
        _placeWeather[saved.cacheKey] = PlaceWeatherState(
          weather: enriched,
          savedAt: enriched.fetchedAt,
          isCached: false,
        );
      }
      _notify();
      unawaited(_cache.save(location, enriched, setAsLastActive: true));
    } on AppNetworkException catch (error) {
      if (_disposed || token != _requestToken) return;
      _isLoadingWeather = false;
      _isOffline = error.type == NetworkErrorType.offline ||
          error.type == NetworkErrorType.dns;
      _weatherError = error.message;
      _isShowingCached = _activeWeather != null;
      _notify();
    } catch (_) {
      if (_disposed || token != _requestToken) return;
      _isLoadingWeather = false;
      _weatherError = 'Unable to load weather right now. Please try again.';
      _isShowingCached = _activeWeather != null;
      _notify();
    }
  }

  /// Searches Open-Meteo geocoding with deduplication of identical in-flight
  /// queries.
  Future<List<LocationModel>> searchCities(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return [];
    if (_activeSearchQuery == trimmed.toLowerCase()) {
      return [];
    }

    _activeSearchQuery = trimmed.toLowerCase();
    try {
      return await _geocodingService.searchCity(trimmed);
    } finally {
      if (_activeSearchQuery == trimmed.toLowerCase()) {
        _activeSearchQuery = null;
      }
    }
  }

  // Saved Places
  bool isPlaceSaved(LocationModel location) {
    return _savedPlaces.any((place) => place.isSamePlace(location));
  }

  /// Adds a place to saved locations if not already present. Returns `false`
  /// if it was a duplicate.
  Future<bool> addSavedPlace(LocationModel location) async {
    final clean = location.copyWith(isCurrentLocation: false);
    if (isPlaceSaved(clean)) return false;

    _savedPlaces = [..._savedPlaces, clean];
    _placeWeather[clean.cacheKey] = const PlaceWeatherState(isLoading: true);
    _notify();

    await _cache.saveSavedPlaces(_savedPlaces);
    unawaited(_fetchWeatherForPlace(clean));
    return true;
  }

  Future<void> removeSavedPlace(LocationModel location) async {
    _savedPlaces =
        _savedPlaces.where((place) => !place.isSamePlace(location)).toList();
    _placeWeather.remove(location.cacheKey);
    _notify();

    await _cache.saveSavedPlaces(_savedPlaces);
  }

  Future<void> refreshSavedPlaces({bool force = false}) async {
    if (_savedPlaces.isEmpty || _isRefreshingPlaces) return;

    final now = DateTime.now();
    if (!force &&
        _lastPlacesRefreshAt != null &&
        now.difference(_lastPlacesRefreshAt!) < const Duration(minutes: 2)) {
      return;
    }

    _isRefreshingPlaces = true;
    _lastPlacesRefreshAt = now;
    _notify();

    try {
      const batchSize = 4;
      final snapshot = List<LocationModel>.from(_savedPlaces);
      for (int i = 0; i < snapshot.length; i += batchSize) {
        if (_disposed) break;
        final end =
            (i + batchSize < snapshot.length) ? i + batchSize : snapshot.length;
        await Future.wait(
          snapshot.sublist(i, end).map(_fetchWeatherForPlace),
        );
      }
    } finally {
      _isRefreshingPlaces = false;
      _notify();
    }
  }

  Future<void> _fetchWeatherForPlace(LocationModel place) async {
    final key = place.cacheKey;
    final current = _placeWeather[key] ?? const PlaceWeatherState();
    _placeWeather[key] = current.copyWith(isLoading: true, clearError: true);
    _notify();

    try {
      final weather = await _weatherService.getWeather(place);
      if (_disposed) return;

      _placeWeather[key] = PlaceWeatherState(
        weather: weather,
        savedAt: weather.fetchedAt,
        isLoading: false,
        isCached: false,
      );
      _notify();

      unawaited(_cache.save(place, weather, setAsLastActive: false));
    } on AppNetworkException catch (error) {
      if (_disposed) return;
      _placeWeather[key] = current.copyWith(
        isLoading: false,
        isCached: current.weather != null,
        errorMessage: error.message,
      );
      _notify();
    } catch (_) {
      if (_disposed) return;
      _placeWeather[key] = current.copyWith(
        isLoading: false,
        isCached: current.weather != null,
        errorMessage: 'Unable to update weather.',
      );
      _notify();
    }
  }

  // Settings
  Future<void> setTemperatureUnit(TemperatureUnit unit) async {
    if (_settings.temperatureUnit == unit) return;
    _settings = _settings.copyWith(temperatureUnit: unit);
    _notify();
    await _cache.saveSettings(_settings);
  }

  Future<void> setWindSpeedUnit(WindSpeedUnit unit) async {
    if (_settings.windSpeedUnit == unit) return;
    _settings = _settings.copyWith(windSpeedUnit: unit);
    _notify();
    await _cache.saveSettings(_settings);
  }

  Future<void> setUseGpsOnStartup(bool value) async {
    if (_settings.useGpsOnStartup == value) return;
    _settings = _settings.copyWith(useGpsOnStartup: value);
    _notify();
    await _cache.saveSettings(_settings);
  }

  Future<void> refreshLocationStatus() async {
    final snapshot = await _locationService.checkStatus();
    if (_disposed) return;
    if (_locationStatus.state == snapshot.state &&
        _locationStatus.serviceEnabled == snapshot.serviceEnabled &&
        _locationStatus.summary == snapshot.summary &&
        _locationStatus.detail == snapshot.detail) {
      return;
    }
    _locationStatus = snapshot;
    _notify();
  }

  Future<LocationStatusSnapshot> requestLocationPermission() async {
    final snapshot = await _locationService.requestPermission();
    if (_disposed) return snapshot;
    _locationStatus = snapshot;
    _notify();
    return snapshot;
  }

  Future<bool> openAppSettings() => _locationService.openAppSettings();

  Future<bool> openLocationSettings() =>
      _locationService.openLocationSettings();

  Future<void> clearOfflineCache() async {
    await _cache.clearWeatherCache();
    if (_disposed) return;

    _lastCachedFallback = null;
    if (_isShowingCached) {
      _activeWeather = null;
      _activeWeatherSavedAt = null;
      _isShowingCached = false;
    }

    for (final place in _savedPlaces) {
      final state = _placeWeather[place.cacheKey];
      if (state != null && state.isCached) {
        _placeWeather[place.cacheKey] = const PlaceWeatherState();
      }
    }
    _notify();
  }

  void _notify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _connectivitySubscription?.cancel();
    if (_ownsApiClient) {
      _apiClient.dispose();
    }
    super.dispose();
  }
}
