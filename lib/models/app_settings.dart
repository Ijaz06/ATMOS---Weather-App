enum TemperatureUnit {
  celsius,
  fahrenheit,
}

enum WindSpeedUnit {
  kmh,
  mph,
}

class AppSettings {
  final TemperatureUnit temperatureUnit;
  final WindSpeedUnit windSpeedUnit;
  final bool useGpsOnStartup;

  const AppSettings({
    this.temperatureUnit = TemperatureUnit.celsius,
    this.windSpeedUnit = WindSpeedUnit.kmh,
    this.useGpsOnStartup = true,
  });

  bool get useCelsius => temperatureUnit == TemperatureUnit.celsius;
  bool get useKmh => windSpeedUnit == WindSpeedUnit.kmh;

  AppSettings copyWith({
    TemperatureUnit? temperatureUnit,
    WindSpeedUnit? windSpeedUnit,
    bool? useGpsOnStartup,
  }) {
    return AppSettings(
      temperatureUnit: temperatureUnit ?? this.temperatureUnit,
      windSpeedUnit: windSpeedUnit ?? this.windSpeedUnit,
      useGpsOnStartup: useGpsOnStartup ?? this.useGpsOnStartup,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'temperatureUnit': temperatureUnit.name,
      'windSpeedUnit': windSpeedUnit.name,
      'useGpsOnStartup': useGpsOnStartup,
    };
  }

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    final rawTemp = json['temperatureUnit'];
    final rawWind = json['windSpeedUnit'];
    final rawGps = json['useGpsOnStartup'];

    return AppSettings(
      temperatureUnit: rawTemp == TemperatureUnit.fahrenheit.name
          ? TemperatureUnit.fahrenheit
          : TemperatureUnit.celsius,
      windSpeedUnit: rawWind == WindSpeedUnit.mph.name
          ? WindSpeedUnit.mph
          : WindSpeedUnit.kmh,
      useGpsOnStartup: rawGps is bool ? rawGps : true,
    );
  }
}
