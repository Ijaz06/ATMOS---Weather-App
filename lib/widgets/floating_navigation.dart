import 'dart:ui';

import 'package:material_ui/material_ui.dart';

class FloatingNavigation extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onItemSelected;

  const FloatingNavigation({
    super.key,
    required this.selectedIndex,
    required this.onItemSelected,
  });

  static const List<IconData> _icons = [
    Icons.home_rounded,
    Icons.location_on_rounded,
    Icons.settings_rounded,
  ];

  static const List<String> _labels = [
    'Home',
    'Places',
    'Settings',
  ];

  static final ImageFilter _pillBlur = ImageFilter.blur(
    sigmaX: 12,
    sigmaY: 12,
  );

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(40),
        child: BackdropFilter(
          filter: _pillBlur,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: const Color(0xD6151619),
              borderRadius: BorderRadius.circular(40),
              border: Border.all(
                color: const Color(0x26FFFFFF),
                width: 0.9,
              ),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x5A000000),
                  blurRadius: 20,
                  offset: Offset(0, 8),
                ),
              ],
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: List.generate(
                  _icons.length,
                  (index) {
                    final isSelected = selectedIndex == index;

                    return Semantics(
                      button: true,
                      selected: isSelected,
                      label: _labels[index],
                      child: GestureDetector(
                        onTap: () => onItemSelected(index),
                        behavior: HitTestBehavior.opaque,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 240),
                          curve: Curves.easeOutCubic,
                          padding: EdgeInsets.symmetric(
                            horizontal: isSelected ? 17 : 15,
                            vertical: 11,
                          ),
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? const Color(0x24FFFFFF)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(30),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              AnimatedScale(
                                scale: isSelected ? 1.06 : 1,
                                duration: const Duration(milliseconds: 200),
                                curve: Curves.easeOutCubic,
                                child: Icon(
                                  _icons[index],
                                  color: isSelected
                                      ? Colors.white
                                      : Colors.white54,
                                  size: 20,
                                ),
                              ),
                              AnimatedSize(
                                duration: const Duration(milliseconds: 220),
                                curve: Curves.easeOutCubic,
                                child: isSelected
                                    ? Padding(
                                        padding: const EdgeInsets.only(left: 8),
                                        child: Text(
                                          _labels[index],
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      )
                                    : const SizedBox.shrink(),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
