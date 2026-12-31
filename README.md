# ATMOS — Weather App

<p align="center">
  <img src="assets/icon/app_icon.png" width="120" alt="ATMOS App Icon"/>
</p>

<h3 align="center">A minimal, atmospheric weather experience.</h3>

<p align="center">
  A modern Flutter weather application featuring real-time weather updates, atmospheric animations, location tracking and a premium liquid-glass interface.
</p>

---

## Overview

**ATMOS** is a modern weather application built using Flutter and powered by Open-Meteo APIs.

Designed around a minimal black-and-silver aesthetic, ATMOS combines essential weather information with smooth atmospheric animations and a clean user interface.

The application provides real-time weather conditions, air quality information, weather forecasts and location management in one place.

## Screenshots

<p align="center">
  <img src="assets/screenshots/home.png" width="220" alt="ATMOS Home Screen"/>
  &nbsp;&nbsp;
  <img src="assets/screenshots/places.png" width="220" alt="ATMOS Places Screen"/>
</p>

<p align="center">
  <img src="assets/screenshots/settings.png" width="220" alt="ATMOS Settings Screen"/>
  &nbsp;&nbsp;
  <img src="assets/screenshots/search_place.png" width="220" alt="ATMOS Search Place Screen"/>
</p>

## Features

### Weather Information
- Real-time weather conditions.
- Current and feels-like temperature.
- Humidity and atmospheric pressure.
- Wind speed and direction.
- Precipitation information.
- Sunrise and sunset timings.
- Seven-day weather forecast.

### Location Management
- Automatic current-location detection using GPS.
- Search for cities and locations.
- Save and manage multiple places.
- View weather information for saved locations.
- Switch between saved locations.

### Air Quality
- Air Quality Index (AQI).
- PM2.5 and PM10 measurements.
- Air quality information alongside weather conditions.

### Visual Experience
- Minimal black-and-silver design.
- Liquid-glass interface elements.
- Weather-responsive atmospheric animations.
- Animated rain, clouds, wind, fog and other weather conditions.
- Floating bottom navigation.
- Smooth screen transitions.

### Settings and Offline Support
- Celsius and Fahrenheit temperature units.
- Kilometres per hour and miles per hour wind-speed units.
- Persistent application preferences.
- Local weather caching.
- Previously fetched weather information available when offline.
- Location permission handling.

## Technology Stack

| Technology | Purpose |
|---|---|
| Flutter | Cross-platform application framework |
| Dart | Programming language |
| Open-Meteo API | Weather and forecast information |
| Geolocator | GPS and location services |
| HTTP | API communication |
| SharedPreferences | Local storage and caching |
| CustomPainter | Atmospheric weather animations |
| Material UI | UI components |

## APIs and Data Sources

ATMOS uses Open-Meteo services to retrieve weather information.

- [Open-Meteo Weather API](https://open-meteo.com/)
- [Open-Meteo Geocoding API](https://open-meteo.com/en/docs/geocoding-api)
- [Open-Meteo Air Quality API](https://open-meteo.com/en/docs/air-quality-api)

The standard Open-Meteo endpoints used in this project do not require an API key.

## Project Structure

```text
weather_app/
│
├── android/
├── assets/
│   ├── icon/
│   └── screenshots/
│
├── docs/
│
├── lib/
│   ├── controllers/
│   ├── models/
│   ├── screens/
│   ├── services/
│   ├── storage/
│   ├── utils/
│   ├── widgets/
│   └── main.dart
│
├── test/
│
├── pubspec.yaml
└── README.md
```

The application follows a modular architecture that separates UI components, application logic, API communication, data models and local storage.

## Installation and Setup

### Prerequisites

- Flutter SDK
- Dart SDK
- Android Studio or Visual Studio Code
- Android device or emulator

### 1. Clone the repository

```bash
git clone https://github.com/Ijaz06/ATMOS---Weather-App.git
```

### 2. Navigate to the project directory

```bash
cd ATMOS---Weather-App
```

### 3. Install dependencies

```bash
flutter pub get
```

### 4. Run the application

```bash
flutter run
```

## Testing

Run Flutter static analysis:

```bash
flutter analyze
```

Run automated tests:

```bash
flutter test
```

## Permissions

ATMOS uses device location services to identify the user's current location and retrieve relevant weather information.

Location permission can be denied, and users can still search for locations manually.

## Future Improvements

- Home-screen weather widget.
- Severe weather alerts.
- Interactive weather maps.
- Additional weather visualizations.

## Developer

**Ijaz**

AI & Data Science Student

Interested in Flutter, Full-Stack Development and building practical applications.

GitHub: [@Ijaz06](https://github.com/Ijaz06)

Project Repository: [ATMOS — Weather App](https://github.com/Ijaz06/ATMOS---Weather-App)

## License

This project was developed for educational and portfolio purposes. No formal open-source license has been specified.