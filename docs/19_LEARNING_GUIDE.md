# 19 — Learning Guide: Teach Me ATMOS

A 12-stage roadmap tailored for a **3rd-year AI & Data Science student** transitioning from Python/ML scripts to production-structured Flutter engineering. Each stage points directly to real ATMOS files.

---

### Stage 1: Flutter Fundamentals Used in ATMOS
- **Concepts**: Widget tree, `StatelessWidget` vs `StatefulWidget`, `BuildContext`, `initState` / `didChangeDependencies` / `dispose`, `SafeArea`, `MediaQuery`, `Stack`, `Expanded`, `const` widgets.
- **Study**: `lib/main.dart`, `lib/screens/main_navigation_screen.dart`, `lib/widgets/sun_cycle_card.dart`.
- **Key methods**: `main()`, `_WeatherAppState.initState()`, `MainNavigationScreen.build()`.
- **You should be able to explain**: Why `WeatherApp` is a `StatefulWidget`, why `dispose()` must check `_ownsController`, and why `SafeArea` wraps screen content.
- **Exercise**: Change `MainNavigationScreen`'s initial `_selectedIndex` to `1` mentally and trace which lifecycle callbacks fire on launch.

### Stage 2: Dart Language Concepts in the Codebase
- **Concepts**: Sound null safety (`?`, `??`, `!`), `final` vs `const`, `late final`, `factory` constructors, named optional parameters, enums, `copyWith`, `==`/`hashCode`, `Future`/`async`/`await`, `Stream`, conditional imports.
- **Study**: `lib/models/location_model.dart`, `lib/models/app_settings.dart`, `lib/services/http_client_factory.dart`.
- **Key methods**: `LocationModel.fromJson`, `LocationModel.isSamePlace`, `AppSettings.copyWith`.
- **You should be able to explain**: Why `fromJson` uses `factory` instead of a regular constructor, and how conditional imports keep Web builds compiling when `dart:io` is unavailable.
- **Exercise**: Write a small pure Dart test (in scratch or `models_and_units_test.dart`) checking `LocationModel.fullLabel` when `admin1 == name` (e.g., `"Tokyo"`, `"Tokyo"`, `"Japan"`).

### Stage 3: Widget Composition & Reusable UI
- **Concepts**: Extracting small widgets, passing data down + callbacks up (`VoidCallback`, `ValueChanged<T>`), `SliverList.builder`, `Dismissible`, `showModalBottomSheet`.
- **Study**: `lib/widgets/liquid_glass.dart`, `lib/widgets/weather_details_grid.dart`, `lib/widgets/forecast_strip.dart`, `lib/widgets/city_search_sheet.dart`, `lib/screens/places_screen.dart`.
- **Key methods**: `WeatherDetailsGrid.build()`, `showCitySearchSheet()`, `PlacesScreen._removePlace()`.
- **You should be able to explain**: Why `showCitySearchSheet` returns `Future<LocationModel?>` instead of mutating `HomeScreen` directly.
- **Exercise**: Trace how adding a new metric card (e.g., UV index) would fit into `_MetricTileData` inside `weather_details_grid.dart`.

### Stage 4: State Management (`ChangeNotifier`)
- **Concepts**: Unidirectional data flow, single source of truth, `ChangeNotifier`, `ListenableBuilder`, `List.unmodifiable`, immutable snapshots, monotonic request tokens (`_requestToken`).
- **Study**: `lib/controllers/atmos_controller.dart`, `lib/screens/home_screen.dart`.
- **Key methods**: `initialize()`, `_activateAndFetch()`, `_fetchWeatherForActive()`, `setTemperatureUnit()`.
- **You should be able to explain**: How changing a switch in `SettingsScreen` updates temperatures in `HomeScreen` and `PlacesScreen` with zero API calls, and how `_requestToken` prevents stale race conditions.
- **Exercise**: Draw the exact timeline when a user taps GPS (takes 3s) and 0.5s later searches for London (takes 0.4s).

### Stage 5: REST API Integration & Resilient Networking
- **Concepts**: `Uri.replace(queryParameters:)`, UTF-8 byte decoding (`response.bodyBytes`), connection vs request timeouts, exponential backoff, retryable vs non-retryable HTTP status codes, typed exceptions.
- **Study**: `lib/services/api_client.dart`, `lib/services/weather_service.dart`, `lib/services/geocoding_service.dart`, `lib/services/air_quality_service.dart`, `lib/services/connectivity_service.dart`.
- **Key methods**: `ApiClient.getJson()`, `_classifyClientError()`, `WeatherService.getWeather()`, `AirQualityService.getAirQuality()`.
- **You should be able to explain**: Why `404` is never retried while `503` and `TimeoutException` are, and why `AirQualityService` returns `null` instead of throwing.
- **Exercise**: Paste the sample URL from `06_API_AND_NETWORKING.md` into a browser or curl and inspect every field returned by Open-Meteo.

### Stage 6: JSON Parsing & Strongly Typed Models
- **Concepts**: Defensive parsing (`is Map<String, dynamic>`, `is num && isFinite`), nullable optional fields, separating API schema (`temperature_2m`) from internal schema (`temperature`), canonical units.
- **Study**: `lib/models/weather_model.dart`, `lib/models/air_quality_model.dart`, `lib/utils/units.dart`, `lib/utils/weather_codes.dart`.
- **Key methods**: `WeatherModel.fromJson()`, `DailyForecast.fromJson()`, `WeatherUnits._normalizeZero()`.
- **You should be able to explain**: Why `WeatherModel` validates `value.isFinite` and why `-0.0°` happens in IEEE-754 floating point.
- **Exercise**: Trace what happens if Open-Meteo returns `null` for `apparent_temperature` vs `null` for `temperature_2m`.

### Stage 7: GPS, Permissions & Reverse Geocoding
- **Concepts**: Runtime permissions (`denied` vs `deniedForever`), hardware service enabled vs permission granted, progressive accuracy fallbacks, Haversine distance, dual-provider API fallback, in-memory coordinate caching.
- **Study**: `lib/services/location_service.dart`, `lib/services/reverse_geocoding_service.dart`, `android/app/src/main/AndroidManifest.xml`.
- **Key methods**: `_resolvePosition()`, `_tryLastKnown()`, `refinePosition()`, `ReverseGeocodingService.resolveLocation()`.
- **You should be able to explain**: The difference between `serviceDisabled`, `denied`, and `deniedForever`, and why `_tryLastKnown` enforces `maxAge` and `maxAccuracyMeters`.
- **Exercise**: Trace the exact city-resolution path when BigDataCloud returns HTTP 500 and Nominatim succeeds.

### Stage 8: Persistent Storage & Offline Caching
- **Concepts**: Key-value storage (`SharedPreferences`), cache keying strategy, pruning/bounding disk size, schema versioning (`_v2` keys + legacy migration), self-healing corrupted JSON recovery, in-memory read cache.
- **Study**: `lib/storage/weather_cache.dart`.
- **Key methods**: `save()`, `loadForLocation()`, `loadLastCached()`, `_pruneEntries()`, `clearWeatherCache()`.
- **You should be able to explain**: Why ATMOS stores weather under `weather_cache_entries_v2` keyed by `location.cacheKey` instead of one global weather blob.
- **Exercise**: Trace what happens if entry #26 is saved to `WeatherCache`.

### Stage 9: `CustomPainter` & Procedural Animations
- **Concepts**: `Canvas`, `Paint`, `Path`, `Shader` (`LinearGradient`, `RadialGradient`), `AnimationController`, `TickerProvider` (`SingleTickerProviderStateMixin`), `super(repaint: animation)`, `Float64List`/`Float32List`, `ui.PointMode`.
- **Study**: `lib/widgets/weather_atmosphere.dart`, `lib/widgets/liquid_glass.dart`, `lib/widgets/floating_navigation.dart`.
- **Key methods**: `_SkyBackdropPainter.paint()`, `AtmospherePainter.paint()`, `_drawRainfall()`, `_drawCloudLayers()`.
- **You should be able to explain**: Why passing `animation` to `super(repaint: animation)` avoids calling `Widget.build()` on every frame.
- **Exercise**: Read `_drawRainfall` and map the 4 floats per drop `(x1, y1, x2, y2)` onto screen coordinates for `windSpeed = 30 km/h`.

### Stage 10: Performance Optimization
- **Concepts**: UI thread vs Raster thread, `saveLayer` cost of `BackdropFilter`, `RepaintBoundary`, draw-call batching, GC allocation pressure, `Future.wait` concurrency, bounded batching, throttling, `TickerMode`.
- **Study**: `docs/14_PERFORMANCE_OPTIMIZATION.md`, `lib/widgets/weather_atmosphere.dart`, `lib/widgets/liquid_glass.dart`, `lib/controllers/atmos_controller.dart`.
- **You should be able to explain**: Why removing `blur: 8` from 8 scrolling cards dramatically reduces GPU work over an animated sky.
- **Exercise**: Run `flutter run --profile` on a phone and inspect DevTools Raster thread timings while scrolling Home in heavy rain vs clear sky.

### Stage 11: Testing & Debugging
- **Concepts**: Unit tests vs widget tests, dependency injection for fakes/mocks, `MockClient`, `SharedPreferences.setMockInitialValues`, `PackageInfo.setMockInitialValues`, why `pumpAndSettle()` hangs on infinite animations.
- **Study**: All 4 files in `test/`.
- **You should be able to explain**: How `test/atmos_controller_test.dart` tests GPS timeout and connectivity recovery without touching hardware or the internet.
- **Exercise**: Run `flutter test --reporter expanded` and trace how `Places screen adds and displays saved city` drives `showCitySearchSheet`.

### Stage 12: Clean Architecture & Production Readiness
- **Concepts**: Separation of concerns, dependency direction, honest UX (no fake data), platform manifests/entitlements, release signing, rate limits, technical debt triage.
- **Study**: `docs/03_ARCHITECTURE.md`, `docs/18_SECURITY_AND_LIMITATIONS.md`, `android/app/build.gradle.kts`.
- **You should be able to explain**: Why ATMOS rejects fake weather fallbacks and which exact steps remain before publishing to the Play Store.
