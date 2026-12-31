import 'package:material_ui/material_ui.dart';

import '../models/app_settings.dart';
import '../models/weather_model.dart';
import '../utils/units.dart';
import 'liquid_glass.dart';

class WeatherDetailsGrid extends StatelessWidget {
  final WeatherModel weather;
  final AppSettings settings;

  const WeatherDetailsGrid({
    super.key,
    required this.weather,
    required this.settings,
  });

  static const Color _silver = Color(0xFFBDBDBD);

  @override
  Widget build(BuildContext context) {
    final today = weather.todayForecast;
    final cards = <_MetricTileData>[
      _MetricTileData(
        icon: Icons.thermostat_outlined,
        label: 'FEELS LIKE',
        value: weather.feelsLike != null
            ? WeatherUnits.formatTemperature(
                weather.feelsLike!,
                settings.temperatureUnit,
                decimals: 1,
                includeUnit: true,
              )
            : 'Unavailable',
        caption: weather.feelsLike != null
            ? 'Apparent temperature'
            : 'Not reported',
      ),
      _MetricTileData(
        icon: Icons.water_drop_outlined,
        label: 'HUMIDITY',
        value: weather.humidity != null
            ? WeatherUnits.formatHumidity(weather.humidity)
            : 'Unavailable',
        caption: weather.humidity != null ? 'Relative humidity' : 'Not reported',
      ),
      _MetricTileData(
        icon: Icons.air_rounded,
        label: 'WIND',
        value: WeatherUnits.formatWindSpeed(
          weather.windSpeed,
          settings.windSpeedUnit,
        ),
        caption: WeatherUnits.formatWindDirection(weather.windDirection),
      ),
      _MetricTileData(
        icon: Icons.umbrella_outlined,
        label: 'PRECIPITATION',
        value: weather.precipitation != null
            ? WeatherUnits.formatPrecipitation(weather.precipitation)
            : 'Unavailable',
        caption: today?.precipitationProbabilityMax != null
            ? 'Chance today: ${today!.precipitationProbabilityMax}%'
            : 'Current rainfall',
      ),
      if (weather.pressureMsl != null)
        _MetricTileData(
          icon: Icons.speed_rounded,
          label: 'PRESSURE',
          value: WeatherUnits.formatPressure(weather.pressureMsl),
          caption: 'Mean sea level',
        ),
      if (weather.cloudCover != null)
        _MetricTileData(
          icon: Icons.cloud_outlined,
          label: 'CLOUD COVER',
          value: WeatherUnits.formatCloudCover(weather.cloudCover),
          caption: 'Total sky coverage',
        ),
    ];

    final rows = <Widget>[];
    for (int i = 0; i < cards.length; i += 2) {
      final first = cards[i];
      final second = i + 1 < cards.length ? cards[i + 1] : null;
      rows.add(
        Row(
          children: [
            Expanded(child: _MetricCard(data: first)),
            const SizedBox(width: 12),
            Expanded(
              child: second != null
                  ? _MetricCard(data: second)
                  : const SizedBox.shrink(),
            ),
          ],
        ),
      );
      if (i + 2 < cards.length) {
        rows.add(const SizedBox(height: 12));
      }
    }

    return Column(children: rows);
  }
}

class _MetricTileData {
  final IconData icon;
  final String label;
  final String value;
  final String caption;

  const _MetricTileData({
    required this.icon,
    required this.label,
    required this.value,
    required this.caption,
  });
}

class _MetricCard extends StatelessWidget {
  final _MetricTileData data;

  const _MetricCard({required this.data});

  @override
  Widget build(BuildContext context) {
    return LiquidGlass(
      radius: 20,
      padding: const EdgeInsets.all(16),
      blur: 0,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                data.icon,
                color: WeatherDetailsGrid._silver,
                size: 18,
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  data.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white38,
                    fontSize: 9.5,
                    letterSpacing: 1.4,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            data.value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w500,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            data.caption,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white54,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }
}
