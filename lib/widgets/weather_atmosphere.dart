import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../utils/weather_codes.dart';

/// Two-layer hardware-friendly atmospheric backdrop:
/// 1. Static sky gradient & ambient glow (`RepaintBoundary`, zero per-frame repaints).
/// 2. Dynamic particles driven directly by `super(repaint: animation)` so Flutter
///    never rebuilds the widget tree on animation ticks.
class WeatherAtmosphere extends StatelessWidget {
  final Animation<double> animation;
  final int weatherCode;
  final double windSpeed;
  final int localHour;
  final bool? isDay;

  const WeatherAtmosphere({
    super.key,
    required this.animation,
    required this.weatherCode,
    this.windSpeed = 0,
    required this.localHour,
    this.isDay,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(
          child: CustomPaint(
            size: Size.infinite,
            painter: _SkyBackdropPainter(
              weatherCode: weatherCode,
              hour: localHour,
              isDay: isDay,
            ),
          ),
        ),
        RepaintBoundary(
          child: CustomPaint(
            size: Size.infinite,
            willChange: true,
            painter: AtmospherePainter(
              animation: animation,
              weatherCode: weatherCode,
              windSpeed: windSpeed,
              hour: localHour,
              isDay: isDay,
            ),
          ),
        ),
      ],
    );
  }
}

bool _computeIsNight(int hour, bool? isDay) {
  if (isDay == false) return true;
  if (isDay == true && hour >= 17 && hour < 20) return false;
  return hour >= 20 || hour < 5;
}

class _SkyBackdropPainter extends CustomPainter {
  final int weatherCode;
  final int hour;
  final bool? isDay;

  const _SkyBackdropPainter({
    required this.weatherCode,
    required this.hour,
    this.isDay,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    final category = WeatherCodes.categorize(weatherCode);
    final isNight = _computeIsNight(hour, isDay);
    final isEvening = !isNight && hour >= 17 && hour < 20;
    final isMorning = !isNight && hour >= 5 && hour < 11;
    final isAfternoon = !isNight && !isMorning && !isEvening;

    Color top;
    Color middle;
    const Color bottom = Color(0xFF000000);
    Color glow;
    double glowAlpha = 0.14;

    if (isMorning) {
      top = const Color(0xFF101C28);
      middle = const Color(0xFF070C13);
      glow = const Color(0xFF7CA4C8);
    } else if (isAfternoon) {
      top = const Color(0xFF11151B);
      middle = const Color(0xFF07090C);
      glow = const Color(0xFFB5BDC7);
      glowAlpha = 0.11;
    } else if (isEvening) {
      top = const Color(0xFF2A1610);
      middle = const Color(0xFF100A09);
      glow = const Color(0xFFC57D50);
      glowAlpha = 0.15;
    } else {
      top = const Color(0xFF070E1F);
      middle = const Color(0xFF040812);
      glow = const Color(0xFF4C6899);
      glowAlpha = 0.12;
    }

    if (category == AtmosphereCategory.overcast ||
        category == AtmosphereCategory.fog) {
      top = Color.lerp(top, const Color(0xFF121518), 0.65)!;
      middle = Color.lerp(middle, const Color(0xFF07080A), 0.6)!;
      glow = Color.lerp(glow, const Color(0xFF707882), 0.65)!;
      glowAlpha *= 0.6;
    } else if (category == AtmosphereCategory.heavyRain ||
        category == AtmosphereCategory.thunderstorm) {
      top = Color.lerp(top, const Color(0xFF0C1219), 0.72)!;
      middle = const Color(0xFF05080D);
      glow = const Color(0xFF53667D);
      glowAlpha = 0.09;
    } else if (category == AtmosphereCategory.rain ||
        category == AtmosphereCategory.drizzle) {
      top = Color.lerp(top, const Color(0xFF0F1720), 0.58)!;
      middle = const Color(0xFF060A0F);
      glow = Color.lerp(glow, const Color(0xFF6B8199), 0.55)!;
      glowAlpha = 0.10;
    } else if (category == AtmosphereCategory.snow) {
      top = Color.lerp(top, const Color(0xFF161D26), 0.55)!;
      middle = const Color(0xFF090C11);
      glow = const Color(0xFF9FB0C4);
      glowAlpha = 0.12;
    }

    final bounds = Offset.zero & size;
    final skyPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [top, middle, bottom],
        stops: const [0.0, 0.56, 1.0],
      ).createShader(bounds);
    canvas.drawRect(bounds, skyPaint);

    // Subtle atmospheric lighting without any hard sun/moon graphic.
    final glowCenter = Offset(size.width * 0.5, size.height * 0.22);
    final glowRadius = size.width * 0.92;
    final glowPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          glow.withValues(alpha: glowAlpha),
          glow.withValues(alpha: glowAlpha * 0.28),
          Colors.transparent,
        ],
        stops: const [0.0, 0.45, 1.0],
      ).createShader(
        Rect.fromCircle(center: glowCenter, radius: glowRadius),
      );
    canvas.drawRect(bounds, glowPaint);
  }

  @override
  bool shouldRepaint(covariant _SkyBackdropPainter oldDelegate) {
    return oldDelegate.weatherCode != weatherCode ||
        oldDelegate.hour != hour ||
        oldDelegate.isDay != isDay;
  }
}

/// Precomputed deterministic particle tables (zero trigonometric hashing per frame).
class _ParticleSeeds {
  static double _hash(int index, int salt) {
    final raw = math.sin((index + 1) * 12.9898 + salt * 78.233) * 43758.5453;
    return raw - raw.floorToDouble();
  }

  static Float64List _table(int count, int salt) {
    final list = Float64List(count);
    for (int i = 0; i < count; i++) {
      list[i] = _hash(i, salt);
    }
    return list;
  }

  static final Float64List rainX = _table(120, 7);
  static final Float64List rainY = _table(120, 29);
  static final Float64List rainSpeed = _table(120, 53);

  static final Float64List drizzleX = _table(42, 11);
  static final Float64List drizzleY = _table(42, 23);
  static final Float64List drizzleSpeed = _table(42, 41);

  static final Float64List snowX = _table(64, 13);
  static final Float64List snowY = _table(64, 31);
  static final Float64List snowR = _table(64, 59);
  static final Float64List snowSpeed = _table(64, 83);
  static final Float64List snowAlpha = _table(64, 97);

  static final Float64List windSeed = _table(24, 19);
  static final Float64List windLen = _table(24, 37);
  static final Float64List windOffset = _table(24, 71);

  static final Float64List moteX = _table(12, 17);
  static final Float64List moteY = _table(12, 43);
  static final Float64List moteR = _table(12, 61);
}

class AtmospherePainter extends CustomPainter {
  final Animation<double>? _animation;
  final double? _staticProgress;
  final int weatherCode;
  final double windSpeed;
  final int hour;
  final bool? isDay;

  AtmospherePainter({
    required Animation<double> animation,
    required this.weatherCode,
    required this.windSpeed,
    required this.hour,
    this.isDay,
  })  : _animation = animation,
        _staticProgress = null,
        super(repaint: animation);

  AtmospherePainter.snapshot({
    required double progress,
    required this.weatherCode,
    required this.windSpeed,
    required this.hour,
    this.isDay,
  })  : _animation = null,
        _staticProgress = progress;

  // Reusable Paint & geometry buffers to minimize per-frame GC allocations.
  static final Paint _rainPaint = Paint()..strokeCap = StrokeCap.round;
  static final Paint _drizzleTailPaint = Paint()
    ..color = const Color(0x24FFFFFF)
    ..strokeWidth = 0.9
    ..strokeCap = StrokeCap.round;
  static final Paint _drizzleDropPaint = Paint()
    ..color = const Color(0x3DFFFFFF)
    ..strokeWidth = 2.6
    ..strokeCap = StrokeCap.round;
  static final Paint _windPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;
  static final Paint _fillPaint = Paint()..style = PaintingStyle.fill;
  static final Path _windPath = Path();

  // Cached raw vertex buffers for batched `drawRawPoints`.
  static final Float32List _rainLines = Float32List(120 * 4);
  static final Float32List _drizzleTails = Float32List(42 * 4);
  static final Float32List _drizzleDrops = Float32List(42 * 2);

  // Cached radial puff shaders keyed by cloud/fog dimensions and tint.
  static ui.Shader? _cloudShaderDense;
  static ui.Shader? _cloudShaderLight;
  static ui.Shader? _fogShader;
  static double _cachedCloudRadius = -1;
  static double _cachedFogRadius = -1;

  double get _progress => _animation?.value ?? _staticProgress ?? 0.0;

  AtmosphereCategory get category => WeatherCodes.categorize(weatherCode);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    final progress = _progress;
    final cat = category;
    final isOvercast = cat == AtmosphereCategory.overcast;
    final isPartlyCloudy = cat == AtmosphereCategory.partlyCloudy;
    final isFoggy = cat == AtmosphereCategory.fog;
    final isDrizzle = cat == AtmosphereCategory.drizzle;
    final isRain = cat == AtmosphereCategory.rain;
    final isHeavyRain = cat == AtmosphereCategory.heavyRain ||
        cat == AtmosphereCategory.thunderstorm;
    final isSnow = cat == AtmosphereCategory.snow;
    final isThunderstorm = cat == AtmosphereCategory.thunderstorm;
    final isWindy = windSpeed >= 15;

    if (isPartlyCloudy ||
        isOvercast ||
        isDrizzle ||
        isRain ||
        isHeavyRain ||
        isSnow) {
      _drawCloudLayers(
        canvas,
        size,
        progress,
        dense: isOvercast || isHeavyRain || isThunderstorm,
      );
    }

    if (isThunderstorm) {
      _drawThunderFlash(canvas, size, progress);
    }

    if (isFoggy) {
      _drawFogLayers(canvas, size, progress);
    }

    if (isWindy) {
      _drawWindStreaks(canvas, size, progress);
    }

    if (isDrizzle) {
      _drawDrizzleDroplets(canvas, size, progress);
    } else if (isRain || isHeavyRain) {
      _drawRainfall(canvas, size, progress, heavy: isHeavyRain);
    } else if (isSnow) {
      _drawSnowfall(canvas, size, progress);
    } else if (!isFoggy && !isOvercast) {
      _drawSubtleAirMotes(canvas, size, progress);
    }
  }

  void _ensureCloudShaders(double denseRadius, double lightRadius) {
    if ((_cachedCloudRadius - denseRadius).abs() < 1.0 &&
        _cloudShaderDense != null &&
        _cloudShaderLight != null) {
      return;
    }
    _cachedCloudRadius = denseRadius;
    _cloudShaderDense = RadialGradient(
      colors: const [
        Color(0x169AA3AE),
        Color(0x079AA3AE),
        Color(0x009AA3AE),
      ],
      stops: const [0.0, 0.52, 1.0],
    ).createShader(Rect.fromCircle(center: Offset.zero, radius: denseRadius));
    _cloudShaderLight = RadialGradient(
      colors: const [
        Color(0x0DE0E5EB),
        Color(0x04E0E5EB),
        Color(0x00E0E5EB),
      ],
      stops: const [0.0, 0.52, 1.0],
    ).createShader(Rect.fromCircle(center: Offset.zero, radius: lightRadius));
  }

  void _drawCloudLayers(
    Canvas canvas,
    Size size,
    double progress, {
    required bool dense,
  }) {
    final layerCount = dense ? 5 : 3;
    final denseRx = size.width * 0.56;
    final lightRx = size.width * 0.48;
    _ensureCloudShaders(denseRx, lightRx);

    final rx = dense ? denseRx : lightRx;
    final ry = size.height * (dense ? 0.16 : 0.12);
    _fillPaint.shader = dense ? _cloudShaderDense : _cloudShaderLight;
    final scaleY = ry / rx;

    for (int i = 0; i < layerCount; i++) {
      final speed = 0.35 + (i % 3) * 0.16;
      final cycle = (progress * speed + i * 0.24) % 1.0;
      final cx = size.width * (cycle * 1.55 - 0.28);
      final cy = size.height * (0.12 + i * 0.125);

      canvas.save();
      canvas.translate(cx, cy);
      canvas.scale(1.0, scaleY);
      canvas.drawCircle(Offset.zero, rx, _fillPaint);
      canvas.restore();
    }
    _fillPaint.shader = null;
  }

  void _drawFogLayers(Canvas canvas, Size size, double progress) {
    final halfW = size.width * 0.62;
    if ((_cachedFogRadius - halfW).abs() >= 1.0 || _fogShader == null) {
      _cachedFogRadius = halfW;
      _fogShader = RadialGradient(
        colors: const [
          Color(0x13FFFFFF),
          Color(0x06FFFFFF),
          Color(0x00FFFFFF),
        ],
        stops: const [0.0, 0.55, 1.0],
      ).createShader(Rect.fromCircle(center: Offset.zero, radius: halfW));
    }

    final halfH = size.height * 0.095;
    final scaleY = halfH / halfW;
    _fillPaint.shader = _fogShader;

    for (int i = 0; i < 4; i++) {
      final cycle = (progress * (0.42 + (i % 2) * 0.18) + i * 0.25) % 1.0;
      final cx = size.width * (cycle * 1.5 - 0.25);
      final cy = size.height * (0.24 + i * 0.155);

      canvas.save();
      canvas.translate(cx, cy);
      canvas.scale(1.0, scaleY);
      canvas.drawCircle(Offset.zero, halfW, _fillPaint);
      canvas.restore();
    }
    _fillPaint.shader = null;
  }

  void _drawWindStreaks(Canvas canvas, Size size, double progress) {
    final intensity = ((windSpeed - 12.0) / 30.0).clamp(0.25, 1.0);
    final streakCount = (10 + (intensity * 14)).round();
    _windPaint
      ..color = Colors.white.withValues(alpha: 0.06 + intensity * 0.09)
      ..strokeWidth = 0.9 + intensity * 0.4;

    final windCycle = (progress * (1.5 + intensity * 1.1)) % 1.0;
    _windPath.reset();

    for (int i = 0; i < streakCount; i++) {
      final baseY = size.height * (0.07 + _ParticleSeeds.windSeed[i] * 0.80);
      final length =
          34.0 + _ParticleSeeds.windLen[i] * (46.0 * intensity + 22.0);
      final offset = (windCycle + _ParticleSeeds.windOffset[i]) % 1.0;
      final x = (offset * 1.4 - 0.2) * size.width;
      final wave = math.sin((offset * math.pi * 2) + i) * 4.5;

      _windPath
        ..moveTo(x, baseY)
        ..quadraticBezierTo(
          x + length * 0.48,
          baseY + wave,
          x + length,
          baseY - wave * 0.4,
        );
    }

    canvas.drawPath(_windPath, _windPaint);
  }

  void _drawDrizzleDroplets(Canvas canvas, Size size, double progress) {
    const count = 42;
    final driftX = windSpeed >= 12 ? (windSpeed / 18.0).clamp(0.4, 2.6) : 0.35;
    final width = size.width;
    final fallSpan = size.height + 24.0;

    for (int i = 0; i < count; i++) {
      final speed = 0.85 + _ParticleSeeds.drizzleSpeed[i] * 0.55;
      final fall = (_ParticleSeeds.drizzleY[i] + progress * speed) % 1.0;
      final x =
          ((_ParticleSeeds.drizzleX[i] * width) - fall * 24.0 * driftX) % width;
      final y = fall * fallSpan - 12.0;

      final li = i * 4;
      _drizzleTails[li] = x;
      _drizzleTails[li + 1] = y - 5.0;
      _drizzleTails[li + 2] = x + 0.8 * driftX;
      _drizzleTails[li + 3] = y - 1.0;

      final di = i * 2;
      _drizzleDrops[di] = x;
      _drizzleDrops[di + 1] = y;
    }

    canvas.drawRawPoints(
      ui.PointMode.lines,
      _drizzleTails,
      _drizzleTailPaint,
    );
    canvas.drawRawPoints(
      ui.PointMode.points,
      _drizzleDrops,
      _drizzleDropPaint,
    );
  }

  void _drawRainfall(
    Canvas canvas,
    Size size,
    double progress, {
    required bool heavy,
  }) {
    final count = heavy ? 116 : 64;
    _rainPaint
      ..color = Colors.white.withValues(alpha: heavy ? 0.25 : 0.19)
      ..strokeWidth = heavy ? 1.35 : 1.05;

    final windSlant = 4.0 + (windSpeed / 7.5).clamp(0.0, 9.0);
    final streakLen = heavy ? 24.0 : 16.0;
    final baseSpeed = heavy ? 2.6 : 1.7;
    final wrapWidth = size.width + 60.0;
    final spanWidth = size.width + 40.0;
    final fallSpan = size.height + streakLen + 20.0;

    for (int i = 0; i < count; i++) {
      final speed = baseSpeed + _ParticleSeeds.rainSpeed[i] * 1.1;
      final fall = (_ParticleSeeds.rainY[i] + progress * speed) % 1.0;
      final x = ((_ParticleSeeds.rainX[i] * wrapWidth) - fall * windSlant * 4.5) %
              spanWidth -
          20.0;
      final y = fall * fallSpan - streakLen;

      final li = i * 4;
      _rainLines[li] = x;
      _rainLines[li + 1] = y;
      _rainLines[li + 2] = x - windSlant;
      _rainLines[li + 3] = y + streakLen;
    }

    canvas.drawRawPoints(
      ui.PointMode.lines,
      Float32List.sublistView(_rainLines, 0, count * 4),
      _rainPaint,
    );
  }

  void _drawSnowfall(Canvas canvas, Size size, double progress) {
    const count = 64;
    final width = size.width;
    final fallSpan = size.height + 20.0;

    for (int i = 0; i < count; i++) {
      final radius = 1.1 + _ParticleSeeds.snowR[i] * 2.1;
      final speed = 0.28 + _ParticleSeeds.snowSpeed[i] * 0.34;
      final fall = (_ParticleSeeds.snowY[i] + progress * speed) % 1.0;
      final sway = math.sin(fall * math.pi * 4 + i * 0.9) * (10 + radius * 4);
      final x = (_ParticleSeeds.snowX[i] * width + sway) % width;
      final y = fall * fallSpan - 10.0;

      _fillPaint.color =
          Colors.white.withValues(alpha: 0.16 + _ParticleSeeds.snowAlpha[i] * 0.26);
      canvas.drawCircle(Offset(x, y), radius, _fillPaint);
    }
  }

  void _drawThunderFlash(Canvas canvas, Size size, double progress) {
    double flashAlpha = 0;
    if (progress > 0.18 && progress < 0.215) {
      flashAlpha = math.sin(((progress - 0.18) / 0.035) * math.pi) * 0.11;
    } else if (progress > 0.72 && progress < 0.745) {
      flashAlpha = math.sin(((progress - 0.72) / 0.025) * math.pi) * 0.08;
    }
    if (flashAlpha <= 0.001) return;

    _fillPaint.shader = RadialGradient(
      colors: [
        const Color(0xFFD8E5F5).withValues(alpha: flashAlpha),
        Colors.transparent,
      ],
    ).createShader(
      Rect.fromCircle(
        center: Offset(size.width * 0.62, size.height * 0.16),
        radius: size.width * 0.95,
      ),
    );
    canvas.drawRect(Offset.zero & size, _fillPaint);
    _fillPaint.shader = null;
  }

  void _drawSubtleAirMotes(Canvas canvas, Size size, double progress) {
    _fillPaint.color = const Color(0x12FFFFFF);
    final width = size.width;
    final height = size.height;

    for (int i = 0; i < 12; i++) {
      final drift = math.sin(progress * math.pi * 2 + i) * 6.0;
      final x = _ParticleSeeds.moteX[i] * width + drift;
      final y =
          height * (0.12 + ((_ParticleSeeds.moteY[i] + progress * 0.06) % 0.76));
      final radius = 1.0 + _ParticleSeeds.moteR[i] * 1.1;
      canvas.drawCircle(Offset(x, y), radius, _fillPaint);
    }
  }

  @override
  bool shouldRepaint(covariant AtmospherePainter oldDelegate) {
    return oldDelegate._animation != _animation ||
        oldDelegate._staticProgress != _staticProgress ||
        oldDelegate.weatherCode != weatherCode ||
        oldDelegate.windSpeed != windSpeed ||
        oldDelegate.hour != hour ||
        oldDelegate.isDay != isDay;
  }
}
