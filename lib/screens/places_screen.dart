import 'package:material_ui/material_ui.dart';

import '../controllers/atmos_controller.dart';
import '../models/location_model.dart';
import '../utils/units.dart';
import '../utils/weather_codes.dart';
import '../widgets/city_search_sheet.dart';
import '../widgets/liquid_glass.dart';

class PlacesScreen extends StatelessWidget {
  final AtmosController controller;
  final VoidCallback onLocationSelected;

  const PlacesScreen({
    super.key,
    required this.controller,
    required this.onLocationSelected,
  });

  static const Color _silver = Color(0xFFBDBDBD);

  Future<void> _addPlace(BuildContext context) async {
    final selected = await showCitySearchSheet(
      context,
      controller: controller,
      title: 'Add a Place',
      hintText: 'Search city to save...',
      markSavedPlaces: true,
    );

    if (selected == null || !context.mounted) return;

    final added = await controller.addSavedPlace(selected);
    if (!context.mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          added
              ? 'Added ${selected.name} to Places.'
              : '${selected.name} is already saved.',
        ),
        backgroundColor: const Color(0xFF1A1C20),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _removePlace(
    BuildContext context,
    LocationModel place,
  ) async {
    await controller.removeSavedPlace(place);
    if (!context.mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Removed ${place.name}.'),
        backgroundColor: const Color(0xFF1A1C20),
        behavior: SnackBarBehavior.floating,
        action: SnackBarAction(
          label: 'UNDO',
          textColor: Colors.white,
          onPressed: () => controller.addSavedPlace(place),
        ),
      ),
    );
  }

  void _selectAndOpen(LocationModel place) {
    controller.selectLocation(place);
    onLocationSelected();
  }

  void _useCurrentGps() {
    controller.useCurrentLocation();
    onLocationSelected();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final savedPlaces = controller.savedPlaces;
        final activeLocation = controller.activeLocation;

        return Scaffold(
          backgroundColor: Colors.black,
          body: SafeArea(
            bottom: false,
            child: RefreshIndicator(
              color: Colors.white,
              backgroundColor: const Color(0xFF15171B),
              onRefresh: () => controller.refreshSavedPlaces(force: true),
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics(),
                ),
                slivers: [
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(22, 24, 22, 0),
                    sliver: SliverToBoxAdapter(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Your Places',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 30,
                              fontWeight: FontWeight.w300,
                              letterSpacing: -0.8,
                            ),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Weather around the world.',
                            style: TextStyle(
                              color: Colors.white54,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 24),
                          _buildAddPlaceCard(context),
                          const SizedBox(height: 16),
                          _buildCurrentLocationCard(activeLocation),
                          const SizedBox(height: 24),
                          Row(
                            children: [
                              const Expanded(
                                child: Text(
                                  'SAVED LOCATIONS',
                                  style: TextStyle(
                                    color: Colors.white38,
                                    fontSize: 10,
                                    letterSpacing: 2,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              if (controller.isRefreshingPlaces)
                                const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 1.5,
                                    color: Colors.white54,
                                  ),
                                )
                              else if (savedPlaces.isNotEmpty)
                                Text(
                                  '${savedPlaces.length}',
                                  style: const TextStyle(
                                    color: Colors.white38,
                                    fontSize: 11,
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 12),
                        ],
                      ),
                    ),
                  ),
                  if (savedPlaces.isEmpty)
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(22, 0, 22, 128),
                      sliver: SliverToBoxAdapter(
                        child: _buildEmptySavedState(),
                      ),
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(22, 0, 22, 128),
                      sliver: SliverList.builder(
                        itemCount: savedPlaces.length,
                        itemBuilder: (context, index) {
                          final place = savedPlaces[index];
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: RepaintBoundary(
                              child: _buildSavedPlaceCard(
                                context,
                                place,
                                isActive: activeLocation != null &&
                                    !activeLocation.isCurrentLocation &&
                                    activeLocation.isSamePlace(place),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildAddPlaceCard(BuildContext context) {
    return GestureDetector(
      onTap: () => _addPlace(context),
      child: LiquidGlass(
        radius: 20,
        blur: 0,
        color: const Color(0xFF141518),
        padding: const EdgeInsets.all(17),
        child: const Row(
          children: [
            Icon(
              Icons.add_location_alt_outlined,
              color: Colors.white,
              size: 22,
            ),
            SizedBox(width: 14),
            Expanded(
              child: Text(
                'Add a place',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 14.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            Icon(
              Icons.search_rounded,
              color: _silver,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCurrentLocationCard(
    LocationModel? activeLocation,
  ) {
    final isGpsActive = activeLocation?.isCurrentLocation == true;
    final weather = isGpsActive ? controller.activeWeather : null;
    final condition = weather == null
        ? null
        : WeatherCodes.getCondition(
            weather.weatherCode,
            isDay: weather.isDay ?? true,
          );

    return GestureDetector(
      onTap: _useCurrentGps,
      child: LiquidGlass(
        radius: 20,
        blur: 0,
        color: isGpsActive
            ? const Color(0x20FFFFFF)
            : const Color(0xFF111215),
        borderColor: isGpsActive
            ? Colors.white.withValues(alpha: 0.28)
            : Colors.white.withValues(alpha: 0.10),
        padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 15),
        child: Row(
          children: [
            Icon(
              Icons.my_location_rounded,
              color: isGpsActive ? Colors.white : _silver,
              size: 20,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Current Location',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    isGpsActive
                        ? activeLocation!.fullLabel
                        : 'Use device GPS for local weather',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white54,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            if (weather != null && condition != null) ...[
              const SizedBox(width: 10),
              Icon(condition.icon, color: _silver, size: 18),
              const SizedBox(width: 8),
              Text(
                WeatherUnits.formatTemperature(
                  weather.temperature,
                  controller.settings.temperatureUnit,
                  decimals: 0,
                ),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.w300,
                ),
              ),
            ] else
              const Icon(
                Icons.arrow_forward_ios_rounded,
                color: Colors.white38,
                size: 14,
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildSavedPlaceCard(
    BuildContext context,
    LocationModel place, {
    required bool isActive,
  }) {
    final state = controller.placeStateFor(place);
    final weather = state.weather;
    final unit = controller.settings.temperatureUnit;
    final condition = weather == null
        ? null
        : WeatherCodes.getCondition(
            weather.weatherCode,
            isDay: weather.isDay ?? true,
          );
    final subtitle = place.regionCountry.isNotEmpty
        ? place.regionCountry
        : place.coordinatesLabel;

    return Dismissible(
      key: ValueKey('saved_${place.cacheKey}'),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 22),
        decoration: BoxDecoration(
          color: const Color(0xFF2B1717),
          borderRadius: BorderRadius.circular(22),
        ),
        child: const Icon(
          Icons.delete_outline_rounded,
          color: Colors.white70,
        ),
      ),
      onDismissed: (_) => _removePlace(context, place),
      child: GestureDetector(
        onTap: () => _selectAndOpen(place),
        child: LiquidGlass(
          radius: 22,
          blur: 0,
          color: isActive
              ? const Color(0x1EFFFFFF)
              : const Color(0xFF121317),
          borderColor: isActive
              ? Colors.white.withValues(alpha: 0.28)
              : Colors.white.withValues(alpha: 0.11),
          padding: const EdgeInsets.fromLTRB(18, 16, 10, 16),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            place.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 17,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        if (isActive) ...[
                          const SizedBox(width: 8),
                          const Text(
                            'ACTIVE',
                            style: TextStyle(
                              color: Colors.white54,
                              fontSize: 9,
                              letterSpacing: 1.4,
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white54,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (weather != null && condition != null)
                      Row(
                        children: [
                          Icon(condition.icon, color: _silver, size: 14),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              state.isCached && state.savedAt != null
                                  ? '${condition.description} · Cached ${WeatherUnits.formatLastUpdated(state.savedAt!)}'
                                  : condition.description,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white38,
                                fontSize: 11,
                              ),
                            ),
                          ),
                        ],
                      )
                    else if (state.errorMessage != null)
                      Text(
                        state.errorMessage!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white38,
                          fontSize: 11,
                        ),
                      )
                    else if (state.isLoading)
                      const Text(
                        'Updating weather...',
                        style: TextStyle(
                          color: Colors.white38,
                          fontSize: 11,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              if (weather != null)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      WeatherUnits.formatTemperature(
                        weather.temperature,
                        unit,
                        decimals: 0,
                      ),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 29,
                        fontWeight: FontWeight.w200,
                        height: 1,
                      ),
                    ),
                    if (weather.todayForecast != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        '${WeatherUnits.formatTemperature(weather.todayForecast!.maxTemperature, unit, decimals: 0)} / '
                        '${WeatherUnits.formatTemperature(weather.todayForecast!.minTemperature, unit, decimals: 0)}',
                        style: const TextStyle(
                          color: Colors.white54,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ],
                )
              else if (state.isLoading)
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 1.5,
                    color: Colors.white54,
                  ),
                )
              else
                const Text(
                  '--',
                  style: TextStyle(
                    color: Colors.white38,
                    fontSize: 22,
                    fontWeight: FontWeight.w200,
                  ),
                ),
              IconButton(
                tooltip: 'Remove ${place.name}',
                onPressed: () => _removePlace(context, place),
                icon: const Icon(
                  Icons.close_rounded,
                  color: Colors.white38,
                  size: 18,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptySavedState() {
    return LiquidGlass(
      radius: 22,
      blur: 0,
      color: const Color(0xFF0E0F12),
      padding: const EdgeInsets.symmetric(vertical: 38, horizontal: 24),
      child: const Column(
        children: [
          Icon(
            Icons.public_rounded,
            color: Colors.white24,
            size: 38,
          ),
          SizedBox(height: 14),
          Text(
            'No saved places yet.',
            style: TextStyle(
              color: Colors.white70,
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          ),
          SizedBox(height: 6),
          Text(
            'Tap "Add a place" to save cities and compare their weather.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white38,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}
