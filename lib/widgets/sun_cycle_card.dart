import 'package:material_ui/material_ui.dart';

import '../models/weather_model.dart';
import '../utils/units.dart';
import 'liquid_glass.dart';

class SunCycleCard extends StatelessWidget {
  final DailyForecast today;

  const SunCycleCard({
    super.key,
    required this.today,
  });

  static const Color _silver = Color(0xFFBDBDBD);

  @override
  Widget build(BuildContext context) {
    if (today.sunrise == null && today.sunset == null) {
      return const SizedBox.shrink();
    }

    return LiquidGlass(
      radius: 20,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      blur: 0,
      child: Row(
        children: [
          Expanded(
            child: _SunPoint(
              icon: Icons.wb_sunny_outlined,
              label: 'SUNRISE',
              time: WeatherUnits.formatIsoClockTime(today.sunrise),
              alignment: CrossAxisAlignment.start,
            ),
          ),
          Container(
            width: 1,
            height: 36,
            color: Colors.white.withValues(alpha: 0.12),
          ),
          Expanded(
            child: _SunPoint(
              icon: Icons.nights_stay_outlined,
              label: 'SUNSET',
              time: WeatherUnits.formatIsoClockTime(today.sunset),
              alignment: CrossAxisAlignment.end,
            ),
          ),
        ],
      ),
    );
  }
}

class _SunPoint extends StatelessWidget {
  final IconData icon;
  final String label;
  final String time;
  final CrossAxisAlignment alignment;

  const _SunPoint({
    required this.icon,
    required this.label,
    required this.time,
    required this.alignment,
  });

  @override
  Widget build(BuildContext context) {
    final isRight = alignment == CrossAxisAlignment.end;
    return Column(
      crossAxisAlignment: alignment,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: isRight
              ? [
                  Text(
                    label,
                    style: const TextStyle(
                      color: Colors.white38,
                      fontSize: 9.5,
                      letterSpacing: 1.4,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Icon(
                    icon,
                    color: SunCycleCard._silver,
                    size: 16,
                  ),
                ]
              : [
                  Icon(icon, color: SunCycleCard._silver, size: 16),
                  const SizedBox(width: 6),
                  Text(
                    label,
                    style: const TextStyle(
                      color: Colors.white38,
                      fontSize: 9.5,
                      letterSpacing: 1.4,
                    ),
                  ),
                ],
        ),
        const SizedBox(height: 8),
        Text(
          time,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 19,
            fontWeight: FontWeight.w400,
            letterSpacing: 0.5,
          ),
        ),
      ],
    );
  }
}
