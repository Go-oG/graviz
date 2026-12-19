import 'dart:typed_data';
import 'dart:ui';

import 'package:graviz/graviz.dart';

/// 合并相邻且样式兼容的不透明基本图元，复杂效果沿用逐元素绘制
final class PrimitiveBatchPainter {
  Canvas2? _canvas;
  Boundary _viewport;
  Float32List? _points;
  Path? _rects;
  final Paint _paint = Paint()..isAntiAlias = true;
  (int, Color, double, StrokeCap)? _key;
  Offset _origin = Offset.zero;
  int _length = 0;
  int _count = 0;
  bool _painted = false;

  PrimitiveBatchPainter(Canvas2 canvas, this._viewport) : _canvas = canvas;

  Canvas2 get canvas => _canvas ?? (throw StateError('Call reset() before drawing with a released batch painter.'));

  /// 批次结束后仅保留缓冲区。下次绘制前使用 [reset] 绑定新画布。
  void releaseCanvas() => _canvas = null;

  Boundary get viewport => _viewport;

  bool get hasPainted => _painted;

  /// 重置画布和视口以复用内部缓冲区，避免每帧/每瓦片重复分配 32KB Float32List 与原生 Path
  void reset(Canvas2 canvas, Boundary viewport) {
    _canvas = canvas;
    _viewport = viewport;
    _key = null;
    _origin = Offset.zero;
    _length = 0;
    _count = 0;
    _painted = false;
    _rects?.reset();
  }

  void draw(MarkElement element, {bool labels = true}) {
    if (element.removed) return;
    final appendResult = _append(element);
    if (appendResult == _AppendResult.fallback) {
      flush();
      element.drawNode(canvas, _viewport);
      _painted = true;
    } else if (appendResult == _AppendResult.batched) {
      _painted = true;
    }
    // 保留节点与标签的原有遮挡顺序
    if (labels && element.labels.any((label) => label.show)) {
      flush();
      element.drawLabel(canvas, _viewport);
      _painted = true;
    }
  }

  _AppendResult _append(MarkElement element) {
    final shape = element.shape;
    final style = element.style;
    if (shape.alpha != 1 ||
        shape.morphState != null ||
        (shape.animationT ?? 1) != 1 ||
        shape.dash.isNotEmpty ||
        shape.clipBox != null ||
        shape.pathWidth != null ||
        shape.translateX != 0 ||
        shape.translateY != 0 ||
        !shape.rotation.isZero ||
        shape.scaleX != 1 ||
        shape.scaleY != 1 ||
        shape.fillStyleFilter != null ||
        shape.strokeStyleFilter != null ||
        style.shadow.isNotEmpty ||
        style.fillGradient != null ||
        style.strokeGradient != null ||
        element.colorFilter != null) {
      return _AppendResult.fallback;
    }
    final bounds = shape.boundary.asRect;
    if (!bounds.isFinite) return _AppendResult.fallback;
    final (int, Color, double, StrokeCap) key;
    final double inflate;
    if (shape.runtimeType == LineShape && style.canDrawStroke && style.strokeColor?.a == 1) {
      key = (0, style.strokeColor!, style.strokeWidth, style.strokeCap);
      inflate = style.strokeWidth.abs() / 2 + 1;
    } else if (shape.runtimeType == CircleShape &&
        !style.canDrawStroke &&
        style.fillColor?.a == 1 &&
        (shape as CircleShape).radius > 0) {
      key = (1, style.fillColor!, shape.radius * 2, StrokeCap.round);
      inflate = 1;
    } else if (shape.runtimeType == RectShape &&
        (shape as RectShape).rect.isRect &&
        !style.canDrawStroke &&
        style.fillColor?.a == 1) {
      key = (2, style.fillColor!, 0, StrokeCap.butt);
      inflate = 1;
    } else {
      return _AppendResult.fallback;
    }
    // 动画期间 elementStore 可能返回未剔除的全量图元，此处跳过视口外基本图元且不打断当前批次
    if (!_viewport.asRect.overlaps(bounds.inflate(inflate))) {
      return _AppendResult.culled;
    }
    if (_key != key || _count >= 2048) flush();
    if (_key == null) {
      _key = key;
      _origin = bounds.center;
    }
    if (shape is LineShape) {
      _point(shape.start);
      _point(shape.end);
    } else if (shape is CircleShape) {
      _point(shape.center);
    } else {
      (_rects ??= Path()).addRect(bounds.shift(-_origin));
    }
    _count++;
    return _AppendResult.batched;
  }

  void _point(Offset point) {
    final points = _points ??= Float32List(8192);
    points[_length++] = point.dx - _origin.dx;
    points[_length++] = point.dy - _origin.dy;
  }

  void flush() {
    final key = _key;
    if (key == null) return;
    _paint
      ..color = key.$2
      ..strokeWidth = key.$3
      ..strokeCap = key.$4
      ..style = PaintingStyle.fill;
    final target = canvas;
    target.save();
    target.translate(_origin.dx, _origin.dy);
    if (key.$1 == 2) {
      target.drawPath(_rects!, _paint);
    } else {
      target.drawRawPoints(
        key.$1 == 0 ? PointMode.lines : PointMode.points,
        Float32List.sublistView(_points!, 0, _length),
        _paint,
      );
    }
    target.restore();
    _key = null;
    _length = 0;
    _count = 0;
    _rects?.reset();
  }
}

enum _AppendResult { batched, culled, fallback }
