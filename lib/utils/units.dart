import '../models/app_settings.dart';

class WeatherUnits {
  static double convertTemperature(double celsius, TemperatureUnit unit) {
    if (unit == TemperatureUnit.fahrenheit) {
      return (celsius * 9.0 / 5.0) + 32.0;
    }
    return celsius;
  }

  static String temperatureSymbol(TemperatureUnit unit) =>
      unit == TemperatureUnit.fahrenheit ? '°F' : '°C';

  static double _normalizeZero(double value, int decimals) {
    final formatted = value.toStringAsFixed(decimals);
    if (double.parse(formatted) == 0) {
      return 0.0;
    }
    return value;
  }

  static String formatTemperature(
    double celsius,
    TemperatureUnit unit, {
    int decimals = 1,
    bool includeUnit = false,
  }) {
    final raw = convertTemperature(celsius, unit);
    final value = _normalizeZero(raw, decimals);
    final suffix = includeUnit ? temperatureSymbol(unit) : '°';
    return '${value.toStringAsFixed(decimals)}$suffix';
  }

  static double convertWindSpeed(double kmh, WindSpeedUnit unit) {
    if (unit == WindSpeedUnit.mph) {
      return kmh * 0.621371;
    }
    return kmh;
  }

  static String windSpeedLabel(WindSpeedUnit unit) =>
      unit == WindSpeedUnit.mph ? 'mph' : 'km/h';

  static String formatWindSpeed(
    double kmh,
    WindSpeedUnit unit, {
    int decimals = 1,
  }) {
    final raw = convertWindSpeed(kmh, unit);
    final value = _normalizeZero(raw, decimals);
    return '${value.toStringAsFixed(decimals)} ${windSpeedLabel(unit)}';
  }

  static String compassDirection(int? degrees) {
    if (degrees == null) return '--';
    const directions = [
      'N',
      'NNE',
      'NE',
      'ENE',
      'E',
      'ESE',
      'SE',
      'SSE',
      'S',
      'SSW',
      'SW',
      'WSW',
      'W',
      'WNW',
      'NW',
      'NNW',
    ];
    final normalized = ((degrees % 360) + 360) % 360;
    final index = ((normalized + 11.25) / 22.5).floor() % 16;
    return directions[index];
  }

  static String formatWindDirection(int? degrees) {
    if (degrees == null) return 'Unavailable';
    final normalized = ((degrees % 360) + 360) % 360;
    return '${compassDirection(normalized)} · $normalized°';
  }

  static String formatHumidity(int? humidity) {
    if (humidity == null) return '--';
    return '$humidity%';
  }

  static String formatPrecipitation(double? mm) {
    if (mm == null) return '--';
    return '${mm.toStringAsFixed(mm == 0 ? 1 : 2)} mm';
  }

  static String formatPressure(double? hpa) {
    if (hpa == null) return '--';
    return '${hpa.round()} hPa';
  }

  static String formatCloudCover(int? percent) {
    if (percent == null) return '--';
    return '$percent%';
  }

  static String formatIsoClockTime(String? isoLocal) {
    if (isoLocal == null || isoLocal.isEmpty) return '--:--';
    final tIndex = isoLocal.indexOf('T');
    if (tIndex == -1 || tIndex + 5 >= isoLocal.length) {
      final parsed = DateTime.tryParse(isoLocal);
      if (parsed == null) return '--:--';
      final h = parsed.hour.toString().padLeft(2, '0');
      final m = parsed.minute.toString().padLeft(2, '0');
      return '$h:$m';
    }
    return isoLocal.substring(tIndex + 1, tIndex + 6);
  }

  static String formatLastUpdated(DateTime time, {DateTime? now}) {
    final reference = now ?? DateTime.now();
    final diff = reference.difference(time);

    if (!diff.isNegative && diff.inSeconds < 60) {
      return 'just now';
    }
    if (!diff.isNegative && diff.inMinutes < 60) {
      final mins = diff.inMinutes;
      return '$mins ${mins == 1 ? 'min' : 'mins'} ago';
    }

    final hour = time.hour.toString().padLeft(2, '0');
    final minute = time.minute.toString().padLeft(2, '0');

    final sameDay = time.year == reference.year &&
        time.month == reference.month &&
        time.day == reference.day;
    if (sameDay) {
      return 'today, $hour:$minute';
    }

    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${time.day} ${months[time.month - 1]}, $hour:$minute';
  }

  static String dayShortLabel(DateTime date, {bool isToday = false}) {
    if (isToday) return 'TODAY';
    const days = ['MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT', 'SUN'];
    return days[date.weekday - 1];
  }
}
