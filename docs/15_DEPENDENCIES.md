# 15 — Dependencies and Technology Stack

All versions below are taken directly from `pubspec.yaml` (constraints) and `pubspec.lock` (resolved versions).

---

## SDK & Tooling Baseline

| Component | Version / Configuration | Source |
|---|---|---|
| Flutter SDK | `3.50.4` (stable, revision `fd84ba6db8`) | `flutter --version` |
| Dart SDK | `3.14.4` (`sdk: ^3.14.4`) | `pubspec.yaml` / `flutter --version` |
| Android Gradle Plugin | `9.3.1` | `android/settings.gradle.kts` |
| Kotlin Android Plugin | `2.4.20` (JVM target `17`) | `android/settings.gradle.kts`, `android/app/build.gradle.kts` |
| Java Compatibility | `JavaVersion.VERSION_17` | `android/app/build.gradle.kts` |
| Android SDKs | `flutter.compileSdkVersion`, `flutter.minSdkVersion`, `flutter.targetSdkVersion` | `android/app/build.gradle.kts` |
| App Version | `1.0.0+1` (`versionName` `1.0.0`, `versionCode` `1`) | `pubspec.yaml` |

---

## Direct Runtime Dependencies (`dependencies` in `pubspec.yaml`)

| Package | Constraint | Resolved (`pubspec.lock`) | What It Does & Why ATMOS Uses It | Files Importing It | Essential? | Impact If Removed |
|---|---|---|---|---|---|---|
| `flutter` (SDK) | `sdk: flutter` | `0.0.0` (SDK) | Core Flutter framework (`foundation`, `services`, rendering, widgets). | `main.dart`, `atmos_controller.dart`, `location_service.dart`, all UI files (via `material_ui`). | **Yes** | App cannot compile. |
| `material_ui` | `^1.1.0` | `1.14.0` | Standalone Material Design widget library exporting `package:flutter/widgets.dart` and Material 3 components (used instead of direct `package:flutter/material.dart`). | `main.dart`, `weather_codes.dart`, all 4 screens, all 8 widgets. | **Yes** | Entire UI fails to compile unless migrated to another Material library. |
| `cupertino_icons` | `^1.0.8` | `1.0.9` | Bundled iOS-style icon font included by Flutter's default template. | **Not imported anywhere in `lib/`** (ATMOS uses Material `Icons.*` everywhere). | **No** (unused template dependency) | No functional impact; removing slightly trims assets. |
| `http` | `^1.7.0` | `1.7.0` | Cross-platform HTTP client library (`Client`, `IOClient`, `Response`, `ClientException`) plus `MockClient` for tests. | `api_client.dart`, `http_client_factory.dart`, `http_client_factory_io.dart`, `http_client_factory_stub.dart`, `test/services_test.dart`, `test/atmos_controller_test.dart`, `test/widget_test.dart`. | **Yes** | All weather, geocoding, reverse-geocoding, and AQI API calls break. |
| `shared_preferences` | `^2.5.6` | `2.5.6` | Lightweight persistent key-value disk store backed by Android `SharedPreferences` / iOS `NSUserDefaults`. | `weather_cache.dart` (and `setMockInitialValues` in tests). | **Yes** | Offline caching, saved places, last active location, and unit/startup settings stop persisting across restarts. |
| `geolocator` | `^14.2.0` | `14.2.0` | Device GPS coordinates, service status checks, permission requests, distance calculations (`distanceBetween`), and OS settings launchers. | `location_service.dart`, `atmos_controller.dart` (`distanceBetween`), `test/atmos_controller_test.dart`, `test/widget_test.dart`. | **Yes** | Automatic GPS detection, permission card actions, and coarse GPS refinement break. |
| `package_info_plus` | `^10.2.2` | `10.2.2` | Reads real app metadata (`version`, `buildNumber`) from host platform manifests at runtime. *(Note: was already a transitive dependency in `pubspec.lock` and promoted to direct.)* | `settings_screen.dart`, `test/widget_test.dart`. | Optional (small UX enhancement) | About card could not show dynamic version/build number from the binary. |
| `connectivity_plus` | `^7.3.1` | `7.3.1` | Reports network interface state (`wifi`, `mobile`, `none`, etc.) and emits `onConnectivityChanged` stream events. | `connectivity_service.dart`. | Optional (offline UX) | App loses proactive offline indicator and automatic reconnect refresh (would still catch network errors on manual retries). |

---

## Direct Dev Dependencies (`dev_dependencies` in `pubspec.yaml`)

| Package | Constraint | Resolved | Purpose |
|---|---|---|---|
| `flutter_test` (SDK) | `sdk: flutter` | SDK | Unit & widget testing framework (`test`, `testWidgets`, `expect`, `WidgetTester`, `find`). |
| `flutter_lints` | `^6.0.0` | `6.0.0` | Recommended Dart/Flutter lint rules activated via `analysis_options.yaml`. |

---

## Notable Transitive Packages

Notable platform implementations pulled in automatically via `pubspec.lock`:
- `geolocator_android`, `geolocator_apple`, `geolocator_web`, `geolocator_windows`, `geolocator_linux`
- `shared_preferences_android`, `shared_preferences_foundation`, `shared_preferences_web`, `shared_preferences_windows`, `shared_preferences_linux`
- `connectivity_plus_platform_interface`, `nm` (Linux NetworkManager D-Bus backend)
- `package_info_plus_platform_interface`
- `intl`, `vector_math`, `collection`, `meta`, `xml`, `win32`, `dbus`

---

## Platform Support Status

| Platform | Configuration Verified | Notes |
|---|---|---|
| **Android** | Yes — `assembleDebug` succeeded | `AndroidManifest.xml` has `INTERNET`, `ACCESS_NETWORK_STATE`, `ACCESS_FINE_LOCATION`, `ACCESS_COARSE_LOCATION`, label `ATMOS`. Default `applicationId` is still `com.example.weather_app` and release uses debug signing config. |
| **iOS** | Partial — `Info.plist` only | `CFBundleDisplayName` = `ATMOS` and `NSLocationWhenInUseUsageDescription` added. Cannot be compiled/verified on Windows. |
| **macOS** | Template only | `DebugProfile.entitlements` has `com.apple.security.network.server` but lacks `com.apple.security.network.client` and location entitlements/plist description. |
| **Windows / Linux / Web** | Template only | `http_client_factory_stub.dart` ensures non-IO compile compatibility, but platform permissions/UI polish were not targeted. |
