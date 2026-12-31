# 03 — Architecture and Application Flow

## Architectural Style

ATMOS follows a **layered, single-controller architecture** (close to Flutter's recommended MVVM pattern, adapted to avoid unnecessary boilerplate or external DI/state packages):

| Layer | Directory / Files | Responsibility |
|---|---|---|
| **App Shell / DI Root** | `lib/main.dart` | System UI setup, `AtmosController` creation/disposal, `MaterialApp` theme & home wiring |
| **View Layer (Screens & Widgets)** | `lib/screens/`, `lib/widgets/` | Purely visual rendering, local ephemeral UI state (text input, tab index, animation controller), delegating all domain actions to `AtmosController` |
| **ViewModel / Controller Layer** | `lib/controllers/atmos_controller.dart` | Owns canonical app state, coordinates services & storage, enforces request ordering (`_requestToken`), notifies UI listeners |
| **Service Layer** | `lib/services/` | Wraps external APIs (`http`), device GPS (`geolocator`), and radio state (`connectivity_plus`) behind clean Dart methods |
| **Storage Layer** | `lib/storage/weather_cache.dart` | Encapsulates `SharedPreferences` JSON persistence plus in-memory entry caching |
| **Model & Utility Layer** | `lib/models/`, `lib/utils/` | Immutable data structures, validation/serialization, WMO code mapping, unit conversion & formatting |

### Why This Architecture Was Chosen

- **Low ceremony, high clarity**: `ChangeNotifier` + `ListenableBuilder` ships with Flutter SDK and needs zero code generation (`build_runner`) or external state packages.
- **Testability via constructor injection**: `AtmosController` accepts optional fakes for every service and `WeatherCache`, and `WeatherApp` accepts an optional injected `AtmosController` (`autoInitialize: false`)—making all 30 tests run fast with zero live network or GPS hardware.
- **Fault isolation**: UI widgets never decode raw JSON or talk to `http.get` or `Geolocator` directly.
- **Single source of truth**: Home, Places, and Settings share one `AtmosController` instance, so unit changes, saved-place additions, and location switches synchronize instantly across tabs.

---

## High-Level Architecture Diagram

```mermaid
flowchart TD
    Main["lib/main.dart (WeatherApp)"] --> Controller["AtmosController (ChangeNotifier)"]
    Main --> Nav["MainNavigationScreen (IndexedStack + TickerMode)"]

    Nav --> Home["HomeScreen"]
    Nav --> Places["PlacesScreen"]
    Nav --> Settings["SettingsScreen"]
    Nav --> Pill["FloatingNavigation"]

    Home --> Search["CitySearchSheet"]
    Places --> Search
    Home --> Atmosphere["WeatherAtmosphere (CustomPainter)"]
    Home --> Grid["WeatherDetailsGrid"]
    Home --> Sun["SunCycleCard"]
    Home --> AQI["AirQualityCard"]
    Home --> Forecast["ForecastStrip"]

    Home -. listens .-> Controller
    Places -. listens .-> Controller
    Settings -. listens .-> Controller
    Search -. calls searchCities .-> Controller

    Controller --> Cache["WeatherCache (SharedPreferences + Memory)"]
    Controller --> LocSvc["LocationService (Geolocator)"]
    Controller --> ConnSvc["ConnectivityService (connectivity_plus)"]
    Controller --> RevGeo["ReverseGeocodingService"]
    Controller --> Geo["GeocodingService"]
    Controller --> WeatherSvc["WeatherService"]
    Controller --> AqiSvc["AirQualityService"]

    RevGeo --> Api["ApiClient (shared instance)"]
    Geo --> Api
    WeatherSvc --> Api
    AqiSvc --> Api
    Api --> Factory["http_client_factory (IO / Stub)"]

    Factory --> OM_W["Open-Meteo Forecast API"]
    Factory --> OM_G["Open-Meteo Geocoding API"]
    Factory --> OM_A["Open-Meteo Air Quality API"]
    Factory --> BDC["BigDataCloud API"]
    Factory --> NOM["Nominatim OSM API"]
```

---

## Detailed Explanation of `lib/main.dart` (77 lines)

1. **Purpose**: Application entry point, Android/iOS system bar styling, `AtmosController` lifecycle ownership, and root `MaterialApp` theme configuration.
2. **Imports & why required**:
   - `dart:async`: provides `unawaited(...)` so `_controller.initialize()` starts asynchronously without triggering `unawaited_futures` lints or blocking `initState`.
   - `package:flutter/services.dart`: provides `SystemChrome` and `SystemUiOverlayStyle`.
   - `package:material_ui/material_ui.dart`: project UI package exporting `MaterialApp`, `ThemeData`, `ColorScheme`, `Colors`, `StatefulWidget`, etc.
   - `controllers/atmos_controller.dart`: creates the shared controller.
   - `screens/main_navigation_screen.dart`: root screen after launch.
3. **Classes & responsibilities**:
   - `WeatherApp` (`StatefulWidget`): accepts optional `controller` and `autoInitialize = true` so production creates its own controller while tests can inject a mocked controller and manually await `initialize()`.
   - `_WeatherAppState`: owns `_controller` and `_ownsController`, starts initialization in `initState()`, and disposes `_controller` in `dispose()` **only if** `_ownsController` is `true` (preventing double-dispose when tests manage lifecycle).
4. **Important fields**:
   - `_controller` (`late final AtmosController`): single app-wide state owner.
   - `_ownsController` (`late final bool`): true when `widget.controller == null`.
5. **Methods**:
   - `main()`: calls `WidgetsFlutterBinding.ensureInitialized()`, configures transparent status bar with light icons and black navigation bar with light icons, then runs `const WeatherApp()`.
   - `initState()`: assigns `_ownsController`, creates `widget.controller ?? AtmosController.standard()`, and fires `unawaited(_controller.initialize())` when `autoInitialize` is true.
   - `dispose()`: disposes `_controller` when owned, then calls `super.dispose()`.
   - `build()`: returns `MaterialApp` with `debugShowCheckedModeBanner: false`, `title: 'ATMOS'`, dark Material 3 `ThemeData` (black scaffold, white primary, silver `#BDBDBD` secondary, `#0E0F12` surface), and `home: MainNavigationScreen(controller: _controller)`.
6. **Callers**: Dart VM / Flutter engine (`main()`), `test/widget_test.dart` (`WeatherApp(controller: ..., autoInitialize: false)`).
7. **Dependents**: Root of the entire widget tree.
8. **Key design decision**: Keeping `AtmosController` creation in `_WeatherAppState` instead of `main()` keeps widget tests completely isolated and properly ties controller disposal to the widget tree lifecycle.
9. **Edge cases**: If `WeatherApp` is replaced in a parent widget with a different `widget.controller`, `didUpdateWidget` is not overridden because `WeatherApp` is the root widget and `_controller` is `late final`.

---

## Widget Hierarchy

```mermaid
graph TD
    A["MaterialApp (title: ATMOS, dark M3)"] --> B["MainNavigationScreen (Scaffold)"]
    B --> C["Stack"]
    C --> D["Positioned.fill → IndexedStack"]
    C --> E["Positioned(bottom: 12) → SafeArea → FloatingNavigation"]

    D --> F["TickerMode(index==0) → HomeScreen"]
    D --> G["TickerMode(index==1) → PlacesScreen"]
    D --> H["TickerMode(index==2) → SettingsScreen"]

    F --> F1["ListenableBuilder(controller) → Scaffold"]
    F1 --> F2["Stack"]
    F2 --> F3["WeatherAtmosphere (_SkyBackdropPainter + AtmospherePainter)"]
    F2 --> F4["Vignette DecoratedBox (IgnorePointer)"]
    F2 --> F5["SafeArea → RepaintBoundary → Column"]
    F5 --> F6["Top Bar (GPS IconButton, City/Region/Badge, Search IconButton)"]
    F5 --> F7["RefreshIndicator → SingleChildScrollView"]
    F7 --> F8["StatusBanner (if cached/offline/error)"]
    F7 --> F9["Hero (FittedBox Temp, Condition, H/L, Timestamp, Save Pill)"]
    F7 --> F10["WeatherDetailsGrid (2-col LiquidGlass cards)"]
    F7 --> F11["SunCycleCard"]
    F7 --> F12["AirQualityCard"]
    F7 --> F13["ForecastStrip (RepaintBoundary horizontal ListView)"]
```

---

## Navigation Architecture

- **No named routes or `go_router`**: Because ATMOS has exactly 3 peer top-level tabs and 1 modal search flow, `MainNavigationScreen` uses an `IndexedStack` driven by `int _selectedIndex` (`0` = Home, `1` = Places, `2` = Settings).
- **Why `IndexedStack` instead of `AnimatedSwitcher`**: Keeping all 3 tabs mounted preserves scroll offsets, `HomeScreen`'s `AnimationController`, and `SettingsScreen`'s loaded `_versionLabel` across tab switches without re-initializing state or flashing blank frames.
- **CPU saving via `TickerMode`**: Only the visible tab has `TickerMode(enabled: true)`, halting `HomeScreen`'s atmosphere animation ticker whenever the user switches to Places or Settings.
- **Modal City Search**: Both `HomeScreen` and `PlacesScreen` invoke `showCitySearchSheet(...)` (`showModalBottomSheet<LocationModel>`), returning the chosen `LocationModel?` directly to the caller.

---

## Dependency Relationships Across Layers

Strict rule enforced across the codebase:

- `models/` → **no imports from any other ATMOS folder** (pure Dart; `weather_model.dart` imports only `air_quality_model.dart`).
- `utils/` → imports only `models/` (`app_settings.dart`) and `material_ui` (`IconData` in `weather_codes.dart`).
- `services/` → imports `models/` and `api_client.dart` / `http_client_factory.dart`; never imports `widgets/`, `screens/`, or `controllers/`.
- `storage/` → imports `models/` and `shared_preferences`.
- `controllers/` → orchestrates `models/`, `services/`, and `storage/`; never imports `material_ui`, `widgets/`, or `screens/`.
- `screens/` and `widgets/` → consume `controllers/`, `models/`, `utils/`, and `AppNetworkException` (typed error catch in `city_search_sheet.dart`); never call `http`, `Geolocator`, or `SharedPreferences` directly.

*Exception worth noting*: `lib/screens/settings_screen.dart` calls `PackageInfo.fromPlatform()` directly to display the app version/build number—a lightweight read-only plugin call kept local to the About card.
