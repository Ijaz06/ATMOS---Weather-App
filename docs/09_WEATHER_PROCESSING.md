# 09 — Weather Processing, Units, and Weather Codes

All weather formatting, unit conversion, and WMO code translation live in `lib/utils/`. Neither file calls APIs or mutates state.

---

## 1. Detailed Explanation of `lib/utils/units.dart` (162 lines)

### Purpose
Converts canonical internal measurements (Celsius, km/h, meteorological degrees, ISO local timestamps) into user-friendly display strings using `AppSettings`.

### Imports
- `../models/app_settings.dart`: `TemperatureUnit`, `WindSpeedUnit`.

### Methods & Exact Formulas

| Method | Behavior / Formula |
|---|---|
| `convertTemperature(celsius, unit)` | Fahrenheit: `(celsius * 9.0 / 5.0) + 32.0`. Celsius: unchanged. |
| `_normalizeZero(value, decimals)` | Formats `value.toStringAsFixed(decimals)`; if `double.parse(formatted) == 0`, returns `0.0` (eliminates `-0.0°` / `-0°` display artifacts). |
| `temperatureSymbol(unit)` | `'°F'` or `'°C'`. |
| `formatTemperature(celsius, unit, {decimals = 1, includeUnit = false})` | Converts from **full-precision** Celsius **first**, normalizes negative zero, rounds once. |
| `convertWindSpeed(kmh, unit)` | mph: `kmh * 0.621371`. km/h: unchanged. |
| `windSpeedLabel(unit)` | `'mph'` or `'km/h'`. |
| `formatWindSpeed(kmh, unit, {decimals = 1})` | Converts, normalizes `-0.0`, formats with unit label. |
| `compassDirection(degrees)` | Normalizes into `[0, 360)` and indexes 16-point compass array (`N`, `NNE`, `NE`, ..., `NNW`) via `((normalized + 11.25) / 22.5).floor() % 16`. Returns `'--'` if `null`. |
| `formatWindDirection(degrees)` | Returns `'${compassDirection(normalized)} · $normalized°'`, or `'Unavailable'` if `null`. |
| `formatHumidity(humidity)` | `'$humidity%'` or `'--'`. |
| `formatPrecipitation(mm)` | `'0.0 mm'` when `0`, otherwise 2 decimals (`'0.25 mm'`), or `'--'`. |
| `formatPressure(hpa)` | `'${hpa.round()} hPa'` or `'--'`. |
| `formatCloudCover(percent)` | `'$percent%'` or `'--'`. |
| `formatIsoClockTime(isoLocal)` | Slices `HH:MM` directly after `'T'` (avoids timezone shifts from `DateTime.parse`!), with `DateTime.tryParse` fallback; `'--:--'` on invalid input. |
| `formatLastUpdated(time, {now})` | `< 60s` → `'just now'`; `< 60m` → `'1 min ago'` / `'N mins ago'`; same calendar day → `'today, HH:MM'`; older → `'D Mon, HH:MM'`. |
| `dayShortLabel(date, {isToday})` | `'TODAY'` if `isToday`, else `'MON'`–`'SUN'` via `date.weekday - 1`. |

### Precision Consistency Across Screens
- **Home hero**: 1 decimal place (`10.0°` + `C`/`F` indicator).
- **Feels Like card**: 1 decimal place with unit (`8.0°C`).
- **Forecast strip, Places cards, Current Location card**: rounded whole degrees (`decimals: 0`).
- **Wind speed**: 1 decimal place (`20.0 km/h` / `12.4 mph`).

---

## 2. Detailed Explanation of `lib/utils/weather_codes.dart` (193 lines)

### Purpose
Translates WMO numeric weather codes returned by Open-Meteo into human-readable descriptions, vector `IconData` icons (no static emojis), and `AtmosphereCategory` enum values driving animations.

### Imports
- `package:material_ui/material_ui.dart`: Material `Icons`.

### Types & WMO Mapping Summary
- **`AtmosphereCategory`**: `clear`, `partlyCloudy`, `overcast`, `fog`, `drizzle`, `rain`, `heavyRain`, `snow`, `thunderstorm`.
- **`WeatherCondition`**: immutable bundle of `description`, `icon`, `category`.
- **`WeatherCodes.conditions`**: 28 WMO entries:
  - `0` Clear sky → `clear` (`wb_sunny_outlined`, or `nights_stay_outlined` when `!isDay`)
  - `1` Mainly clear, `2` Partly cloudy → `partlyCloudy` (`1` swaps to `nights_stay_outlined` when `!isDay`)
  - `3` Overcast → `overcast`
  - `45`, `48` Fog / depositing rime fog → `fog`
  - `51`, `53`, `55`, `56`, `57` Drizzle / freezing drizzle → `drizzle`
  - `61`, `63`, `66`, `80`, `81` Slight/moderate rain, freezing rain, showers → `rain`
  - `65`, `67`, `82` Heavy rain / heavy freezing rain / violent showers → `heavyRain`
  - `71`, `73`, `75`, `77`, `85`, `86` Snow / snow grains / snow showers → `snow`
  - `95`, `96`, `99` Thunderstorm (with/without hail) → `thunderstorm`
  - Unknown code fallback: `'Unknown condition'`, `Icons.cloud_outlined`, `AtmosphereCategory.overcast`.
- **Note**: `ForecastStrip` passes default `isDay: true` for daily summaries (since daily forecasts span day + night), whereas `HomeScreen` and `PlacesScreen` pass `weather.isDay ?? true`.

---

## Direct API Values vs Locally Derived Values

| Measurement / Label | Source |
|---|---|
| Temperature, Feels Like, Humidity, Wind Speed, Wind Direction, Precipitation, Pressure, Cloud Cover, `is_day`, WMO Code | Direct from **Open-Meteo Forecast API** (`current`) |
| Daily High/Low, Daily WMO Code, Sunrise, Sunset, Rain Probability Max | Direct from **Open-Meteo Forecast API** (`daily`) |
| US AQI, EU AQI, PM2.5, PM10 | Direct from **Open-Meteo Air Quality API** (`current`) |
| City, Region/State, Country | Direct from **BigDataCloud** or **Nominatim** (or **Open-Meteo Geocoding** for searched cities) |
| Fahrenheit / mph values | **Computed locally** in `WeatherUnits` |
| Compass label (`WSW`) | **Computed locally** from degree bearing in `WeatherUnits.compassDirection` |
| AQI Category (`Good`, `Fair`, etc.) | **Computed locally** from index thresholds in `AirQualityModel.category` |
| Local wall-clock hour for sky lighting | **Computed locally** from `utcOffsetSeconds` in `WeatherModel.localHour` |
| Relative update timestamp (`15 mins ago`) | **Computed locally** in `WeatherUnits.formatLastUpdated` |
| Day name (`TODAY`, `MON`–`SUN`) | **Computed locally** in `WeatherUnits.dayShortLabel` |
| Weather description, icon & animation category | **Mapped locally** from WMO code in `WeatherCodes` |
