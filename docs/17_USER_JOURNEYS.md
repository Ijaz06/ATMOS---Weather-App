# 17 — Complete User Journeys

Step-by-step execution traces across actual files and methods for 10 key scenarios.

---

### A. First Application Launch (Clean Install, No Cache)
1. `main()` (`lib/main.dart`) initializes bindings, styles system bars, mounts `WeatherApp`.
2. `_WeatherAppState.initState()` creates `AtmosController.standard()` and calls `unawaited(_controller.initialize())`.
3. `MainNavigationScreen` renders `HomeScreen` (with `FloatingNavigation` at bottom).
4. `AtmosController.initialize()` runs `Future.wait` → returns default `AppSettings`, `[]` saved places, `null` last cached, and `isOnline()`.
5. Since `settings.useGpsOnStartup` defaults to `true`, calls `useCurrentLocation(isAutoStart: true)`.
6. `HomeScreen` displays `"LOCATING DEVICE"` spinner while `_atmosphereController` animates the calm clear-sky backdrop.

### B. User Grants GPS Permission
1. `LocationService.detectCurrentPosition()` sees `serviceEnabled == true`, checks permission (`denied`), calls `Geolocator.requestPermission()` → user chooses *While using the app*.
2. Requests `LocationAccuracy.high` via `AndroidSettings` (`10s` timeout) → receives `Position`.
3. `AtmosController.useCurrentLocation()` refreshes `locationStatus` (`granted`).
4. `ReverseGeocodingService.resolveLocation()` calls BigDataCloud (fallback: Nominatim) → returns `LocationModel(name, admin1, country, isCurrentLocation: true)`.
5. `_activateAndFetch()` sets `_activeLocation` immediately (city appears in top bar with `CURRENT LOCATION` badge) and notifies.
6. `_fetchWeatherForActive()` runs `WeatherService.getWeather` and `AirQualityService.getAirQuality` in parallel.
7. Live weather renders (`LIVE · OBS HH:MM LOCAL`), atmosphere updates to match `weatherCode`/`isDay`/`localHour()`, snapshot saves to `WeatherCache`, then AQI merges in when ready.
8. If `position.accuracy > 200 m`, `_maybeRefineGps()` runs silently in the background.

### C. User Denies GPS Permission
1. `Geolocator.requestPermission()` returns `LocationPermission.denied` (or `deniedForever`).
2. `LocationService._resolvePosition()` throws `LocationFailure(state: denied | deniedForever, message: ...)`.
3. `AtmosController.useCurrentLocation()` catches `LocationFailure`, sets `_isDetectingLocation = false`, stores `_locationError` & `_locationErrorState`, refreshes `locationStatus`.
4. `HomeScreen._buildLocationUnavailableState()` renders the explanation card with:
   - `TRY GPS AGAIN` (if `denied`) or `OPEN APP SETTINGS` (if `deniedForever`)
   - `SEARCH A CITY`
   - Optional `"View saved weather: <City>"` button only if a prior cache exists.

### D. User Searches for "Chennai"
1. User taps Search icon in `HomeScreen._buildTopBar()` → `showCitySearchSheet(...)`.
2. User types `"Chennai"` and presses submit/arrow → `_CitySearchSheetState._performSearch()`.
3. Checks empty input and `_lastCompletedQuery` dedup, sets `_isSearching = true`, increments `_searchToken`.
4. Calls `controller.searchCities("Chennai")` → `GeocodingService.searchCity("Chennai")` → Open-Meteo `GET /v1/search?name=Chennai&count=10&language=en&format=json`.
5. Displays matching `LocationModel` list tiles (`name`, `regionCountry`) wrapped in `Material`.
6. User taps Chennai → `Navigator.pop(location)` returns `LocationModel` to `HomeScreen._openSearch()`.
7. `controller.selectLocation(selected)` runs (`isCurrentLocation: false`), immediately shows Chennai in the top bar (no `CURRENT LOCATION` badge), clears previous city weather if Chennai is uncached, hydrates Chennai's cache if present, fetches live Weather + AQI in parallel, and saves Chennai as `last_active_location_v2`.

### E. User Switches from Searched City to Current GPS Location
1. User taps the GPS icon (`Icons.location_searching_rounded`) in `HomeScreen._buildTopBar()` (or the `Current Location` card in `PlacesScreen`).
2. `controller.useCurrentLocation()` increments `_requestToken` (invalidating any pending request for the searched city), detects GPS coordinates, reverse-geocodes them, and calls `_activateAndFetch(..., isCurrentLocation: true)`.
3. Top bar switches to the actual detected city with the `CURRENT LOCATION` badge, replaces weather/cache strictly for the GPS coordinate, and updates `last_active_location_v2`.

### F. User Saves a City in Places
1. User taps `Places` in `FloatingNavigation` → `MainNavigationScreen._changeScreen(1)` triggers `refreshSavedPlaces()` (throttled 2 min).
2. User taps `Add a place` → `showCitySearchSheet(..., markSavedPlaces: true)`. Already-saved cities show `SAVED` and cannot be re-selected.
3. User picks a city → `controller.addSavedPlace(selected)` checks `isPlaceSaved()` (2.5 km / normalized name dedup), strips `isCurrentLocation`, appends to `_savedPlaces`, sets `PlaceWeatherState(isLoading: true)`, saves `saved_places_v2`, and fires `_fetchWeatherForPlace(clean)`.
4. Card renders immediately with spinner, then populates temperature, H/L, and condition icon once Open-Meteo responds; persists weather with `setAsLastActive: false`.
5. *(Alternative path)*: User taps `Save to Places` bookmark pill directly on `HomeScreen` for a searched city.

### G. User Changes Temperature Units (`°C → °F`)
1. User opens `Settings` tab → taps the `Celsius (°C)` `Switch` in `SettingsScreen`.
2. Calls `controller.setTemperatureUnit(TemperatureUnit.fahrenheit)`.
3. Updates `_settings`, calls `_notify()` **immediately** (zero API calls!), and saves `app_settings_v2` asynchronously.
4. `HomeScreen`, `WeatherDetailsGrid`, `ForecastStrip`, and `PlacesScreen` all rebuild via `ListenableBuilder` and re-format canonical Celsius values into Fahrenheit through `WeatherUnits.formatTemperature` (no `-0.0`, single rounding).

### H. User Opens the Application Without Internet
1. `initialize()` loads cached `settings`, `savedPlaces`, `lastCachedFallback`, `_placeWeather` (from disk), and sets `_isOffline = true`.
2. Saved places immediately show cached temps with `"Cached <time>"` labels.
3. If `useGpsOnStartup == true`: GPS tries hardware GNSS. If GPS succeeds, reverse geocoding fails → `"Current location"` + coordinates; shows exact cached weather for those coordinates if stored (with offline banner + Retry), otherwise `WEATHER UNAVAILABLE`. If GPS also fails → `LOCATION UNAVAILABLE` + optional `"View saved weather: <City>"` button.
4. If `useGpsOnStartup == false`: restores `lastLocation`, displays its cached weather + offline banner + Retry.

### I. User Reconnects to the Internet
1. `ConnectivityService.onOnlineChanged` emits `true` (transitioning from `_isOffline == true`).
2. `AtmosController._subscribeConnectivity()` sets `_isOffline = false`, notifies, and calls `_handleConnectivityRestored()`.
3. Checks 10-second throttle (`_lastAutoRefreshAt`). If `_activeLocation != null` and data is cached, errored, or missing, launches `unawaited(refreshActiveWeather())`.
4. Live weather + AQI load, status banner disappears, `LIVE · OBS HH:MM LOCAL` appears, and fresh snapshot overwrites cache.

### J. User Clears the Cache
1. User opens `Settings` → taps `Clear offline cache`.
2. `SettingsScreen._clearCache()` calls `controller.clearOfflineCache()`.
3. `WeatherCache.clearWeatherCache()` clears `_memoryEntries` and removes `weather_cache_entries_v2` and legacy `last_weather_data`. **Saved places and settings remain untouched.**
4. Controller clears `_lastCachedFallback`; if Home is currently showing cached weather, clears `_activeWeather`; resets cached-only saved place cards to empty state; notifies listeners.
5. SnackBar confirms *"Offline weather cache cleared."*
