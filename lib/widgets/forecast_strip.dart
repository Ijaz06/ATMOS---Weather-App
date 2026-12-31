import 'package:material_ui/material_ui.dart';

import '../models/app_settings.dart';
import '../models/weather_model.dart';
import '../utils/units.dart';
import '../utils/weather_codes.dart';
import 'liquid_glass.dart';

class ForecastStrip extends StatelessWidget {
  final List<DailyForecast> forecast;
  final AppSettings settings;

  const ForecastStrip({
    super.key,
    required this.forecast,
    required this.settings,
  });

  static const Color _silver = Color(0xFFBDBDBD);

  @override
  Widget build(BuildContext context) {
    if (forecast.isEmpty) return const SizedBox.shrink();

    final dayCountLabel = forecast.length == 7
        ? 'NEXT 7 DAYS'
        : 'NEXT ${forecast.length} DAYS';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                dayCountLabel,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 2,
                ),
              ),
            ),
            const Icon(
              Icons.calendar_today_outlined,
              color: Colors.white38,
              size: 16,
            ),
          ],
        ),
        const SizedBox(height: 14),
        SizedBox(
          height: 162,
          child: RepaintBoundary(
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              addAutomaticKeepAlives: false,
              itemCount: forecast.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (context, index) {
                final day = forecast[index];
                final condition = WeatherCodes.getCondition(day.weatherCode);
                final isToday = index == 0;
                final precipProb = day.precipitationProbabilityMax;

                return SizedBox(
                  width: 106,
                  child: LiquidGlass(
                    radius: 20,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 14,
                    ),
                    blur: 0,
                    borderColor: isToday
                        ? Colors.white.withValues(alpha: 0.25)
                        : Colors.white.withValues(alpha: 0.11),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          WeatherUnits.dayShortLabel(
                            day.date,
                            isToday: isToday,
                          ),
                          style: TextStyle(
                            color: isToday ? Colors.white : Colors.white54,
                            fontSize: 10,
                            letterSpacing: 1.2,
                            fontWeight:
                                isToday ? FontWeight.w600 : FontWeight.w400,
                          ),
                        ),
                        Icon(
                          condition.icon,
                          color: isToday ? Colors.white : _silver,
                          size: 26,
                        ),
                        Column(
                          children: [
                            Text(
                              WeatherUnits.formatTemperature(
                                day.maxTemperature,
                                settings.temperatureUnit,
                                decimals: 0,
                              ),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              WeatherUnits.formatTemperature(
                                day.minTemperature,
                                settings.temperatureUnit,
                                decimals: 0,
                              ),
                              style: const TextStyle(
                                color: Colors.white54,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                        if (precipProb != null)
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(
                                Icons.water_drop_outlined,
                                size: 11,
                                color: Colors.white38,
                              ),
                              const SizedBox(width: 3),
                              Text(
                                '$precipProb%',
                                style: const TextStyle(
                                  color: Colors.white54,
                                  fontSize: 10.5,
                                ),
                              ),
                            ],
                          )
                        else
                          const SizedBox(height: 12),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}
