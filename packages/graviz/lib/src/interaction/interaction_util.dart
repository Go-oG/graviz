import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/painting.dart' show EdgeInsets;
import 'package:graviz/graviz.dart';

/// 附加层圆点的中心使用画布局部坐标，半径使用逻辑像素
typedef InteractionMarker = ({Offset center, double radius, PaintStyle style});

abstract final class InteractionUtil {
  /// 解析叶图元中心全局坐标
  /// 独立叶图元使用 shape.boundary.boxCenter
  /// 组合图元（折线/面积等）内部叶节点未同步 shape，优先使用布局属性或比例尺反算顶点坐标
  static Offset? leafCenterGlobal(MarkView view, LeafElement leaf, {Scale? xScale, Scale? yScale}) {
    if (leaf.shape is! EmptyShape) {
      final center = leaf.boundary.boxCenter;
      if (center.dx.isFinite && center.dy.isFinite) {
        return view.localToGlobal(center, includeScroll: true);
      }
    }

    final attr = leaf.attr;
    if (attr is OffsetLayoutAttr && attr.hasPosition) {
      final point = view.positionOf(attr.normalizedX, attr.normalizedY);
      if (point != null && point.dx.isFinite && point.dy.isFinite) {
        return view.localToGlobal(point, includeScroll: true);
      }
    }

    final x = PositionPicker.pick(leaf.datum, xScale ?? view.scaleOf(view.mark, Dim.x), isX: true);
    final y = PositionPicker.pick(leaf.datum, yScale ?? view.scaleOf(view.mark, Dim.y), isX: false);
    final point = view.positionOf(x, y);
    if (point == null || !point.dx.isFinite || !point.dy.isFinite) {
      return null;
    }
    return view.localToGlobal(point, includeScroll: true);
  }

  /// 根据交互转置配置解析坐标轴方向
  static AxisDim resolveInteractionAxis(CoordApi coord, AxisDim direction, {bool transposed = false}) {
    if (transposed) {
      return direction == AxisDim.x ? AxisDim.y : AxisDim.x;
    }
    return coord.visualAxisOf(direction);
  }

  /// 查找每个视图在指定全局位置命中的元素
  /// [inclusive] 为 true 时采用闭区间边界检查（包含 right / bottom 边缘）
  static Map<MarkView, List<Element>> hitElementsByView(
    Iterable<MarkView> views,
    Offset globalOffset, {
    bool inclusive = false,
  }) {
    final result = <MarkView, List<Element>>{};
    for (final view in views) {
      if (!view.isInteractive || !view.hasSize) {
        continue;
      }
      final box = view.globalBox;
      final inside = inclusive
          ? globalOffset.dx >= box.left &&
                globalOffset.dx <= box.right &&
                globalOffset.dy >= box.top &&
                globalOffset.dy <= box.bottom
          : box.contains(globalOffset);
      if (!inside) {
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
    // 无限视口的 range 相对于当前可见区域，有限视口则相对于完整内容
    final requiredMaxZoom = (viewport.isContentUnbounded ? viewport.zoom : 1.0) / span;
    if (requiredMaxZoom > viewport.maxZoom) {
      viewport.setMaxZoom(requiredMaxZoom);
    }
  }

  /// 获取元素绘制脏区边界，空图元返回 null
  static Rect? elementBoundsOf(Element element) {
    if (element is MarkElement) {
      if (element.shape is EmptyShape) {
        return null;
      }
      return element.paintBounds;
    }
    return element.boundary.asRect;
  }

  /// 合并两个可选脏区边界
  static Rect? unionDirtyBounds(Rect? first, Rect? second) {
    if (first == null) return second;
    if (second == null) return first;
    return first.expandToInclude(second);
  }

  /// 展平任意图元（支持 [LeafElement] 与 [ElementGroup]）内的叶图元
  static Iterable<LeafElement> leafElementsOf(
    Element element, {
    bool skipRemoved = true,
    bool skipEmpty = false,
  }) sync* {
    if (element is LeafElement) {
      if (skipRemoved && element.removed) return;
      if (skipEmpty && element.shape is EmptyShape) return;
      yield element;
      return;
    }
    if (element is ElementGroup) {
      if (skipRemoved && element.removed) return;
      for (final leaf in element.elementList) {
        if (skipRemoved && leaf.removed) continue;
        if (skipEmpty && leaf.shape is EmptyShape) continue;
        yield leaf;
      }
    }
  }

  /// 获取坐标系绘图区在全局坐标系中的矩形
  static Rect plotGlobalRect(CoordView coord) => coord.windowBox.shift(coord.globalOffset);

  /// 将全局矩形转换到坐标系绘图区局部坐标（原点为 windowBox.topLeft）
  static Rect globalRectToPlotLocal(CoordView coord, Rect globalRect) =>
      globalRect.shift(-coord.globalOffset - coord.windowBox.topLeft);

  /// 将坐标系绘图区局部矩形（原点为 windowBox.topLeft）转换到全局坐标
  static Rect plotLocalRectToGlobal(CoordView coord, Rect plotLocalRect) =>
      plotLocalRect.shift(coord.windowBox.topLeft + coord.globalOffset);

  /// 解析坐标系的主 X/Y [ScaleBinding] 对；单轴缺失时以 [NoneEncoder] 兜底补齐
  static (ScaleBinding, ScaleBinding)? resolveAxisBindings(
    Iterable<AxisView> axisViews, {
    Iterable<MarkView> markViews = const [],
  }) {
    ScaleBinding? xBinding;
    ScaleBinding? yBinding;
    for (final axis in axisViews) {
      final binding = axis.scaleBinding;
      if (binding.isXPos) {
        xBinding ??= binding;
      } else {
        yBinding ??= binding;
      }
      if (xBinding != null && yBinding != null) {
        return (xBinding, yBinding);
      }
    }
    for (final view in markViews) {
      xBinding ??= view.xBinding;
      yBinding ??= view.yBinding;
      if (xBinding != null && yBinding != null) {
        return (xBinding, yBinding);
      }
    }
    if (xBinding == null && yBinding == null) {
      return null;
    }
    final mark = xBinding?.mark ?? yBinding!.mark;
    return (
      xBinding ??
          ScaleBinding(
            mark: mark,
            encoder: const NoneEncoder(dim: Dim.x),
          ),
      yBinding ??
          ScaleBinding(
            mark: mark,
            encoder: const NoneEncoder(dim: Dim.y),
          ),
    );
  }

  /// 提取图元的 X 维分组键（供按 X 高亮/选中交互复用）
  static Object? xKeyOfElement(MarkElement element) {
    if (element is LeafElement) {
      return element.datum.rowDimData(Dim.x);
    }
    if (element is ElementGroup && element.elementList.isNotEmpty) {
      final firstX = element.elementList.first.datum.rowDimData(Dim.x);
      if (firstX == null) {
        return null;
      }
      for (var i = 1; i < element.elementList.length; i++) {
        if (element.elementList[i].datum.rowDimData(Dim.x) != firstX) {
          return null;
        }
      }
      return firstX;
    }
    return null;
  }

  /// 提取图元的颜色分组键（供按颜色高亮/选中交互复用）
  static Object colorKeyOfElement(MarkElement element) => element.style.pickColor ?? element.style;

  /// 提取 [Datum] 的系列标识 `(dim, value)`（不含索引，适合跨数据行分组判等）
  static ({Dim dim, Object value}) seriesIdentityOfDatum(Datum datum) {
    for (final dim in const [Dim.series, Dim.style, Dim.shape]) {
      final raw = datum.rowDimData(dim);
      if (raw is SeriesKey) {
        return (dim: raw.dim, value: raw.value);
      }
      if (raw != null) {
        return (dim: dim, value: raw);
      }
    }
    final key = datum.series ?? datum.pickSeriesValue();
    return (dim: key.dim, value: key.value);
  }

  /// 提取图元的系列名称字符串
  static String? seriesNameOfElement(Element element) {
    if (element is LeafElement) {
      return seriesIdentityOfDatum(element.datum).value.toString();
    }
    if (element is ElementGroup) {
      if (element.elementList.isNotEmpty) {
        final key = seriesIdentityOfDatum(element.elementList.first.datum).value.toString();
        if (key.isNotEmpty) {
          return key;
        }
      }
      return element.series.value.toString();
    }
    return null;
  }

  /// 判断两个坐标系引用是否匹配
  static bool coordMatches(Coord? a, Coord? b) => identical(a, b) || a == b;

  /// 将浮层左上角坐标限制在父容器安全区域内
  static Offset clampOffsetToSize(
    Offset raw, {
    required Size parentSize,
    required Size childSize,
    EdgeInsets margin = EdgeInsets.zero,
  }) {
    final minX = margin.left;
    final minY = margin.top;
    final maxX = math.max(minX, parentSize.width - childSize.width - margin.right);
    final maxY = math.max(minY, parentSize.height - childSize.height - margin.bottom);
    final x = raw.dx.isFinite ? raw.dx : minX;
    final y = raw.dy.isFinite ? raw.dy : minY;
    return Offset(x.clamp(minX, maxX).toDouble(), y.clamp(minY, maxY).toDouble());
  }

  /// 清理映射表中已销毁的节点
  static void pruneDisposed<K extends DisposerMixin, V>(Map<K, V> map) {
    map.removeWhere((node, _) => node.isDisposed);
  }

  /// 按显示名称查找图例项
  static LegendItem? findLegendByName(Context context, String name) {
    for (final item in context.legendManager.legends) {
      if (item.displayName == name) {
        return item;
      }
    }
    return null;
  }
}
