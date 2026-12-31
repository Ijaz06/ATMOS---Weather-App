import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:weather_app/controllers/atmos_controller.dart';
import 'package:weather_app/main.dart';
import 'package:weather_app/models/air_quality_model.dart';
import 'package:weather_app/models/location_model.dart';
import 'package:weather_app/models/location_status.dart';
import 'package:weather_app/models/weather_model.dart';
import 'package:weather_app/services/air_quality_service.dart';
import 'package:weather_app/services/api_client.dart';
import 'package:weather_app/services/connectivity_service.dart';
import 'package:weather_app/services/geocoding_service.dart';
import 'package:weather_app/services/location_service.dart';
import 'package:weather_app/services/reverse_geocoding_service.dart';
import 'package:weather_app/services/weather_service.dart';
import 'package:weather_app/storage/weather_cache.dart';
import 'package:weather_app/widgets/weather_atmosphere.dart';

class _TestLocationService extends LocationService {
  LocationFailure? failure;

  @override
  Future<LocationStatusSnapshot> checkStatus() async =>
      const LocationStatusSnapshot(
        state: LocationAccessState.granted,
        serviceEnabled: true,
        summary: 'Allowed',
        detail: 'Ready to detect your current location.',
      );

  @override
  Future<Position> detectCurrentPosition({
    bool requestPermissionIfDenied = true,
  }) async {
    if (failure != null) throw failure!;
    return Position(
      longitude: -0.1278,
      latitude: 51.5074,
      timestamp: DateTime(2026, 12, 31, 13, 0),
      accuracy: 20,
      altitude: 0,
      altitudeAccuracy: 0,
      heading: 0,
      headingAccuracy: 0,
      speed: 0,
      speedAccuracy: 0,
    );
  }
}

class _TestReverseGeocoding extends ReverseGeocodingService {
  _TestReverseGeocoding(ApiClient api) : super(apiClient: api);

  @override
  Future<LocationModel> resolveLocation({
    required double latitude,
    required double longitude,
  }) async {
    return const LocationModel(
      name: 'London',
      admin1: 'England',
      country: 'United Kingdom',
      latitude: 51.5074,
      longitude: -0.1278,
      isCurrentLocation: true,
    );
  }
}

class _TestWeatherService extends WeatherService {
  _TestWeatherService(ApiClient api) : super(apiClient: api);

  @override
  Future<WeatherModel> getWeather(LocationModel location) async {
    return WeatherModel(
      temperature: 10.0,
      feelsLike: 8.0,
      humidity: 70,
      precipitation: 0.4,
      windSpeed: 20.0,
      windDirection: 180,
      pressureMsl: 1012.0,
      cloudCover: 45,
      isDay: true,
      weatherCode: 2,
      utcOffsetSeconds: 0,
      timezone: 'Europe/London',
      fetchedAt: DateTime.now(),
      airQuality: const AirQualityModel(
        europeanAqi: 22,
        usAqi: 28,
        pm25: 5.2,
        pm10: 11.4,
      ),
      forecast: List.generate(
        7,
        (index) => DailyForecast(
          date: DateTime(2026, 12, 31).add(Duration(days: index)),
          maxTemperature: 12.0 + index,
          minTemperature: 5.0 + index,
          weatherCode: index.isEven ? 2 : 61,
          sunrise: '2026-12-31T08:06',
          sunset: '2026-12-31T16:00',
          precipitationProbabilityMax: 15 + index * 5,
        ),
      ),
    );
  }
}

class _TestAirQualityService extends AirQualityService {
  _TestAirQualityService(ApiClient api) : super(apiClient: api);

  @override
  Future<AirQualityModel?> getAirQuality(LocationModel location) async =>
      const AirQualityModel(
        europeanAqi: 22,
        usAqi: 28,
        pm25: 5.2,
        pm10: 11.4,
      );
}

class _TestGeocodingService extends GeocodingService {
  _TestGeocodingService(ApiClient api) : super(apiClient: api);

  @override
  Future<List<LocationModel>> searchCity(String city, {int count = 10}) async {
    return const [
      LocationModel(
        name: 'Tokyo',
        admin1: 'Tokyo',
        country: 'Japan',
        latitude: 35.6762,
        longitude: 139.6503,
      ),
    ];
  }
}

class _TestConnectivity extends ConnectivityService {
  @override
  Stream<bool> get onOnlineChanged => const Stream.empty();

  @override
  Future<bool> isOnline() async => true;
}

AtmosController _buildController({_TestLocationService? loc}) {
  final api = ApiClient(client: MockClient((_) async => http.Response('{}', 200)));
  return AtmosController(
    apiClient: api,
    weatherService: _TestWeatherService(api),
    airQualityService: _TestAirQualityService(api),
    geocodingService: _TestGeocodingService(api),
    reverseGeocodingService: _TestReverseGeocoding(api),
    locationService: loc ?? _TestLocationService(),
    connectivityService: _TestConnectivity(),
    cache: WeatherCache(),
    ownsApiClient: true,
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    PackageInfo.setMockInitialValues(
      appName: 'ATMOS',
      packageName: 'com.example.weather_app',
      version: '1.0.0',
      buildNumber: '1',
      buildSignature: '',
    );
  });

  testWidgets('displays dashboard metrics and updates units live via Settings',
      (tester) async {
    final controller = _buildController();
    await controller.initialize();

    await tester.pumpWidget(
      WeatherApp(controller: controller, autoInitialize: false),
    );
    await tester.pump();

    expect(find.text('London'), findsOneWidget);
    expect(find.text('CURRENT LOCATION'), findsOneWidget);
    expect(find.text('10.0°'), findsOneWidget);
    expect(find.text('70%'), findsOneWidget);
    expect(find.text('20.0 km/h'), findsOneWidget);
    expect(find.text('08:06'), findsOneWidget);
    expect(find.text('16:00'), findsOneWidget);
    expect(find.text('NEXT 7 DAYS'), findsOneWidget);
    expect(find.text('AIR QUALITY'), findsOneWidget);

    // Navigate to Settings tab and switch units to Fahrenheit & mph.
    await tester.tap(find.byIcon(Icons.settings_rounded));
    await tester.pump(const Duration(milliseconds: 350));

    final switches = find.byType(Switch);
    expect(switches, findsNWidgets(3));
    await tester.tap(switches.at(0)); // Celsius -> Fahrenheit
    await tester.tap(switches.at(1)); // km/h -> mph
    await tester.pump();

    // Scroll down to verify About ATMOS & dynamic version info.
    final settingsScroll = find.descendant(
      of: find.byType(ListView).last,
      matching: find.byType(Scrollable),
    );
    await tester.scrollUntilVisible(
      find.text('ATMOS'),
      250,
      scrollable: settingsScroll,
    );
    expect(find.text('ATMOS'), findsOneWidget);
    expect(find.text('Version 1.0.0 (1)'), findsOneWidget);

    // Return to Home and verify updated units rendered live.
    await tester.tap(find.byIcon(Icons.home_rounded));
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.text('50.0°'), findsOneWidget);
    expect(find.text('12.4 mph'), findsOneWidget);

    controller.dispose();
  });

  testWidgets('Places screen adds and displays saved city', (tester) async {
    final controller = _buildController();
    await controller.initialize();

    await tester.pumpWidget(
      WeatherApp(controller: controller, autoInitialize: false),
    );
    await tester.pump();

    await tester.tap(find.byIcon(Icons.location_on_rounded));
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.text('Your Places'), findsOneWidget);
    await tester.tap(find.text('Add a place'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    await tester.enterText(find.byType(TextField), 'Tokyo');
    await tester.tap(find.byTooltip('Search city'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.widgetWithText(ListTile, 'Tokyo'), findsOneWidget);
    await tester.tap(find.widgetWithText(ListTile, 'Tokyo'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(controller.savedPlaces.map((p) => p.name), contains('Tokyo'));
    controller.dispose();
  });

  testWidgets('shows actionable settings button when GPS permission deniedForever',
      (tester) async {
    final loc = _TestLocationService()
      ..failure = const LocationFailure(
        state: LocationAccessState.deniedForever,
        message: 'Location permission is permanently denied.',
      );
    final controller = _buildController(loc: loc);
    await controller.initialize();

    await tester.pumpWidget(
      WeatherApp(controller: controller, autoInitialize: false),
    );
    await tester.pump();

    expect(find.text('LOCATION UNAVAILABLE'), findsOneWidget);
    expect(find.text('OPEN APP SETTINGS'), findsOneWidget);
    expect(find.text('SEARCH A CITY'), findsOneWidget);

    controller.dispose();
  });

  testWidgets('WeatherAtmosphere paints all weather codes safely', (tester) async {
    final controller = AnimationController(
      vsync: tester,
      duration: const Duration(seconds: 2),
    );
    const codes = [0, 1, 2, 3, 45, 51, 61, 65, 71, 82, 95];

    for (final code in codes) {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: WeatherAtmosphere(
              animation: controller,
              weatherCode: code,
              windSpeed: 28,
              localHour: code.isEven ? 18 : 23,
              isDay: code.isEven,
            ),
          ),
        ),
      );
      controller.value = 0.2;
      await tester.pump();
    }

    controller.dispose();
  });
}
