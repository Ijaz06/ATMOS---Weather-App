# 05 — Location Detection System

ATMOS separates GPS acquisition from name lookup across two dedicated services:
- `lib/services/location_service.dart` (328 lines) — device GPS, permissions, accuracy tiers, timeouts, fallbacks, and OS settings launchers.
- `lib/services/reverse_geocoding_service.dart` (178 lines) — converting latitude/longitude into city, state/region, and country names.

---

## Android & iOS Platform Configuration

- **`android/app/src/main/AndroidManifest.xml`**:
  - `android.permission.ACCESS_FINE_LOCATION` (precise GNSS/Wi-Fi fusion)
  - `android.permission.ACCESS_COARSE_LOCATION` (approximate cell/Wi-Fi location)
  - `android.permission.INTERNET` and `android.permission.ACCESS_NETWORK_STATE`
- **`ios/Runner/Info.plist`**:
  - `NSLocationWhenInUseUsageDescription`: *"ATMOS uses your location to show live local weather conditions and forecasts."*
- **macOS/Windows/Linux**: Not customized with location usage descriptions or entitlements (see [18_SECURITY_AND_LIMITATIONS.md](18_SECURITY_AND_LIMITATIONS.md)).

---

## Detailed Explanation of `lib/services/location_service.dart` (328 lines)

### 1. Purpose
Safely wraps `geolocator` so callers receive either a validated `Position`, a `LocationStatusSnapshot` for UI display, or a typed `LocationFailure` with clear human-readable recovery instructions.

### 2. Imports & Why Required
- `dart:async`: `Future`, `TimeoutException`.
- `package:flutter/foundation.dart`: `kIsWeb`, `defaultTargetPlatform`, `TargetPlatform` (to apply `AndroidSettings` only on Android).
- `package:geolocator/geolocator.dart`: platform location & permission APIs.
- `../models/location_status.dart`: `LocationAccessState`, `LocationStatusSnapshot`, `LocationFailure`.

### 3. Constants & Fields
- `highAccuracyTimeout` (default `10s`): timeout for primary `LocationAccuracy.high` fix.
- `fallbackAccuracyTimeout` (default `6s`): timeout for secondary `LocationAccuracy.medium` indoor fallback.
- `freshLastKnownMaxAge = Duration(minutes: 2)`: maximum age allowed by `getFreshLastKnownPosition()`.
- `freshLastKnownMaxAccuracyMeters = 500`: maximum uncertainty allowed by `getFreshLastKnownPosition()`.
- `fallbackLastKnownMaxAge = Duration(minutes: 30)`: absolute ceiling for timeout-fallback cached fixes so yesterday's city is never reported as today's location.
- `_inFlightPosition` (`Future<Position>?`): deduplicates concurrent GPS requests.

### 4. Methods — Step by Step

| Method | Internal Behavior |
|---|---|
| `checkStatus()` | Calls `Geolocator.isLocationServiceEnabled()`. If false → `serviceDisabled`. Else calls `Geolocator.checkPermission()` and maps via `_snapshotFromPermission`. Any plugin error → `unavailable`. |
| `requestPermission()` | Checks GPS service first. If `denied`, calls `Geolocator.requestPermission()` once. Returns mapped snapshot. |
| `getFreshLastKnownPosition()` | Calls `_tryLastKnown(maxAge: 2 min, maxAccuracyMeters: 500)`. *(Note: exposed on `LocationService`, currently available as a helper and not directly invoked by `AtmosController.useCurrentLocation`, which requests a live fix first.)* |
| `detectCurrentPosition({requestPermissionIfDenied = true})` | If `_inFlightPosition != null`, returns the existing in-flight `Future<Position>`. Otherwise invokes `_resolvePosition(...)`, stores it until completion, and clears in `finally`. |
| `_resolvePosition(...)` | **1.** Check `isLocationServiceEnabled()` → throw `LocationFailure(serviceDisabled)` if off.<br>**2.** Check permission; if `denied` and `requestPermissionIfDenied`, call `requestPermission()`.<br>**3.** If still `denied` → throw `LocationFailure(denied)`. If `deniedForever` → throw `LocationFailure(deniedForever)`.<br>**4.** Primary fix: `getCurrentPosition` with `LocationAccuracy.high` (`10s`).<br>**5.** On `TimeoutException`: try secondary `LocationAccuracy.medium` (`6s`). If that fails, try `_tryLastKnown(maxAge: 30 min)`. If still null → throw `LocationFailure(unavailable)`.<br>**6.** On other exceptions: try `_tryLastKnown(maxAge: 30 min)` or throw `LocationFailure(unavailable)`. |
| `refinePosition()` | Silent non-blocking refinement attempt used when an initial fix has `accuracy > 200 m`. Verifies service enabled and permission already granted (never prompts!), requests `LocationAccuracy.high`, returns `null` on any failure. |
| `_buildSettings({accuracy, timeLimit})` | Returns `AndroidSettings(accuracy: accuracy, distanceFilter: 0, timeLimit: timeLimit)` on Android (non-web), or generic `LocationSettings` elsewhere. |
| `_tryLastKnown({maxAge, maxAccuracyMeters})` | Calls `Geolocator.getLastKnownPosition()`. Rejects if `null`, if `!age.isNegative && age > maxAge`, or if `maxAccuracyMeters != null && position.accuracy > 0 && position.accuracy > maxAccuracyMeters`. |
| `openAppSettings()` / `openLocationSettings()` | Wraps `Geolocator.openAppSettings()` / `openLocationSettings()` safely returning `false` on unsupported platforms. |
| `_snapshotFromPermission(permission, {serviceEnabled})` | Maps `always`/`whileInUse` → `granted`, `denied` → `denied`, `deniedForever` → `deniedForever`, `unableToDetermine` → `unavailable`. |

---

## Detailed Explanation of `lib/services/reverse_geocoding_service.dart` (178 lines)

### 1. Purpose
Turns GPS coordinates `(latitude, longitude)` into a `LocationModel` containing city (`name`), state/region (`admin1`), and normalized country (`country`), marked `isCurrentLocation: true`.

### 2. Imports & Fields
- Imports `../models/location_model.dart` and `api_client.dart`.
- `_countryAliases`: normalizes verbose official country names from BigDataCloud (e.g., `"United Kingdom of Great Britain and Northern Ireland"` → `"United Kingdom"`, `"United States of America"` → `"United States"`, `"Czechia"` → `"Czech Republic"`).
- `_apiClient`: shared `ApiClient` instance (when constructed via `AtmosController.standard()`).
- `_memoryCache` (`Map<String, LocationModel>`): max 32 entries (oldest key evicted when `length > 32`), keyed by `'${lat.toStringAsFixed(3)}_${lon.toStringAsFixed(3)}'` (~100 m grid).

### 3. Resolution Pipeline (`resolveLocation`)
1. Check `_memoryCache[key]`. On hit, return cached `LocationModel` updated with the exact incoming `latitude`/`longitude`.
2. **Primary provider — BigDataCloud** (`_fromBigDataCloud`):
   - Endpoint: `https://api.bigdatacloud.net/data/reverse-geocode-client`
   - Query params: `latitude` (5 decimals), `longitude` (5 decimals), `localityLanguage=en`
   - Timeout: `7s`, retries: `1`
   - Field precedence for `name`: `city` → `locality` → `principalSubdivision`.
   - `admin1`: `principalSubdivision` (omitted if case-insensitively equal to `name`).
   - `country`: `_countryAliases[countryName] ?? countryName`.
3. **Fallback provider — OpenStreetMap Nominatim** (`_fromNominatim`):
   - Endpoint: `https://nominatim.openstreetmap.org/reverse`
   - Query params: `lat` (5 decimals), `lon` (5 decimals), `format=jsonv2`, `zoom=12`, `accept-language=en`
   - Header: `User-Agent: ATMOSWeatherApp/1.0 (flutter-weather-client)` (required by Nominatim usage policy)
   - Timeout: `8s`, retries: `0` (respects rate limits)
   - Field precedence for `name`: `city` → `town` → `village` → `municipality` → `county` → `state_district`.
   - `admin1`: `state` → `region` (omitted if equal to `name`).
4. Stores resolved model in `_memoryCache` and returns it. If both fail, throws `AppNetworkException` to `AtmosController`, which falls back to `"Current location"` + formatted coordinates so **weather retrieval is never blocked**.

---

## Complete GPS-to-Dashboard Sequence Diagram

```mermaid
sequenceDiagram
    actor User
    participant Home as HomeScreen
    participant Ctrl as AtmosController
    participant Loc as LocationService
    participant Geo as ReverseGeocodingService
    participant Cache as WeatherCache
    participant W as WeatherService
    participant A as AirQualityService

    User->>Home: Tap GPS Icon
    Home->>Ctrl: useCurrentLocation()
    Ctrl->>Ctrl: token = ++_requestToken, _isDetectingLocation = true
    Ctrl-->>Home: notify (spinner in top bar)

    Ctrl->>Loc: detectCurrentPosition(requestPermissionIfDenied: true)
    Loc->>Loc: isLocationServiceEnabled() & check/requestPermission()
    Loc->>Loc: getCurrentPosition(high, 10s) [fallback: medium 6s → lastKnown ≤30m]
    Loc-->>Ctrl: Position(lat, lon, accuracy)

    Ctrl->>Geo: resolveLocation(lat, lon)
    alt Cache hit (~100 m)
        Geo-->>Ctrl: cached LocationModel
    else Primary succeeds
        Geo->>Geo: GET BigDataCloud (7s, retry 1)
        Geo-->>Ctrl: LocationModel(city, admin1, country, isCurrentLocation: true)
    else Primary fails
        Geo->>Geo: GET Nominatim zoom=12 (8s, retry 0)
        Geo-->>Ctrl: LocationModel or exception → fallback "Current location"
    end

    Ctrl->>Ctrl: _activeLocation = detectedLocation (independent of weather!)
    Ctrl-->>Home: notify (city displayed immediately)
    Ctrl->>Cache: loadForLocation(detectedLocation)
    opt Exact location cached
        Cache-->>Ctrl: CachedWeather
        Ctrl-->>Home: notify (show cached + banner while refreshing)
    end

    par Parallel Requests
        Ctrl->>W: getWeather(detectedLocation)
        Ctrl->>A: getAirQuality(detectedLocation)
    end

    W-->>Ctrl: WeatherModel (7-day + current)
    Ctrl-->>Home: notify (live weather rendered)
    Ctrl->>Cache: save(location, weather)

    A-->>Ctrl: AirQualityModel? (non-blocking)
    opt AQI non-null & token matches
        Ctrl->>Ctrl: weather.copyWith(airQuality: aqi)
        Ctrl-->>Home: notify (AQI card updated)
        Ctrl->>Cache: save(location, enriched)
    end

    opt Initial position.accuracy > 200 m
        Ctrl->>Loc: refinePosition()
        alt Moved ≥ 250 m
            Ctrl->>Geo: resolveLocation(refinedLat, refinedLon)
            Ctrl->>W: getWeather(refinedLocation)
            Ctrl-->>Home: notify (refined city & weather)
        end
    end
```

---

## Edge Cases & Limitations

- **Stale timestamp check**: `_tryLastKnown` checks `age.isNegative == false && age > maxAge` so minor clock skews returning a slightly negative age do not discard a position.
- **No manual `getFreshLastKnownPosition()` fast-start call**: Although `getFreshLastKnownPosition()` is implemented on `LocationService`, `AtmosController` currently always requests a fresh fix via `detectCurrentPosition()` first (prioritizing accuracy over showing a potentially stale city).
- **Reverse geocoding cache eviction**: Uses FIFO insertion order (`_memoryCache.keys.first`) rather than strict LRU; with a 32-entry cap this is lightweight and negligible.
- **Mock/emulator coordinates**: On emulators without a mock location set, `getCurrentPosition` times out and surfaces `GPS timed out...` with a manual city search button.
