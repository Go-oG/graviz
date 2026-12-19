import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz/src/coord/window_zoom.dart';

///平行坐标系
class ParallelCoordView extends CoordView<Parallel> with WindowZoom<Parallel> {
  ParallelCoordView(super.context, super.props) {
    if (coord.valueReverse) {
      defaultActionList.add(isHorizontal ? const FlipYTransform() : const FlipXTransform());
    }
  }

  final Map<AxisView, Pair<Offset, Offset>> axisLinePosMap = {};

  @protected
  List<ParallelAxisView> mAxisViewList = [];

  ParallelAxisView? draggingAxis;
  double dragOffset = 0.0;

  @override
  AxisView<CoordView<Coord>> onBuildAxisView(ScaleBinding binding) =>
      isHorizontal ? ParallelVAxisView(context, this, binding) : ParallelHAxisView(context, this, binding);

  @override
  void onAllocateAxisIndex(List<AxisView<CoordView<Coord>>> axisViewList) {
    mAxisViewList = axisViewList.whereType<ParallelAxisView>().toList();
    _syncAxisIndex();
  }

  @override
  void onLayout(LayoutReason reason, bool changed, Rect bounds) {
    final leftOffset = layoutParams.leftPadding;
    final topOffset = layoutParams.topPadding;
    final rightOffset = layoutParams.rightPadding;
    final bottomOffset = layoutParams.bottomPadding;

    final w = (width - leftOffset - rightOffset).clamp(0.0, double.infinity);
    final h = (height - topOffset - bottomOffset).clamp(0.0, double.infinity);
    windowBox = Rect.fromLTWH(leftOffset, topOffset, w, h);

    viewport.setViewSize(w <= 0 ? 1 : w, h <= 0 ? 1 : h);

    axisLinePosMap.clear();

    final axisList = axisViewList.cast<ParallelAxisView>();
    final positions = _axisPositions(axisList);
    for (var i = 0; i < axisList.length; i++) {
      final axis = axisList[i];
      final mainPos = positions[i];
      _layoutAxis(reason, axis, mainPos);
    }

    _layoutContentChildren(reason);
  }

  void _layoutAxis(LayoutReason reason, ParallelAxisView axis, double mainPos) {
    if (isHorizontal) {
      final x = windowBox.left + mainPos;
      final left = x - axis.axisPos;
      axis.layout(
        reason,
        left,
        windowBox.top - axis.axisNameStartSize,
        left + axis.width,
        windowBox.bottom + axis.axisNameEndSize,
      );
      axisLinePosMap[axis] = Pair(Offset(x, windowBox.top), Offset(x, windowBox.bottom));
    } else {
      final y = windowBox.top + mainPos;
      final top = y - axis.axisPos;
      axis.layout(
        reason,
        windowBox.left - axis.axisNameStartSize,
        top,
        windowBox.right + axis.axisNameEndSize,
        top + axis.height,
      );
      axisLinePosMap[axis] = Pair(Offset(windowBox.left, y), Offset(windowBox.right, y));
    }
  }

  void _layoutContentChildren(LayoutReason reason) {
    for (final child in children) {
      if (child is AxisView) {
        continue;
      }
      child.layout(reason, windowBox.left, windowBox.top, windowBox.right, windowBox.bottom);
    }
  }

  List<double> _axisPositions(List<ParallelAxisView> axisList) {
    if (axisList.isEmpty) {
      return const [];
    }
    if (axisList.length == 1) {
      return [mainSize / 2];
    }

    final count = axisList.length;
    final expandedGaps = _expandedGapCount(count);
    final extra = expandable ? (expandedGaps * expandWidthPx).clamp(0.0, mainSize) : 0.0;
    final baseGap = (mainSize - extra) / (count - 1);

    var cursor = 0.0;
    final positions = <double>[];
    for (var i = 0; i < count; i++) {
      var p = cursor;
      if (axisList[i] == draggingAxis) {
        p += dragOffset;
      }
      positions.add(p.clamp(0.0, mainSize));
      if (i < count - 1) {
        cursor += baseGap + (_isExpandedGap(i) ? expandWidthPx : 0.0);
      }
    }
    return positions;
  }

  int _expandedGapCount(int axisCount) {
    if (!expandable || axisCount <= 1 || expandCount <= 0) {
      return 0;
    }
    final start = expandStartIndex.clamp(0, axisCount - 2);
    final end = (start + expandCount).clamp(start, axisCount - 1);
    return end - start;
  }

  bool _isExpandedGap(int gapIndex) {
    if (!expandable || expandCount <= 0) {
      return false;
    }
    return gapIndex >= expandStartIndex && gapIndex < expandStartIndex + expandCount;
  }

  AxisDir get direction => coord.direction;

  bool get isHorizontal => direction == AxisDir.horizontal;

  double get mainSize => isHorizontal ? windowBox.width : windowBox.height;

  double get crossSize => isHorizontal ? windowBox.height : windowBox.width;

  double get expandWidthPx => expandWidth.toDouble().clamp(0.0, double.infinity);

  bool get expandable => coord.expandable;

  num get expandWidth => coord.expandWidth;

  int get expandStartIndex => coord.expandStartIndex;

  int get expandCount => coord.expandCount;

  @override
  Boundary get paintBoundary => RectBoundary.fromRect(windowBox);

  @override
  NormalizedOffset? indicatorLocalToNormalized(Offset local) {
    final x = xViewPort.normalizeOf(local.dx, includeScroll: true);
    final y = yViewPort.normalizeOf(local.dy, includeScroll: true);
    final axisList = curIndicatorAxisPair;
    if (axisList == null) {
      return NormalizedOffset.of(x, y);
    }
    return invertCoordTransform(axisList.first, Normalized(x), axisList.second, Normalized(y));
  }

  @override
  Offset indicatorNormalizedToLocal(NormalizedOffset normalized) {
    final axisList = curIndicatorAxisPair;
    if (axisList == null) {
      return Offset(
        xViewPort.contentToView(xViewPort.pixelOf(normalized.dx)),
        yViewPort.contentToView(yViewPort.pixelOf(normalized.dy)),
      );
    }
    final p = pixelPosOf(axisList.first, normalized.dx, axisList.second, normalized.dy);
    if (isHorizontal) {
      return Offset(p.dx - windowBox.left, yViewPort.contentToView(p.dy - windowBox.top));
    }
    return Offset(xViewPort.contentToView(p.dx - windowBox.left), p.dy - windowBox.top);
  }

  @override
  ParallelAxisView axisView(ScaleBinding binding) {
    return super.axisView(binding) as ParallelAxisView;
  }

  @override
  double onPixelOf(ScaleBinding? binding, double normalizedV) {
    if (binding == null) {
      return 0;
    }
    if (isHorizontal) {
      if (binding.isXPos) {
        return _axisLinePosition(axisView(binding));
      }
      return windowBox.top + yViewPort.pixelOf(normalizedV);
    }
    if (binding.isXPos) {
      return windowBox.left + xViewPort.pixelOf(normalizedV);
    }
    return _axisLinePosition(axisView(binding));
  }

  double _axisLinePosition(ParallelAxisView axis) {
    final line = axisLinePosMap[axis];
    if (line != null) {
      return isHorizontal ? line.first.dx : line.first.dy;
    }
    final fallbackIndex = axisViewList.indexOf(axis).clamp(0, axisViewList.length - 1);
    final gap = _axisGap();
    return (isHorizontal ? windowBox.left : windowBox.top) + fallbackIndex * gap;
  }

  @override
  NormalizedOffset normalizeOf(
    ScaleBinding xBinding,
    double pixelX,
    ScaleBinding yBinding,
    double pixelY, {
    bool includeScroll = false,
  }) {
    final x = xViewPort.normalizeOf(pixelX - windowBox.left, includeScroll: includeScroll);
    final y = yViewPort.normalizeOf(pixelY - windowBox.top, includeScroll: includeScroll);
    return invertCoordTransform(xBinding, Normalized(x), yBinding, Normalized(y));
  }

  void startDrag(AxisView view) {
    if (view is! ParallelAxisView) {
      return;
    }
    draggingAxis = view;
    dragOffset = 0.0;
  }

  void updateDrag(double delta) {
    if (draggingAxis == null) return;
    dragOffset += delta;
    _checkReorder();
    requestLayout(LayoutReason.forceLayout);
  }

  void endDrag() {
    draggingAxis = null;
    dragOffset = 0.0;
    _syncAxisIndex();
    requestLayout(LayoutReason.forceLayout);
  }

  void _checkReorder() {
    final draggingAxis = this.draggingAxis;
    if (draggingAxis == null) return;

    final dims = mAxisViewList;
    final dragIndex = dims.indexOf(draggingAxis);
    if (dragIndex < 0) return;
    final positions = _baseAxisPositions(dims);
    if (positions.length != dims.length) return;
    final dragCenter = (positions[dragIndex] + dragOffset).clamp(0.0, mainSize);

    if (dragIndex > 0) {
      final prevCenter = positions[dragIndex - 1];
      final mid = (prevCenter + positions[dragIndex]) / 2;
      if (dragCenter < mid) {
        mAxisViewList.removeAt(dragIndex);
        mAxisViewList.insert(dragIndex - 1, draggingAxis);
        dragOffset += positions[dragIndex] - prevCenter;
        _syncAxisIndex();
        return;
      }
    }

    if (dragIndex < dims.length - 1) {
      final nextCenter = positions[dragIndex + 1];
      final mid = (positions[dragIndex] + nextCenter) / 2;
      if (dragCenter > mid) {
        mAxisViewList.removeAt(dragIndex);
        mAxisViewList.insert(dragIndex + 1, draggingAxis);
        dragOffset -= nextCenter - positions[dragIndex];
        _syncAxisIndex();
        return;
      }
    }
  }

  List<double> _baseAxisPositions(List<ParallelAxisView> axisList) {
    final currentDraggingAxis = draggingAxis;
    final currentDragOffset = dragOffset;
    draggingAxis = null;
    dragOffset = 0.0;
    try {
      return _axisPositions(axisList);
    } finally {
      draggingAxis = currentDraggingAxis;
      dragOffset = currentDragOffset;
    }
  }

  double _axisGap() {
    final visibleCount = mAxisViewList.length;
    return visibleCount > 1 ? mainSize / (visibleCount - 1) : 0;
  }

  void _syncAxisIndex() {
    for (var i = 0; i < mAxisViewList.length; i++) {
      mAxisViewList[i].axisIndex
        ..index = i
        ..total = mAxisViewList.length;
    }
  }

  @override
  List<ParallelAxisView> get axisViewList => List.unmodifiable(mAxisViewList);

  @override
  List<IndicatorItem> buildIndicatorItems(ctx, values) {
    final value = values.firstOrNull;
    if (value == null || !value.visible) {
      return const [];
    }
    final p = ctx.resolvedLocal;
    final content = ctx.contentRect;

    final shape = isHorizontal
        ? LineShape(Offset(content.left, p.dy), Offset(content.right, p.dy), dash: ctx.config.dash)
        : LineShape(Offset(p.dx, content.top), Offset(p.dx, content.bottom), dash: ctx.config.dash);

    final text = formatIndicatorText(value, ctx);
    final labels = text == null
        ? <Text2>[]
        : [
            buildIndicatorText(
              text,
              isHorizontal ? Offset(content.left, p.dy) : Offset(p.dx, content.bottom),
              ctx.config.label,
              labelAlign: ctx.config.labelAlign,
              autoAlign: isHorizontal ? Alignment.centerRight : Alignment.topCenter,
            ),
          ];

    return [
      IndicatorItem(
        kind: value.kind,
        visible: true,
        shapes: [StyledShape(shape: shape, style: ctx.config.style)],
        labels: labels,
      ),
    ];
  }

  @override
  List<IndicatorValue> resolveIndicatorValues(IndicatorContext ctx) {
    return [
      IndicatorValue(
        kind: isHorizontal ? AxisDim.y : AxisDim.x,
        value: isHorizontal ? ctx.resolvedNormalized.dy : ctx.resolvedNormalized.dx,
      ),
    ];
  }

  @override
  Size get contentSize => size;
}

class Parallel extends Coord {
  final bool expandable;
  final int expandStartIndex;
  final int expandCount;
  final num expandWidth;
  final AxisDir direction;
  final bool valueReverse;

  Parallel({
    this.expandable = false,
    this.expandStartIndex = 0,
    this.expandCount = 0,
    this.expandWidth = 30,
    this.direction = AxisDir.horizontal,
    this.valueReverse = true,
    super.axisStyles,
    super.brush,
    super.id,
    super.toolTip,
    super.background,
    super.padding = const EdgeInsets.fromLTRB(16, 16, 16, 16),
    super.width,
    super.height,
    super.transform,
    super.flingBehavior,
    super.round,
  });

  @override
  CoordType get type => CoordType.parallel;

  @override
  CoordView<Coord> asCoordView(Context context) => ParallelCoordView(context, this);

  @override
  Coord copyWith({required String id}) {
    return Parallel(
      id: id,
      expandable: expandable,
      expandStartIndex: expandStartIndex,
      expandCount: expandCount,
      expandWidth: expandWidth,
      direction: direction,
      valueReverse: valueReverse,
      axisStyles: axisStyles,
      brush: brush,
      toolTip: toolTip,
      background: background,
      padding: padding,
      width: width,
      height: height,
      transform: transform,
      flingBehavior: flingBehavior,
      round: round,
    );
  }
}
