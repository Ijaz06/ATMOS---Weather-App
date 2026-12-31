# 04 — State Management

ATMOS uses Flutter's built-in **`ChangeNotifier` + `ListenableBuilder`** pattern centered on a single class: **`AtmosController`** (`lib/controllers/atmos_controller.dart`, 745 lines).

---

## Detailed Explanation of `lib/controllers/atmos_controller.dart`

### 1. Purpose
Owns all mutable application state, coordinates GPS detection, reverse geocoding, weather/AQI/geocoding requests, connectivity monitoring, saved-place persistence, settings persistence, and cache hydration.

### 2. Imports & Why Required
- `dart:async`: `StreamSubscription`, `Future.wait`, `unawaited`.
- `package:flutter/foundation.dart`: `ChangeNotifier` base class.
- `package:geolocator/geolocator.dart`: `Geolocator.distanceBetween(...)` inside `_maybeRefineGps`.
- `models/`: `air_quality_model.dart`, `app_settings.dart`, `location_model.dart`, `location_status.dart`, `weather_model.dart`.
- `services/`: all domain services (`air_quality_service`, `api_client`, `connectivity_service`, `geocoding_service`, `location_service`, `reverse_geocoding_service`, `weather_service`).
- `storage/weather_cache.dart`: persistent + in-memory cache layer.

### 3. Classes & Responsibilities
- **`PlaceWeatherState`** (immutable value class): represents one saved city's weather card state (`weather`, `savedAt`, `isLoading`, `isCached`, `errorMessage`, plus `copyWith(..., clearError: ...)`).
- **`AtmosController extends ChangeNotifier`**: single source of truth for the entire app.

### 4. Constructors & Dependency Injection
- Primary constructor `AtmosController({required ApiClient apiClient, ..., this._ownsApiClient = false})`: accepts optional fakes/overrides for every service and cache (used by tests).
- Factory `AtmosController.standard(...)`: instantiates **one shared `ApiClient`** and passes it to all 4 network services with `ownsApiClient: true` so `dispose()` closes the underlying HTTP client cleanly.

### 5. All State Variables

| Group | Field(s) | Purpose |
|---|---|---|
| Dependencies | `_apiClient`, `_weatherService`, `_airQualityService`, `_geocodingService`, `_reverseGeocodingService`, `_locationService`, `_connectivityService`, `_cache`, `_ownsApiClient` | Injected services & ownership flag |
| Settings & Permissions | `_settings` (`AppSettings`), `_locationStatus` (`LocationStatusSnapshot`) | Unit preferences, startup GPS toggle, live permission/GPS status |
| Active View | `_activeLocation`, `_activeWeather`, `_activeWeatherSavedAt`, `_lastCachedFallback` | Currently displayed city/weather and explicit offline fallback |
| Saved Places | `_savedPlaces` (`List<LocationModel>`), `_placeWeather` (`Map<String, PlaceWeatherState>`) | Persisted list + weather keyed by `location.cacheKey` |
| Lifecycle & Flags | `_isInitialized`, `_isDetectingLocation`, `_isLoadingWeather`, `_isShowingCached`, `_isOffline`, `_isRefreshingPlaces`, `_disposed` | Drives spinners, banners, guards, and safe async notifications |
| Errors & Dedup | `_locationError`, `_locationErrorState`, `_weatherError`, `_activeSearchQuery` | User-facing error strings, typed GPS state, search dedup |
| Concurrency & Throttles | `_requestToken` (`int`), `_lastAutoRefreshAt`, `_lastPlacesRefreshAt`, `_connectivitySubscription` | Cancels stale async writes, throttles auto-refreshes, avoids leaks |

Exposed read-only getters include `savedPlaces` returning `List.unmodifiable(_savedPlaces)` (prevents external mutation of controller state), `isBusy` (`_isDetectingLocation || _isLoadingWeather`), and `placeStateFor(LocationModel place)`.

### 6. Every Method — Internal Behavior

| Method | What It Does Internally | Called By |
|---|---|---|
| `initialize()` | Guards `if (_isInitialized) return;`. Uses `Future.wait` to load settings, saved places, last cached entry, and `isOnline()` in parallel. Hydrates `_placeWeather` from cache, subscribes to connectivity stream, sets `_isInitialized = true`, calls `_notify()`. Fires `unawaited(refreshLocationStatus())`. Calls `useCurrentLocation(isAutoStart: true)` if `useGpsOnStartup`, else restores `lastLocation`. | `_WeatherAppState.initState()`, tests |
| `_subscribeConnectivity()` | Cancels any prior subscription, listens to `_connectivityService.onOnlineChanged`. Tracks `wasOffline = _isOffline`, updates `_isOffline`, notifies, and triggers `_handleConnectivityRestored()` only on `false → true` transition. | `initialize()` |
| `_handleConnectivityRestored()` | Throttles auto-refresh to at most once every 10 seconds (`_lastAutoRefreshAt`). If `_activeLocation != null` and state is cached/errored/empty, calls `unawaited(refreshActiveWeather())`. | `_subscribeConnectivity()` |
| `useCurrentLocation({isAutoStart})` | Guards `if (_isDetectingLocation) return;`. Increments `_requestToken`, clears errors, sets `_isDetectingLocation = true`, notifies. Calls `_locationService.detectCurrentPosition()`, checks `_disposed \|\| token != _requestToken`, refreshes permission status. Creates fallback `LocationModel(name: 'Current location', isCurrentLocation: true)`, tries `_reverseGeocodingService.resolveLocation()`, falling back to `coordinatesLabel` as `admin1` on error. Calls `_activateAndFetch(...)`. If `position.accuracy > 200`, launches `unawaited(_maybeRefineGps(...))`. On `LocationFailure`, records message/state and refreshes `lastCachedFallback` on startup. | `initialize()`, Home GPS button, Places GPS card, retry buttons |
| `selectLocation(location, {persistAsLast, asCurrentGps})` | Increments `_requestToken`, cancels any GPS error/detecting flag, copies `isCurrentLocation: asCurrentGps`, calls `_activateAndFetch(...)`. | `HomeScreen._openSearch()`, `PlacesScreen._selectAndOpen()`, `initialize()` |
| `showLastCachedObservation()` | Increments `_requestToken`, loads `_lastCachedFallback` with `isCurrentLocation: false` and `_isShowingCached = true` so the user explicitly acknowledges it is saved (not current GPS). | `HomeScreen` fallback button |
| `_activateAndFetch(location, {token, persistAsLast})` | Computes `changedPlace` via `isSamePlace`. Sets `_activeLocation = location` **immediately** (independent of weather success). If `changedPlace`, clears `_activeWeather`, `_activeWeatherSavedAt`, and `_isShowingCached`. Sets `_isLoadingWeather = true`, notifies, persists last location asynchronously, checks `_cache.loadForLocation(location)` (exact match only!), hydrates cache if found and no weather loaded yet, then calls `_fetchWeatherForActive(...)`. | `useCurrentLocation`, `selectLocation`, `_maybeRefineGps` |
| `refreshActiveWeather()` | If `_activeLocation == null`, delegates to `useCurrentLocation()`. Else increments `_requestToken`, sets `_isLoadingWeather = true`, clears `_weatherError`, notifies, calls `_fetchWeatherForActive`. | Pull-to-refresh, Retry button, `_handleConnectivityRestored` |
| `_maybeRefineGps({token, initialLat, initialLon})` | Calls `_locationService.refinePosition()`. Aborts if disposed, stale token, or null. Computes `Geolocator.distanceBetween(...)`; aborts if `< 250 m`. Reverse-geocodes new position and calls `_activateAndFetch(...)`. | `useCurrentLocation` (when `accuracy > 200`) |
| `_fetchWeatherForActive(location, {token})` | **Starts AQI request immediately in parallel** (`aqiFuture` swallows errors to `null`). Awaits `_weatherService.getWeather(location)`. On success: discards if stale token/disposed, stores live weather, updates matching `_savedPlaces` card entry, notifies, persists to cache. Then awaits `aqiFuture`; if non-null and token still matches, enriches weather via `copyWith(airQuality: airQuality)`, re-finds matching saved place index safely, notifies, and re-saves enriched entry. On `AppNetworkException`: sets `_isLoadingWeather = false`, sets `_isOffline` for `offline`/`dns`, sets `_weatherError`, keeps `_isShowingCached = _activeWeather != null`. | `_activateAndFetch`, `refreshActiveWeather` |
| `searchCities(query)` | Trims query; returns `[]` if empty or identical to in-flight `_activeSearchQuery`. Sets `_activeSearchQuery = trimmed.toLowerCase()`, calls `_geocodingService.searchCity(trimmed)`, clears in `finally`. | `CitySearchSheet._performSearch` |
| `isPlaceSaved(location)` | Returns `_savedPlaces.any((p) => p.isSamePlace(location))`. | `HomeScreen`, `CitySearchSheet`, `addSavedPlace` |
| `addSavedPlace(location)` | Strips `isCurrentLocation`, rejects duplicates (returns `false`), appends immutably, sets loading `PlaceWeatherState`, notifies, persists saved list, launches `unawaited(_fetchWeatherForPlace(clean))`. | `HomeScreen`, `PlacesScreen` |
| `removeSavedPlace(location)` | Filters out matching places, removes `_placeWeather[location.cacheKey]`, notifies, persists updated list. | `HomeScreen`, `PlacesScreen` |
| `refreshSavedPlaces({force})` | Skips if empty or already refreshing. Throttles non-forced refreshes to once per 2 minutes (`_lastPlacesRefreshAt`). Fetches in **bounded parallel batches of 4** using `Future.wait`. | `MainNavigationScreen` tab switch, `PlacesScreen` pull-to-refresh |
| `_fetchWeatherForPlace(place)` | Marks card `isLoading`, calls `_weatherService.getWeather(place)`, updates live state + persists with `setAsLastActive: false` on success, or keeps existing cached weather + sets `errorMessage` on failure. | `addSavedPlace`, `refreshSavedPlaces` |
| `setTemperatureUnit` / `setWindSpeedUnit` / `setUseGpsOnStartup` | Early-return if value unchanged; immutably `copyWith` `_settings`, notify immediately (optimistic UI), persist asynchronously. | `SettingsScreen` |
| `refreshLocationStatus()` | Queries `_locationService.checkStatus()`. **Early-returns without notifying** if all 4 snapshot fields match the previous state. | `initialize`, `MainNavigationScreen` resume/tab switch, `useCurrentLocation`, `SettingsScreen` |
| `requestLocationPermission()` | Calls `_locationService.requestPermission()`, updates `_locationStatus`, notifies, returns snapshot. | `SettingsScreen` |
| `openAppSettings()` / `openLocationSettings()` | Delegates straight to `LocationService`. | `HomeScreen`, `SettingsScreen` |
| `clearOfflineCache()` | Calls `_cache.clearWeatherCache()`, clears `_lastCachedFallback`, clears active weather **only if** `_isShowingCached`, resets cached-only saved place cards, notifies. | `SettingsScreen` |
| `_notify()` | Calls `notifyListeners()` only if `!_disposed`. | Internally throughout |
| `dispose()` | Sets `_disposed = true`, cancels `_connectivitySubscription`, disposes `_apiClient` if `_ownsApiClient`, calls `super.dispose()`. | `_WeatherAppState.dispose()`, tests |

---

## How Widgets Receive Updates & Preserve State

- Every screen wraps its body in `ListenableBuilder(listenable: widget.controller, builder: (context, _) => ...)`.
- `MainNavigationScreen` keeps `HomeScreen`, `PlacesScreen`, and `SettingsScreen` alive inside an `IndexedStack`. Switching tabs never resets scroll position, search history, or loaded weather.
- `HomeScreen` keeps `_atmosphereController` inside `State` and wraps inactive tabs in `TickerMode(enabled: _selectedIndex == index)`.

---

## Stale-Response & Duplicate-Request Protection

ATMOS prevents race conditions using **monotonic request tokens** (`_requestToken`):

```dart
final token = ++_requestToken;
// ... await GPS or HTTP ...
if (_disposed || token != _requestToken) return;
```

Example: Suppose the user taps **GPS** (token `1`) and while GPS is resolving, taps **Search → Chennai** (token `2`). When token `1` finishes later, `1 != 2`, so token `1` is silently discarded and **cannot overwrite Chennai**.

Duplicate requests are additionally prevented by:
- `_isDetectingLocation` guard in `useCurrentLocation()`.
- `_inFlightPosition` shared future in `LocationService.detectCurrentPosition()`.
- `_activeSearchQuery` guard in `searchCities()` + `_lastCompletedQuery` guard in `CitySearchSheet`.
- `_isRefreshingPlaces` + 2-minute throttle in `refreshSavedPlaces()`.
- 10-second throttle in `_handleConnectivityRestored()`.

---

## State Transitions for Loading, Success, Cached, Offline & Error

```mermaid
stateDiagram-v2
    [*] --> Uninitialized
    Uninitialized --> DetectingGPS: initialize() [useGpsOnStartup=true]
    Uninitialized --> LoadingWeather: initialize() [lastLocation restored]

    DetectingGPS --> LocationUnavailable: LocationFailure
    DetectingGPS --> LoadingWeather: Position + (reverse geocode or coord fallback)

    LoadingWeather --> CachedWhileRefreshing: exact location cache hit
    CachedWhileRefreshing --> LiveWeather: Weather API 200
    CachedWhileRefreshing --> CachedWithError: Weather API failed
    LoadingWeather --> LiveWeather: Weather API 200
    LoadingWeather --> WeatherUnavailable: Weather API failed (no cache for location)

    LiveWeather --> LiveWeather: AQI merged / pull-to-refresh / GPS refined
    CachedWithError --> LoadingWeather: Retry / connectivity restored
    WeatherUnavailable --> LoadingWeather: Retry / connectivity restored
    LocationUnavailable --> DetectingGPS: Try GPS again
    LocationUnavailable --> LoadingWeather: Search city manually
    LocationUnavailable --> CachedExplicit: View saved weather button
```

---

## Potential Edge Cases in `AtmosController`

- **Active weather during `clearOfflineCache()`**: If the user clears the cache while viewing live weather, live weather remains visible; if viewing cached weather, it clears to `WEATHER UNAVAILABLE` until retried.
- **Same-place check on rapid GPS refinement**: `_activateAndFetch` checks `isSamePlace(location)` (2.5 km threshold). A refinement of 500 m updates `_activeLocation` and refetches live weather, keeping the old weather visible while the refined request runs (because `changedPlace == false`).
- **Missing saved-place cache check in `_fetchWeatherForPlace`**: Note that when `addSavedPlace` is called for a city already cached from an earlier search on Home, `_placeWeather[key]` is briefly set to `PlaceWeatherState(isLoading: true)` until the fresh HTTP call completes rather than immediately pre-hydrating from `WeatherCache`. (Not a bug, just a UX polish opportunity.)
