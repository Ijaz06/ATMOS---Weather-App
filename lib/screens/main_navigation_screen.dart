import 'package:material_ui/material_ui.dart';

import '../controllers/atmos_controller.dart';
import '../widgets/floating_navigation.dart';
import 'home_screen.dart';
import 'places_screen.dart';
import 'settings_screen.dart';

class MainNavigationScreen extends StatefulWidget {
  final AtmosController controller;

  const MainNavigationScreen({
    super.key,
    required this.controller,
  });

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen>
    with WidgetsBindingObserver {
  int _selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // Refresh permission/service state if the user visited OS Settings.
      widget.controller.refreshLocationStatus();
    }
  }

  void _changeScreen(int index) {
    if (_selectedIndex == index) return;

    setState(() {
      _selectedIndex = index;
    });

    if (index == 1) {
      widget.controller.refreshSavedPlaces();
    } else if (index == 2) {
      widget.controller.refreshLocationStatus();
    }
  }

  void _openHome() {
    _changeScreen(0);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          Positioned.fill(
            child: IndexedStack(
              index: _selectedIndex,
              children: [
                TickerMode(
                  enabled: _selectedIndex == 0,
                  child: HomeScreen(controller: widget.controller),
                ),
                TickerMode(
                  enabled: _selectedIndex == 1,
                  child: PlacesScreen(
                    controller: widget.controller,
                    onLocationSelected: _openHome,
                  ),
                ),
                TickerMode(
                  enabled: _selectedIndex == 2,
                  child: SettingsScreen(controller: widget.controller),
                ),
              ],
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 12,
            child: SafeArea(
              top: false,
              child: Center(
                child: FloatingNavigation(
                  selectedIndex: _selectedIndex,
                  onItemSelected: _changeScreen,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
