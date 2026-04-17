import 'dart:async';
import 'dart:ui';

import 'package:graviz/graviz.dart';

///实现一个完整的Path 内部将拆分为多个子Shape
///尽可能使用原始绘制方法
final class PathElement extends ElementGroup {
  PathElement(super.context, {required super.elementList, required super.series});

  @override
  FutureOr<void> syncStyle() async {
    await super.syncStyle();
    final path = shape;
    if (path is PathsShape) {
      path.strokeWidth = _pathStrokeWidth(elementList.first, style);
      _syncSegmentStyles(path);
    }
  }

  @override
  FutureOr<Shape> onBuildShape(MarkView view, {List<double>? dash, ShapeSpec? type, LineStyle? lineStyle}) {
    final coord = view.coord;
    final pathMark = mark as PathMark;
    final vertexList = <Offset?>[];
    final xBinding = view.xBinding;
    final yBinding = view.yBinding;
    if (xBinding == null || yBinding == null) {
      return EmptyShape();
    }

    var hasSegment = false;
    LeafElement? previousElement;

    for (var element in elementList) {
      final region = element.attr;
      if (region is! OffsetLayoutAttr || !region.hasPosition) {
        if (!pathMark.connectNull) {
          vertexList.add(null);
          previousElement = null;
        }
        continue;
      }
      if (previousElement != null) {
        hasSegment = true;
      }
      previousElement = element;
      final point = coord.pixelPosOf(xBinding, Normalized(region.x), yBinding, Normalized(region.y));
      vertexList.add(point);
    }

    if (!hasSegment) {
      return EmptyShape();
    }

    final shaderRect = ShaderRectUtil.shaderRect(
      pathMark.shaderRectMode,
      view.coord.contentSize,
      BoundsUtil.pointsBounds(vertexList),
    );

    final path = PathsShape.fromVertex(
      vertexList,
      dash: dash ?? const [],
      style: lineStyle ?? const NormalLineStyle(),
      paintShaderRect: shaderRect,
      strokeWidth: _pathStrokeWidth(elementList.first, style),
      closed: pathMark.shouldClosePath(view.coord),
    );
    _syncSegmentStyles(path);
    return path;
  }

  void _syncSegmentStyles(PathsShape path) {
    final styles = _segmentStyles();
    final segments = path.meta.segList;
    if (styles.isEmpty || segments.isEmpty) {
      path.clearStyles();
      return;
    }
    if (styles.every((style) => style == styles.first)) {
      // 全部片段样式与基础样式一致时无需按区间绘制
      path.clearStyles();
      return;
    }

    final ranges = <PathStyleRange>[];
    final step = segments.length % styles.length == 0 ? segments.length ~/ styles.length : 1;
    for (var i = 0; i < segments.length; i++) {
      final styleIndex = step > 1 ? i ~/ step : i;
      if (styleIndex >= styles.length) {
        break;
      }
      final style = styles[styleIndex];
      if (style == null || !style.canDrawStroke) {
        continue;
      }
      final segment = segments[i];
      ranges.add(PathStyleRange(start: segment.startLen, end: segment.endLen, style: style));
    }
    path.setStyles(ranges);
  }

  List<PaintStyle?> _segmentStyles() {
    final styles = <PaintStyle?>[];
    final pathMark = mark as PathMark;
    final closed = pathMark.shouldClosePath(coord);
    final connectNull = pathMark.connectNull;
    LeafElement? preElement;
    LeafElement? segmentStartElement;
    int segmentPointCount = 0;
    for (var element in elementList) {
      final region = element.attr;
      if (region is! OffsetLayoutAttr || !region.hasPosition) {
        if (!connectNull) {
          _addCloseStyle(styles, closed, preElement, segmentStartElement, segmentPointCount);
          preElement = null;
          segmentStartElement = null;
          segmentPointCount = 0;
        }
        continue;
      }
      if (preElement != null) {
        styles.add(preElement.datum.style);
      }
      segmentStartElement ??= element;
      segmentPointCount++;
      preElement = element;
    }
    _addCloseStyle(styles, closed, preElement, segmentStartElement, segmentPointCount);
    return styles;
  }

  void _addCloseStyle(
    List<PaintStyle?> styles,
    bool closed,
    LeafElement? preElement,
    LeafElement? segmentStartElement,
    int pointCount,
  ) {
    if (!closed || preElement == null || segmentStartElement == null || pointCount < 3) {
      return;
    }
    styles.add(preElement.datum.style);
  }

  double? _pathStrokeWidth(LeafElement element, PaintStyle baseStyle) {
    final datum = element.datum;
    final fixedWidth = validNum(datum.width);
    var minWidth = validNum(datum.minWidth);
    var maxWidth = validNum(datum.maxWidth);
    if (fixedWidth == null && minWidth == null && maxWidth == null) {
      return null;
    }
    return clampNum(baseStyle.strokeWidth, minValue: minWidth, maxValue: maxWidth, fixed: fixedWidth);
  }
}
