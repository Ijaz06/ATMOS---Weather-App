# 16 — Testing

ATMOS includes **4 test files** containing **30 automated tests** (`flutter test` output: `00:03 +30: All tests passed!`). All tests run offline using fakes and `MockClient`—no live network or GPS hardware is required.

---

## Test Suite Inventory

### 1. `test/models_and_units_test.dart` (286 lines — 9 tests)
Pure unit tests for models, unit conversions, formatting, and `WeatherCache` (using `SharedPreferences.setMockInitialValues({})`).
- **`LocationModel` (3 tests)**:
  - Parses valid JSON and checks `name`, `regionCountry`, `fullLabel`, `coordinatesLabel`.
  - Throws `FormatException` when coordinates are missing.
  - Checks `isSamePlace` returns `true` for London/Westminster (within 2.5 km) and `false` for London, UK vs London, Ontario.
- **`WeatherModel & AirQualityModel` (2 tests)**:
  - Parses a complete Open-Meteo sample payload + AQI payload, verifies all fields (`temperature`, `feelsLike`, `humidity`, `precipitation`, `windSpeed`, `windDirection`, `pressureMsl`, `cloudCover`, `isDay`, 7-day forecast, `sunrise`, `precipitationProbabilityMax`, `category`), and verifies lossless `toCacheJson()` → `fromCacheJson()` round-trip.
  - Rejects malformed payload (`{'current': {}}`) with `FormatException`.
- **`WeatherUnits` (2 tests)**:
  - Converts `0°C` → `32°`, `20°C` → `20.0°C`, `100 km/h` → `62.1 mph`, `243°` → `'WSW · 243°'`, `'2026-12-31T08:06'` → `'08:06'`, and verifies **negative-zero normalization** (`-0.04°C` → `'0.0°'`, `-0.4°C` rounded → `'0°'`, `-0.01 km/h` → `'0.0 km/h'`).
  - Checks relative `formatLastUpdated` (`'just now'`, `'15 mins ago'`, `'today, 09:05'`).
- **`WeatherCache` (2 tests)**:
  - Verifies cached weather is isolated per location (saving London returns `null` for Tokyo).
  - Verifies `clearWeatherCache()` clears weather snapshots while preserving saved places and settings.

### 2. `test/services_test.dart` (270 lines — 10 tests)
Uses `http/testing.dart`'s `MockClient` to test HTTP behavior without real requests.
- **`ApiClient` (5 tests)**:
  - Decodes UTF-8 responses cleanly (`'München'`).
  - Retries transient `503` and succeeds on attempt 2.
  - Does **not** retry `404` client errors (`attempts == 1`).
  - Converts `TimeoutException` into `AppNetworkException(timeout)` whose message does not leak `"TimeoutException"`.
  - Handles empty (`'   '`) and malformed (`'{broken'`) JSON responses.
- **Domain API Services (5 tests)**:
  - `WeatherService` sends `api.open-meteo.com/v1/forecast`, `forecast_days=7`, `models=best_match`, 5-decimal latitude (`51.50740`), `wind_direction_10m`, `sunrise`, and parses response.
  - `GeocodingService` returns `[]` when `"results"` key is omitted.
  - `ReverseGeocodingService` falls back from BigDataCloud `500` to Nominatim (`Mumbai`, `Maharashtra`, `India`, `isCurrentLocation: true`).
  - `ReverseGeocodingService` caches nearby lookups (`18.52041` and `18.52042`) in memory (`httpCalls == 1`).
  - `AirQualityService` returns `null` on HTTP `500` without throwing.

### 3. `test/atmos_controller_test.dart` (367 lines — 7 tests)
Uses local fake classes (`_FakeLocationService`, `_FakeReverseGeocodingService`, `_FakeWeatherService`, `_FakeAirQualityService`, `_FakeGeocodingService`, `_FakeConnectivityService`) injected into `AtmosController` with mocked `SharedPreferences`.
1. Updates GPS location (`Mumbai`) even when weather API fails with timeout.
2. Still fetches weather when reverse geocoding fails (`name == 'Current location'`, `temp == 9.0`).
3. Never displays a previously searched city (`Tokyo`) as current GPS when GPS is disabled; allows explicit viewing via `showLastCachedObservation()` with `isCurrentLocation == false`.
4. Switching to an uncached city (`Reykjavik`) clears previous city's weather (`Mumbai`) when offline.
5. Deduplicates saved places (`Berlin` added twice → length `1`) and persists settings (`°F`, `mph`, `useGpsOnStartup: false`).
6. Auto-refreshes when connectivity flips `false → true` and populates fresh weather.
7. Silently refines a coarse GPS fix (`accuracy: 850 m`) when the refined fix (`18 m`) is ~4.2 km away.

### 4. `test/widget_test.dart` (314 lines — 4 tests)
Injects test controller into `WeatherApp(controller: controller, autoInitialize: false)` with mocked `SharedPreferences` and `PackageInfo.setMockInitialValues(...)`.
1. **`displays dashboard metrics and updates units live via Settings`**: checks `London`, `CURRENT LOCATION`, `10.0°`, `70%`, `20.0 km/h`, `08:06`, `16:00`, `NEXT 7 DAYS`, `AIR QUALITY`, toggles both unit switches in Settings, scrolls to verify `ATMOS` & `Version 1.0.0 (1)`, returns to Home and verifies `50.0°` and `12.4 mph`.
2. **`Places screen adds and displays saved city`**: navigates to Places, taps `Add a place`, enters `Tokyo`, submits search, taps result `ListTile`, verifies `Tokyo` is saved. *(Note: this test uses explicit `tester.pump(duration)` calls instead of `pumpAndSettle()` because `_atmosphereController.repeat()` runs continuously.)*
3. **`shows actionable settings button when GPS permission deniedForever`**: verifies `LOCATION UNAVAILABLE`, `OPEN APP SETTINGS`, and `SEARCH A CITY` appear.
4. **`WeatherAtmosphere paints all weather codes safely`**: pumps codes `[0, 1, 2, 3, 45, 51, 61, 65, 71, 82, 95]` across evening (`18`) and night (`23`) hours at progress `0.2`.

---

## What the Tests Do NOT Verify
- Real Android/iOS GPS plugin channels (`Geolocator` hardware behavior, OS permission dialogs, cold-start satellite locks).
- Real network latency, TLS certificates, captive portals, or live DNS failures.
- Physical frame timing / jank / GPU rasterization (`--profile` DevTools required).
- Visual pixel regressions (no golden screenshot tests exist).
- `LocationService` internal timeout/fallback branches (since controller/widget tests replace `LocationService` with fakes).
- `PlacesScreen` swipe-to-dismiss (`Dismissible`) + Undo snackbar interaction, `clearOfflineCache()` UI action, or `HomeScreen` pull-to-refresh gesture.

---

## How to Run and Interpret Tests

```powershell
cd "C:\Users\amoha\Documents\VirtualWorks projects\virtualworks-app-development-task-4\weather_app"
flutter analyze
flutter test
```
- Run a single file: `flutter test test/services_test.dart`
- Verbose output: `flutter test --reporter expanded`
- Expected summary: `No issues found!` from `flutter analyze` and `All tests passed!` (`+30`) from `flutter test`.
- **Important tip**: Never use `tester.pumpAndSettle()` on `HomeScreen` with animations active—it will time out waiting for the infinite repeating `AnimationController`.
