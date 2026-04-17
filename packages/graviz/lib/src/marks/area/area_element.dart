import 'dart:async';
import 'dart:ui';

import 'package:graviz/graviz.dart';

class AreaElement extends ElementGroup {
  final int stackIndex;
  final List<LeafElement> downElementList;

  AreaElement(
    super.context, {
    required this.stackIndex,
    required this.downElementList,
    required List<LeafElement> upElementList,
    required super.series,
  }) : super(elementList: upElementList);

  @override
  void drawNode(Canvas2 canvas, [Boundary? viewPort]) {
    shape.draw(canvas, viewPort, style);
  }

  @override
  FutureOr<Shape> onBuildShape(MarkView view, {List<double>? dash, ShapeSpec? type, LineStyle? lineStyle}) {
    final coord = view.coord;
    final xBinding = view.xBinding;
    final yBinding = view.yBinding;
    if (xBinding == null || yBinding == null) {
      return EmptyShape();
    }

    final xScale = context.scaleManager.getBy(xBinding);
    final yScale = context.scaleManager.getBy(yBinding);
    final areaMark = mark as AreaMark;

    Normalized? baseline;
    LeafElement? styleElement;
    final connectNull = areaMark.connectNull;
    final upList = <Offset?>[];
    final downList = <Offset?>[];
    for (int i = 0; i < elementList.length; i++) {
      final element = elementList[i];
      final x = PositionPicker.pick(element.datum, xScale, isX: true);
      final explicitYRange = _explicitYRange(element.datum, yScale);
      final topY = explicitYRange?.maxValue ?? PositionPicker.pick(element.datum, yScale, isX: false);
      if (x == null || topY == null) {
        if (!connectNull) {
          upList.add(null);
          downList.add(null);
        }
        continue;
      }

      styleElement ??= element;
      final up = coord.pixelPosOf(xBinding, x, yBinding, topY);
      upList.add(up);

      final bottomY = explicitYRange?.minValue;
      if (bottomY != null) {
        downList.add(coord.pixelPosOf(xBinding, x, yBinding, bottomY));
        continue;
      }

      final downY = _fallbackDownY(i, x, xScale, yScale);
      downList.add(
        coord.pixelPosOf(xBinding, x, yBinding, downY ?? (baseline ??= _baseline(yScale, areaMark.baseline))),
      );
    }

    return _buildShape(view, upList, downList, dash, lineStyle);
  }

  Shape _buildShape(
    MarkView view,
    List<Offset?> upList,
    List<Offset?> downList,
    List<double>? dash,
    LineStyle? curveStyle,
  ) {
    if (upList.length != downList.length) {
      throw StateError('up/down area vertex length mismatch: ${upList.length} != ${downList.length}');
    }

    final upVertexList = <List<Offset>>[];
    final downVertexList = <List<Offset>>[];
    int segmentStart = -1;
    for (int i = 0; i <= upList.length; i++) {
      final isBreak = i == upList.length || upList[i] == null || downList[i] == null;
      if (!isBreak) {
        segmentStart = segmentStart < 0 ? i : segmentStart;
        continue;
      }
      if (segmentStart < 0) {
        continue;
      }
      final segmentEnd = i;
      if (segmentEnd - segmentStart >= 2) {
        upVertexList.add([for (int j = segmentStart; j < segmentEnd; j++) upList[j]!]);
        downVertexList.add([for (int j = segmentStart; j < segmentEnd; j++) downList[j]!]);
      }
      segmentStart = -1;
    }

    if (upVertexList.isEmpty) {
      return EmptyShape();
    }

    final shaderRect = ShaderRectUtil.shaderRect(
      (mark as PathMark).shaderRectMode,
      view.coord.contentSize,
      BoundsUtil.pointsBounds([...upList, ...downList]),
    );

    final pathMark = mark as PathMark;
    return AreaShape(
      upVertexs: upVertexList,
      downVertexs: downVertexList,
      dash: dash ?? const [],
      lineStyle: curveStyle ?? const NormalLineStyle(),
      paintShaderRect: shaderRect,
      closed: pathMark.shouldClosePath(coord),
    )..stackIndex = stackIndex;
  }

  NormalizedRange? _explicitYRange(Datum datum, Scale? yScale) {
    if (datum.yList.length < 2) {
      return null;
    }
    return PositionPicker.range(datum, yScale, isX: false);
  }

  Normalized? _fallbackDownY(int index, Normalized x, Scale? xScale, Scale? yScale) {
    if (index >= downElementList.length) {
      return null;
    }
    final downMark = downElementList[index].datum;
    final downX = PositionPicker.pick(downMark, xScale, isX: true);
    if (downX == null || !x.equal(downX)) {
      return null;
    }
    return PositionPicker.pick(downMark, yScale, isX: false);
  }

  Normalized _baseline(Scale? scale, AreaBaseline baseline) {
    if (baseline == AreaBaseline.normalizedZero) {
      return Normalized.zero;
    }
    if (scale is TimeScale) {
      final mapped = ScaleAdapter.mapPosition(scale, scale.startTime);
      return mapped != null && mapped.isFinite ? Normalized(mapped) : Normalized.zero;
    }
    if (scale is ContinuousScale) {
      num value = 0;
      if (!ScaleAdapter.containsDomain(scale, value)) {
        value = ScaleAdapter.domainMax(scale) < 0 ? ScaleAdapter.domainMax(scale) : ScaleAdapter.domainMin(scale);
      }
      final mapped = ScaleAdapter.mapPosition(scale, value);
      return mapped != null && mapped.isFinite ? Normalized(mapped) : Normalized.zero;
    }
    return Normalized.zero;
  }
}
