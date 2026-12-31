import 'package:material_ui/material_ui.dart';

import '../models/air_quality_model.dart';
import 'liquid_glass.dart';

class AirQualityCard extends StatelessWidget {
  final AirQualityModel? airQuality;

  const AirQualityCard({
    super.key,
    required this.airQuality,
  });

  static const Color _silver = Color(0xFFBDBDBD);

  @override
  Widget build(BuildContext context) {
    final data = airQuality;
    if (data == null || !data.hasAnyData) {
      return const LiquidGlass(
        radius: 20,
        padding: EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        blur: 0,
        child: Row(
          children: [
            Icon(Icons.air_outlined, color: Colors.white38, size: 18),
            SizedBox(width: 12),
            Expanded(
              child: Text(
                'Air quality data is currently unavailable for this location.',
                style: TextStyle(
                  color: Colors.white54,
                  fontSize: 12,
                ),
              ),
            ),
          ],
        ),
      );
    }

    final aqi = data.primaryAqi;

    return LiquidGlass(
      radius: 20,
      padding: const EdgeInsets.all(18),
      blur: 0,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.eco_outlined, color: _silver, size: 17),
              SizedBox(width: 7),
              Text(
                'AIR QUALITY',
                style: TextStyle(
                  color: Colors.white38,
                  fontSize: 9.5,
                  letterSpacing: 1.4,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (aqi != null)
                Text(
                  '$aqi',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 32,
                    fontWeight: FontWeight.w300,
                    height: 1,
                  ),
                ),
              if (aqi != null) const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      data.category,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      data.primaryScaleLabel,
                      style: const TextStyle(
                        color: Colors.white38,
                        fontSize: 10,
                        letterSpacing: 1.1,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (data.pm25 != null || data.pm10 != null) ...[
            const SizedBox(height: 14),
            Divider(height: 1, color: Colors.white.withValues(alpha: 0.08)),
            const SizedBox(height: 12),
            Row(
              children: [
                if (data.pm25 != null)
                  Expanded(
                    child: _PollutantValue(
                      label: 'PM2.5',
                      value: '${data.pm25!.toStringAsFixed(1)} μg/m³',
                    ),
                  ),
                if (data.pm10 != null)
                  Expanded(
                    child: _PollutantValue(
                      label: 'PM10',
                      value: '${data.pm10!.toStringAsFixed(1)} μg/m³',
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _PollutantValue extends StatelessWidget {
  final String label;
  final String value;

  const _PollutantValue({
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: Colors.white38,
            fontSize: 9.5,
            letterSpacing: 1.1,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white70,
            fontSize: 13.5,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}
