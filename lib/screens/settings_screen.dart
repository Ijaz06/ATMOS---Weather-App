import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../controllers/atmos_controller.dart';
import '../models/app_settings.dart';
import '../models/location_status.dart';
import '../widgets/liquid_glass.dart';

class SettingsScreen extends StatefulWidget {
  final AtmosController controller;

  const SettingsScreen({
    super.key,
    required this.controller,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  String _versionLabel = 'Loading...';

  static const Color _silver = Color(0xFFBDBDBD);

  @override
  void initState() {
    super.initState();
    _loadPackageInfo();
  }

  Future<void> _loadPackageInfo() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (!mounted) return;
      final build = info.buildNumber.isNotEmpty ? ' (${info.buildNumber})' : '';
      setState(() {
        _versionLabel = 'Version ${info.version}$build';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _versionLabel = 'Version unavailable';
      });
    }
  }

  Future<void> _handleLocationAction(LocationStatusSnapshot status) async {
    final controller = widget.controller;
    if (status.needsLocationSettings) {
      await controller.openLocationSettings();
    } else if (status.needsAppSettings) {
      await controller.openAppSettings();
    } else if (status.canRequestPermission) {
      await controller.requestLocationPermission();
    } else {
      await controller.refreshLocationStatus();
    }
  }

  Future<void> _clearCache() async {
    await widget.controller.clearOfflineCache();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Offline weather cache cleared.'),
        backgroundColor: Color(0xFF1A1C20),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Widget _sectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12, top: 26),
      child: Text(
        title.toUpperCase(),
        style: const TextStyle(
          color: Colors.white38,
          fontSize: 10,
          letterSpacing: 2,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _switchTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      child: LiquidGlass(
        radius: 18,
        blur: 0,
        color: const Color(0xFF121215),
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
        child: Row(
          children: [
            Icon(icon, color: Colors.white70, size: 21),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13.5,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      color: Colors.white38,
                      fontSize: 11.5,
                    ),
                  ),
                ],
              ),
            ),
            Switch(
              value: value,
              onChanged: onChanged,
              activeThumbColor: Colors.white,
              activeTrackColor: Colors.white24,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLocationStatusCard(LocationStatusSnapshot status) {
    final String buttonLabel;
    if (status.needsLocationSettings) {
      buttonLabel = 'Open location settings';
    } else if (status.needsAppSettings) {
      buttonLabel = 'Open app settings';
    } else if (status.canRequestPermission) {
      buttonLabel = 'Allow location access';
    } else {
      buttonLabel = 'Refresh status';
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      child: LiquidGlass(
        radius: 18,
        blur: 0,
        color: const Color(0xFF121215),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  status.state == LocationAccessState.granted
                      ? Icons.my_location_rounded
                      : Icons.location_off_outlined,
                  color: status.state == LocationAccessState.granted
                      ? Colors.white
                      : _silver,
                  size: 20,
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'Location Access',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 13.5,
                    ),
                  ),
                ),
                Text(
                  status.summary.toUpperCase(),
                  style: TextStyle(
                    color: status.state == LocationAccessState.granted
                        ? Colors.white70
                        : Colors.white38,
                    fontSize: 9.5,
                    letterSpacing: 1.2,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Device GPS: ${status.serviceEnabled ? 'On' : 'Off'} · ${status.detail}',
              style: const TextStyle(
                color: Colors.white54,
                fontSize: 11.5,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: () => _handleLocationAction(status),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: BorderSide(color: Colors.white.withValues(alpha: 0.2)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                ),
                child: Text(
                  buttonLabel,
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final settings = widget.controller.settings;
        final locationStatus = widget.controller.locationStatus;

        return Scaffold(
          backgroundColor: Colors.black,
          body: SafeArea(
            bottom: false,
            child: ListView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(22, 24, 22, 128),
              children: [
                const Text(
                  'Settings',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 30,
                    fontWeight: FontWeight.w300,
                    letterSpacing: -0.8,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Make your weather experience yours.',
                  style: TextStyle(
                    color: Colors.white54,
                    fontSize: 13,
                  ),
                ),
                _sectionTitle('Measurements'),
                _switchTile(
                  icon: Icons.thermostat_outlined,
                  title: 'Celsius (°C)',
                  subtitle: settings.useCelsius
                      ? 'Displaying temperatures in Celsius'
                      : 'Displaying temperatures in Fahrenheit (°F)',
                  value: settings.useCelsius,
                  onChanged: (useCelsius) {
                    widget.controller.setTemperatureUnit(
                      useCelsius
                          ? TemperatureUnit.celsius
                          : TemperatureUnit.fahrenheit,
                    );
                  },
                ),
                _switchTile(
                  icon: Icons.air_rounded,
                  title: 'Kilometres per hour (km/h)',
                  subtitle: settings.useKmh
                      ? 'Displaying wind speeds in km/h'
                      : 'Displaying wind speeds in mph',
                  value: settings.useKmh,
                  onChanged: (useKmh) {
                    widget.controller.setWindSpeedUnit(
                      useKmh ? WindSpeedUnit.kmh : WindSpeedUnit.mph,
                    );
                  },
                ),
                _sectionTitle('Location'),
                _switchTile(
                  icon: Icons.gps_fixed_rounded,
                  title: 'Detect location on startup',
                  subtitle: settings.useGpsOnStartup
                      ? 'Automatically fetches weather for your GPS location'
                      : 'Resumes your last selected city on launch',
                  value: settings.useGpsOnStartup,
                  onChanged: (value) {
                    widget.controller.setUseGpsOnStartup(value);
                  },
                ),
                _buildLocationStatusCard(locationStatus),
                _sectionTitle('Notifications'),
                const LiquidGlass(
                  radius: 18,
                  blur: 0,
                  color: Color(0xFF121215),
                  padding: EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Icon(
                        Icons.notifications_off_outlined,
                        color: Colors.white38,
                        size: 20,
                      ),
                      SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Weather notifications unavailable',
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 13.5,
                              ),
                            ),
                            SizedBox(height: 3),
                            Text(
                              'Background alert scheduling is not enabled in this build.',
                              style: TextStyle(
                                color: Colors.white38,
                                fontSize: 11.5,
                                height: 1.35,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                _sectionTitle('Storage'),
                GestureDetector(
                  onTap: _clearCache,
                  child: const LiquidGlass(
                    radius: 18,
                    blur: 0,
                    color: Color(0xFF121215),
                    padding: EdgeInsets.symmetric(horizontal: 16, vertical: 15),
                    child: Row(
                      children: [
                        Icon(
                          Icons.delete_sweep_outlined,
                          color: Colors.white70,
                          size: 20,
                        ),
                        SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Clear offline cache',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 13.5,
                                ),
                              ),
                              SizedBox(height: 3),
                              Text(
                                'Removes cached weather snapshots. Keeps saved places and settings.',
                                style: TextStyle(
                                  color: Colors.white38,
                                  fontSize: 11.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.arrow_forward_ios_rounded,
                          color: Colors.white38,
                          size: 13,
                        ),
                      ],
                    ),
                  ),
                ),
                _sectionTitle('About'),
                LiquidGlass(
                  radius: 18,
                  blur: 0,
                  color: const Color(0xFF121215),
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.cloud_outlined,
                            color: Colors.white,
                            size: 22,
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'ATMOS',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: 2.2,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  _versionLabel,
                                  style: const TextStyle(
                                    color: Colors.white38,
                                    fontSize: 11.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Divider(
                        height: 1,
                        color: Colors.white.withValues(alpha: 0.08),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Weather, geocoding and air quality data provided by '
                        'Open-Meteo. Reverse geocoding powered by BigDataCloud '
                        'and OpenStreetMap Nominatim.',
                        style: TextStyle(
                          color: Colors.white38,
                          fontSize: 11,
                          height: 1.45,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
