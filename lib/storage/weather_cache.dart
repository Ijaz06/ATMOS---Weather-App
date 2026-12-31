import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/app_settings.dart';
import '../models/location_model.dart';
import '../models/weather_model.dart';

class CachedWeather {
  final LocationModel location;
  final WeatherModel weather;
  final DateTime savedAt;

  const CachedWeather({
    required this.location,
    required this.weather,
    required this.savedAt,
  });
}

class WeatherCache {
  static const String _legacyCacheKey = 'last_weather_data';
  static const String _cacheEntriesKey = 'weather_cache_entries_v2';
  static const String _lastLocationKey = 'last_active_location_v2';
  static const String _savedPlacesKey = 'saved_places_v2';
  static const String _settingsKey = 'app_settings_v2';
  static const int _maxCachedLocations = 25;

  SharedPreferences? _cachedPrefs;
  Map<String, dynamic>? _memoryEntries;

  Future<SharedPreferences> get _prefs async =>
      _cachedPrefs ??= await SharedPreferences.getInstance();

  /// Saves weather indexed by [location.cacheKey] and optionally records it
  /// as the last active location.
  Future<void> save(
    LocationModel location,
    WeatherModel weather, {
    bool setAsLastActive = true,
  }) async {
    final prefs = await _prefs;
    final entries = await _readAllEntries(prefs);
    final now = DateTime.now();

    entries[location.cacheKey] = {
      'location': location.toJson(),
      'weather': weather.toCacheJson(),
      'savedAt': now.toIso8601String(),
    };

    _pruneEntries(entries);
    _memoryEntries = entries;
    await prefs.setString(_cacheEntriesKey, jsonEncode(entries));

    if (setAsLastActive) {
      await saveLastLocation(location);
    }

    if (prefs.containsKey(_legacyCacheKey)) {
      await prefs.remove(_legacyCacheKey);
    }
  }

  /// Persists the most recently selected/detected location independently of
  /// weather success.
  Future<void> saveLastLocation(LocationModel location) async {
    final prefs = await _prefs;
    await prefs.setString(_lastLocationKey, jsonEncode(location.toJson()));
  }

  Future<LocationModel?> loadLastLocation() async {
    final prefs = await _prefs;
    final raw = prefs.getString(_lastLocationKey);
    if (raw != null) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          return LocationModel.fromJson(decoded);
        }
      } catch (_) {
        await prefs.remove(_lastLocationKey);
      }
    }

    final legacy = await _loadLegacy(prefs);
    return legacy?.location;
  }

  /// Loads cached weather for a specific [location], returning null if no entry
  /// matches that location. Never returns a different city's weather.
  Future<CachedWeather?> loadForLocation(LocationModel location) async {
    final prefs = await _prefs;
    final entries = await _readAllEntries(prefs);
    final rawEntry = entries[location.cacheKey];

    if (rawEntry is Map<String, dynamic>) {
      final parsed = _parseEntry(rawEntry);
      if (parsed != null) return parsed;
    }

    final legacy = await _loadLegacy(prefs);
    if (legacy != null && legacy.location.isSamePlace(location)) {
      return legacy;
    }

    return null;
  }

  /// Loads the most recently cached location + weather entry (used when
  /// explicitly showing the last saved observation offline).
  Future<CachedWeather?> loadLastCached() async {
    final prefs = await _prefs;
    final lastLocation = await loadLastLocation();
    if (lastLocation != null) {
      final exact = await loadForLocation(lastLocation);
      if (exact != null) return exact;
    }

    final entries = await _readAllEntries(prefs);
    CachedWeather? newest;
    for (final value in entries.values) {
      if (value is! Map<String, dynamic>) continue;
      final parsed = _parseEntry(value);
      if (parsed == null) continue;
      if (newest == null || parsed.savedAt.isAfter(newest.savedAt)) {
        newest = parsed;
      }
    }

    return newest ?? await _loadLegacy(prefs);
  }

  /// Loads cached weather map keyed by [LocationModel.cacheKey] for fast UI
  /// hydration on the Places screen.
  Future<Map<String, CachedWeather>> loadAllForPlaces(
    List<LocationModel> places,
  ) async {
    final prefs = await _prefs;
    final entries = await _readAllEntries(prefs);
    final result = <String, CachedWeather>{};

    for (final place in places) {
      final raw = entries[place.cacheKey];
      if (raw is Map<String, dynamic>) {
        final parsed = _parseEntry(raw);
        if (parsed != null) {
          result[place.cacheKey] = parsed;
        }
      }
    }
    return result;
  }

  Future<List<LocationModel>> loadSavedPlaces() async {
    final prefs = await _prefs;
    final raw = prefs.getString(_savedPlacesKey);
    if (raw == null || raw.isEmpty) return [];

    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];
      final places = <LocationModel>[];
      for (final item in decoded) {
        if (item is Map<String, dynamic>) {
          try {
            final loc = LocationModel.fromJson(item)
                .copyWith(isCurrentLocation: false);
            if (!places.any((existing) => existing.isSamePlace(loc))) {
              places.add(loc);
            }
          } catch (_) {
            // Skip individual malformed entry instead of wiping all places.
          }
        }
      }
      return places;
    } catch (_) {
      await prefs.remove(_savedPlacesKey);
      return [];
    }
  }

  Future<void> saveSavedPlaces(List<LocationModel> places) async {
    final prefs = await _prefs;
    final encoded = places
        .map((place) => place.copyWith(isCurrentLocation: false).toJson())
        .toList();
    await prefs.setString(_savedPlacesKey, jsonEncode(encoded));
  }

  Future<AppSettings> loadSettings() async {
    final prefs = await _prefs;
    final raw = prefs.getString(_settingsKey);
    if (raw == null || raw.isEmpty) return const AppSettings();

    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return AppSettings.fromJson(decoded);
      }
    } catch (_) {
      await prefs.remove(_settingsKey);
    }
    return const AppSettings();
  }

  Future<void> saveSettings(AppSettings settings) async {
    final prefs = await _prefs;
    await prefs.setString(_settingsKey, jsonEncode(settings.toJson()));
  }

  Future<void> clearWeatherCache() async {
    final prefs = await _prefs;
    _memoryEntries = <String, dynamic>{};
    await prefs.remove(_cacheEntriesKey);
    await prefs.remove(_legacyCacheKey);
  }

  Future<Map<String, dynamic>> _readAllEntries(SharedPreferences prefs) async {
    final cached = _memoryEntries;
    if (cached != null) return cached;

    final raw = prefs.getString(_cacheEntriesKey);
    if (raw == null || raw.isEmpty) {
      return _memoryEntries = <String, dynamic>{};
    }

    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return _memoryEntries = Map<String, dynamic>.from(decoded);
      }
    } catch (_) {
      await prefs.remove(_cacheEntriesKey);
    }
    return _memoryEntries = <String, dynamic>{};
  }

  void _pruneEntries(Map<String, dynamic> entries) {
    if (entries.length <= _maxCachedLocations) return;

    final sortedKeys = entries.keys.toList()
      ..sort((a, b) {
        final aDate = _extractSavedAt(entries[a]);
        final bDate = _extractSavedAt(entries[b]);
        return aDate.compareTo(bDate);
      });

    final removeCount = entries.length - _maxCachedLocations;
    for (int i = 0; i < removeCount; i++) {
      entries.remove(sortedKeys[i]);
    }
  }

  DateTime _extractSavedAt(Object? entry) {
    if (entry is Map<String, dynamic>) {
      final raw = entry['savedAt'];
      if (raw is String) {
        final parsed = DateTime.tryParse(raw);
        if (parsed != null) return parsed;
      }
    }
    return DateTime.fromMillisecondsSinceEpoch(0);
  }

  CachedWeather? _parseEntry(Map<String, dynamic> entry) {
    try {
      final locJson = entry['location'];
      final weatherJson = entry['weather'];
      if (locJson is! Map<String, dynamic> ||
          weatherJson is! Map<String, dynamic>) {
        return null;
      }
      final location = LocationModel.fromJson(locJson);
      final weather = WeatherModel.fromCacheJson(weatherJson);
      final rawSaved = entry['savedAt'];
      final savedAt = (rawSaved is String ? DateTime.tryParse(rawSaved) : null) ??
          weather.fetchedAt;
      return CachedWeather(
        location: location,
        weather: weather,
        savedAt: savedAt,
      );
    } catch (_) {
      return null;
    }
  }

  Future<CachedWeather?> _loadLegacy(SharedPreferences prefs) async {
    final raw = prefs.getString(_legacyCacheKey);
    if (raw == null || raw.isEmpty) return null;

    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        await prefs.remove(_legacyCacheKey);
        return null;
      }
      return _parseEntry(decoded);
    } catch (_) {
      await prefs.remove(_legacyCacheKey);
      return null;
    }
  }
}
