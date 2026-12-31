# 01 — Project Overview

## What ATMOS Does

**ATMOS** is a Flutter weather application designed around a minimal dark interface, translucent "liquid-glass" cards, vector iconography, and a real-time procedural atmospheric background. It detects the user's physical location via device GPS, resolves coordinates to a city/region/country name, fetches live weather, 7-day daily forecasts, and air quality data from free Open-Meteo APIs (no API keys required), and supports searching, saving, comparing, and switching between multiple cities worldwide.

The app also works offline using per-location caching backed by `SharedPreferences`, clearly labeling cached observations with timestamps and automatically refreshing when network connectivity returns.

---

## Primary Features (Verified in Source Code)

| Feature | Status | Key Source Files |
|---|---|---|
| Automatic GPS detection & permission handling | Implemented | `location_service.dart`, `atmos_controller.dart`, `home_screen.dart` |
| High-accuracy GPS with medium fallback & silent refinement | Implemented | `location_service.dart`, `atmos_controller.dart` |
| Dual-provider reverse geocoding (BigDataCloud + Nominatim) | Implemented | `reverse_geocoding_service.dart` |
| Live weather via Open-Meteo (`models=best_match`) | Implemented | `weather_service.dart`, `weather_model.dart` |
| 7-day daily forecast with highs, lows, icons & rain chance | Implemented | `weather_model.dart`, `forecast_strip.dart` |
| Sunrise & sunset display | Implemented | `weather_model.dart`, `sun_cycle_card.dart` |
| Open-Meteo Air Quality (US/EU AQI, PM2.5, PM10) | Implemented | `air_quality_service.dart`, `air_quality_model.dart`, `air_quality_card.dart` |
| City search bottom sheet with deduplication | Implemented | `geocoding_service.dart`, `city_search_sheet.dart` |
| Saved Places list with persistence, swipe-delete & Undo | Implemented | `places_screen.dart`, `weather_cache.dart` |
| Persistent unit & startup settings (`°C/°F`, `km/h/mph`, GPS on startup) | Implemented | `app_settings.dart`, `settings_screen.dart`, `units.dart` |
| Dynamic procedural weather atmosphere animations | Implemented | `weather_atmosphere.dart`, `weather_codes.dart` |
| Liquid-glass surfaces & floating navigation pill | Implemented | `liquid_glass.dart`, `floating_navigation.dart` |
| Per-location offline cache & automatic reconnect recovery | Implemented | `weather_cache.dart`, `connectivity_service.dart`, `atmos_controller.dart` |
| Dynamic app version & build number in Settings | Implemented | `settings_screen.dart` (`package_info_plus`) |
| Weather notifications / background alert scheduling | **Not implemented** | Explicitly reported as unavailable in `settings_screen.dart` |

---

## Overall Architecture

ATMOS uses a **lightweight layered MVVM-inspired architecture** built purely on Flutter's built-in reactive primitives (`ChangeNotifier` + `ListenableBuilder`) without external state-management packages such as Provider, Bloc, or Riverpod:

1. **Entry & Shell**: `lib/main.dart` configures dark system chrome, instantiates and owns a single `AtmosController` (via `AtmosController.standard()`), and renders `MainNavigationScreen`.
2. **State Controller Layer**: `lib/controllers/atmos_controller.dart` is the single source of truth holding active location, active weather, saved places, per-place weather states, settings, location permission snapshot, offline/loading flags, and error messages.
3. **Service Layer**: Stateless/scoped classes under `lib/services/` handle HTTP (`ApiClient` + platform client factory), Open-Meteo endpoints (`WeatherService`, `AirQualityService`, `GeocodingService`), reverse geocoding (`ReverseGeocodingService`), GPS/permissions (`LocationService`), and radio connectivity (`ConnectivityService`).
4. **Storage Layer**: `lib/storage/weather_cache.dart` wraps `SharedPreferences` with an in-memory map cache for weather snapshots, last active location, saved places, and user settings.
5. **Models & Utils Layer**: `lib/models/` defines immutable, strongly typed Dart classes with strict validation (`LocationModel`, `WeatherModel`, `DailyForecast`, `AirQualityModel`, `AppSettings`, `LocationStatusSnapshot`, `LocationFailure`). `lib/utils/` provides `WeatherUnits` and `WeatherCodes`.
6. **Presentation Layer**: `lib/screens/` contains the 3 tabs inside an `IndexedStack` (`HomeScreen`, `PlacesScreen`, `SettingsScreen`) hosted by `MainNavigationScreen`. `lib/widgets/` houses reusable UI building blocks (`WeatherAtmosphere`, `LiquidGlass`, `FloatingNavigation`, `CitySearchSheet`, `WeatherDetailsGrid`, `SunCycleCard`, `AirQualityCard`, `ForecastStrip`).

---

## Launch-to-Display Execution Flow

This is what actually happens from tapping the ATMOS icon until live weather renders on screen:

1. **`main()`** (`lib/main.dart:9`) calls `WidgetsFlutterBinding.ensureInitialized()`, applies transparent status bar and black navigation bar styling via `SystemChrome.setSystemUIOverlayStyle(...)`, and calls `runApp(const WeatherApp())`.
2. **`_WeatherAppState.initState()`** (`lib/main.dart:41`) creates `AtmosController.standard()` (creating one shared `ApiClient` injected into `WeatherService`, `AirQualityService`, `GeocodingService`, and `ReverseGeocodingService`) and calls `unawaited(_controller.initialize())` so the first frame paints immediately without blocking on I/O.
3. **`MainNavigationScreen`** builds an `IndexedStack` holding `HomeScreen`, `PlacesScreen`, and `SettingsScreen` wrapped in `TickerMode`, plus the `FloatingNavigation` pill overlaid at the bottom. `HomeScreen` immediately displays its initial frame (loading/empty state depending on init timing) and starts `_atmosphereController.repeat()` if animations are enabled.
4. **`AtmosController.initialize()`** (`lib/controllers/atmos_controller.dart:152`) executes 4 reads in parallel via `Future.wait`:
   - `_cache.loadSettings()`
   - `_cache.loadSavedPlaces()`
   - `_cache.loadLastCached()`
   - `_connectivityService.isOnline()`
   It then hydrates `_placeWeather` from `_cache.loadAllForPlaces(_savedPlaces)`, subscribes to `_connectivityService.onOnlineChanged`, sets `_isInitialized = true`, and notifies listeners.
5. **Startup permission check**: `unawaited(refreshLocationStatus())` checks device GPS and permission status in the background without blocking startup.
6. **Location decision**:
   - If `_settings.useGpsOnStartup == true` (default), it calls `useCurrentLocation(isAutoStart: true)`.
   - Otherwise, it loads `_cache.loadLastLocation()`; if one exists, it calls `selectLocation(...)`, or falls back to `useCurrentLocation(isAutoStart: true)`.
7. **GPS & Reverse Geocoding**:
   - `LocationService.detectCurrentPosition()` checks GPS service, checks/requests permission, and requests `LocationAccuracy.high` (Android GNSS + Wi-Fi/cell fusion, 10 s timeout) with medium-accuracy (6 s) and ≤30-minute last-known fallbacks.
   - `ReverseGeocodingService.resolveLocation()` queries BigDataCloud (fallback: Nominatim) to obtain city, region/state, and country. If reverse geocoding fails, weather fetching still proceeds with `"Current location"` and coordinates as subtitle.
8. **Immediate Location Update & Cache Hydration**:
   - `_activateAndFetch()` immediately updates `_activeLocation` (independent of whether weather succeeds!) and notifies listeners.
   - It checks `_cache.loadForLocation(location)` for that **exact** location; if found, it renders cached weather immediately labeled `CACHED · UPDATED ...` while live data fetches.
9. **Parallel Weather + Air Quality Fetch**:
   - `_fetchWeatherForActive()` starts `AirQualityService.getAirQuality(location)` and `WeatherService.getWeather(location)` concurrently.
   - As soon as Open-Meteo Forecast returns, `_activeWeather` updates, `_isLoadingWeather` becomes `false`, UI notifies and renders live weather (`LIVE · OBS HH:MM LOCAL`), and weather is persisted to `WeatherCache`.
   - When Open-Meteo Air Quality completes (if non-null), the controller calls `weather.copyWith(airQuality: airQuality)`, notifies again, and saves the enriched snapshot.
10. **Optional Background GPS Refinement**:
    - If the initial GPS `position.accuracy > 200` meters, `_maybeRefineGps()` silently runs `LocationService.refinePosition()`. Only if the refined position is ≥ 250 m away does it re-resolve the city name and refresh weather.

---

## How Major Components Work Together

- **Single Shared Controller**: `WeatherApp` creates one `AtmosController` and passes it explicitly via constructor parameters to `MainNavigationScreen`, which forwards it to `HomeScreen`, `PlacesScreen`, and `SettingsScreen` (and `HomeScreen` / `PlacesScreen` forward it to `showCitySearchSheet`). There are no hidden global singletons for app state.
- **Unidirectional Reactive Updates**: Screens mutate state exclusively through async methods on `AtmosController` (e.g., `selectLocation`, `addSavedPlace`, `setTemperatureUnit`). The controller mutates private fields and calls `_notify()`, which triggers `ListenableBuilder` widgets across `HomeScreen`, `PlacesScreen`, and `SettingsScreen`.
- **Canonical Internal Units**: All weather models store temperature in **Celsius** and wind speed in **km/h** internally. `WeatherUnits` converts values at render time according to `AppSettings`, so changing `°C/°F` or `km/h/mph` in Settings updates every screen instantaneously without making new API calls.
- **Non-Blocking Optional Features**: Reverse geocoding failures do not block weather loading; air quality failures do not block weather loading; cache read/write errors degrade cleanly to live or empty states.
