# 08 — Local Storage and Caching

ATMOS persists data using **`shared_preferences`** wrapped by a single class: **`WeatherCache`** (`lib/storage/weather_cache.dart`, 306 lines).

---

## Detailed Explanation of `lib/storage/weather_cache.dart`

### 1. Purpose
Manages all local persistence (weather cache per city, last active location, saved places, user settings, and legacy cache migration) while keeping an in-memory copy of decoded weather entries for fast lookups.

### 2. Imports
- `dart:convert`: `jsonEncode`, `jsonDecode`.
- `package:shared_preferences/shared_preferences.dart`: key-value disk persistence.
- `../models/app_settings.dart`, `../models/location_model.dart`, `../models/weather_model.dart`.

### 3. Storage Keys & Constants

| Constant | Key String | What It Stores |
|---|---|---|
| `_legacyCacheKey` | `'last_weather_data'` | Pre-v2 single-location cache (read for migration, removed on next save) |
| `_cacheEntriesKey` | `'weather_cache_entries_v2'` | JSON map `{ cacheKey: { location, weather, savedAt } }` |
| `_lastLocationKey` | `'last_active_location_v2'` | Most recently active `LocationModel` JSON |
| `_savedPlacesKey` | `'saved_places_v2'` | JSON array of saved `LocationModel`s (`isCurrentLocation: false`) |
| `_settingsKey` | `'app_settings_v2'` | `AppSettings` JSON (`temperatureUnit`, `windSpeedUnit`, `useGpsOnStartup`) |
| `_maxCachedLocations` | `25` | Maximum weather entries retained before pruning oldest by `savedAt` |

### 4. In-Memory Cache Architecture
- `_cachedPrefs` (`SharedPreferences?`): caches the `SharedPreferences.getInstance()` future result so repeated reads/writes skip platform channel lookup overhead.
- `_memoryEntries` (`Map<String, dynamic>?`): holds the decoded `weather_cache_entries_v2` map after the first read. Subsequent `loadForLocation`, `loadAllForPlaces`, and `save` calls avoid re-running `jsonDecode` on the entire 25-city cache blob on the UI thread.
- `clearWeatherCache()` resets `_memoryEntries = <String, dynamic>{}` and deletes `_cacheEntriesKey` and `_legacyCacheKey` from disk **without touching saved places or settings**.

### 5. All Classes & Methods

- **`CachedWeather`**: immutable wrapper holding `location`, `weather`, and `savedAt`.
- **`save(location, weather, {setAsLastActive = true})`**: inserts/overwrites entry at `entries[location.cacheKey]`, calls `_pruneEntries(entries)`, updates `_memoryEntries`, writes full JSON string to `_cacheEntriesKey`, optionally calls `saveLastLocation(location)`, and removes `_legacyCacheKey` if present.
- **`saveLastLocation(location)` / `loadLastLocation()`**: stores/loads the last active location independently of weather success (falls back to legacy entry's location if v2 key absent).
- **`loadForLocation(location)`**: looks up `entries[location.cacheKey]` strictly; falls back to legacy entry **only if** `legacy.location.isSamePlace(location)`. **Never returns weather for a different city.**
- **`loadLastCached()`**: tries exact match for `loadLastLocation()` first; otherwise scans all entries and returns the one with the newest `savedAt`; finally falls back to legacy.
- **`loadAllForPlaces(places)`**: returns `Map<String, CachedWeather>` keyed by `place.cacheKey` for instant Places hydration.
- **`loadSavedPlaces()` / `saveSavedPlaces(places)`**: deduplicates via `isSamePlace`, strips `isCurrentLocation`, and skips individual malformed items instead of wiping the whole list.
- **`loadSettings()` / `saveSettings(settings)`**: reads/writes `AppSettings` JSON, returning `const AppSettings()` on missing or corrupted data.
- **`_pruneEntries(entries)`**: sorts keys by `_extractSavedAt` ascending and removes oldest entries until `length <= 25`.
- **`_parseEntry(entry)`**: safely validates and converts raw maps into `CachedWeather`, returning `null` on any parse error.

---

## Cache Expiration & Freshness Policy

**Important factual note**: ATMOS does **not** enforce a TTL/expiration timer that deletes cached weather entries. Instead:
- Every saved snapshot retains its `savedAt` timestamp (plus `weather.fetchedAt` and `weather.observedTimeLocal`).
- Cached entries are always clearly labeled `CACHED · UPDATED <relative time>` (e.g., `15 mins ago`, `today, 09:05`, or `31 Dec, 09:05`).
- ATMOS always attempts a live fetch when online; cache is used purely for immediate hydration while loading and as an offline fallback when requests fail.
- Entries are evicted only when total cached locations exceed `25` or when the user taps **Clear offline cache** in Settings.

---

## Corrupted Cache Handling

| Corrupted Key | Recovery Behavior |
|---|---|
| `weather_cache_entries_v2` (invalid JSON / non-Map) | Removed from `SharedPreferences`; resets `_memoryEntries` to `{}` |
| Single entry inside `weather_cache_entries_v2` | `_parseEntry` returns `null`; other cities remain intact |
| `last_active_location_v2` | Key removed; returns `null` (or legacy location) |
| `saved_places_v2` (invalid JSON / non-List) | Key removed; returns `[]` |
| Single item inside `saved_places_v2` | Item skipped silently; valid saved places remain intact |
| `app_settings_v2` | Key removed; returns default `const AppSettings()` |
| `last_weather_data` (legacy) | Key removed on parse failure |

---

## What Happens When Opened Without Internet

1. `initialize()` loads `settings`, `savedPlaces`, `lastCachedFallback`, and `_placeWeather` (from disk cache) immediately, and detects `_isOffline = true`.
2. Saved places display their cached temperatures with `"Cached <time>"` labels.
3. **If `useGpsOnStartup == true`**:
   - GPS itself works without internet (hardware GNSS)!
   - If GPS succeeds, reverse geocoding fails (no network) → city name becomes `"Current location"` with coordinates subtitle.
   - If that exact coordinate is cached, cached weather appears with an offline banner and retry button; otherwise `WEATHER UNAVAILABLE` is shown while keeping the detected coordinates visible.
   - If GPS fails too, `LOCATION UNAVAILABLE` appears with a **"View saved weather: \<City\>"** button that explicitly calls `showLastCachedObservation()` (marking `isCurrentLocation: false` so it is never confused with live GPS).
4. **If `useGpsOnStartup == false`**:
   - Restores `lastLocation`, hydrates its cached weather immediately (if present), tries HTTP (which fails), and leaves cached weather on screen with the offline banner + Retry button.
