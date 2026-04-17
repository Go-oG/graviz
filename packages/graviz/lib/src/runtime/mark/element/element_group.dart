import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:graviz/graviz.dart';

abstract class ElementGroup extends MarkElement {
  final List<LeafElement> elementList;
  final SeriesKey series;

  ElementGroup(super.context, {required this.elementList, required this.series});

  @override
  Mark<dynamic> get mark => elementList.first.mark;

  @override
  String get id => elementList.first.id;

  @override
  int get drawOrder => series.index;

  @override
  Boundary get boundary => shape.boundary;

  @override
  void disposeLabel() {
    super.disposeLabel();
    for (var e in elementList) {
      e.disposeLabel();
    }
  }

  @override
  void drawLabel(Canvas2 canvas, [Boundary? viewPort]) {
    super.drawLabel(canvas, viewPort);
    for (var v in elementList) {
      v.drawLabel(canvas, viewPort);
    }
  }

  @override
  TooltipItem? buildTooltipItem(MarkView<Mark<dynamic>> view, Tooltip toolTip) {
    return elementList.first.buildTooltipItem(view, toolTip);
  }

  @override
  AnimData? animSpecOf(AnimationSpec? config, DiffType type) {
    return elementList.firstOrNull?.animSpecOf(config, type) ?? super.animSpecOf(config, type);
  }

  @override
  FutureOr<PaintStyle> onSyncStyle() async {
    if (elementList.isEmpty) {
      return PaintStyle.empty;
    }

    PaintStyle? explicitStyle;
    PaintStyle? fallbackStyle;
    PaintStyle? drawableExplicitStyle;
    for (var v in elementList) {
      await v.syncStyle();
      final markStyle = v.datum.style;
      if (markStyle != null) {
        explicitStyle ??= markStyle;
        if (drawableExplicitStyle == null && markStyle.canDraw) {
          drawableExplicitStyle = markStyle;
        }
      } else if (fallbackStyle == null && v.style.canDraw) {
        fallbackStyle = v.style;
      }
    }
    return drawableExplicitStyle ?? fallbackStyle ?? explicitStyle ?? mark.defaultNodeStyle(this);
  }

  @nonVirtual
  @override
  FutureOr<Shape> onSyncShape(MarkView view, {List<double>? dash, ShapeSpec? type, LineStyle? lineStyle}) async {
    final newShape = await onBuildShape(view, dash: dash, type: type, lineStyle: lineStyle ?? mark.lineStyle);
    double opacity = 1;
    for (var item in elementList) {
      final op = item.datum.opacity;
      if (op != null && op >= 0) {
        opacity = min(op, opacity);
      }
    }
    newShape.alpha = opacity;
    return newShape;
  }

  FutureOr<Shape> onBuildShape(MarkView view, {List<double>? dash, ShapeSpec? type, LineStyle? lineStyle});

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ElementGroup &&
          runtimeType == other.runtimeType &&
          identical(mark, other.mark) &&
          series == other.series;

  @override
  int get hashCode => Object.hash(runtimeType, mark, series);
}
