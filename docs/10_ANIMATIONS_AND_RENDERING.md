# 10 — Atmospheric Animation and Rendering

ATMOS renders weather conditions procedurally on the GPU using **`lib/widgets/weather_atmosphere.dart`** (589 lines)—no videos, Lottie files, GIFs, or static emojis.

---

## Rendering Architecture Diagram

```mermaid
flowchart TD
    Anim["AnimationController (12s repeat in HomeScreen)"] -->|repaint Listenable| DynPainter
    Obs["MediaQuery.disableAnimationsOf + AppLifecycleState + TickerMode"] -. start/stop .-> Anim

    subgraph WA["WeatherAtmosphere (Stack.expand)"]
        L1["RepaintBoundary (Layer 1 — Static Sky)"]
        L2["RepaintBoundary (Layer 2 — Dynamic Particles)"]
        L1 --> SkyPainter["_SkyBackdropPainter (repaints ONLY on weatherCode/hour/isDay/size change)"]
        L2 --> DynPainter["AtmospherePainter(super.repaint: animation) — NO widget rebuilds per tick"]
    end

    SkyPainter --> GPU1["Cached GPU Layer Texture"]
    DynPainter --> GPU2["Canvas: Clouds → Thunder → Fog → Wind → Drizzle/Rain/Snow/Motes"]
    GPU1 --> Compositor["Flutter Scene Compositor"]
    GPU2 --> Compositor
```

---

## Detailed Explanation of `lib/widgets/weather_atmosphere.dart`

### 1. Imports
- `dart:math`: `sin`, `pi` (wave sway, flash curves, initial seed hashing).
- `dart:typed_data`: `Float64List` (seed tables) and `Float32List` (raw GPU vertex buffers).
- `dart:ui` as `ui`: `ui.Shader`, `ui.PointMode`.
- `package:material_ui/material_ui.dart`: `CustomPaint`, `CustomPainter`, `RepaintBoundary`, `LinearGradient`, `RadialGradient`, `Colors`.
- `../utils/weather_codes.dart`: `WeatherCodes.categorize`, `AtmosphereCategory`.

### 2. Why Two Separate Layers Beat Rebuilding Widgets
If you used `AnimatedBuilder` + a single `CustomPainter`, every animation tick (`60`–`120` times/sec) would:
1. Invoke the widget's `builder` closure and allocate a new `CustomPaint` + `AtmospherePainter`.
2. Re-rasterize the full-screen sky gradient and radial ambient glow even though the sky colors didn't change.

Instead, ATMOS:
- Isolates `_SkyBackdropPainter` in its own `RepaintBoundary`. It paints **once** per condition/hour change and stays cached in GPU memory.
- Passes `animation` directly to `super(repaint: animation)` on `AtmospherePainter`. Flutter's render object schedules repaints directly on `RenderCustomPaint` **with zero `build()` calls per frame**.

### 3. Time-of-Day Lighting (`_SkyBackdropPainter`)
`_computeIsNight(hour, isDay)`:
- If `isDay == false` → Night (`#070E1F` → `#040812` → `#000000`, glow `#4C6899`).
- If `isDay == true && 17 <= hour < 20` → Evening (`#2A1610` → `#100A09` → `#000000`, warm glow `#C57D50`).
- Morning (`5 <= hour < 11`): cool blue-slate (`#101C28` → `#070C13` → `#000000`, glow `#7CA4C8`).
- Afternoon (`11 <= hour < 17`): neutral graphite (`#11151B` → `#07090C` → `#000000`, glow `#B5BDC7`).
- Weather tints blend into the base sky using `Color.lerp(...)` for overcast/fog (`0.65`), heavy rain/thunderstorm (`0.72`), rain/drizzle (`0.58`), and snow (`0.55`).
- Ambient glow is a large soft `RadialGradient` centered at `(0.5w, 0.22h)`—no hard sun/moon disc.

### 4. Precomputed Particle Seeds (`_ParticleSeeds`)
Static `Float64List` tables generated **once** using deterministic sine hashing (replacing hundreds of `math.sin` calls per frame):
- Rain: `rainX`, `rainY`, `rainSpeed` (120 entries each).
- Drizzle: `drizzleX`, `drizzleY`, `drizzleSpeed` (42 entries each).
- Snow: `snowX`, `snowY`, `snowR`, `snowSpeed`, `snowAlpha` (64 entries each).
- Wind: `windSeed`, `windLen`, `windOffset` (24 entries each).
- Air motes: `moteX`, `moteY`, `moteR` (12 entries each).

### 5. Reusable Buffers, Paints & Cached Shaders (`AtmospherePainter`)
- Reuses static `Paint` objects (`_rainPaint`, `_drizzleTailPaint`, `_drizzleDropPaint`, `_windPaint`, `_fillPaint`) and a single `_windPath` (`_windPath.reset()` per frame).
- Reuses static `Float32List` vertex buffers:
  - `_rainLines` (`120 * 4` floats — `(x1, y1, x2, y2)` pairs).
  - `_drizzleTails` (`42 * 4` floats).
  - `_drizzleDrops` (`42 * 2` floats).
- Caches radial shaders (`_cloudShaderDense`, `_cloudShaderLight`, `_fogShader`), rebuilding them only if screen width radius changes by `≥ 1.0` logical pixel—eliminating per-frame `RadialGradient.createShader(...)` allocations and expensive Gaussian `MaskFilter.blur` passes.

### 6. Weather-Specific Effects (Draw Order)

| Condition | Layer Drawn | Technique |
|---|---|---|
| Partly cloudy / overcast / drizzle / rain / heavy rain / snow | `_drawCloudLayers` | 3 light or 5 dense drifting radial ellipses (`canvas.translate` + `scaleY`) |
| Thunderstorm (`95, 96, 99`) | `_drawThunderFlash` | Two brief, calm ambient pulses (`0.18–0.215` max alpha `0.11`; `0.72–0.745` max alpha `0.08`) |
| Fog (`45, 48`) | `_drawFogLayers` | 4 slow horizontal translucent radial mist bands |
| Wind (`windSpeed >= 15 km/h`) | `_drawWindStreaks` | 10–24 quadratic Bezier curves batched in one `_windPath` / `drawPath` |
| Drizzle (`51–57`) | `_drawDrizzleDroplets` | 42 droplets drawn in **2** batched calls (`drawRawPoints(lines)` + `drawRawPoints(points)`) |
| Rain (`61, 63, 66, 80, 81`) / Heavy rain (`65, 67, 82, 95–99`) | `_drawRainfall` | 64 or 116 wind-slanted streaks via **1** batched `drawRawPoints(PointMode.lines)` call |
| Snow (`71–77, 85, 86`) | `_drawSnowfall` | 64 softly swaying circles with varied radius & opacity |
| Clear / partly cloudy (non-fog, non-overcast) | `_drawSubtleAirMotes` | 12 tiny gently drifting motes (`0x12FFFFFF`) |

### 7. Animation Lifecycle & Reduced Motion
In `HomeScreen` (`lib/screens/home_screen.dart`):
- `_atmosphereController = AnimationController(vsync: this, duration: const Duration(seconds: 12))`.
- `_syncAnimationPlayback()` checks **both** `_appResumed` (from `WidgetsBindingObserver.didChangeAppLifecycleState`) **and** `MediaQuery.disableAnimationsOf(context)`. If backgrounded or reduced motion is enabled, it calls `_atmosphereController.stop()`.
- Switching to Places or Settings sets `TickerMode(enabled: false)` on `HomeScreen`, halting animation ticks completely.
- `dispose()` removes the observer and disposes `_atmosphereController`.

### 8. Edge Cases & Details
- `AtmospherePainter.snapshot(...)` provides a static-progress constructor (useful if snapshots/golden tests are added later).
- Static shader caches (`_cachedCloudRadius`) assume one active viewport size; if two `WeatherAtmosphere` widgets rendered simultaneously at very different widths, shaders would rebuild alternately (not an issue today since only `HomeScreen` renders it).
- `_drawRainfall` uses `Float32List.sublistView(_rainLines, 0, count * 4)` when `count = 64` (light rain), which creates a tiny view without copying underlying memory.
- `_drawThunderFlash` allocates one temporary `RadialGradient` shader only during the brief flash windows (~5.5% of the 12-second cycle).
