import 'dart:ui';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:graviz/graviz.dart';

final class PathShape extends Shape with ShapeMixin {
  @override
  bool get supportsInlineAlpha => fillStyleFilter == null && strokeStyleFilter == null;

  late Pair<Path, bool> _data;
  Path? _dashPath;

  PathShape(Path path, bool isClose) {
    _data = Pair(path, isClose);
  }

  @override
  bool get supportsMorphFill => _data.second;

  void update(Path path, bool isClose) {
    if (path == _data.first && isClose == _data.second) {
      return;
    }
    _data = Pair(path, isClose);
    rebuild();
  }

  @override
  Path? Function(double) prepareLerp(covariant PathShape end) {
    final morph = preparePathMorph(end);
    return (t) => morph?.lerp(t);
  }

  @override
  Rect? morphBoundsTo(Shape end) => end is PathShape ? boundary.asRect.expandToInclude(end.boundary.asRect) : null;

  @override
  bool hasSameMorphGeometry(Shape end) =>
      end is PathShape &&
      identical(_data.first, end._data.first) &&
      _data.second == end._data.second &&
      listEquals(dash, end.dash);

  @override
  Path getPath() => _data.first;

  @override
  bool contains(Offset point, {double accuracy = 1e-9}) {
    if (!boundary.contains(point, accuracy: accuracy)) {
      return false;
    }
    return _data.first.contains(point);
  }

  @override
  void onDraw(Canvas2 canvas, Boundary? viewport, PaintStyle style, double t) {
    final isClose = _data.second;
    final path = _data.first;
    if (isClose && style.canDrawArea) {
      canvas.drawPath(path, getFillPaint(style));
    }
    if (style.canDrawStroke) {
      final strokePath = dash.isEmpty ? path : (_dashPath ??= path.dashPath(dash));
      canvas.drawPath(strokePath, getStrokePaint(style));
    }
  }

  @override
  Boundary onBoundary() => RectBoundary.fromRect(_data.first.getBounds());

  @override
  List<Curve> onBuildSegments() => const [];

  @override
  void clearCache() {
    _dashPath = null;
    super.clearCache();
  }

  @override
  void onDashChanged() => rebuild();
}
