# 14 — Performance Optimizations

This document covers every concrete optimization present in the current ATMOS source code. **No synthetic benchmark numbers are claimed**—each entry explains how to verify its real impact on device.

---

### 1. Eliminating Per-Frame `BackdropFilter` Blur Passes on Scrolling Cards
- **Original problem**: 8 scrolling dashboard cards (`WeatherDetailsGrid`, `SunCycleCard`, `AirQualityCard`) used `blur: 8` over an animated full-screen `CustomPaint`. Every animation frame forced offscreen GPU `saveLayer` captures and multi-pass Gaussian blurs for every visible card.
- **Implementation**: `LiquidGlass` defaults to `blur: 0`, skipping both `BackdropFilter` and `ClipRRect` and rendering a `DecoratedBox` with `_specularGradient` (`static const LinearGradient`) and hairline border.
- **Why it helps**: Eliminates 8 offscreen render-target swaps and blur passes per frame while preserving the translucent glass aesthetic.
- **Trade-off**: Cards use translucent specular layering instead of live optical background blurring.
- **How to measure**: Flutter DevTools → Performance → Frame Rendering Chart / Raster thread time while scrolling Home in `--profile` mode.

### 2. Reduced Blur Sigma & Cached `ImageFilter` on `FloatingNavigation`
- **Original problem**: `FloatingNavigation` recreated `ImageFilter.blur(sigmaX: 22, sigmaY: 22)` on builds; a sigma of 22 requires a large blur kernel radius.
- **Implementation**: Reuses `static final ImageFilter _pillBlur = ImageFilter.blur(sigmaX: 12, sigmaY: 12)` wrapped inside a `RepaintBoundary`.
- **Why it helps**: Significantly cuts GPU sampling area while keeping the floating pill optically frosted.
- **Trade-off**: Slightly crisper shapes show through behind the pill compared to sigma 22.
- **How to measure**: Raster thread timing in DevTools with Performance Overlay (`flutter run --profile`).

### 3. Two-Layer Static/Dynamic `WeatherAtmosphere` + `super(repaint: animation)`
- **Original problem**: Single `AnimatedBuilder` + `CustomPainter` rebuilt the widget element tree every frame and re-rendered the full-screen gradient and radial glow on every tick.
- **Implementation**: Static `_SkyBackdropPainter` in its own `RepaintBoundary` (repaints only when `weatherCode`, `hour`, `isDay`, or size changes). Dynamic `AtmospherePainter` passes `animation` directly to `super(repaint: animation)`.
- **Why it helps**: Zero Dart widget `build()` calls during animation ticks; static sky texture stays cached on the GPU.
- **Trade-off**: Slightly more code (two painters instead of one).
- **How to measure**: DevTools → Performance → Track Widget Rebuilds / Timeline (`Build` phase stays empty during idle animation).

### 4. Precomputed Particle Seeds (`Float64List`)
- **Original problem**: Running sine-hash trigonometry hundreds of times per frame for rain, drizzle, snow, wind, and motes wasted CPU.
- **Implementation**: `_ParticleSeeds` computes all deterministic coordinates/speeds once into static `Float64List` arrays.
- **Why it helps**: Replaces per-frame `math.sin` hashing with O(1) contiguous array indexing.
- **Trade-off**: Small permanent static memory footprint (a few KB).
- **How to measure**: CPU Profiler / Timeline UI thread time during heavy rain or snow animation.

### 5. `Paint`, `Path`, Vertex Buffer & `Shader` Reuse + Batched `drawRawPoints`
- **Original problem**: Allocating `Paint`, `Path`, and `RadialGradient.createShader(...)` inside `paint()` plus calling `canvas.drawLine` up to 116 times per frame increased GC pressure and draw calls.
- **Implementation**: Static reusable `Paint` objects, `_windPath.reset()`, cached `_cloudShaderDense` / `_cloudShaderLight` / `_fogShader` (rebuilt only if radius changes by `≥ 1.0 px`), static `Float32List` buffers, and `canvas.drawRawPoints(ui.PointMode.lines / points, ...)`.
- **Why it helps**: Replaces 42–116 separate line draw calls with 1–2 batched calls and nearly eliminates per-frame allocations (also removed Gaussian `MaskFilter.blur` on clouds/fog).
- **Trade-off**: Static caches are shared across instances (acceptable because only one `WeatherAtmosphere` renders at a time).
- **How to measure**: DevTools → Memory (allocation churn) and Raster frame duration under heavy rain (`weatherCode: 65`).

### 6. `RepaintBoundary` Scroll & Tab Isolation
- **Implementation**: Added `RepaintBoundary` around `HomeScreen`'s foreground `SafeArea` column, `ForecastStrip`'s horizontal `ListView`, and each saved-place card in `PlacesScreen`.
- **Why it helps**: Scrolling cards or swiping the forecast does not trigger repainting the atmosphere layers underneath.
- **Trade-off**: Extra GPU layer textures (minor VRAM cost).
- **How to measure**: Enable `debugRepaintRainbowEnabled = true` in a temporary debug run and observe independent repaint colors.

### 7. Lazy Virtualized Lists
- **Implementation**: `PlacesScreen` uses `SliverList.builder` (instead of eagerly mapping all cards inside a `ListView` children array). `ForecastStrip` sets `addAutomaticKeepAlives: false`.
- **Why it helps**: Only visible saved-place cards are built and laid out, scaling cleanly as saved cities grow.
- **Trade-off**: Cards scrolled far offscreen are disposed and rebuilt when scrolled back.
- **How to measure**: Timeline build time with 20+ saved cities.

### 8. Animation Lifecycle & Reduced-Motion Gating
- **Implementation**: `HomeScreen` stops `_atmosphereController` when backgrounded (`AppLifecycleState != resumed`) or when `MediaQuery.disableAnimationsOf(context)` is true. `MainNavigationScreen` wraps inactive tabs in `TickerMode(enabled: false)`.
- **Why it helps**: Zero wasted animation ticks/battery while browsing Places/Settings, when the app is minimized, or when the user enables OS reduced-motion.
- **Trade-off**: None.
- **How to measure**: Verify frame scheduler idles in DevTools Timeline when switched to Settings tab.

### 9. Cached `SharedPreferences` & In-Memory Cache Map
- **Implementation**: `WeatherCache` caches `_cachedPrefs` and `_memoryEntries` (`Map<String, dynamic>?`) after first load.
- **Why it helps**: Eliminates repeated platform-channel lookups and repeated `jsonDecode` of the entire 25-entry cache on every city switch.
- **Trade-off**: Holds up to 25 weather JSON maps in RAM (negligible on modern phones).
- **How to measure**: Stopwatch timing around repeated `loadForLocation` / `save` calls in tests or profiling.

### 10. Parallel Startup & Concurrent API Fetching
- **Implementation**: `initialize()` executes 4 local reads concurrently via `Future.wait`. `_fetchWeatherForActive()` kicks off `AirQualityService.getAirQuality` in parallel with `WeatherService.getWeather` without delaying main weather display.
- **Why it helps**: Cuts wall-clock latency to `max(t_weather, t_aqi)` rather than `t_weather + t_aqi` for full data, and shows core weather immediately on `t_weather`.
- **Trade-off**: Two simultaneous HTTP requests consume slightly more radio peak concurrency (both hit Open-Meteo over HTTPS).
- **How to measure**: DevTools → Network tab request start/end waterfall.

### 11. Bounded Parallel Batching on Places Refresh
- **Implementation**: `refreshSavedPlaces()` refreshes in batches of `4` via `Future.wait`.
- **Why it helps**: Much faster than sequential `for/await` across 8+ cities while avoiding flooding Open-Meteo with unbounded concurrent requests.
- **Trade-off**: One slow city in a batch delays starting the next batch slightly (up to timeout).
- **How to measure**: Network tab waterfall or elapsed time in pull-to-refresh on Places.

### 12. Request Deduplication, Throttling & Reduced Notifications
- **Implementation**:
  - `LocationService._inFlightPosition` deduplicates simultaneous GPS calls.
  - `AtmosController._isDetectingLocation` blocks overlapping GPS taps.
  - `AtmosController._activeSearchQuery` + `CitySearchSheet._lastCompletedQuery` prevent duplicate geocoding requests.
  - `refreshSavedPlaces()` throttled to 2 min; `_handleConnectivityRestored()` throttled to 10 s.
  - `refreshLocationStatus()` compares all 4 snapshot fields before calling `_notify()`.
  - `ReverseGeocodingService._memoryCache` caches ~100 m lookups (max 32).
- **Why it helps**: Reduces battery usage, redundant network traffic, rate-limit risk (HTTP 429), and pointless widget rebuilds.
- **Trade-off**: Tab-switching to Places won't re-fetch within 2 minutes unless the user pulls to refresh.
- **How to measure**: Count outgoing calls in DevTools Network tab during rapid taps/tab switches.

---

### How to Profile ATMOS Properly
Debug builds run with JIT overhead and assertions, so **always measure smoothness in profile or release mode**:
```powershell
flutter run --profile -d <device-id>
```
Open Flutter DevTools → **Performance** tab to inspect UI/Raster frame times against the 16.6 ms (60 Hz) or 8.3 ms (120 Hz) budget.
