import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:graviz/graviz.dart' hide Polygon;

abstract class AnimShape extends Shape with ShapeMixin {
  @override
  bool get supportsPathMorph => false;

  final Context context;
  final int fps;
  final Duration duration;
  final VoidCallback repaint;
  final LoopAnimMode mode;
  LoopAnimNode? _animNode;

  AnimShape({
    required this.context,
    required this.repaint,
    required this.duration,
    this.fps = -1,
    this.mode = LoopAnimMode.restart,
    super.dash,
  }) {
    final node = LoopAnimNode(
      durationMicros: duration.inMicroseconds,
      fixedFps: fps,
      mode: mode,
      onStop: onAnimStop,
      onValue: (v) {
        repaint();
      },
    );
    context.animScheduler.addAnimation(node);
    _animNode = node;
  }

  double get currentT => _animNode?.value ?? 1.0;

  double get continuousT => _animNode?.elapsedT ?? 1.0;

  @protected
  void onAnimStop() {}

  @override
  void dispose() {
    final node = _animNode;
    _animNode = null;
    if (node != null) {
      context.animScheduler.removeAnimation(node);
    }
    super.dispose();
  }

  @override
  List<Curve?> onBuildSegments() => const [];
}

///对Shape作了一些基本优化
abstract class BaseShape extends Shape with ShapeMixin {
  BaseShape({super.dash});

  @override
  bool get supportsInlineAlpha => fillStyleFilter == null && strokeStyleFilter == null;

  final LateVar<ShapeMeta> _meta = LateVar();

  @protected
  ShapeMeta get meta {
    if (_meta.hasValue) {
      return _meta.value;
    }
    Path rawPath = getPath() ?? Path();
    Path? fillPath = isClosedShape ? rawPath : null;
    Path? sideDashPath;
    if (dash.isNotEmpty) {
      sideDashPath = rawPath.dashPath(dash);
    }
    final meta = ShapeMeta(rawPath: rawPath, fillPath: fillPath, sideDashPath: sideDashPath);
    _meta.value = meta;
    return meta;
  }

  void onShouldRebuildSegment() {}

  @mustCallSuper
  @override
  void rebuild() {
    super.rebuild();
    onShouldRebuildSegment();
  }

  @override
  void clearCache() {
    super.clearCache();
    _meta.clear();
  }

  @override
  void onDashChanged() {
    rebuild();
  }

  bool get isClosedShape;

  @override
  bool get supportsMorphFill => isClosedShape;

  ///标识它是否为一个简单图形
  ///简单图形的定义为 canvas能够直接绘制不用额外构造Path 来实现
  /// 注意由于 Flutter 原生不支持Dash 因此该属性只有在Dash 为空时生效
  bool get isSimpleShape;

  @nonVirtual
  @override
  void onDraw(Canvas2 canvas, Boundary? viewport, PaintStyle style, double animaT) {
    if (isSimpleShape) {
      if (style.canDrawArea && isClosedShape) {
        onDrawArea(canvas, getFillPaint(style));
      }
      if (style.canDrawStroke) {
        if (dash.isEmpty) {
          onDrawStroke(canvas, getStrokePaint(style));
        } else {
          final data = this.meta;
          canvas.drawPath(data.sideDashPath ?? data.rawPath, getStrokePaint(style));
        }
      }
      return;
    }

    final meta = this.meta;
    if (style.canDrawArea && isClosedShape) {
      final fillPath = meta.fillPath!;
      canvas.drawPath(fillPath, getFillPaint(style));
    }
    if (style.canDrawStroke) {
      final paint = getStrokePaint(style);
      if (meta.sideDashPath != null) {
        canvas.drawPath(meta.sideDashPath!, paint);
      } else {
        canvas.drawPath(meta.rawPath, paint);
      }
    }
  }

  @override
  Boundary onBoundary() {
    Rect? box;
    for (final seg in segments) {
      if (seg == null) {
        continue;
      }
      final rect = seg.boundary;
      box = box == null ? rect : box.expandToInclude(rect);
    }
    if (box == null) {
      return Boundary.zero;
    }
    return RectBoundary.fromRect(box);
  }

  @protected
  void onDrawArea(Canvas2 canvas, Paint paint);

  @protected
  void onDrawStroke(Canvas2 canvas, Paint paint);
}
