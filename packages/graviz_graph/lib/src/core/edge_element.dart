import 'dart:async';

import 'package:graviz/graviz.dart';

/// 连线几何及增量更新由布局属性提供，不根据节点位置自动补线
final class GraphEdgeElement<RE, EL extends LayoutAttr> extends MarkElement {
  @override
  final Mark mark;
  final Edge<RE> edge;

  GraphEdgeElement(super.context, EL attr, this.edge, {required this.mark}) {
    this.attr = attr;
  }

  @override
  TooltipItem? buildTooltipItem(
    MarkView<Mark<dynamic>> view,
    Tooltip toolTip,
  ) => null;

  @override
  String get id => edge.id;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is GraphEdgeElement<RE, EL> && other.mark == mark && other.id == id;

  @override
  int get hashCode => Object.hash(mark, id);

  @override
  FutureOr<PaintStyle> onSyncStyle() {
    final mark = this.mark;
    if (mark is TransformMark) {
      final style = mark.getEdgeStyle(edge);
      if (style != null) {
        return style;
      }
    }
    return const PaintStyle.stroke();
  }
}
