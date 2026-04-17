import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

class FacetCircle extends FaceComposition {
  final CompositionField field;
  final Num radius;
  final Angle startAngle;
  final Angle sweepAngle;

  @internal
  final List<Composition> children;

  FacetCircle({
    required this.field,
    required super.coord,
    this.radius = const Num.percent(0.5),
    this.startAngle = Angle.zero,
    this.sweepAngle = Angle.full,
    super.id,
    super.padding,
  }) : children = const [];

  @internal
  FacetCircle.runtime({
    required this.field,
    required List<Composition> children,
    required this.radius,
    required this.startAngle,
    required this.sweepAngle,
    String? id,
    EdgeInsets padding = EdgeInsets.zero,
  }) : children = List.unmodifiable(children),
       super(coord: const [], id: id, padding: padding);

  @override
  ViewNode buildCompositionTree(Context context, Map<String, ViewNode> coordViewMap) {
    final Iterable<Composition> compositions = children.isEmpty ? coord.map(CoordComposition.new) : children;
    final layout = _CircleLayout(
      context,
      radius: radius,
      startAngle: startAngle,
      sweepAngle: sweepAngle,
      padding: padding,
    );
    for (final composition in compositions) {
      layout.addViewInner(composition.buildCompositionTree(context, coordViewMap), relayout: false);
    }
    return layout;
  }
}

final class _CircleLayout extends ViewGroupNode {
  final Num radius;
  final Angle startAngle;
  final Angle sweepAngle;

  _CircleLayout(
    super.context, {
    required this.radius,
    required this.startAngle,
    required this.sweepAngle,
    required EdgeInsets padding,
  }) {
    layoutParams = LayoutParams.matchAll(
      leftPadding: padding.left,
      topPadding: padding.top,
      rightPadding: padding.right,
      bottomPadding: padding.bottom,
    );
  }

  @override
  Size onMeasure(LayoutReason reason, MeasureSpec widthSpec, MeasureSpec heightSpec) {
    final measuredWidth = widthSpec.mode.isUnLimit || !widthSpec.size.isFinite
        ? layoutParams.hPadding
        : math.max(0.0, widthSpec.size);
    final measuredHeight = heightSpec.mode.isUnLimit || !heightSpec.size.isFinite
        ? layoutParams.vPadding
        : math.max(0.0, heightSpec.size);
    final availableWidth = math.max(0.0, measuredWidth - layoutParams.hPadding);
    final availableHeight = math.max(0.0, measuredHeight - layoutParams.vPadding);
    final shortestSide = math.min(availableWidth, availableHeight);
    final count = childCount;
    final childExtent = count <= 1 ? shortestSide : shortestSide / (2 + math.sqrt(count));
    for (final child in layoutChildren) {
      child.measure(reason, MeasureSpec.exactly(childExtent), MeasureSpec.exactly(childExtent));
    }
    return Size(measuredWidth, measuredHeight);
  }

  @override
  void onLayout(LayoutReason reason, bool changed, Rect bounds) {
    final count = childCount;
    if (count == 0) {
      return;
    }

    final left = layoutParams.leftPadding;
    final top = layoutParams.topPadding;
    final availableWidth = math.max(0.0, width - layoutParams.hPadding);
    final availableHeight = math.max(0.0, height - layoutParams.vPadding);
    final center = Offset(left + availableWidth / 2, top + availableHeight / 2);
    if (count == 1) {
      final child = layoutChildAt(0);
      final origin = center - Offset(child.width / 2, child.height / 2);
      child.layout(reason, origin.dx, origin.dy, origin.dx + child.width, origin.dy + child.height);
      return;
    }

    final shortestSide = math.min(availableWidth, availableHeight);
    var childExtent = 0.0;
    for (var index = 0; index < count; index++) {
      final child = layoutChildAt(index);
      final extent = math.max(child.width, child.height);
      if (extent > childExtent) {
        childExtent = extent;
      }
    }
    final maxRadius = math.max(0.0, (shortestSide - childExtent) / 2);
    final resolvedRadius = radius.resolve(shortestSide).clamp(0.0, maxRadius).toDouble();
    final angleStep = sweepAngle.isFull ? sweepAngle.radians / count : sweepAngle.radians / (count - 1);

    for (var index = 0; index < count; index++) {
      final child = layoutChildAt(index);
      final angle = startAngle.radians + angleStep * index;
      final itemCenter = center + Offset(math.cos(angle), math.sin(angle)) * resolvedRadius;
      final origin = itemCenter - Offset(child.width / 2, child.height / 2);
      child.layout(reason, origin.dx, origin.dy, origin.dx + child.width, origin.dy + child.height);
    }
  }
}
