# 13 — Offline Behaviour and Error Handling

ATMOS is designed to fail honestly—never replacing failed weather with fabricated numbers and never silently displaying another city's weather as the current location.

---

## Complete Failure Matrix

| Scenario | Where Handled | What User Sees | Recovery Path |
|---|---|---|---|
| **No internet on launch** | `ConnectivityService`, `ApiClient`, `AtmosController` | Saved places show cached temps + `"Cached <time>"`. If active location has exact cached weather, shows it with offline banner (`Icons.cloud_off_outlined`). If not, shows `WEATHER UNAVAILABLE`. If GPS also fails, shows `LOCATION UNAVAILABLE` + optional `"View saved weather: <City>"`. | Auto-refreshes when `ConnectivityService.onOnlineChanged` flips `false → true` (10s throttle), or user taps Retry / pull-to-refresh. |
| **GPS / Location services disabled** | `LocationService._resolvePosition` → `LocationFailure(serviceDisabled)` | `LOCATION UNAVAILABLE` card explaining GPS is off, primary button **`OPEN LOCATION SETTINGS`**, secondary **`SEARCH A CITY`**, and optional `"Retry GPS detection"`. | User enables GPS and returns; `MainNavigationScreen` refreshes status on `resumed`. User taps retry or selects city manually. |
| **Location permission denied (recoverable)** | `LocationService._resolvePosition` → `LocationFailure(denied)` | `LOCATION UNAVAILABLE` card with **`TRY GPS AGAIN`** (re-prompts) and **`SEARCH A CITY`**. | Tapping Try GPS Again or Settings → `Allow location access` re-requests permission. |
| **Location permission permanently denied** | `LocationService._resolvePosition` → `LocationFailure(deniedForever)` | `LOCATION UNAVAILABLE` card with **`OPEN APP SETTINGS`**, **`SEARCH A CITY`**, and retry link. | Returning from App Settings refreshes `locationStatus` automatically on resume. |
| **Reverse geocoding fails (both BigDataCloud & Nominatim)** | `ReverseGeocodingService` → caught in `AtmosController.useCurrentLocation` | City name shows **`Current location`** with formatted coordinates (e.g., `48.86°N, 2.35°E`) and `CURRENT LOCATION` badge. Weather **still loads normally**. | Next GPS tap retries reverse geocoding automatically. |
| **Weather API times out** | `ApiClient.getJson` (`TimeoutException` → `NetworkErrorType.timeout`, after 1 retry with 450 ms backoff) | Clean message: *"Connection timed out. Check your network and try again."* (no raw `TimeoutException` stack/class name). Cached weather for that exact city stays visible if present. | Retry icon in banner, `RETRY WEATHER` button, pull-to-refresh, or connectivity restoration. |
| **DNS lookup failure** | `ApiClient._classifyClientError` / `_classifySocketError` | *"Could not resolve server address..."* / *"Could not reach the server..."*; sets `_isOffline = true`. | Same retry/recovery paths as offline. |
| **HTTP 429 / 5xx server error** | `ApiClient.getJson` | Retries once after `450 ms`. If still failing, shows *"Too many requests right now..."* or *"Weather service is temporarily unavailable (HTTP 5xx)."* | User retry or later auto-refresh. |
| **HTTP 4xx client error (e.g. 404)** | `ApiClient.getJson` | Does **not** retry (`isRetryable == false`). Shows *"Request could not be completed (HTTP 404)."* | User chooses another city or retries later. |
| **Air Quality API fails** | `AirQualityService.getAirQuality` returns `null` | `AirQualityCard` shows *"Air quality data is currently unavailable for this location."* Weather dashboard loads completely unaffected. | Retried on next weather refresh. |
| **Empty or malformed JSON response** | `ApiClient.getJson` + `WeatherModel.fromJson` | Shows *"The server returned an empty response."* or *"Invalid data received from the weather service."* (or `FormatException` message). | Retry button / pull-to-refresh. |
| **Corrupted cached data** | `WeatherCache` | Malformed key is deleted (or single corrupt array entry skipped). App gracefully falls back to defaults (`const AppSettings()`, `[]` saved places, or fresh network fetch). | Seamless self-healing. |
| **City search empty or no results** | `CitySearchSheet._performSearch` + `GeocodingService` | Empty input: *"Enter a city name to search."* No results: *"No matching cities found for \"<query>\"."* with **`Try again`** button. | User refines search query or retries. |
| **GPS hardware/plugin unavailable (e.g., unsupported desktop)** | `LocationService` catches plugin exceptions → `LocationAccessState.unavailable` | Clear unavailable message in both Home and Settings, with manual **`SEARCH A CITY`** action. | Manual search works independently of GPS. |
| **GPS cold-start timeout indoors** | `LocationService._resolvePosition` | Tries `high` (10s) → `medium` (6s) → `lastKnown` (`≤ 30 min`). Only shows error if all three yield nothing. | Retry GPS or search manually. |

---

## Error Taxonomy (`AppNetworkException`)

Defined in `lib/services/api_client.dart`:

- `timeout` — **retryable**
- `offline` — **retryable**
- `dns` — **retryable**
- `server` (HTTP 429 or ≥ 500, or Open-Meteo `error: true`) — **retryable**
- `client` (other 4xx, unexpected errors) — **not retryable**
- `malformedResponse` — **not retryable**
- `emptyResponse` — **not retryable**

---

## Design Safeguards Against Misleading States

1. **No fake fallback temperatures**: ATMOS never inserts default numbers like `22°C` or `"Sunny"` when APIs fail.
2. **Exact-location caching only**: `loadForLocation(location)` matches only `location.cacheKey` (or legacy `isSamePlace`). Switching to a new uncached city while offline clears the old city's weather immediately.
3. **Explicit saved-fallback consent**: When GPS fails on startup, `lastCachedFallback` is **never** silently displayed as current location—the user must tap `"View saved weather: <City>"`, which explicitly sets `isCurrentLocation: false` and `isShowingCached: true`.
