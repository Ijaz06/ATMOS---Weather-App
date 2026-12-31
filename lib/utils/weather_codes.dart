import 'package:material_ui/material_ui.dart';

enum AtmosphereCategory {
  clear,
  partlyCloudy,
  overcast,
  fog,
  drizzle,
  rain,
  heavyRain,
  snow,
  thunderstorm,
}

class WeatherCondition {
  final String description;
  final IconData icon;
  final AtmosphereCategory category;

  const WeatherCondition({
    required this.description,
    required this.icon,
    required this.category,
  });
}

class WeatherCodes {
  static const Map<int, WeatherCondition> conditions = {
    0: WeatherCondition(
      description: 'Clear sky',
      icon: Icons.wb_sunny_outlined,
      category: AtmosphereCategory.clear,
    ),
    1: WeatherCondition(
      description: 'Mainly clear',
      icon: Icons.wb_sunny_outlined,
      category: AtmosphereCategory.partlyCloudy,
    ),
    2: WeatherCondition(
      description: 'Partly cloudy',
      icon: Icons.cloud_queue_rounded,
      category: AtmosphereCategory.partlyCloudy,
    ),
    3: WeatherCondition(
      description: 'Overcast',
      icon: Icons.cloud_outlined,
      category: AtmosphereCategory.overcast,
    ),
    45: WeatherCondition(
      description: 'Fog',
      icon: Icons.blur_on_rounded,
      category: AtmosphereCategory.fog,
    ),
    48: WeatherCondition(
      description: 'Depositing rime fog',
      icon: Icons.blur_on_rounded,
      category: AtmosphereCategory.fog,
    ),
    51: WeatherCondition(
      description: 'Light drizzle',
      icon: Icons.grain_rounded,
      category: AtmosphereCategory.drizzle,
    ),
    53: WeatherCondition(
      description: 'Moderate drizzle',
      icon: Icons.grain_rounded,
      category: AtmosphereCategory.drizzle,
    ),
    55: WeatherCondition(
      description: 'Dense drizzle',
      icon: Icons.grain_rounded,
      category: AtmosphereCategory.drizzle,
    ),
    56: WeatherCondition(
      description: 'Light freezing drizzle',
      icon: Icons.grain_rounded,
      category: AtmosphereCategory.drizzle,
    ),
    57: WeatherCondition(
      description: 'Dense freezing drizzle',
      icon: Icons.grain_rounded,
      category: AtmosphereCategory.drizzle,
    ),
    61: WeatherCondition(
      description: 'Slight rain',
      icon: Icons.water_drop_outlined,
      category: AtmosphereCategory.rain,
    ),
    63: WeatherCondition(
      description: 'Moderate rain',
      icon: Icons.water_drop_outlined,
      category: AtmosphereCategory.rain,
    ),
    65: WeatherCondition(
      description: 'Heavy rain',
      icon: Icons.water_drop_rounded,
      category: AtmosphereCategory.heavyRain,
    ),
    66: WeatherCondition(
      description: 'Light freezing rain',
      icon: Icons.water_drop_outlined,
      category: AtmosphereCategory.rain,
    ),
    67: WeatherCondition(
      description: 'Heavy freezing rain',
      icon: Icons.water_drop_rounded,
      category: AtmosphereCategory.heavyRain,
    ),
    71: WeatherCondition(
      description: 'Slight snowfall',
      icon: Icons.ac_unit_rounded,
      category: AtmosphereCategory.snow,
    ),
    73: WeatherCondition(
      description: 'Moderate snowfall',
      icon: Icons.ac_unit_rounded,
      category: AtmosphereCategory.snow,
    ),
    75: WeatherCondition(
      description: 'Heavy snowfall',
      icon: Icons.ac_unit_rounded,
      category: AtmosphereCategory.snow,
    ),
    77: WeatherCondition(
      description: 'Snow grains',
      icon: Icons.ac_unit_rounded,
      category: AtmosphereCategory.snow,
    ),
    80: WeatherCondition(
      description: 'Slight rain showers',
      icon: Icons.water_drop_outlined,
      category: AtmosphereCategory.rain,
    ),
    81: WeatherCondition(
      description: 'Moderate rain showers',
      icon: Icons.water_drop_outlined,
      category: AtmosphereCategory.rain,
    ),
    82: WeatherCondition(
      description: 'Violent rain showers',
      icon: Icons.thunderstorm_outlined,
      category: AtmosphereCategory.heavyRain,
    ),
    85: WeatherCondition(
      description: 'Slight snow showers',
      icon: Icons.ac_unit_rounded,
      category: AtmosphereCategory.snow,
    ),
    86: WeatherCondition(
      description: 'Heavy snow showers',
      icon: Icons.ac_unit_rounded,
      category: AtmosphereCategory.snow,
    ),
    95: WeatherCondition(
      description: 'Thunderstorm',
      icon: Icons.thunderstorm_outlined,
      category: AtmosphereCategory.thunderstorm,
    ),
    96: WeatherCondition(
      description: 'Thunderstorm with slight hail',
      icon: Icons.thunderstorm_outlined,
      category: AtmosphereCategory.thunderstorm,
    ),
    99: WeatherCondition(
      description: 'Thunderstorm with heavy hail',
      icon: Icons.thunderstorm_outlined,
      category: AtmosphereCategory.thunderstorm,
    ),
  };

  static WeatherCondition getCondition(int code, {bool isDay = true}) {
    final condition = conditions[code] ??
        const WeatherCondition(
          description: 'Unknown condition',
          icon: Icons.cloud_outlined,
          category: AtmosphereCategory.overcast,
        );

    if (!isDay && (code == 0 || code == 1)) {
      return WeatherCondition(
        description: condition.description,
        icon: Icons.nights_stay_outlined,
        category: condition.category,
      );
    }

    return condition;
  }

  static AtmosphereCategory categorize(int code) {
    return getCondition(code).category;
  }
}
