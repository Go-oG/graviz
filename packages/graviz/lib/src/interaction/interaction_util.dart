import 'dart:ui';

import 'package:graviz/graviz.dart';

final class InteractionUtil {
  InteractionUtil._();

  /// 根据交互转置配置解析坐标轴方向
  static AxisDim resolveInteractionAxis(CoordApi coord, AxisDim direction, {bool transposed = false}) {
    if (transposed) {
      return direction == AxisDim.x ? AxisDim.y : AxisDim.x;
    }
    return coord.visualAxisOf(direction);
  }

  /// 查找每个视图在指定全局位置命中的元素
  static Map<MarkView, List<Element>> hitElementsByView(Iterable<MarkView> views, Offset globalOffset) {
    final result = <MarkView, List<Element>>{};
    for (final view in views) {
      if (!view.isInteractive || !view.hasSize || !view.globalBox.contains(globalOffset)) {
        continue;
      }
      final local = view.globalToLocal(globalOffset, includeScroll: true);
      final elements = view.hitTestElements(local);
      if (elements.isNotEmpty) {
        result[view] = elements;
      }
    }
    return result;
  }

  /// 建立元素到所属视图的索引
  static Map<Element, MarkView> elementViewMap(Iterable<MarkView> views) {
    final result = <Element, MarkView>{};
    for (final view in views) {
      if (!view.isInteractive || !view.hasSize) continue;
      for (final element in view.getAllElements()) {
        result[element] = view;
      }
    }
    return result;
  }

  /// 将全局矩形转换到视图局部坐标系
  static Rect globalRectToLocal(ViewNode view, Rect rect, {bool includeScroll = true}) {
    final topLeft = view.globalToLocal(rect.topLeft, includeScroll: includeScroll);
    final bottomRight = view.globalToLocal(rect.bottomRight, includeScroll: includeScroll);
    return Rect.fromPoints(topLeft, bottomRight);
  }

  /// 将视图局部矩形转换到全局坐标系
  static Rect localRectToGlobal(ViewNode view, Rect rect, {bool includeScroll = true}) {
    final topLeft = view.localToGlobal(rect.topLeft, includeScroll: includeScroll);
    final bottomRight = view.localToGlobal(rect.bottomRight, includeScroll: includeScroll);
    return Rect.fromPoints(topLeft, bottomRight);
  }

  /// 重绘按视图收集的脏区
  static void repaintDirty(Map<MarkView, List<Rect>> dirty) {
    for (final entry in dirty.entries) {
      if (entry.value.isNotEmpty) {
        entry.key.repaint(dirty: entry.value);
      }
    }
  }

  /// 扩展视口最大缩放倍数以支持显示指定范围
  static void expandViewportMaxZoom(Viewport viewport, NormalizedRange range) {
    final span = range.end.value - range.start.value;
    if (span <= 0) {
      return;
    }
    final requiredMaxZoom = 1 / span;
    if (requiredMaxZoom > viewport.maxZoom) {
      viewport.setMaxZoom(requiredMaxZoom);
    }
  }
}
