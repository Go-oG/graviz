import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:graviz/graviz.dart';

/// 在布局完成后的二维平面上缩放，适用于轴范围无法直接描述矩形选区的坐标系。
/// 轴、指示器和网格跟随图元变换，选框仍使用原窗口。
@internal
mixin WindowZoom<T extends Coord> on CoordView<T> {
  static const _full = Rect.fromLTWH(0, 0, 1, 1);
  Rect _window = _full;

  /// [selection] 是相对于当前窗口的归一化矩形。
  void zoomWindow(Rect selection) {
    final next = Rect.fromLTRB(
      _window.left + selection.left * _window.width,
      _window.top + selection.top * _window.height,
      _window.left + selection.right * _window.width,
      _window.top + selection.bottom * _window.height,
    );
    if (next == _window ||
        !next.isFinite ||
        next.width <= Viewport.defaultEpsilon ||
        next.height <= Viewport.defaultEpsilon) {
      return;
    }
    _window = next;
    repaint();
  }

  void resetWindow() {
    _window = _full;
    repaint();
  }

  @override
  Offset layoutToView(Offset point) {
    if (_window == _full) return point;
    return Offset(
      (point.dx - _window.left * windowBox.width) / _window.width,
      (point.dy - _window.top * windowBox.height) / _window.height,
    );
  }

  @override
  Offset viewToLayout(Offset point) {
    if (_window == _full) return point;
    return Offset(
      point.dx * _window.width + _window.left * windowBox.width,
      point.dy * _window.height + _window.top * windowBox.height,
    );
  }

  @override
  Offset contentToView(Offset point) => layoutToView(super.contentToView(point));

  @override
  Offset viewToContent(Offset point) => super.viewToContent(viewToLayout(point));

  @override
  Rect contentToViewRect(Rect rect) => Rect.fromPoints(contentToView(rect.topLeft), contentToView(rect.bottomRight));

  @override
  Rect viewToContentRect(Rect rect) => Rect.fromPoints(viewToContent(rect.topLeft), viewToContent(rect.bottomRight));

  @override
  Rect get visibleContentRect => viewToContentRect(Offset.zero & windowBox.size);

  @override
  Offset get contentScale => Offset(super.contentScale.dx / _window.width, super.contentScale.dy / _window.height);

  @override
  Offset get contentTranslation => contentToView(Offset.zero);

  @override
  Rect get contentClipRect => _window == _full ? super.contentClipRect : Offset.zero & windowBox.size;

  @override
  void drawChild(ViewNode child, Canvas2 canvas) {
    if (_window != _full && (child is AxisView || identical(child, indicatorView))) {
      paintWindow(canvas, () => super.drawChild(child, canvas));
    } else {
      super.drawChild(child, canvas);
    }
  }

  @protected
  void paintWindow(Canvas2 canvas, VoidCallback paint) {
    if (_window == _full) {
      paint();
      return;
    }
    canvas.save();
    try {
      canvas.clipRect(windowBox);
      canvas.translate(windowBox.left, windowBox.top);
      canvas.scale(1 / _window.width, 1 / _window.height);
      canvas.translate(
        -windowBox.left - _window.left * windowBox.width,
        -windowBox.top - _window.top * windowBox.height,
      );
      paint();
    } finally {
      canvas.restore();
    }
  }
}
