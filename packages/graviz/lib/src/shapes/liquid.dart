import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

class LiquidShapeSpec extends ShapeSpec {
  final double percent;
  final List<LiquidWave> waves;
  final int waveCount;
  final double waveSpeed;
  final int waveDirection;
  final Path? clipPath;
  final Color? backgroundColor;
  final PaintStyle? outlineStyle;
  final Duration duration;
  final int fps;
  final EdgeInsets padding;

  LiquidShapeSpec({
    required double percent,
    List<LiquidWave>? waves,
    this.waveCount = 3,
    this.waveSpeed = 1.0,
    this.waveDirection = 1,
    this.clipPath,
    this.backgroundColor,
    this.outlineStyle,
    this.duration = const Duration(milliseconds: 1800),
    this.fps = -1,
    this.padding = EdgeInsets.zero,
  }) : percent = percent.clamp(0.0, 1.0),
       waves = _normalizeWaves(waves, waveCount),
       super('liquid');

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        super == other &&
            other is LiquidShapeSpec &&
            runtimeType == other.runtimeType &&
            percent == other.percent &&
            listEquals(waves, other.waves) &&
            waveCount == other.waveCount &&
            waveSpeed == other.waveSpeed &&
            waveDirection == other.waveDirection &&
            clipPath == other.clipPath &&
            backgroundColor == other.backgroundColor &&
            outlineStyle == other.outlineStyle &&
            duration == other.duration &&
            fps == other.fps &&
            padding == other.padding &&
            name == other.name;
  }

  @override
  int get hashCode => Object.hash(
    name,
    percent,
    Object.hashAll(waves),
    waveCount,
    waveSpeed,
    waveDirection,
    clipPath,
    backgroundColor,
    outlineStyle,
    duration,
    fps,
    padding,
  );

  @override
  FutureOr<Shape> build(MarkView<Mark<dynamic>> view, ShapeDesc desc) {
    final rect = desc.boundary.asRect;
    return LiquidShape(
      context: view.context,
      repaint: () => view.repaint(dirty: [rect]),
      rect: rect,
      percent: percent,
      clipPath: clipPath,
      waves: waves,
      waveCount: waveCount,
      waveSpeed: waveSpeed,
      waveDirection: waveDirection,
      backgroundColor: backgroundColor,
      outlineStyle: outlineStyle,
      duration: duration,
      fps: fps,
      padding: padding,
      dash: desc.dash,
    );
  }
}

class LiquidShape extends AnimShape {
  final Rect rect;
  final Path? clipPath;
  final int waveCount;
  final double waveSpeed;
  final int waveDirection;
  final PaintStyle? outlineStyle;
  final EdgeInsets padding;
  final List<LiquidWave> waves;
  double _percent;
  Color? backgroundColor;

  Rect? _containerRect;
  Rect? _drawRect;
  List<_LiquidWavePath?>? _wavePaths;

  Path? _cachedContainerPath;
  Path? _outlineDashPath;

  Path get _containerPath => _cachedContainerPath ??= _buildContainerPath();

  late final _paint = Paint();

  LiquidShape({
    required super.context,
    required super.repaint,
    required this.rect,
    required double percent,
    List<LiquidWave>? waves,
    this.clipPath,
    this.waveCount = 3,
    this.waveSpeed = 1.0,
    this.waveDirection = 1,
    this.backgroundColor,
    this.outlineStyle,
    this.padding = EdgeInsets.zero,
    super.duration = const Duration(milliseconds: 2000),
    super.fps = -1,
    super.dash,
  }) : _percent = percent.clamp(0.0, 1.0),
       waves = _normalizeWaves(waves, waveCount);

  double get percent => _percent;

  set percent(double value) {
    final next = value.clamp(0.0, 1.0);
    if (next == _percent) {
      return;
    }
    _percent = next;
    repaint();
  }

  @override
  bool contains(Offset point, {double accuracy = 1e-9}) {
    if (!rect.contains(point)) {
      return false;
    }
    return _containerPath.contains(point);
  }

  @override
  Boundary onBoundary() => RectBoundary.fromRect(rect);

  @override
  List<Curve?> onBuildSegments() => const [];

  @override
  Path? getPath() => _containerPath;

  @override
  Path? lerp(covariant LiquidShape end, double t) => null;

  @override
  void rebuild() {
    _cachedContainerPath = null;
    _outlineDashPath = null;
    _containerRect = null;
    _drawRect = null;
    _wavePaths = null;
    super.rebuild();
  }

  @override
  void onDraw(Canvas2 canvas, Boundary? viewport, PaintStyle style, double animateT) {
    final containerRect = _containerRectValue;
    final rect = _contentRect;
    if (containerRect.isEmpty || (_percent <= 0 && backgroundColor == null && !style.canDrawStroke)) {
      return;
    }

    final saveCount = canvas.getSaveCount();
    canvas.save();
    canvas.clipPath(_containerPath);
    _drawBackground(canvas);
    if (style.canDrawArea && _percent > 0 && !rect.isEmpty) {
      _drawWaves(canvas, rect, style, animateT);
    }
    canvas.restoreToCount(saveCount);
    _drawOutline(canvas, style);
  }

  void _drawBackground(Canvas2 canvas) {
    final color = backgroundColor;
    if (color == null) {
      return;
    }
    final paint = _paint
      ..reset()
      ..isAntiAlias = true
      ..style = PaintingStyle.fill
      ..color = color;
    canvas.drawPath(_containerPath, paint);
  }

  void _drawWaves(Canvas2 canvas, Rect rect, PaintStyle style, double animateT) {
    final basePaint = getFillPaint(style);
    for (var i = 0; i < waves.length; i++) {
      final wave = waves[i];
      final opacity = wave.opacity.clamp(0.0, 1.0);
      if (opacity <= 0) {
        continue;
      }
      final wavePath = _wavePathOf(i, rect, wave);
      _drawWave(canvas, rect, wave, wavePath, basePaint, opacity, animateT);
    }
  }

  void _drawWave(
    Canvas2 canvas,
    Rect rect,
    LiquidWave wave,
    _LiquidWavePath wavePath,
    Paint basePaint,
    double opacity,
    double animateT,
  ) {
    final waterLine = _waterLine(rect, animateT);
    final offsetX = _waveOffsetX(rect, wave, wavePath);
    if (opacity >= 1) {
      _drawTranslatedWave(canvas, wavePath.path, basePaint, offsetX, waterLine);
      return;
    }

    if (basePaint.shader == null) {
      final paint = _paint
        ..isAntiAlias = basePaint.isAntiAlias
        ..style = PaintingStyle.fill
        ..color = basePaint.color.withValues(alpha: basePaint.color.a * opacity)
        ..colorFilter = basePaint.colorFilter
        ..imageFilter = basePaint.imageFilter
        ..maskFilter = basePaint.maskFilter
        ..blendMode = basePaint.blendMode
        ..filterQuality = basePaint.filterQuality;
      _drawTranslatedWave(canvas, wavePath.path, paint, offsetX, waterLine);
      return;
    }
    final saveCount = canvas.getSaveCount();
    final paint = _paint
      ..reset()
      ..color = const Color(0xFFFFFFFF).withValues(alpha: opacity);
    canvas.saveLayer(_containerRectValue, paint);
    canvas.translate(offsetX, waterLine);
    canvas.drawPath(wavePath.path, basePaint);
    canvas.restoreToCount(saveCount);
  }

  void _drawTranslatedWave(Canvas2 canvas, Path path, Paint paint, double offsetX, double offsetY) {
    final saveCount = canvas.getSaveCount();
    canvas.save();
    canvas.translate(offsetX, offsetY);
    canvas.drawPath(path, paint);
    canvas.restoreToCount(saveCount);
  }

  double _waterLine(Rect rect, double animateT) {
    final safePercent = (_percent * animateT).clamp(0.0, 1.0);
    return rect.bottom - rect.height * safePercent;
  }

  double _waveOffsetX(Rect rect, LiquidWave wave, _LiquidWavePath wavePath) {
    final direction = (waveSpeed < 0 ? -1 : 1) * (waveDirection < 0 ? -1 : 1) * (wave.direction < 0 ? -1 : 1);
    final phase = wave.phase + continuousT * math.pi * 2 * wave.speed.abs() * waveSpeed.abs() * direction;
    final phaseOffset = _positiveModulo(phase / (math.pi * 2) * wavePath.waveLength, wavePath.waveLength);
    final rawOffset = rect.left - phaseOffset;
    final hiddenLeft = _containerRectValue.left - wavePath.waveLength;
    final periods = ((hiddenLeft - rawOffset) / wavePath.waveLength).floor();
    return rawOffset + periods * wavePath.waveLength;
  }

  _LiquidWavePath _wavePathOf(int index, Rect rect, LiquidWave wave) {
    final cache = _wavePaths ??= List<_LiquidWavePath?>.filled(waves.length, null);
    final current = cache[index];
    final containerRect = _containerRectValue;
    if (current != null && current.matches(rect, containerRect)) {
      return current;
    }
    final next = _buildWavePath(rect, containerRect, wave);
    cache[index] = next;
    return next;
  }

  _LiquidWavePath _buildWavePath(Rect rect, Rect containerRect, LiquidWave wave) {
    final amplitude = rect.height * wave.amplitude.abs();
    final waveLength = math.max(1.0, rect.width * wave.length.abs());
    final pathWidth = ((containerRect.width + waveLength * 3) / waveLength).ceil() * waveLength;
    final fillBottom = containerRect.bottom - rect.top + rect.height * wave.verticalOffset.abs() + amplitude * 2 + 1;
    final verticalOffset = rect.height * wave.verticalOffset;
    final step = math.max(2.0, waveLength / 32);
    final sampleCount = math.max(1, (pathWidth / step).ceil());
    final path = Path()..moveTo(0, fillBottom);
    for (var i = 0; i <= sampleCount; i++) {
      final x = pathWidth * i / sampleCount;
      final y = verticalOffset + math.sin(x / waveLength * math.pi * 2) * amplitude;
      path.lineTo(x, y);
    }
    path
      ..lineTo(pathWidth, fillBottom)
      ..close();
    return _LiquidWavePath(path: path, rect: rect, containerRect: containerRect, waveLength: waveLength);
  }

  void _drawOutline(Canvas2 canvas, PaintStyle style) {
    final outline = outlineStyle ?? style;
    if (!outline.canDrawStroke) {
      return;
    }
    final path = dash.isEmpty ? _containerPath : (_outlineDashPath ??= _containerPath.dashPath(dash));
    canvas.drawPath(path, getStrokePaint(outline));
  }

  @override
  void onDashChanged() => rebuild();

  Rect get _contentRect {
    return _drawRect ??= padding.deflateRect(_containerRectValue);
  }

  Rect get _defaultCircleRect {
    if (rect.isEmpty) {
      return rect;
    }
    final side = math.min(rect.width, rect.height);
    return Rect.fromCenter(center: rect.center, width: side, height: side);
  }

  Rect get _containerRectValue {
    return _containerRect ??= _containerPath.getBounds();
  }

  Path _buildContainerPath() {
    final path = clipPath;
    if (path == null) {
      return Path()..addOval(_defaultCircleRect);
    }
    final bounds = path.getBounds();
    if (bounds.isEmpty) {
      return path.shift(Offset.zero);
    }
    return path.shift(rect.center - bounds.center);
  }
}

class _LiquidWavePath {
  final Path path;
  final Rect rect;
  final Rect containerRect;
  final double waveLength;

  const _LiquidWavePath({
    required this.path,
    required this.rect,
    required this.containerRect,
    required this.waveLength,
  });

  bool matches(Rect rect, Rect containerRect) {
    return this.rect == rect && this.containerRect == containerRect;
  }
}

class LiquidWave {
  static const defaults = [
    LiquidWave(amplitude: 0.06, length: 1.0, speed: 1.0, phase: 0.0, opacity: 0.88),
    LiquidWave(amplitude: 0.045, length: 0.72, speed: 0.65, phase: math.pi, opacity: 0.45),
  ];

  final double amplitude;
  final double length;
  final double speed;
  final double phase;
  final double opacity;
  final double verticalOffset;
  final int direction;

  const LiquidWave({
    this.amplitude = 0.06,
    this.length = 1.0,
    this.speed = 1.0,
    this.phase = 0.0,
    this.opacity = 1.0,
    this.verticalOffset = 0.0,
    this.direction = 1,
  });

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is LiquidWave &&
            runtimeType == other.runtimeType &&
            amplitude == other.amplitude &&
            length == other.length &&
            speed == other.speed &&
            phase == other.phase &&
            opacity == other.opacity &&
            verticalOffset == other.verticalOffset &&
            direction == other.direction;
  }

  @override
  int get hashCode => Object.hash(amplitude, length, speed, phase, opacity, verticalOffset, direction);
}

List<LiquidWave> _normalizeWaves(List<LiquidWave>? waves, int? waveCount) {
  final source = waves == null || waves.isEmpty ? LiquidWave.defaults : waves;
  final count = _adjustWaveCount(waves, waveCount);
  return List.unmodifiable(
    List.generate(count, (index) {
      if (index < source.length) {
        return source[index];
      }
      return _defaultWaveAt(index);
    }),
  );
}

int _adjustWaveCount(List<LiquidWave>? waves, int? waveCount) {
  int safeCount(int? count) {
    if (count == null || count < 1) {
      return 1;
    }
    return count;
  }

  if (waveCount != null) {
    return safeCount(waveCount);
  }
  final sourceCount = waves == null || waves.isEmpty ? LiquidWave.defaults.length : waves.length;

  return safeCount(sourceCount);
}

LiquidWave _defaultWaveAt(int index) {
  final preset = LiquidWave.defaults[index % LiquidWave.defaults.length];
  if (index < LiquidWave.defaults.length) {
    return preset;
  }
  final offset = index - LiquidWave.defaults.length + 1;
  return LiquidWave(
    amplitude: preset.amplitude * math.max(0.55, 1 - offset * 0.08),
    length: math.max(0.45, preset.length * (1 + offset * 0.1)),
    speed: preset.speed,
    phase: preset.phase + offset * math.pi / 3,
    opacity: math.max(0.18, preset.opacity - offset * 0.1),
    verticalOffset: preset.verticalOffset,
    direction: preset.direction,
  );
}

double _positiveModulo(double value, double modulus) {
  final result = value % modulus;
  if (result < 0) {
    return result + modulus;
  }
  return result;
}
