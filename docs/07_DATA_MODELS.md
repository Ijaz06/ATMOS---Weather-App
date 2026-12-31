# 07 — Data Models

All 5 files under `lib/models/` define strongly typed, immutable Dart classes. Widgets never access raw JSON maps directly.

---

## Model Relationship Diagram

```mermaid
classDiagram
    class WeatherModel {
        +double temperature
        +double? feelsLike
        +int? humidity
        +double? precipitation
        +double windSpeed
        +int? windDirection
        +double? pressureMsl
        +int? cloudCover
        +bool? isDay
        +int weatherCode
        +int? utcOffsetSeconds
        +String timezone
        +String? observedTimeLocal
        +List~DailyForecast~ forecast
        +AirQualityModel? airQuality
        +DateTime fetchedAt
        +todayForecast DailyForecast?
        +localHour() int
    }
    class DailyForecast {
        +DateTime date
        +double maxTemperature
        +double minTemperature
        +int weatherCode
        +String? sunrise
        +String? sunset
        +int? precipitationProbabilityMax
    }
    class AirQualityModel {
        +int? europeanAqi
        +int? usAqi
        +double? pm25
        +double? pm10
        +DateTime? observedAt
        +hasAnyData bool
        +primaryAqi int?
        +category String
    }
    class LocationModel {
        +String name
        +String country
        +String? admin1
        +double latitude
        +double longitude
        +String timezone
        +bool isCurrentLocation
        +cacheKey String
        +regionCountry String
        +fullLabel String
        +coordinatesLabel String
        +isSamePlace(other) bool
    }
    class AppSettings {
        +TemperatureUnit temperatureUnit
        +WindSpeedUnit windSpeedUnit
        +bool useGpsOnStartup
    }
    class LocationStatusSnapshot {
        +LocationAccessState state
        +bool serviceEnabled
        +String summary
        +String detail
    }

    WeatherModel "1" *-- "1..7" DailyForecast
    WeatherModel "1" o-- "0..1" AirQualityModel
```

---

## 1. `lib/models/location_model.dart` (182 lines)

- **Purpose**: Represents either a searched/saved city or a GPS-detected location.
- **Imports**: `dart:math` (for Haversine distance calculation).
- **Properties**:
  - `name` (`String`): city or place name (required, non-empty).
  - `country` (`String`): country name (empty string allowed if unavailable).
  - `admin1` (`String?`): state/province/region name.
  - `latitude`, `longitude` (`double`): WGS-84 coordinates (validated finite).
  - `timezone` (`String`, default `'auto'`).
  - `isCurrentLocation` (`bool`, default `false`): distinguishes GPS location from searched/saved cities.
- **Computed getters & methods**:
  - `cacheKey`: `'${latitude.toStringAsFixed(3)}_${longitude.toStringAsFixed(3)}'` (~111 m bucket used by `WeatherCache` and `_placeWeather`).
  - `regionCountry`: joins non-empty `admin1` and `country` with `', '`.
  - `fullLabel`: joins `name`, `admin1` (skipping if case-insensitively equal to `name`), and `country`.
  - `coordinatesLabel`: formats e.g. `51.51°N, 0.13°W` when reverse geocoding fails.
  - `isSamePlace(LocationModel other)`: returns `true` if Haversine distance `< 2500 m` **OR** if normalized `name`, `country`, and `admin1` all match identically (prevents duplicate saves such as London/Westminster while keeping London, UK distinct from London, Canada).
  - `copyWith(...)`, `toJson()`, value equality (`==` and `hashCode`).
- **JSON parsing (`fromJson`)**: Strictly validates `rawName` is a non-empty `String` and `rawLat`/`rawLon` are finite `num`s; throws `FormatException` otherwise.
- **Used by**: Almost every layer—controller, cache, services, screens, and search sheet.
- **Edge case**: Because `isSamePlace` uses a 2.5 km radius, two adjacent suburbs within 2.5 km are considered the same saved place.

---

## 2. `lib/models/weather_model.dart` (393 lines)

- **Purpose**: Canonical representation of current weather, metadata, air quality, and multi-day daily forecasts.
- **Imports**: `air_quality_model.dart`.
- **Two classes**:
  1. **`WeatherModel`**:
     - Required fields: `temperature` (°C), `windSpeed` (km/h), `weatherCode` (WMO int), `forecast` (`List<DailyForecast>`), `fetchedAt` (`DateTime`).
     - Optional fields (nullable so unavailable data is never fabricated): `feelsLike`, `humidity`, `precipitation`, `windDirection`, `pressureMsl`, `cloudCover`, `isDay`, `utcOffsetSeconds`, `timezone`, `observedTimeLocal`, `airQuality`.
     - `todayForecast`: `forecast.isNotEmpty ? forecast.first : null`.
     - `localHour({referenceNow})`: computes current hour at the viewed city using `now.toUtc().add(Duration(seconds: utcOffsetSeconds!)).hour`; falls back to `observedTimeLocal` hour, then device `now.hour`.
     - `copyWith({AirQualityModel? airQuality})`: merges asynchronously fetched AQI cleanly.
     - `fromJson(json, {fetchedAt})`: validates `current` & `daily` maps, required numeric fields via `_readRequiredDouble` / `_readRequiredInt` (finite checks!), daily array length intersection (`reduce((a, b) => a < b ? a : b)`), rejects empty forecast lists, handles `is_day` as either `num` (`1`/`0`) or `bool`.
     - `toCacheJson()` / `fromCacheJson(json)`: full lossless round-trip including nested `forecast` and `airQuality` (corrupted cached `airQuality` degrades to `null` instead of failing the entire weather entry).
  2. **`DailyForecast`**:
     - Properties: `date` (`DateTime`), `maxTemperature` (°C), `minTemperature` (°C), `weatherCode` (`int`), `sunrise` (`String?`), `sunset` (`String?`), `precipitationProbabilityMax` (`int?`).
     - `toJson()` / `fromJson(json)` reusing `WeatherModel`'s static validation helpers.
- **Used by**: `WeatherService`, `WeatherCache`, `AtmosController`, `HomeScreen`, `PlacesScreen`, `WeatherDetailsGrid`, `SunCycleCard`, `ForecastStrip`.

---

## 3. `lib/models/air_quality_model.dart` (102 lines)

- **Purpose**: Stores Open-Meteo Air Quality indices and particulate concentrations.
- **Properties**: `europeanAqi` (`int?`), `usAqi` (`int?`), `pm25` (`double?`), `pm10` (`double?`), `observedAt` (`DateTime?`).
- **Computed logic**:
  - `hasAnyData`: `true` if any of the 4 readings is non-null.
  - `primaryAqi`: prefers `usAqi ?? europeanAqi`.
  - `primaryScaleLabel`: `'US AQI'` if `usAqi != null`, else `'EU AQI'`.
  - `category`:
    - US AQI: `≤50` Good, `≤100` Moderate, `≤150` Sensitive, `≤200` Unhealthy, `≤300` Very Unhealthy, `>300` Hazardous.
    - EU AQI: `≤20` Good, `≤40` Fair, `≤60` Moderate, `≤80` Poor, `≤100` Very Poor, `>100` Extremely Poor.
    - Otherwise: `'Unavailable'`.
- **Serialization**: `fromJson` reads `json['current']` keys `european_aqi`, `us_aqi`, `pm2_5`, `pm10`, `time`. `toJson` / `fromCacheJson` use camelCase keys (`europeanAqi`, `usAqi`, `pm25`, `pm10`, `observedAt`).

---

## 4. `lib/models/app_settings.dart` (60 lines)

- **Purpose**: Stores persisted user preferences.
- **Enums**:
  - `TemperatureUnit { celsius, fahrenheit }`
  - `WindSpeedUnit { kmh, mph }`
- **Properties** (`AppSettings`):
  - `temperatureUnit` (default `celsius`)
  - `windSpeedUnit` (default `kmh`)
  - `useGpsOnStartup` (default `true`)
- **Helpers**: `useCelsius`, `useKmh`, `copyWith(...)`, `toJson()`, `fromJson(json)` (safely falls back to defaults on unknown/missing values).

---

## 5. `lib/models/location_status.dart` (47 lines)

- **Purpose**: Typed representation of OS GPS/permission state and failures.
- **Enum `LocationAccessState`**: `unknown`, `granted`, `serviceDisabled`, `denied`, `deniedForever`, `unavailable`.
- **`LocationStatusSnapshot`**: holds `state`, `serviceEnabled`, `summary`, `detail`, static `unknown` constant, and action helpers `canRequestPermission`, `needsAppSettings`, `needsLocationSettings`.
- **`LocationFailure implements Exception`**: pairs `LocationAccessState` with a user-friendly `message` (`toString()` returns `message`).

---

## How Raw JSON Becomes Strongly Typed Objects

Every API parser follows the same defensive pattern:
1. Validate container object types (`is Map<String, dynamic>`, `is List`).
2. Validate required numbers are `is num && value.isFinite` (rejects `NaN`, `Infinity`, strings, and nulls).
3. Treat optional/supplementary fields as nullable via `_readOptionalInt` / `_readOptionalDouble`.
4. Throw `FormatException` for malformed required payloads so `ApiClient`/`WeatherService` can convert them into typed `AppNetworkException(malformedResponse)`.
