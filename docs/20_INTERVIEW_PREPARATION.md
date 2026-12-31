# 20 — Interview & Project Defence Preparation

All questions and answers reflect the **actual ATMOS source code**—not generic textbook replies.

---

### Basic Project Questions

**Q1. What is ATMOS and what problems did you solve in it?**
ATMOS is a Flutter weather app built around a minimal dark liquid-glass UI and procedural weather animations using free Open-Meteo APIs. Key engineering problems solved include reliable GPS detection with explicit permission/service recovery, separating location display from weather fetch success, handling timeouts/retries cleanly, per-location offline caching with reconnect recovery, full Places management, live unit switching, and GPU-friendly rendering without jank.

**Q2. Which APIs does ATMOS use, and why Open-Meteo?**
1. Open-Meteo Forecast (`https://api.open-meteo.com/v1/forecast`, `models=best_match`, 7 days)
2. Open-Meteo Geocoding (`https://geocoding-api.open-meteo.com/v1/search`)
3. Open-Meteo Air Quality (`https://air-quality-api.open-meteo.com/v1/air-quality`)
4. BigDataCloud reverse geocoding (primary) + OpenStreetMap Nominatim (`zoom=12`, fallback)
None require API keys, avoiding secret-management risk in a client app.

---

### Flutter & Dart Questions

**Q3. Why does ATMOS import `package:material_ui/material_ui.dart` instead of `package:flutter/material.dart`?**
The existing project depends on `material_ui: ^1.1.0` (resolved `1.14.0`), which exports `package:flutter/widgets.dart` plus Material 3 components. Keeping that dependency preserved consistency across every screen and widget.

**Q4. Why do you use `IndexedStack` + `TickerMode` in `MainNavigationScreen`?**
`IndexedStack` keeps Home, Places, and Settings mounted so scroll positions, `SettingsScreen`'s loaded package version, and Home's `AnimationController` stay alive across tab switches. Wrapping inactive tabs in `TickerMode(enabled: _selectedIndex == index)` stops `HomeScreen`'s animation ticker whenever the user is on Places or Settings, saving CPU/battery.

**Q5. How do conditional imports work in `lib/services/http_client_factory.dart`?**
`http_client_factory.dart` imports `http_client_factory_stub.dart` by default and switches to `http_client_factory_io.dart` when `dart.library.io` is available. On Android/iOS/desktop it constructs `IOClient(HttpClient()..connectionTimeout = connectionTimeout)` and checks `error is SocketException`; on Web it falls back to standard `http.Client()` so compilation never breaks.

**Q6. What subtle floating-point bug did you prevent in `WeatherUnits`?**
Tiny negative numbers like `-0.04°C` format as `"-0.0°"` with `toStringAsFixed(1)`. `WeatherUnits._normalizeZero` parses the formatted string back; if equal to `0`, it returns `0.0`, producing `"0.0°"` / `"0°"` / `"0.0 km/h"`.

---

### State Management & Architecture Questions

**Q7. Why did you use `ChangeNotifier` + `ListenableBuilder` instead of Provider, Bloc, or Riverpod?**
ATMOS has a single shared state domain (`AtmosController`) across 3 peer tabs. Using Flutter's built-in `ChangeNotifier` + `ListenableBuilder` with constructor injection keeps dependencies minimal, eliminates code generation, maintains clear one-way data flow, and lets tests inject fake services directly.

**Q8. How do you prevent an older slow GPS/weather response from overwriting a newly searched city?**
`AtmosController` keeps a monotonic integer `_requestToken`. Every navigation/fetch increments it (`final token = ++_requestToken;`). After every `await`, the controller checks `if (_disposed || token != _requestToken) return;`, silently discarding stale responses.

**Q9. How does changing Celsius to Fahrenheit update every screen instantly without API calls?**
Canonical units (Celsius and km/h) are always requested from Open-Meteo and stored in `WeatherModel` / `WeatherCache`. `setTemperatureUnit` updates `_settings`, calls `_notify()`, and persists asynchronously. Every screen listens via `ListenableBuilder` and converts values at render time using `WeatherUnits`.

---

### GPS & Location Questions

**Q10. How does `LocationService` handle slow indoor GPS vs accuracy?**
It uses a tiered fallback: first checks `isLocationServiceEnabled()` and permission (`denied` vs `deniedForever`). Then it requests `LocationAccuracy.high` (`AndroidSettings` with `distanceFilter: 0`, `10s` timeout). On `TimeoutException`, it falls back to a fresh `LocationAccuracy.medium` fix (`6s`), and finally `getLastKnownPosition()` **only if ≤ 30 minutes old** so yesterday's city is never reported as current GPS.

**Q11. What happens if GPS succeeds with coarse accuracy (e.g., 850 m cell tower fix)?**
ATMOS immediately reverse-geocodes and renders weather so the user isn't blocked. Because `position.accuracy > 200`, `AtmosController._maybeRefineGps()` runs `LocationService.refinePosition()` silently in the background. Only if the refined position is **≥ 250 m** away does it re-resolve the city name and refresh weather.

**Q12. What happens if reverse geocoding fails completely?**
`AtmosController.useCurrentLocation()` catches the error and falls back to `LocationModel(name: 'Current location', admin1: coordinatesLabel, isCurrentLocation: true)`. Weather fetching still executes using the real GPS coordinates.

---

### API, Networking & Caching Questions

**Q13. How does `ApiClient` distinguish retryable vs non-retryable errors?**
HTTP `429` / `5xx`, `TimeoutException`, `SocketException`, and DNS errors are marked `isRetryable: true` and retried with exponential backoff (`retryBaseDelay * (1 << attempt)`). HTTP `4xx` (other than `429`), empty bodies, and malformed JSON are **not** retried—failing fast with typed `AppNetworkException` messages.

**Q14. Why does `ApiClient` decode `utf8.decode(response.bodyBytes)` instead of reading `response.body`?**
If a server omits `charset=utf-8` in its `Content-Type` header, Dart's `http.Response.body` defaults to Latin-1, corrupting city names like `München`. Decoding `bodyBytes` as UTF-8 prevents that bug.

**Q15. How do you guarantee cached weather for City A is never shown as City B?**
`WeatherCache` stores weather inside a JSON map (`weather_cache_entries_v2`) keyed by `location.cacheKey` (`lat` and `lon` rounded to 3 decimals, ~111 m). `loadForLocation(location)` returns `null` if no entry matches that exact key (or legacy `isSamePlace`). On city switch, `_activateAndFetch` clears `_activeWeather` when `changedPlace == true`. And when GPS fails on startup, `lastCachedFallback` is offered only behind an explicit `"View saved weather: <City>"` button that sets `isCurrentLocation: false`.

**Q16. Does ATMOS have a cache expiration TTL?**
No. ATMOS stores `savedAt` and always shows `CACHED · UPDATED <relative time>` whenever displaying cached data. It always tries live fetches when online and caps disk storage at `25` entries (pruning oldest by `savedAt`).

---

### Performance Questions

**Q17. What was the biggest rendering bottleneck and how did you fix it?**
Eight scrolling dashboard cards previously used `BackdropFilter(blur: 8)` over a continuously animating `CustomPaint`, forcing offscreen GPU `saveLayer` + multi-pass blur every frame. Defaulting scrolling cards to `blur: 0` (keeping specular gradient + hairline border) and lowering `FloatingNavigation`'s single cached `ImageFilter` sigma from `22` to `12` removed those scrolling blur passes.

**Q18. How does `WeatherAtmosphere` animate smoothly without rebuilding widgets every frame?**
It splits rendering into two `RepaintBoundary` layers: static `_SkyBackdropPainter` (repaints only when `weatherCode`/`hour`/`isDay` changes) and dynamic `AtmospherePainter`, which passes `animation` directly to `super(repaint: animation)`. It precomputes particle seeds into `Float64List` arrays, reuses static `Paint`/`Path`/radial `Shader` objects, and batches rain/drizzle into `canvas.drawRawPoints`.

**Q19. How are startup and Places refresh sped up?**
`initialize()` runs 4 local reads concurrently via `Future.wait`. `_fetchWeatherForActive()` runs Forecast and Air Quality in parallel (rendering weather immediately without waiting for AQI). `refreshSavedPlaces()` refreshes in bounded batches of `4`. `WeatherCache` caches decoded entries in `_memoryEntries` to skip repeated `jsonDecode`.

---

### Testing & Difficult Follow-Up Questions

**Q20. Why can't you call `tester.pumpAndSettle()` on `HomeScreen` in widget tests?**
Because `HomeScreen` runs `_atmosphereController.repeat()` continuously; `pumpAndSettle()` waits until no frames are scheduled and times out. Tests use explicit `tester.pump()` and `tester.pump(const Duration(milliseconds: ...))` steps instead.

**Q21. Follow-up: What is one real bug your automated tests caught?**
In `CitySearchSheet`, the bottom sheet `Container` used non-uniform `Border` side colors with `borderRadius` (triggering a Flutter paint assertion) and lacked a `Material` ancestor around `ListView.separated` (so `ListTile` ink splashes triggered a framework assertion). Fixing both was caught immediately by `test/widget_test.dart`.

**Q22. Follow-up: What would break if two `WeatherAtmosphere` widgets rendered simultaneously at different widths?**
`AtmospherePainter` stores `_cloudShaderDense`, `_cloudShaderLight`, and `_fogShader` in `static` fields keyed by `_cachedCloudRadius`/`_cachedFogRadius`, so two differently sized instances would overwrite each other's cached shaders every frame. Today only `HomeScreen` mounts it; making the cache instance-scoped or keyed by size fixes that if ever reused elsewhere.

**Q23. Follow-up: If you shipped ATMOS to the Play Store tomorrow, what must you change first?**
Replace placeholder `applicationId = "com.example.weather_app"`, add a real release signing config in `android/app/build.gradle.kts`, replace default launcher icons, remove unused `cupertino_icons`, profile frame timings in `--profile` mode on physical hardware, and decide whether to implement background weather notifications (WorkManager + `POST_NOTIFICATIONS`).
