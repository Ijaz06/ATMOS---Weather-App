# 06 — Weather API and Networking

ATMOS uses a centralized HTTP client (`ApiClient`) shared across four stateless API services. All weather, geocoding, and air quality data comes from **Open-Meteo** (free, no API key required). Reverse geocoding uses BigDataCloud with Nominatim fallback (documented in [05_LOCATION_SYSTEM.md](05_LOCATION_SYSTEM.md)).

---

## 1. Platform HTTP Client Factory

Three small files use Dart conditional imports to get true TCP connection timeouts on IO platforms while remaining compilable on Web:

- **`lib/services/http_client_factory.dart` (12 lines)**:
  ```dart
  import 'http_client_factory_stub.dart'
      if (dart.library.io) 'http_client_factory_io.dart' as impl;
  ```
  Exposes `createHttpClient({required Duration connectionTimeout})` and `isSocketException(Object error)`.
- **`lib/services/http_client_factory_io.dart` (13 lines)**: Used on Android, iOS, macOS, Windows, Linux. Creates `HttpClient()..connectionTimeout = connectionTimeout` wrapped in `IOClient`, and checks `error is SocketException`.
- **`lib/services/http_client_factory_stub.dart` (9 lines)**: Used on Web/non-IO targets. Returns default `http.Client()` and `false` for socket checks.

---

## 2. Detailed Explanation of `lib/services/api_client.dart` (199 lines)

### Classes & Types
- **`NetworkErrorType`** enum: `timeout`, `offline`, `dns`, `server`, `client`, `malformedResponse`, `emptyResponse`.
- **`AppNetworkException implements Exception`**: holds `type`, user-facing `message`, optional HTTP `statusCode`, and `isRetryable` (`true` for `timeout`, `offline`, `server`, `dns`; `false` for `client`, `malformedResponse`, `emptyResponse`).
- **`ApiClient`**:
  - Defaults: `connectionTimeout = 6s`, `requestTimeout = 10s`, `maxRetries = 1`, `retryBaseDelay = 450ms`.
  - `_ownsClient`: `true` when `ApiClient` constructed its own client; `dispose()` closes `_client` only if owned (so injected `MockClient`s in tests are safely handled).

### `getJson(Uri uri, {headers, timeout, retries})` — Step by Step
1. Loops `attempt` from `0` to `effectiveRetries` inclusive.
2. Executes `_client.get(uri, headers: {'Accept': 'application/json', ...?headers}).timeout(effectiveTimeout)`.
3. **HTTP 2xx**:
   - Decodes bytes explicitly with **`utf8.decode(response.bodyBytes).trim()`** (prevents mojibake for city names like `München` when servers omit `charset=utf-8`).
   - Throws `emptyResponse` if empty string.
   - Calls `jsonDecode(body)` inside `try/on FormatException` → throws `malformedResponse` if invalid JSON or if root is not a `Map<String, dynamic>`.
4. **HTTP 429 or 5xx**: creates retryable `AppNetworkException(type: NetworkErrorType.server, statusCode: statusCode)`.
5. **Other non-2xx (e.g., 400, 404)**: throws non-retryable `AppNetworkException(type: NetworkErrorType.client)` immediately.
6. **Exception mapping**:
   - `AppNetworkException`: rethrows immediately if `!error.isRetryable` or on final attempt.
   - `TimeoutException`: maps to `NetworkErrorType.timeout` (*"Connection timed out. Check your network and try again."*).
   - `http.ClientException`: `_classifyClientError` inspects lowercased message for DNS phrases (`failed host lookup`, `name resolution`, `no address associated`) → `dns`, otherwise `offline`.
   - `SocketException` (via `isSocketException`): `_classifySocketError` distinguishes `dns` vs `offline`.
   - Any other error → `AppNetworkException(type: NetworkErrorType.client)`.
7. **Exponential backoff**: before retrying (`attempt < effectiveRetries`), awaits `retryBaseDelay * (1 << attempt)` (450 ms, then 900 ms if retries=2).

---

## 3. Domain API Services

### `lib/services/weather_service.dart` (51 lines)
- **Endpoint**: `https://api.open-meteo.com/v1/forecast`
- **Timeout / Retries**: Uses `ApiClient` defaults (`10s` request, `6s` connect, `1` retry).
- **Sample request URL** (constructed from `location`):
  ```text
  https://api.open-meteo.com/v1/forecast?latitude=51.50740&longitude=-0.12780&current=temperature_2m,relative_humidity_2m,apparent_temperature,is_day,precipitation,weather_code,wind_speed_10m,wind_direction_10m,pressure_msl,cloud_cover&daily=weather_code,temperature_2m_max,temperature_2m_min,sunrise,sunset,precipitation_probability_max&forecast_days=7&models=best_match&timezone=auto&wind_speed_unit=kmh&temperature_unit=celsius
  ```
- **Why 5 decimals & `models=best_match`**: `toStringAsFixed(5)` gives ~1.1 m precision; `models=best_match` explicitly selects Open-Meteo's best available weather model for the coordinate.
- **Canonical units**: Always requests `temperature_unit=celsius` and `wind_speed_unit=kmh`; UI converts units locally.
- **API-level errors**: Checks `if (data['error'] == true)` and surfaces `data['reason']` as `AppNetworkException(server)`.
- **Parsing**: Delegates strictly to `WeatherModel.fromJson(data, fetchedAt: DateTime.now())`, converting any `FormatException` to `AppNetworkException(malformedResponse)`.

**Simplified Forecast Response Structure**:
```json
{
  "utc_offset_seconds": 0,
  "timezone": "Europe/London",
  "current": {
    "time": "2026-12-31T08:30",
    "interval": 900,
    "temperature_2m": 5.3,
    "apparent_temperature": 1.0,
    "relative_humidity_2m": 78,
    "is_day": 1,
    "precipitation": 0.0,
    "weather_code": 2,
    "wind_speed_10m": 16.6,
    "wind_direction_10m": 243,
    "pressure_msl": 994.6,
    "cloud_cover": 59
  },
  "daily": {
    "time": ["2026-12-31", "... 6 more days ..."],
    "weather_code": [51, "..."],
    "temperature_2m_max": [7.4, "..."],
    "temperature_2m_min": [4.2, "..."],
    "sunrise": ["2026-12-31T08:06", "..."],
    "sunset": ["2026-12-31T16:00", "..."],
    "precipitation_probability_max": [26, "..."]
  }
}
```

### `lib/services/geocoding_service.dart` (58 lines)
- **Endpoint**: `https://geocoding-api.open-meteo.com/v1/search`
- **Timeout / Retries**: `10s`, `1` retry.
- **Sample request URL**:
  ```text
  https://geocoding-api.open-meteo.com/v1/search?name=London&count=10&language=en&format=json
  ```
- **No-results quirk**: Open-Meteo omits the `"results"` key entirely when nothing matches; the service returns `[]` cleanly when `results == null || results is! List`.
- **Resilience**: Loops over `results` with per-item `try/catch` so one malformed entry does not discard valid cities. Forces `isCurrentLocation: false`.

### `lib/services/air_quality_service.dart` (43 lines)
- **Endpoint**: `https://air-quality-api.open-meteo.com/v1/air-quality`
- **Timeout / Retries**: `9s`, `1` retry.
- **Sample request URL**:
  ```text
  https://air-quality-api.open-meteo.com/v1/air-quality?latitude=51.5074&longitude=-0.1278&current=european_aqi,us_aqi,pm10,pm2_5&timezone=auto
  ```
- **Simplified Response**:
  ```json
  {
    "current": {
      "time": "2026-12-31T08:00",
      "european_aqi": 34,
      "us_aqi": 27,
      "pm10": 9.5,
      "pm2_5": 4.5
    }
  }
  ```
- **Graceful degradation**: Returns `null` on `data['error'] == true`, empty data (`!model.hasAnyData`), or any thrown exception so AQI failure never blocks weather display.

### `lib/services/connectivity_service.dart` (33 lines)
- Wraps `connectivity_plus`'s `Connectivity`.
- `onOnlineChanged`: maps `List<ConnectivityResult>` via `results.any((r) => r != ConnectivityResult.none)` and calls `.distinct()`.
- `isOnline()`: checks current radio status; defaults to `true` on plugin failure so requests are never falsely blocked.
- *Important nuance*: Radio connectivity (Wi-Fi connected) does **not** guarantee internet reachability (e.g., captive portal). ATMOS treats actual HTTP failures as authoritative.

---

## Parallel Request Execution

1. **Active Weather + AQI**: `_fetchWeatherForActive` starts `aqiFuture` before awaiting `_weatherService.getWeather(location)`. Both TCP requests execute concurrently; weather renders as soon as Forecast completes, and AQI merges via `copyWith` whenever it finishes.
2. **Saved Places Batch Refresh**: `refreshSavedPlaces` processes cities in batches of `4` via `Future.wait`, avoiding both slow sequential loading and excessive burst traffic.

---

## Note on Coordinate Precision

`WeatherService` rounds coordinates to 5 decimals (`~1.1 m`), while `AirQualityService` uses 4 decimals (`~11 m`). Both are far finer than Open-Meteo's underlying weather/air-quality grid resolutions.

## End-to-End JSON → Screen Transformation

`HTTP bytes` → `utf8.decode` → `jsonDecode` → `Map<String, dynamic>` → `WeatherModel.fromJson` (validating required types, converting JSON arrays into `List<DailyForecast>`) → stored on `AtmosController._activeWeather` → `_notify()` → `ListenableBuilder` triggers `HomeScreen.build` → `WeatherUnits` formats values into `Text` widgets.
