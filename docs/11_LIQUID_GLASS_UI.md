# 11 — Liquid Glass UI

ATMOS creates a minimal black-and-silver frosted aesthetic through two reusable widgets:
- **`lib/widgets/liquid_glass.dart`** (70 lines)
- **`lib/widgets/floating_navigation.dart`** (131 lines)

---

## 1. Detailed Explanation of `lib/widgets/liquid_glass.dart`

### Purpose
Provides consistent translucent "liquid-glass" cards across Home, Places, Settings, and the city search sheet—while staying fast during scrolling.

### Imports
- `dart:ui`: `ImageFilter.blur` (only used when `blur > 0`).
- `package:material_ui/material_ui.dart`.

### Properties & Defaults
- `child` (`Widget`, required)
- `padding` (`EdgeInsetsGeometry`, default `EdgeInsets.all(16)`)
- `radius` (`double`, default `24`)
- `blur` (`double`, default **`0`**)
- `color` (`Color`, default `Color(0x16FFFFFF)` — ~8.6% white tint)
- `borderColor` (`Color?`, default `Color(0x24FFFFFF)` — ~14% white hairline)

### How the Visual Effect Is Built
1. **Base translucent fill**: dark underlying canvas shows subtly through `color`.
2. **Specular diagonal sheen** (`_specularGradient`, `static const LinearGradient`):
   ```dart
   static const LinearGradient _specularGradient = LinearGradient(
     begin: Alignment.topLeft,
     end: Alignment.bottomRight,
     colors: [
       Color(0x19FFFFFF), // ~10% top-left reflection
       Color(0x06FFFFFF), // ~2% mid sheen
       Color(0x0DFFFFFF), // ~5% bottom-right bounce
     ],
     stops: [0.0, 0.52, 1.0],
   );
   ```
3. **Crisp hairline border**: `Border.all(width: 0.9)` catches the eye like polished glass edges.
4. **Zero-cost fast path (`blur <= 0`)**: returns plain `DecoratedBox` + `Padding` without `ClipRRect` or `BackdropFilter`.
5. **Real blur path (`blur > 0`)**: wraps `surface` in `ClipRRect(borderRadius)` → `BackdropFilter(filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur))`.

### Why Scrolling Cards Use `blur: 0`
When a `BackdropFilter` sits inside a scrollable list **on top of an animated `CustomPaint`**, Flutter must run an offscreen `saveLayer` capture + multi-pass GPU Gaussian blur **every single frame for every visible card** (previously 8 cards × 60–120 fps). Switching cards to `blur: 0` retains the specular glass look while eliminating all scrolling card blur passes.

---

## 2. Detailed Explanation of `lib/widgets/floating_navigation.dart`

### Purpose
Renders the persistent floating pill navigation bar hovering `12 px` above the bottom safe area with smooth expanding labels and accessibility semantics.

### Imports
- `dart:ui`: `ImageFilter.blur`.
- `package:material_ui/material_ui.dart`.

### Properties & Static Assets
- `selectedIndex` (`int`) and `onItemSelected` (`ValueChanged<int>`).
- `_icons`: `[Icons.home_rounded, Icons.location_on_rounded, Icons.settings_rounded]`.
- `_labels`: `['Home', 'Places', 'Settings']`.
- `_pillBlur`: `static final ImageFilter _pillBlur = ImageFilter.blur(sigmaX: 12, sigmaY: 12)` — reused across rebuilds instead of reallocating `ImageFilter`, lowered from `22` to `12` to reduce sampled blur kernel area substantially.

### Composition & Animations
1. **`RepaintBoundary`**: isolates the pill from the rest of the screen so scrolling behind it or switching tabs stays bounded cleanly.
2. **`ClipRRect(borderRadius: 40)` → `BackdropFilter(_pillBlur)`**: provides the *only* active frosted blur in the entire app, floating over scrolling cards and atmosphere.
3. **`DecoratedBox`**: semi-opaque dark surface (`#D6151619`), `0.9 px` hairline border (`#26FFFFFF`), and soft bottom shadow (`blurRadius: 20`, offset `(0, 8)`).
4. **Per-tab widgets**:
   - `Semantics(button: true, selected: isSelected, label: _labels[index])` for screen-reader accessibility.
   - `GestureDetector(behavior: HitTestBehavior.opaque)` so the entire pill segment responds to taps.
   - `AnimatedContainer` (`240 ms`, `Curves.easeOutCubic`): smoothly shifts horizontal padding (`17` vs `15`) and subtle highlight (`#24FFFFFF`).
   - `AnimatedScale` (`200 ms`, `Curves.easeOutCubic`): scales active icon to `1.06`.
   - `AnimatedSize` (`220 ms`, `Curves.easeOutCubic`): smoothly expands/collapses the active tab's text label.

### Performance Consideration
Because `AnimatedSize` dynamically changes the pill's width during a tab switch, the `BackdropFilter` clip region briefly resizes during that 220 ms animation. Keeping `sigma = 12` and only running the transition on explicit user taps keeps it lightweight.
