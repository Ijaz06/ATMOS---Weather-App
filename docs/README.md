# ATMOS — Technical Documentation & Developer Guide

Welcome to the complete technical documentation for **ATMOS**, a Flutter weather application located at `weather_app/` (`C:/Users/amoha/Documents/VirtualWorks projects/virtualworks-app-development-task-4/weather_app`).

Every statement, file path, line count, class name, method name, query parameter, code snippet, and limitation in this documentation is derived directly from the actual source code on disk—no application code was modified to produce these guides.

> **Version & Environment Baseline**
> - App package name: `weather_app` (display label: `ATMOS` on Android and iOS; app title `ATMOS` in `lib/main.dart`)
> - App version (`pubspec.yaml`): `1.0.0+1`
> - Flutter SDK: `3.50.4` (stable channel, revision `fd84ba6db8`)
> - Dart SDK: `3.14.4` (`sdk: ^3.14.4` in `pubspec.yaml`)
> - UI framework package: `material_ui: ^1.1.0` (resolved `1.14.0`) — preserved instead of direct `package:flutter/material.dart` imports
> - Source footprint: **32 Dart files under `lib/`** and **4 Dart test files under `test/`**

---

## Recommended Reading Order

If you are learning ATMOS from the ground up, read the docs in this sequence:

| # | Document | Focus |
|---|---|---|
| 1 | [01_PROJECT_OVERVIEW.md](01_PROJECT_OVERVIEW.md) | What ATMOS does, features, launch-to-display flow, and high-level collaboration |
| 2 | [02_PROJECT_STRUCTURE.md](02_PROJECT_STRUCTURE.md) | Complete directory tree, purpose, dependencies, and essential vs optional classification |
| 3 | [03_ARCHITECTURE.md](03_ARCHITECTURE.md) | Layered architecture, entry point (`main.dart`), widget hierarchy, Mermaid diagrams |
| 4 | [04_STATE_MANAGEMENT.md](04_STATE_MANAGEMENT.md) | Deep dive into `AtmosController` (`ChangeNotifier`), `ListenableBuilder`, async flows |
| 5 | [05_LOCATION_SYSTEM.md](05_LOCATION_SYSTEM.md) | `LocationService`, `ReverseGeocodingService`, permissions, accuracy, refinement, sequence diagram |
| 6 | [06_API_AND_NETWORKING.md](06_API_AND_NETWORKING.md) | `ApiClient`, HTTP client factory, Open-Meteo Forecast/Geocoding/AQI APIs, retries & timeouts |
| 7 | [07_DATA_MODELS.md](07_DATA_MODELS.md) | All 5 model files, JSON parsing, serialization, validation, and relationships |
| 8 | [08_STORAGE_AND_CACHING.md](08_STORAGE_AND_CACHING.md) | `WeatherCache`, `SharedPreferences`, in-memory cache, offline behavior, corruption recovery |
| 9 | [09_WEATHER_PROCESSING.md](09_WEATHER_PROCESSING.md) | `WeatherUnits`, `WeatherCodes`, conversions, `-0.0` normalization, API vs computed values |
| 10 | [10_ANIMATIONS_AND_RENDERING.md](10_ANIMATIONS_AND_RENDERING.md) | `WeatherAtmosphere`, two-layer `CustomPainter`, `Float64List` seeds, `drawRawPoints`, lifecycle |
| 11 | [11_LIQUID_GLASS_UI.md](11_LIQUID_GLASS_UI.md) | `LiquidGlass`, `FloatingNavigation`, `BackdropFilter`, specular gradients, GPU trade-offs |
| 12 | [12_SCREENS_AND_NAVIGATION.md](12_SCREENS_AND_NAVIGATION.md) | `MainNavigationScreen`, `HomeScreen`, `PlacesScreen`, `SettingsScreen`, `CitySearchSheet`, dashboard cards |
| 13 | [13_ERROR_HANDLING.md](13_ERROR_HANDLING.md) | Complete offline/error matrix: what fails, what users see, and how ATMOS recovers |
| 14 | [14_PERFORMANCE_OPTIMIZATION.md](14_PERFORMANCE_OPTIMIZATION.md) | Every implemented optimization: problem, code, rationale, trade-offs, how to measure |
| 15 | [15_DEPENDENCIES.md](15_DEPENDENCIES.md) | Every direct dependency in `pubspec.yaml`, resolved versions, and platform requirements |
| 16 | [16_TESTING.md](16_TESTING.md) | All 4 test files (30 tests), fakes/mocks, coverage gaps, how to run and interpret |
| 17 | [17_USER_JOURNEYS.md](17_USER_JOURNEYS.md) | End-to-end walkthrough of scenarios A–J with participating files and methods |
| 18 | [18_SECURITY_AND_LIMITATIONS.md](18_SECURITY_AND_LIMITATIONS.md) | Security, privacy, race conditions, desktop/web gaps, unimplemented features, technical debt |
| 19 | [19_LEARNING_GUIDE.md](19_LEARNING_GUIDE.md) | 12-stage learning path tailored for a 3rd-year AI & Data Science student |
| 20 | [20_INTERVIEW_PREPARATION.md](20_INTERVIEW_PREPARATION.md) | Real ATMOS-specific Q&A for technical interviews and project defence |

---

## Complete `lib/` File Coverage Index

Every one of the 32 Dart files under `lib/` is documented in detail (purpose, imports, classes, fields, methods, internal mechanics, callers, dependents, decisions, and edge cases) in the following guide:

| Source File | Lines | Documented In |
|---|---:|---|
| `lib/main.dart` | 77 | [03_ARCHITECTURE.md](03_ARCHITECTURE.md) |
| `lib/controllers/atmos_controller.dart` | 745 | [04_STATE_MANAGEMENT.md](04_STATE_MANAGEMENT.md) |
| `lib/models/air_quality_model.dart` | 102 | [07_DATA_MODELS.md](07_DATA_MODELS.md) |
| `lib/models/app_settings.dart` | 60 | [07_DATA_MODELS.md](07_DATA_MODELS.md) |
| `lib/models/location_model.dart` | 182 | [07_DATA_MODELS.md](07_DATA_MODELS.md) |
| `lib/models/location_status.dart` | 47 | [07_DATA_MODELS.md](07_DATA_MODELS.md) |
| `lib/models/weather_model.dart` | 393 | [07_DATA_MODELS.md](07_DATA_MODELS.md) |
| `lib/screens/main_navigation_screen.dart` | 109 | [12_SCREENS_AND_NAVIGATION.md](12_SCREENS_AND_NAVIGATION.md) |
| `lib/screens/home_screen.dart` | 818 | [12_SCREENS_AND_NAVIGATION.md](12_SCREENS_AND_NAVIGATION.md) |
| `lib/screens/places_screen.dart` | 559 | [12_SCREENS_AND_NAVIGATION.md](12_SCREENS_AND_NAVIGATION.md) |
| `lib/screens/settings_screen.dart` | 461 | [12_SCREENS_AND_NAVIGATION.md](12_SCREENS_AND_NAVIGATION.md) |
| `lib/services/api_client.dart` | 199 | [06_API_AND_NETWORKING.md](06_API_AND_NETWORKING.md) |
| `lib/services/http_client_factory.dart` | 12 | [06_API_AND_NETWORKING.md](06_API_AND_NETWORKING.md) |
| `lib/services/http_client_factory_io.dart` | 13 | [06_API_AND_NETWORKING.md](06_API_AND_NETWORKING.md) |
| `lib/services/http_client_factory_stub.dart` | 9 | [06_API_AND_NETWORKING.md](06_API_AND_NETWORKING.md) |
| `lib/services/weather_service.dart` | 51 | [06_API_AND_NETWORKING.md](06_API_AND_NETWORKING.md) |
| `lib/services/air_quality_service.dart` | 43 | [06_API_AND_NETWORKING.md](06_API_AND_NETWORKING.md) |
| `lib/services/geocoding_service.dart` | 58 | [06_API_AND_NETWORKING.md](06_API_AND_NETWORKING.md) |
| `lib/services/connectivity_service.dart` | 33 | [06_API_AND_NETWORKING.md](06_API_AND_NETWORKING.md) |
| `lib/services/location_service.dart` | 328 | [05_LOCATION_SYSTEM.md](05_LOCATION_SYSTEM.md) |
| `lib/services/reverse_geocoding_service.dart` | 178 | [05_LOCATION_SYSTEM.md](05_LOCATION_SYSTEM.md) |
| `lib/storage/weather_cache.dart` | 306 | [08_STORAGE_AND_CACHING.md](08_STORAGE_AND_CACHING.md) |
| `lib/utils/units.dart` | 162 | [09_WEATHER_PROCESSING.md](09_WEATHER_PROCESSING.md) |
| `lib/utils/weather_codes.dart` | 193 | [09_WEATHER_PROCESSING.md](09_WEATHER_PROCESSING.md) |
| `lib/widgets/weather_atmosphere.dart` | 589 | [10_ANIMATIONS_AND_RENDERING.md](10_ANIMATIONS_AND_RENDERING.md) |
| `lib/widgets/liquid_glass.dart` | 70 | [11_LIQUID_GLASS_UI.md](11_LIQUID_GLASS_UI.md) |
| `lib/widgets/floating_navigation.dart` | 131 | [11_LIQUID_GLASS_UI.md](11_LIQUID_GLASS_UI.md) |
| `lib/widgets/city_search_sheet.dart` | 405 | [12_SCREENS_AND_NAVIGATION.md](12_SCREENS_AND_NAVIGATION.md) |
| `lib/widgets/weather_details_grid.dart` | 185 | [12_SCREENS_AND_NAVIGATION.md](12_SCREENS_AND_NAVIGATION.md) |
| `lib/widgets/sun_cycle_card.dart` | 120 | [12_SCREENS_AND_NAVIGATION.md](12_SCREENS_AND_NAVIGATION.md) |
| `lib/widgets/air_quality_card.dart` | 170 | [12_SCREENS_AND_NAVIGATION.md](12_SCREENS_AND_NAVIGATION.md) |
| `lib/widgets/forecast_strip.dart` | 161 | [12_SCREENS_AND_NAVIGATION.md](12_SCREENS_AND_NAVIGATION.md) |

All 4 test files under `test/` are covered in [16_TESTING.md](16_TESTING.md).

---

## Documentation Conventions

- **Implemented vs Proposed**: Anything described as active behavior exists in source files today. Planned ideas or missing capabilities are explicitly tagged as **Not implemented** or **Proposed improvement**.
- **Unverified claims**: No synthetic benchmark metrics are invented. Anything that cannot be verified purely from static code and automated tests (such as real-world 60/120 Hz frame times or live GPS lock behavior on a physical handset) is explicitly labeled as unverified.
- **Line counts & snippets**: Line counts and code excerpts reflect the files inspected at documentation time.
