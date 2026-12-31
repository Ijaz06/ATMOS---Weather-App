# 18 — Security, Reliability, and Limitations

Findings below distinguish **actual verified issues/gaps** in the current codebase from **optional future enhancements**.

---

## Security & Privacy Considerations

- **No hardcoded secrets or API keys**: Open-Meteo and BigDataCloud client endpoint require no credentials; Nominatim requires only a descriptive `User-Agent` header (`ATMOSWeatherApp/1.0 (flutter-weather-client)`).
- **HTTPS everywhere**: All 5 API endpoints use `https://` (`api.open-meteo.com`, `geocoding-api.open-meteo.com`, `air-quality-api.open-meteo.com`, `api.bigdatacloud.net`, `nominatim.openstreetmap.org`).
- **Location privacy**: GPS coordinates are sent strictly to Open-Meteo and reverse-geocoding services to resolve local weather/city names; no analytics, crash-reporting SDKs, or user accounts exist. Coordinates are stored locally only inside `SharedPreferences` (`last_active_location_v2` and `weather_cache_entries_v2`).
- **Unencrypted local storage**: `SharedPreferences` is plaintext XML/plist on device storage (acceptable for public weather forecasts and city coordinates; unsuitable if sensitive user secrets were ever added).
- **Android release signing & app ID**: `android/app/build.gradle.kts` still uses placeholder `applicationId = "com.example.weather_app"` and `signingConfig = signingConfigs.getByName("debug")` in the `release` buildType. Must be updated before Play Store distribution.
- **No certificate pinning or backup exclusion config**: Standard OS TLS trust store is used; Android `allowBackup` is left at default.

---

## External API Dependencies & Reliability

| Provider | Policy / Rate-Limit Considerations |
|---|---|
| Open-Meteo (Forecast, Geocoding, Air Quality) | Free tier is intended for non-commercial/reasonable usage; heavy polling or many concurrent users could trigger HTTP 429 (handled with 1 retry and clear message). |
| BigDataCloud (`reverse-geocode-client`) | Public client-side endpoint with fair-use limits; falls back to Nominatim if unavailable. |
| OpenStreetMap Nominatim | Strict usage policy (requires `User-Agent`, discouraged for heavy/bulk usage); ATMOS disables retries (`retries: 0`) and caches ~100 m lookups in memory. |

---

## Potential Race Conditions & Subtle Issues (Verified in Code)

1. **`_activeSearchQuery` deduplication returns `[]` on concurrent identical query**: In `AtmosController.searchCities()`, if two callers queried the exact same string simultaneously, the second immediately returns `[]` (which a UI could misread as "no results"). Unlikely in normal UX because only one modal search sheet opens at a time, but sharing the in-flight `Future` would be cleaner.
2. **Saved-place weather cache not pre-hydrated on `addSavedPlace`**: Adding a city that was just viewed on Home sets `PlaceWeatherState(isLoading: true)` until HTTP responds rather than checking `WeatherCache.loadForLocation` first.
3. **Connectivity restoration does not trigger saved-places refresh**: `_handleConnectivityRestored()` refreshes only `_activeLocation`, not stale/errored cards in `PlacesScreen`.
4. **Shared static shader cache in `AtmospherePainter`**: `_cloudShaderDense`, `_cloudShaderLight`, and `_fogShader` are `static`. Safe today with one `HomeScreen` instance, but two concurrent `WeatherAtmosphere` widgets at different sizes would thrash the cached radius.
5. **FIFO reverse-geocoding cache eviction**: Uses insertion order (`_memoryCache.keys.first`) instead of true LRU. Minor impact at 32 entries.
6. **Stale `WeatherAtmosphere` `localHour` across midnight**: `localHour` is recomputed when `HomeScreen` rebuilds (e.g., on controller notification). If the app stays open untouched for hours without refreshing weather, time-of-day sky tint updates only on the next rebuild.
7. **In-flight `LocationService.refinePosition()` not deduplicated separately**: Rapidly changing `accuracy > 200` fixes could overlap `refinePosition()` calls, though `_requestToken` discards stale results safely.
8. **`WeatherCache._memoryEntries` mutation before disk write**: `save()` updates `_memoryEntries` before `await prefs.setString(...)`; if disk write failed, memory and disk could diverge until restart.

---

## Actual Platform Gaps & Unimplemented Features

| Item | Status | Impact |
|---|---|---|
| **Weather notifications & background alerts** | **Not implemented** | Honestly labeled unavailable in Settings. Requires a notification plugin, Android 13+ `POST_NOTIFICATIONS` permission, and background scheduling (e.g., WorkManager). |
| **macOS entitlements & location plist** | **Missing** | `macos/Runner/DebugProfile.entitlements` lacks `com.apple.security.network.client` and `Info.plist` lacks location descriptions. |
| **Windows / Linux / Web customization** | **Template defaults** | Compiles safely via `http_client_factory_stub.dart`, not tuned for desktop/web UX or location APIs. |
| **Physical-device verification of GPS & 60/120 Hz pacing** | **Unverified here** | Automated tests and `assembleDebug` passed, but live satellite locks, permission dialogs, airplane-mode switching, and `--profile` frame times were not executed on the attached phone (`A015`). |
| **Hourly forecast chart / UV index / alerts** | **Not implemented** | Optional future enhancement; Open-Meteo supports hourly arrays and UV index. |
| **Unused template dependency (`cupertino_icons`)** | **Technical debt** | Listed in `pubspec.yaml`, unused in `lib/`. |
| **Default `README.md` & app icons** | **Technical debt** | Root `README.md` is still Flutter's starter text; launcher icons are default Flutter icons. |
| **`HomeScreen` / `AtmosController` file sizes** | **Minor debt** | `home_screen.dart` (818 lines) and `atmos_controller.dart` (745 lines) are cohesive and readable today, though extracting sub-widgets or a dedicated places controller would help if features grow substantially. |

---

## Battery & Storage Considerations

- **Battery**: High-accuracy GPS uses GNSS radios during the ≤10 s lock window (only on startup/tap/coarse refinement, never continuous background tracking). `AtmospherePainter` stops when backgrounded, on inactive tabs (`TickerMode`), and with reduced motion enabled.
- **Storage**: `WeatherCache` caps cached cities at `25`, keeping `SharedPreferences` small and fast. Saved places have no hard cap.

---

## Recommended Future Improvements (Optional)
1. Update `applicationId`, release signing config, launcher icons, and root `README.md` before publishing.
2. Add WorkManager + local notifications for severe weather / daily forecast alerts.
3. Share in-flight `Future` in `searchCities()` and pre-hydrate `addSavedPlace()` from `WeatherCache`.
4. Add macOS `network.client` entitlement and location descriptions if targeting macOS.
5. Remove unused `cupertino_icons` if never needed.
6. Run `flutter run --profile` on physical hardware and record real Raster/UI frame timings.
