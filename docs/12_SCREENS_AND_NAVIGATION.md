# 12 — Screens, Navigation, and Dashboard Widgets

This guide documents all **4 screens** (`lib/screens/`) and the **5 feature widgets** (`lib/widgets/` excluding `weather_atmosphere`, `liquid_glass`, and `floating_navigation`, which have dedicated docs).

---

## Navigation Shell: `lib/screens/main_navigation_screen.dart` (109 lines)

- **Purpose**: Hosts the 3 top-level tabs inside an `IndexedStack` plus the bottom `FloatingNavigation` pill, and observes app resume to refresh location permission state.
- **Imports**: `material_ui`, `atmos_controller`, `floating_navigation`, `home_screen`, `places_screen`, `settings_screen`.
- **Mixin**: `WidgetsBindingObserver`.
- **Key behavior**:
  - `didChangeAppLifecycleState(AppLifecycleState.resumed)` calls `widget.controller.refreshLocationStatus()` (updates Settings immediately if the user returned from OS Settings after granting permission or toggling GPS).
  - `_changeScreen(int index)`: no-ops if unchanged; updates `_selectedIndex`; triggers `refreshSavedPlaces()` when entering Places (`1`, throttled to 2 min) and `refreshLocationStatus()` when entering Settings (`2`).
  - Wraps each tab in `TickerMode(enabled: _selectedIndex == index)` so inactive tabs halt animation tickers.
  - Passes `_openHome` callback to `PlacesScreen` so tapping a saved city or Current Location switches straight back to Home.

---

## 1. `lib/screens/home_screen.dart` (818 lines)

- **Purpose**: Primary weather dashboard displaying live/cached weather, location controls, animations, details, sunrise/sunset, air quality, and 7-day forecast.
- **Imports**: `material_ui`, `atmos_controller`, models (`location_model`, `location_status`, `weather_model`), utils (`units`, `weather_codes`), widgets (`air_quality_card`, `city_search_sheet`, `forecast_strip`, `liquid_glass`, `sun_cycle_card`, `weather_atmosphere`, `weather_details_grid`).
- **State & Lifecycle** (`SingleTickerProviderStateMixin`, `WidgetsBindingObserver`):
  - `_atmosphereController` (`12s` repeating `AnimationController`).
  - `_appResumed` flag synced with `didChangeAppLifecycleState`.
  - `_syncAnimationPlayback()`: runs `repeat()` only when `_appResumed && !MediaQuery.disableAnimationsOf(context)`.
  - `dispose()`: removes observer and disposes `_atmosphereController`.
- **Top Bar (`_buildTopBar`)**:
  - Left: GPS button (`Icons.my_location_rounded` / `location_searching_rounded`, or spinner while `isDetectingLocation`).
  - Center: city name, optional region/country (or coordinates when GPS reverse geocode failed), and `CURRENT LOCATION` badge **only** when `location.isCurrentLocation == true`.
  - Right: Search icon button calling `_openSearch()`.
- **Main Content State Branching (`_buildMainContent`)**:
  1. `isDetectingLocation && location == null` → `"LOCATING DEVICE"` spinner.
  2. `isLoadingWeather && weather == null && location != null` → `"READING THE ATMOSPHERE"` spinner (shows detected city in subtitle).
  3. `location == null` → `_buildLocationUnavailableState` (shows contextual action button: `OPEN LOCATION SETTINGS`, `OPEN APP SETTINGS`, or `TRY GPS AGAIN`, plus `SEARCH A CITY`, retry link, and explicit `"View saved weather: <City>"` button when `lastCachedFallback != null`).
  4. `weather == null` → `_buildWeatherUnavailableState` (explicitly confirms location is set to `location.fullLabel`, displays error message, `RETRY WEATHER`, `CHOOSE ANOTHER CITY`).
  5. Loaded weather → `RefreshIndicator` + `SingleChildScrollView` wrapped in `RepaintBoundary` with `padding` bottom `128` (clears floating nav pill). Shows optional `_buildStatusBanner` (cached/offline/error + retry icon), thin `LinearProgressIndicator` while refreshing, Hero section, `WeatherDetailsGrid`, `SunCycleCard`, `AirQualityCard`, and `ForecastStrip`.
- **Hero Section (`_buildHeroSection`)**:
  - Big `100 pt` temperature inside `FittedBox(fit: BoxFit.scaleDown)` (prevents overflow on narrow devices or `-10.0°F` / `105.2°F`).
  - Condition vector icon + uppercase description.
  - Today's `H / L` temperatures (whole degrees).
  - Timestamp line: `CACHED · UPDATED <relative>` or `LIVE · OBS HH:MM LOCAL` (or `LIVE · UPDATED ...` if `observedTimeLocal` missing).
  - Bookmark pill (`Save to Places` / `Saved in Places`) shown for searched/non-GPS locations.

---

## 2. `lib/screens/places_screen.dart` (559 lines)

- **Purpose**: Manage saved cities, view live/cached temperatures side-by-side, switch active city, or return to GPS.
- **Type**: `StatelessWidget` driven entirely by `ListenableBuilder(listenable: controller)`.
- **Layout**: `RefreshIndicator` → `CustomScrollView` with:
  - `SliverToBoxAdapter`: header (`Your Places`), `Add a place` card (`_addPlace`), `Current Location` GPS card (shows active GPS temp/icon if GPS is currently active), and `SAVED LOCATIONS` count/spinner header.
  - `SliverList.builder` (lazy virtualization) with `RepaintBoundary` wrapping each card (or `_buildEmptySavedState` when empty).
- **Interactions**:
  - **Add**: opens `showCitySearchSheet(..., markSavedPlaces: true)` and calls `controller.addSavedPlace(selected)` with SnackBar feedback.
  - **Remove**: swipe left (`Dismissible`, keyed by `'saved_${place.cacheKey}'`) or tap close icon → `controller.removeSavedPlace(place)` + SnackBar with **`UNDO`** action calling `addSavedPlace(place)`.
  - **Select**: tap card → `controller.selectLocation(place)` + `onLocationSelected()` (jumps to Home).
  - **GPS**: tap `Current Location` card → `controller.useCurrentLocation()` + `onLocationSelected()`.

---

## 3. `lib/screens/settings_screen.dart` (461 lines)

- **Purpose**: Persistent preferences, live permission management, cache control, and app info.
- **Local State**: `_versionLabel` loaded asynchronously in `initState()` via `PackageInfo.fromPlatform()`.
- **Sections**:
  1. **Measurements**: `Celsius (°C)` switch (`°C ↔ °F`) and `Kilometres per hour (km/h)` switch (`km/h ↔ mph`). Both update Home and Places immediately and persist via `WeatherCache`.
  2. **Location**: `Detect location on startup` switch + `_buildLocationStatusCard` showing `Device GPS: On/Off`, permission summary/detail, and a dynamic action button (`Open location settings` / `Open app settings` / `Allow location access` / `Refresh status`).
  3. **Notifications**: Honest informational card stating background alert scheduling is not enabled in this build (no fake toggle).
  4. **Storage**: `Clear offline cache` row triggering `controller.clearOfflineCache()` + confirmation SnackBar (keeps saved places and settings).
  5. **About**: `ATMOS` title, dynamic `Version X.Y.Z (build)`, and Open-Meteo / BigDataCloud / Nominatim attribution.

---

## 4. `lib/widgets/city_search_sheet.dart` (405 lines)

- **Purpose**: Shared modal bottom sheet (`showCitySearchSheet(...)`) returning `Future<LocationModel?>`. Used by both Home (switch city) and Places (save city).
- **Local State**: `TextEditingController _textController`, `_results`, `_isSearching`, `_hasSearched`, `_errorMessage`, `_lastCompletedQuery`, `_searchToken`.
- **Guards & UX**:
  - Disposes `_textController` in `dispose()`.
  - Prevents empty searches with inline prompt; clears stale error while typing.
  - Prevents duplicate searches for the same query (`_lastCompletedQuery`) unless user taps **Try again** (`force: true`).
  - `_searchToken` discards stale out-of-order results.
  - Adjusts bottom padding with `MediaQuery.of(context).viewInsets.bottom` so the keyboard never hides results, capped at `78%` viewport height.
  - Wraps `ListView.separated` in `Material(color: Colors.transparent)` so `ListTile` ripple splashes render properly over the sheet's dark `Container`.
  - When `markSavedPlaces == true`, already-saved cities display `SAVED` and disable `onTap`.

---

## 5. Dashboard Cards

| Widget | File (Lines) | Purpose & Details |
|---|---|---|
| `WeatherDetailsGrid` | `lib/widgets/weather_details_grid.dart` (185) | 2-column grid of `LiquidGlass(blur: 0)` cards: **Feels Like**, **Humidity**, **Wind** (speed + compass/degrees), **Precipitation** (+ today's chance), and optional **Pressure** / **Cloud Cover** (only rendered when non-null). |
| `SunCycleCard` | `lib/widgets/sun_cycle_card.dart` (120) | Side-by-side **Sunrise** and **Sunset** card using `WeatherUnits.formatIsoClockTime`. Returns `SizedBox.shrink()` if both are null. |
| `AirQualityCard` | `lib/widgets/air_quality_card.dart` (170) | Displays primary AQI (`usAqi ?? europeanAqi`), category, scale (`US AQI`/`EU AQI`), and `PM2.5` / `PM10` in `μg/m³`. Renders an honest unavailable notice when `airQuality == null \|\| !hasAnyData`. |
| `ForecastStrip` | `lib/widgets/forecast_strip.dart` (161) | Header (`NEXT 7 DAYS` or dynamic count) + `RepaintBoundary`-isolated horizontal `ListView.separated` (`height: 162`, `addAutomaticKeepAlives: false`). Highlights index `0` (`TODAY`) with a slightly brighter border; shows icon, high, low, and precipitation probability if available. |
