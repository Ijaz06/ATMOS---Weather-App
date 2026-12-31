# 02 — Complete Project Structure

ATMOS lives at:
`C:/Users/amoha/Documents/VirtualWorks projects/virtualworks-app-development-task-4/weather_app`

Build output and IDE caches (`build/`, `.dart_tool/`, `android/.gradle/`, `android/.kotlin/`, `*/ephemeral/`) are generated artifacts and excluded from the source tree below.

---

## Full Project Tree

```text
weather_app/
├── pubspec.yaml                       # Project metadata, SDK constraint, dependencies
├── pubspec.lock                       # Exact pinned dependency versions resolved by pub
├── analysis_options.yaml              # Dart analyzer & flutter_lints rules
├── README.md                          # Default Flutter starter README (not updated for ATMOS)
├── weather_app.iml                    # IntelliJ/Android Studio module metadata
├── .metadata                          # Flutter tool migration/channel metadata
├── .gitignore                         # Git ignore rules
├── .flutter-plugins-dependencies      # Generated plugin dependency manifest for build tools
├── .idea/                             # Android Studio / IntelliJ workspace files
│   ├── modules.xml
│   ├── workspace.xml
│   ├── libraries/ (Dart_SDK.xml, KotlinJavaRuntime.xml)
│   └── runConfigurations/main_dart.xml
├── lib/                               # All Dart application source code (32 files)
│   ├── main.dart                      # Entry point, system UI style, WeatherApp root widget
│   ├── controllers/
│   │   └── atmos_controller.dart      # Central ChangeNotifier state & orchestration controller
│   ├── models/
│   │   ├── air_quality_model.dart     # AQI indices, PM2.5, PM10 & category logic
│   │   ├── app_settings.dart          # TemperatureUnit, WindSpeedUnit, AppSettings
│   │   ├── location_model.dart        # Coordinates, labels, Haversine deduplication, JSON
│   │   ├── location_status.dart       # Permission/service state enum, snapshot, LocationFailure
│   │   └── weather_model.dart         # WeatherModel & DailyForecast models + JSON validation
│   ├── screens/
│   │   ├── main_navigation_screen.dart# Root Scaffold, IndexedStack, TickerMode, FloatingNavigation
│   │   ├── home_screen.dart           # Main weather dashboard, GPS/search bar, empty/error states
│   │   ├── places_screen.dart         # Saved cities manager, live cards, swipe delete, GPS card
│   │   └── settings_screen.dart       # Units, startup GPS, permission card, cache clear, About
│   ├── services/
│   │   ├── api_client.dart            # Shared HTTP GET client, timeouts, retries, error mapping
│   │   ├── http_client_factory.dart   # Conditional import facade for platform HttpClient
│   │   ├── http_client_factory_io.dart# IOClient(HttpClient()..connectionTimeout) for IO platforms
│   │   ├── http_client_factory_stub.dart# Fallback http.Client() for web/non-IO targets
│   │   ├── weather_service.dart       # Open-Meteo Forecast API client
│   │   ├── air_quality_service.dart   # Open-Meteo Air Quality API client
│   │   ├── geocoding_service.dart     # Open-Meteo Geocoding search API client
│   │   ├── reverse_geocoding_service.dart # BigDataCloud (primary) + Nominatim (fallback)
│   │   ├── location_service.dart      # Geolocator wrapper, timeouts, accuracy, fallbacks
│   │   └── connectivity_service.dart  # connectivity_plus stream & online check wrapper
│   ├── storage/
│   │   └── weather_cache.dart         # SharedPreferences + in-memory cache persistence layer
│   ├── utils/
│   │   ├── units.dart                 # Unit conversions, formatting, -0.0 fix, timestamps
│   │   └── weather_codes.dart         # WMO weather code map, AtmosphereCategory, icons
│   └── widgets/
│       ├── weather_atmosphere.dart    # Two-layer CustomPainter atmospheric backdrop
│       ├── liquid_glass.dart          # Reusable translucent specular surface widget
│       ├── floating_navigation.dart   # Blurred floating bottom navigation pill
│       ├── city_search_sheet.dart     # Modal bottom sheet for city search & adding places
│       ├── weather_details_grid.dart  # 2-column metrics grid (feels like, humidity, wind, etc.)
│       ├── sun_cycle_card.dart        # Sunrise & sunset card
│       ├── air_quality_card.dart      # AQI score, scale, category, PM2.5, PM10 card
│       └── forecast_strip.dart        # Horizontal 7-day forecast strip
├── test/                              # Automated test suites (4 files, 30 tests total)
│   ├── models_and_units_test.dart     # Unit tests for models, units & WeatherCache
│   ├── services_test.dart             # Unit tests for ApiClient & domain API services
│   ├── atmos_controller_test.dart     # Unit tests for controller state, GPS, cache, recovery
│   └── widget_test.dart               # Widget tests for dashboard, unit switching, Places, sky
├── android/                           # Android host project (Kotlin + Gradle KTS)
│   ├── build.gradle.kts / settings.gradle.kts / gradle.properties
│   ├── gradlew / gradlew.bat / gradle/wrapper/*
│   ├── local.properties / .gitignore / weather_app_android.iml
│   └── app/
│       ├── build.gradle.kts           # applicationId com.example.weather_app, Java 17
│       └── src/
│           ├── main/AndroidManifest.xml # INTERNET, ACCESS_NETWORK_STATE, FINE/COARSE LOCATION, ATMOS
│           ├── main/kotlin/com/example/weather_app/MainActivity.kt
│           ├── main/java/io/flutter/plugins/GeneratedPluginRegistrant.java
│           ├── main/res/**            # Launch drawables, mipmap icons, light/dark styles.xml
│           ├── debug/AndroidManifest.xml
│           └── profile/AndroidManifest.xml
├── ios/                               # iOS host project (partially configured for ATMOS)
│   └── Runner/Info.plist              # CFBundleDisplayName=ATMOS + NSLocationWhenInUseUsageDescription
├── macos/                             # Default Flutter macOS template (not customized)
├── windows/                           # Default Flutter Windows template (not customized)
├── linux/                             # Default Flutter Linux template (not customized)
└── web/                               # Default Flutter Web template (not customized)
```

---

## Detailed File & Folder Inventory

### Root Configuration Files

| Path | Purpose & Contents | Dependencies / Consumers | Classification |
|---|---|---|---|
| `pubspec.yaml` | Declares package name (`weather_app`), version (`1.0.0+1`), Dart SDK (`^3.14.4`), 7 direct runtime packages (`material_ui`, `cupertino_icons`, `http`, `shared_preferences`, `geolocator`, `package_info_plus`, `connectivity_plus`), and `flutter_lints`. | Used by `flutter pub get`, compiler, Gradle, and IDEs. | **Essential** |
| `pubspec.lock` | Locks exact resolved package versions and SHA-256 hashes (e.g., `material_ui 1.14.0`, `geolocator 14.2.0`). | Ensures reproducible builds across machines. | **Essential** |
| `analysis_options.yaml` | Includes `package:flutter_lints/flutter.yaml` and excludes build/platform folders from Dart analysis. | Read by `flutter analyze` and IDE analyzer. | **Essential** (quality) |
| `README.md` | Generic Flutter boilerplate instructions; does not describe ATMOS architecture. | None (human readers only). | Optional |
| `.metadata` | Records Flutter template revision/channel info used by `flutter upgrade`. | Flutter CLI tooling. | Optional / generated |
| `.gitignore` | Prevents committing build artifacts, IDE temp files, etc. | Git. | Optional (repo hygiene) |
| `.flutter-plugins-dependencies` | Auto-generated JSON listing plugin paths per platform. | Flutter Gradle/Xcode/CMake build tools. | Generated / essential for builds |
| `.idea/`, `weather_app.iml` | IntelliJ / Android Studio project files. | IDE only. | Optional |

### `lib/` Application Files (All 32 Files)

| Path | Lines | Purpose | Depended On By | Essential? |
|---|---:|---|---|---|
| `lib/main.dart` | 77 | Entry point; configures system UI overlay; creates & disposes `AtmosController`; mounts `MaterialApp` → `MainNavigationScreen`. | App launcher, `test/widget_test.dart`. | **Essential** |
| `lib/controllers/atmos_controller.dart` | 745 | Single `ChangeNotifier` managing active location/weather, saved places, settings, GPS status, connectivity, search dedup, caching. | `main.dart`, all 4 screens, `city_search_sheet.dart`, `atmos_controller_test.dart`, `widget_test.dart`. | **Essential** |
| `lib/models/location_model.dart` | 182 | Immutable place representation (`name`, `country`, `admin1`, `latitude`, `longitude`, `timezone`, `isCurrentLocation`), `cacheKey`, Haversine `isSamePlace`, JSON parsing. | `atmos_controller`, `weather_cache`, `geocoding_service`, `reverse_geocoding_service`, `weather_service`, `air_quality_service`, screens & `city_search_sheet`. | **Essential** |
| `lib/models/weather_model.dart` | 393 | `WeatherModel` and `DailyForecast` models, strict Open-Meteo `fromJson`, cache round-trip (`toCacheJson`/`fromCacheJson`), `localHour()`. | `atmos_controller`, `weather_service`, `weather_cache`, `home_screen`, `places_screen`, `weather_details_grid`, `sun_cycle_card`, `forecast_strip`. | **Essential** |
| `lib/models/air_quality_model.dart` | 102 | `AirQualityModel` (`europeanAqi`, `usAqi`, `pm25`, `pm10`, `observedAt`), `category` classification, JSON/cache parsing. | `air_quality_service`, `weather_model`, `atmos_controller`, `air_quality_card`. | Optional feature (essential for AQI) |
| `lib/models/app_settings.dart` | 60 | `TemperatureUnit`, `WindSpeedUnit`, immutable `AppSettings` with `copyWith` & JSON serialization. | `atmos_controller`, `weather_cache`, `units`, `settings_screen`, `weather_details_grid`, `forecast_strip`. | **Essential** |
| `lib/models/location_status.dart` | 47 | `LocationAccessState` enum, `LocationStatusSnapshot` helper flags, typed `LocationFailure` exception. | `location_service`, `atmos_controller`, `home_screen`, `settings_screen`. | **Essential** |
| `lib/services/api_client.dart` | 199 | Shared HTTP GET client with configurable connection/request timeouts, retry backoff, UTF-8 decoding, and `AppNetworkException` taxonomy. | `atmos_controller`, all 4 API services, `city_search_sheet`, `services_test`. | **Essential** |
| `lib/services/http_client_factory.dart` | 12 | Conditional export/facade routing IO platforms vs web/stub for `HttpClient.connectionTimeout` and `SocketException`. | `api_client.dart`. | **Essential** |
| `lib/services/http_client_factory_io.dart` | 13 | Uses `dart:io` `HttpClient` wrapped in `IOClient` to enforce true TCP `connectionTimeout` and detect `SocketException`. | `http_client_factory.dart` (mobile/desktop). | **Essential** (IO) |
| `lib/services/http_client_factory_stub.dart` | 9 | Fallback `http.Client()` and `false` socket check for non-`dart:io` environments (e.g., Web). | `http_client_factory.dart` (Web). | **Essential** (Web compile safety) |
| `lib/services/weather_service.dart` | 51 | Queries `https://api.open-meteo.com/v1/forecast` (`models=best_match`, 7 days, 5-decimal coords) and returns `WeatherModel`. | `atmos_controller`, `services_test`, `atmos_controller_test`, `widget_test`. | **Essential** |
| `lib/services/air_quality_service.dart` | 43 | Queries `https://air-quality-api.open-meteo.com/v1/air-quality`; returns `null` on error so AQI never blocks weather. | `atmos_controller`, `services_test`, `atmos_controller_test`, `widget_test`. | Optional feature |
| `lib/services/geocoding_service.dart` | 58 | Queries `https://geocoding-api.open-meteo.com/v1/search` (`count=10`, English JSON) and returns `List<LocationModel>`. | `atmos_controller`, `services_test`, `atmos_controller_test`, `widget_test`. | **Essential** |
| `lib/services/reverse_geocoding_service.dart` | 178 | Resolves coordinates via BigDataCloud (primary) → Nominatim (fallback, `zoom=12`), with 32-entry in-memory ~100 m cache. | `atmos_controller`, `services_test`, `atmos_controller_test`, `widget_test`. | **Essential** |
| `lib/services/location_service.dart` | 328 | Wraps `geolocator` for status/permission checks, deduped high-accuracy GPS (`AndroidSettings`), medium fallback, age-gated `lastKnown`, `refinePosition()`, settings openers. | `atmos_controller`, `atmos_controller_test`, `widget_test`. | **Essential** |
| `lib/services/connectivity_service.dart` | 33 | Wraps `connectivity_plus` into `Stream<bool> onOnlineChanged` and `Future<bool> isOnline()`. | `atmos_controller`, `atmos_controller_test`, `widget_test`. | **Essential** (offline recovery) |
| `lib/storage/weather_cache.dart` | 306 | Persistent `SharedPreferences` storage + in-memory cache map for weather snapshots (max 25, LRU-like prune by `savedAt`), last location, saved places, settings, legacy key migration. | `atmos_controller`, `models_and_units_test`, `atmos_controller_test`, `widget_test`. | **Essential** |
| `lib/utils/units.dart` | 162 | Pure static formatters/converters (`°C/°F`, `km/h/mph`, `-0.0` normalization, compass bearing, clock time, relative update time, day labels). | `home_screen`, `places_screen`, `weather_details_grid`, `sun_cycle_card`, `forecast_strip`, `models_and_units_test`. | **Essential** |
| `lib/utils/weather_codes.dart` | 193 | Maps 28 WMO weather codes to description, vector `IconData` (day/night variant for codes 0 & 1), and `AtmosphereCategory`. | `home_screen`, `places_screen`, `forecast_strip`, `weather_atmosphere`. | **Essential** |
| `lib/screens/main_navigation_screen.dart` | 109 | Hosts `IndexedStack` with `TickerMode`, `WidgetsBindingObserver` for resume permission refresh, and `FloatingNavigation`. | `main.dart`. | **Essential** |
| `lib/screens/home_screen.dart` | 818 | Main weather dashboard: top bar (GPS/city/search), atmosphere backdrop, hero temperature (`FittedBox`), status banner, metrics, sun cycle, AQI, 7-day forecast, empty/unavailable states. | `main_navigation_screen.dart`. | **Essential** |
| `lib/screens/places_screen.dart` | 559 | Saved locations management: add place card, GPS card, lazy `SliverList.builder` of saved cards with swipe-delete + Undo, pull-to-refresh. | `main_navigation_screen.dart`. | **Essential** |
| `lib/screens/settings_screen.dart` | 461 | Measurements (`°C/°F`, `km/h/mph`), startup GPS toggle, live location status/action card, honest unavailable notifications card, clear cache, About ATMOS (`PackageInfo`). | `main_navigation_screen.dart`. | **Essential** |
| `lib/widgets/weather_atmosphere.dart` | 589 | Two-layer `CustomPainter` (`_SkyBackdropPainter` static + `AtmospherePainter` animated), precomputed `Float64List` seeds, cached shaders, batched `drawRawPoints`. | `home_screen.dart`, `widget_test.dart`. | **Essential** (signature UI) |
| `lib/widgets/liquid_glass.dart` | 70 | Reusable translucent glass card (`blur = 0` default for zero-jank scrolling; optional `BackdropFilter` when `blur > 0`). | `home_screen`, `places_screen`, `settings_screen`, `city_search_sheet`, `weather_details_grid`, `sun_cycle_card`, `air_quality_card`, `forecast_strip`. | **Essential** (design system) |
| `lib/widgets/floating_navigation.dart` | 131 | Blurred floating bottom nav pill (`sigma: 12`, cached `ImageFilter`, `RepaintBoundary`, `Semantics`, `AnimatedContainer`/`AnimatedScale`/`AnimatedSize`). | `main_navigation_screen.dart`. | **Essential** |
| `lib/widgets/city_search_sheet.dart` | 405 | Reusable modal bottom sheet for searching cities (both Home switch and Places add), deduped queries, error/retry UI, `Material`-wrapped `ListView`. | `home_screen.dart`, `places_screen.dart`. | **Essential** |
| `lib/widgets/weather_details_grid.dart` | 185 | 2-column grid displaying Feels Like, Humidity, Wind (+ direction), Precipitation (+ rain chance), and optional Pressure & Cloud Cover. | `home_screen.dart`. | **Essential** |
| `lib/widgets/sun_cycle_card.dart` | 120 | Side-by-side Sunrise & Sunset card using `WeatherUnits.formatIsoClockTime`. | `home_screen.dart`. | **Essential** |
| `lib/widgets/air_quality_card.dart` | 170 | Displays primary AQI (`usAqi ?? europeanAqi`), category, scale label, PM2.5, PM10, or honest unavailable card. | `home_screen.dart`. | Optional feature UI |
| `lib/widgets/forecast_strip.dart` | 161 | Horizontal `RepaintBoundary`-isolated `ListView.separated` showing daily highs, lows, icons, and precipitation probabilities. | `home_screen.dart`. | **Essential** |

### `test/` Files (All 4 Files)

| Path | Lines | Purpose | Essential? |
|---|---:|---|---|
| `test/models_and_units_test.dart` | 286 | Tests `LocationModel`, `WeatherModel`, `AirQualityModel`, `WeatherUnits`, and `WeatherCache`. | **Essential** (CI/regression) |
| `test/services_test.dart` | 270 | Tests `ApiClient`, `WeatherService`, `GeocodingService`, `ReverseGeocodingService` (fallback + cache), and `AirQualityService`. | **Essential** |
| `test/atmos_controller_test.dart` | 367 | Tests controller flows using fakes: GPS vs weather independence, reverse-geocoding failure tolerance, no stale city as GPS, city switching, saved place dedup, connectivity recovery, coarse GPS refinement. | **Essential** |
| `test/widget_test.dart` | 314 | Widget tests: full Home dashboard, live unit switching via Settings, adding city via Places search sheet, `deniedForever` UI, painting 11 weather codes in `WeatherAtmosphere`. | **Essential** |

### Platform Directories

| Directory | Status in ATMOS |
|---|---|
| `android/` | **Actively configured**: `AndroidManifest.xml` declares `INTERNET`, `ACCESS_NETWORK_STATE`, `ACCESS_FINE_LOCATION`, `ACCESS_COARSE_LOCATION`, and label `ATMOS`. `build.gradle.kts` uses Java 17 / Kotlin JVM 17 and default `applicationId = "com.example.weather_app"`. |
| `ios/` | **Partially configured**: `Info.plist` sets `CFBundleDisplayName` to `ATMOS` and includes `NSLocationWhenInUseUsageDescription`. Not compiled/tested on macOS here. |
| `macos/` | **Template only**: Default Flutter scaffold. `DebugProfile.entitlements` lacks `com.apple.security.network.client` and `Info.plist` has no location description. |
| `windows/`, `linux/`, `web/` | **Template only**: Default Flutter scaffolds; `http_client_factory_stub.dart` exists to keep non-IO compilation safe. |
