import 'dart:async';
import 'dart:ui';

import 'package:flutter/rendering.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz/src/interaction/tooltip/model.dart';
import 'package:graviz/src/interaction/tooltip/tooltip_content_builder.dart';

class LeafElement extends MarkElement {
  Datum datum;

  @override
  Mark<dynamic> get mark => datum.mark;

  LeafElement(super.context, {required this.datum}) {
    drawOrder = datum.index;
  }

  @override
  String get id => datum.id;

  List<Object?>? rawDimData(Dim? dim) {
    if (dim == null) {
      return null;
    }
    final data = datum.rowDimData(dim);
    if (data == null) {
      return null;
    }

    if (data is Iterable) {
      if (data is List) {
        return data;
      }
      return data.toList();
    }
    return [data];
  }

  List<Object?>? get rawXData => rawDimData(Dim.x);

  List<Object?>? get rawYData => rawDimData(Dim.y);

  bool hasOriginData(Dim dim) => rawDimData(dim)?.isNotEmpty == true;

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is LeafElement && runtimeType == other.runtimeType && datum == other.datum;

  @override
  int get hashCode => datum.hashCode;

  @override
  TooltipItem? buildTooltipItem(MarkView view, Tooltip toolTip) {
    final spec = toolTip.item;
    if (spec != null) {
      return spec.resolve(context, view, this, toolTip);
    }
    const builder = TooltipContentBuilder(groupName: true);
    final menu = builder.build(
      context: context,
      coord: view.coord,
      menuTooltip: toolTip,
      interactionTooltip: toolTip,
      anchor: Offset.zero,
      hits: [TooltipHit(view, this)],
    );
    return menu?.itemList.firstOrNull;
  }

  Size pickSize() {
    double? w = datum.width;
    double? h = datum.height;
    if ((w != null && w >= 0) && (h != null && h >= 0)) {
      return Size(w, h);
    }
    final defSize = mark.defaultNodeSize(this);
    if (w == null || w < 0) {
      w = defSize.width;
    }
    if (h == null || h < 0) {
      h = defSize.height;
    }
    return Size(w, h);
  }

  @override
  FutureOr<Shape> onSyncShape(
    MarkView<Mark<dynamic>> view, {
    List<double>? dash,
    ShapeSpec? type,
    LineStyle? lineStyle,
  }) {
    final result = super.onSyncShape(view, dash: dash, type: type, lineStyle: lineStyle);
    if (result is Future<Shape>) {
      return result.then((shape) {
        shape.alpha = datum.opacity ?? 1;
        return shape;
      });
    }
    final shape = result;
    shape.alpha = datum.opacity ?? 1;
    return shape;
  }

  @override
  AnimData? animSpecOf(AnimationSpec? config, DiffType type) {
    return datum.animSpecOf(config, type);
  }

  @override
  FutureOr<PaintStyle> onSyncStyle() {
    final v = datum.style ?? mark.defaultNodeStyle(this);
    shape.alpha = datum.opacity ?? 1;
    return v;
  }
}
