import 'package:material_ui/material_ui.dart';

import '../controllers/atmos_controller.dart';
import '../models/location_model.dart';
import '../models/location_status.dart';
import '../models/weather_model.dart';
import '../utils/units.dart';
import '../utils/weather_codes.dart';
import '../widgets/air_quality_card.dart';
import '../widgets/city_search_sheet.dart';
import '../widgets/forecast_strip.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/sun_cycle_card.dart';
import '../widgets/weather_atmosphere.dart';
import '../widgets/weather_details_grid.dart';

class HomeScreen extends StatefulWidget {
  final AtmosController controller;

  const HomeScreen({
    super.key,
    required this.controller,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _atmosphereController;
  bool _appResumed = true;

  static const Color _silver = Color(0xFFBDBDBD);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _atmosphereController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 12),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimationPlayback();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appResumed = state == AppLifecycleState.resumed;
    _syncAnimationPlayback();
  }

  void _syncAnimationPlayback() {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (_appResumed && !reduceMotion) {
      if (!_atmosphereController.isAnimating) {
        _atmosphereController.repeat();
      }
    } else if (_atmosphereController.isAnimating) {
      _atmosphereController.stop();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _atmosphereController.dispose();
    super.dispose();
  }

  Future<void> _openSearch() async {
    final selected = await showCitySearchSheet(
      context,
      controller: widget.controller,
      title: 'Search Location',
      hintText: 'Enter city name...',
    );

    if (selected != null && mounted) {
      await widget.controller.selectLocation(selected);
    }
  }

  Future<void> _toggleSavePlace(LocationModel location) async {
    final controller = widget.controller;
    if (controller.isPlaceSaved(location)) {
      await controller.removeSavedPlace(location);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Removed ${location.name} from Places.'),
          backgroundColor: const Color(0xFF1A1C20),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } else {
      await controller.addSavedPlace(location);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Saved ${location.name} to Places.'),
          backgroundColor: const Color(0xFF1A1C20),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final controller = widget.controller;
        final location = controller.activeLocation;
        final weather = controller.activeWeather;
        final isDay = weather?.isDay ?? true;
        final condition = weather == null
            ? null
            : WeatherCodes.getCondition(weather.weatherCode, isDay: isDay);
        final localHour = weather?.localHour() ?? DateTime.now().hour;

        return Scaffold(
          backgroundColor: Colors.black,
          body: Stack(
            children: [
              Positioned.fill(
                child: WeatherAtmosphere(
                  animation: _atmosphereController,
                  weatherCode: weather?.weatherCode ?? 0,
                  windSpeed: weather?.windSpeed ?? 0,
                  localHour: localHour,
                  isDay: weather?.isDay,
                ),
              ),
              Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.black.withValues(alpha: 0.22),
                          Colors.transparent,
                          Colors.black.withValues(alpha: 0.62),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              SafeArea(
                bottom: false,
                child: RepaintBoundary(
                  child: Column(
                    children: [
                      _buildTopBar(controller, location),
                      Expanded(
                        child: _buildMainContent(
                          controller,
                          location,
                          weather,
                          condition,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildTopBar(AtmosController controller, LocationModel? location) {
    final isGps = location?.isCurrentLocation == true;
    final subtitle = location == null
        ? null
        : (location.regionCountry.isNotEmpty
            ? location.regionCountry
            : (isGps ? location.coordinatesLabel : null));

    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 6),
      child: Row(
        children: [
          IconButton(
            onPressed: controller.isDetectingLocation
                ? null
                : () => controller.useCurrentLocation(),
            tooltip: 'Use current GPS location',
            icon: controller.isDetectingLocation
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 1.8,
                      color: Colors.white,
                    ),
                  )
                : Icon(
                    isGps
                        ? Icons.my_location_rounded
                        : Icons.location_searching_rounded,
                    color: isGps ? Colors.white : _silver,
                    size: 20,
                  ),
          ),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  location?.name ?? 'Select a location',
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w500,
                    letterSpacing: 0.3,
                  ),
                ),
                if (subtitle != null && subtitle.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white54,
                      fontSize: 11,
                      letterSpacing: 0.7,
                    ),
                  ),
                ],
                if (isGps) ...[
                  const SizedBox(height: 3),
                  const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.near_me_outlined,
                        color: Colors.white38,
                        size: 10,
                      ),
                      SizedBox(width: 4),
                      Text(
                        'CURRENT LOCATION',
                        style: TextStyle(
                          color: Colors.white38,
                          fontSize: 9,
                          letterSpacing: 1.5,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          IconButton(
            onPressed: _openSearch,
            tooltip: 'Search cities',
            icon: const Icon(
              Icons.search_rounded,
              color: Colors.white,
              size: 23,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMainContent(
    AtmosController controller,
    LocationModel? location,
    WeatherModel? weather,
    WeatherCondition? condition,
  ) {
    if (controller.isDetectingLocation && location == null) {
      return _buildLoading(
        title: 'LOCATING DEVICE',
        subtitle: 'Acquiring your current GPS position...',
      );
    }

    if (controller.isLoadingWeather && weather == null && location != null) {
      return _buildLoading(
        title: 'READING THE ATMOSPHERE',
        subtitle: 'Loading live weather for ${location.name}...',
      );
    }

    if (location == null) {
      return _buildLocationUnavailableState(controller);
    }

    if (weather == null || condition == null) {
      return _buildWeatherUnavailableState(controller, location);
    }

    final showStatusBanner = controller.isShowingCached ||
        controller.isOffline ||
        controller.weatherError != null;

    return RefreshIndicator(
      color: Colors.white,
      backgroundColor: const Color(0xFF15171B),
      onRefresh: () => controller.refreshActiveWeather(),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 128),
        child: Column(
          children: [
            if (showStatusBanner) ...[
              _buildStatusBanner(controller, location),
              const SizedBox(height: 16),
            ],
            if (controller.isLoadingWeather) ...[
              const SizedBox(
                height: 2,
                child: LinearProgressIndicator(
                  color: Colors.white70,
                  backgroundColor: Colors.white12,
                ),
              ),
              const SizedBox(height: 14),
            ],
            const SizedBox(height: 26),
            _buildHeroSection(controller, location, weather, condition),
            const SizedBox(height: 46),
            WeatherDetailsGrid(
              weather: weather,
              settings: controller.settings,
            ),
            if (weather.todayForecast != null) ...[
              const SizedBox(height: 12),
              SunCycleCard(today: weather.todayForecast!),
            ],
            const SizedBox(height: 12),
            AirQualityCard(airQuality: weather.airQuality),
            const SizedBox(height: 30),
            ForecastStrip(
              forecast: weather.forecast,
              settings: controller.settings,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeroSection(
    AtmosController controller,
    LocationModel location,
    WeatherModel weather,
    WeatherCondition condition,
  ) {
    final unit = controller.settings.temperatureUnit;
    final today = weather.todayForecast;
    final isSaved = controller.isPlaceSaved(location);
    final updatedAt = controller.activeWeatherSavedAt ?? weather.fetchedAt;
    final updatedLabel = WeatherUnits.formatLastUpdated(updatedAt);

    return SizedBox(
      width: double.infinity,
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  WeatherUnits.formatTemperature(
                    weather.temperature,
                    unit,
                    decimals: 1,
                  ),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 100,
                    fontWeight: FontWeight.w200,
                    letterSpacing: -6,
                    height: 1,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Text(
                    controller.settings.useCelsius ? 'C' : 'F',
                    style: const TextStyle(
                      color: Colors.white54,
                      fontSize: 20,
                      fontWeight: FontWeight.w300,
                      letterSpacing: 1,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(condition.icon, color: _silver, size: 18),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  condition.description.toUpperCase(),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: _silver,
                    fontSize: 12.5,
                    letterSpacing: 3.4,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
          if (today != null) ...[
            const SizedBox(height: 12),
            Text(
              'H ${WeatherUnits.formatTemperature(today.maxTemperature, unit, decimals: 0)}  ·  '
              'L ${WeatherUnits.formatTemperature(today.minTemperature, unit, decimals: 0)}',
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 13,
                letterSpacing: 1.2,
                fontWeight: FontWeight.w400,
              ),
            ),
          ],
          const SizedBox(height: 10),
          Text(
            controller.isShowingCached
                ? 'CACHED · UPDATED ${updatedLabel.toUpperCase()}'
                : (weather.observedTimeLocal != null
                    ? 'LIVE · OBS ${WeatherUnits.formatIsoClockTime(weather.observedTimeLocal)} LOCAL'
                    : 'LIVE · UPDATED ${updatedLabel.toUpperCase()}'),
            style: const TextStyle(
              color: Colors.white38,
              fontSize: 9.5,
              letterSpacing: 1.8,
            ),
          ),
          if (!location.isCurrentLocation) ...[
            const SizedBox(height: 16),
            GestureDetector(
              onTap: () => _toggleSavePlace(location),
              child: LiquidGlass(
                radius: 24,
                blur: 0,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 7,
                ),
                borderColor: isSaved
                    ? Colors.white.withValues(alpha: 0.28)
                    : Colors.white.withValues(alpha: 0.14),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      isSaved
                          ? Icons.bookmark_rounded
                          : Icons.bookmark_add_outlined,
                      size: 14,
                      color: isSaved ? Colors.white : _silver,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      isSaved ? 'Saved in Places' : 'Save to Places',
                      style: TextStyle(
                        color: isSaved ? Colors.white : _silver,
                        fontSize: 11,
                        letterSpacing: 0.4,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStatusBanner(
    AtmosController controller,
    LocationModel location,
  ) {
    final savedAt = controller.activeWeatherSavedAt;
    final cachedSuffix = savedAt == null
        ? 'Showing cached observation for ${location.name}.'
        : 'Cached for ${location.name} · Updated ${WeatherUnits.formatLastUpdated(savedAt)}';

    final message = controller.weatherError != null
        ? '${controller.weatherError!} $cachedSuffix'
        : (controller.isOffline
            ? 'Offline · $cachedSuffix'
            : cachedSuffix);

    return LiquidGlass(
      radius: 16,
      blur: 0,
      color: const Color(0xCC17181C),
      padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
      child: Row(
        children: [
          Icon(
            controller.isOffline
                ? Icons.cloud_off_outlined
                : Icons.history_rounded,
            color: Colors.white70,
            size: 19,
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 11.5,
                height: 1.35,
              ),
            ),
          ),
          IconButton(
            tooltip: 'Retry weather request',
            onPressed: controller.isLoadingWeather
                ? null
                : () => controller.refreshActiveWeather(),
            icon: const Icon(
              Icons.refresh_rounded,
              color: Colors.white,
              size: 20,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoading({
    required String title,
    required String subtitle,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SizedBox(
              width: 48,
              height: 48,
              child: CircularProgressIndicator(
                strokeWidth: 1.5,
                color: Colors.white,
                backgroundColor: Colors.white12,
              ),
            ),
            const SizedBox(height: 24),
            Text(
              title,
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 11,
                letterSpacing: 2.2,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white38,
                fontSize: 12.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLocationUnavailableState(AtmosController controller) {
    final errorState = controller.locationErrorState;
    final fallback = controller.lastCachedFallback;
    final message = controller.locationError ??
        'Allow location access to see your local weather, or search for a city.';

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(26, 20, 26, 120),
        child: LiquidGlass(
          radius: 26,
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                errorState == LocationAccessState.serviceDisabled
                    ? Icons.location_disabled_rounded
                    : Icons.location_off_outlined,
                size: 46,
                color: _silver,
              ),
              const SizedBox(height: 18),
              const Text(
                'LOCATION UNAVAILABLE',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 13.5,
                  letterSpacing: 2.1,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white60,
                  fontSize: 13,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 22),
              if (errorState == LocationAccessState.serviceDisabled)
                _actionButton(
                  icon: Icons.settings_outlined,
                  label: 'OPEN LOCATION SETTINGS',
                  primary: true,
                  onPressed: () => controller.openLocationSettings(),
                )
              else if (errorState == LocationAccessState.deniedForever)
                _actionButton(
                  icon: Icons.settings_applications_outlined,
                  label: 'OPEN APP SETTINGS',
                  primary: true,
                  onPressed: () => controller.openAppSettings(),
                )
              else
                _actionButton(
                  icon: Icons.my_location_rounded,
                  label: 'TRY GPS AGAIN',
                  primary: true,
                  onPressed: () => controller.useCurrentLocation(),
                ),
              const SizedBox(height: 10),
              _actionButton(
                icon: Icons.search_rounded,
                label: 'SEARCH A CITY',
                onPressed: _openSearch,
              ),
              if (errorState == LocationAccessState.serviceDisabled ||
                  errorState == LocationAccessState.deniedForever) ...[
                const SizedBox(height: 6),
                TextButton(
                  onPressed: () => controller.useCurrentLocation(),
                  child: const Text(
                    'Retry GPS detection',
                    style: TextStyle(color: Colors.white60, fontSize: 12),
                  ),
                ),
              ],
              if (fallback != null) ...[
                const SizedBox(height: 10),
                Divider(color: Colors.white.withValues(alpha: 0.08)),
                const SizedBox(height: 8),
                TextButton.icon(
                  onPressed: () => controller.showLastCachedObservation(),
                  icon: const Icon(
                    Icons.history_rounded,
                    size: 16,
                    color: _silver,
                  ),
                  label: Text(
                    'View saved weather: ${fallback.location.name}',
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildWeatherUnavailableState(
    AtmosController controller,
    LocationModel location,
  ) {
    final errorText = controller.weatherError ??
        'No cached weather is available for ${location.name} yet.';

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(26, 20, 26, 120),
        child: LiquidGlass(
          radius: 26,
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.cloud_off_outlined,
                size: 46,
                color: _silver,
              ),
              const SizedBox(height: 18),
              const Text(
                'WEATHER UNAVAILABLE',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 13.5,
                  letterSpacing: 2.1,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Location is set to ${location.fullLabel}.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 12.5,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                errorText,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white54,
                  fontSize: 12.5,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 22),
              _actionButton(
                icon: Icons.refresh_rounded,
                label: 'RETRY WEATHER',
                primary: true,
                onPressed: () => controller.refreshActiveWeather(),
              ),
              const SizedBox(height: 10),
              _actionButton(
                icon: Icons.search_rounded,
                label: 'CHOOSE ANOTHER CITY',
                onPressed: _openSearch,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _actionButton({
    required IconData icon,
    required String label,
    required VoidCallback onPressed,
    bool primary = false,
  }) {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: onPressed,
        icon: Icon(icon, size: 17),
        label: Text(
          label,
          style: const TextStyle(
            fontSize: 11.5,
            letterSpacing: 1.2,
            fontWeight: FontWeight.w500,
          ),
        ),
        style: OutlinedButton.styleFrom(
          foregroundColor: primary ? Colors.black : Colors.white,
          backgroundColor: primary ? Colors.white : Colors.transparent,
          side: BorderSide(
            color: primary
                ? Colors.white
                : Colors.white.withValues(alpha: 0.22),
          ),
          padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
    );
  }
}
