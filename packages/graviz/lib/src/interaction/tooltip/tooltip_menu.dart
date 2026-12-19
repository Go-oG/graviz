import 'package:collection/collection.dart';
import 'package:equatable/equatable.dart';
import 'package:graviz/graviz.dart';
import 'package:material_ui/material_ui.dart' hide Tooltip;

/// 提示框一次展示所需的完整菜单数据，包含锚点位置、标题与条目列表
class TooltipMenu extends Equatable {
  final ChartOption option;
  final Tooltip toolTip;
  final Offset anchor;
  final String? title;
  final TextStyle titleStyle;
  final List<TooltipItem> itemList;
  final List<InteractionMarker> markers;

  const TooltipMenu(
    this.option,
    this.toolTip,
    this.anchor,
    this.itemList, {
    this.markers = const [],
    this.title,
    this.titleStyle = const TextStyle(),
  });

  TooltipMenu copyWith({Offset? anchor, List<InteractionMarker>? markers}) {
    return TooltipMenu(
      option,
      toolTip,
      anchor ?? this.anchor,
      itemList,
      markers: markers ?? this.markers,
      title: title,
      titleStyle: titleStyle,
    );
  }

  bool sameMarkers(TooltipMenu other) => const ListEquality<InteractionMarker>().equals(markers, other.markers);

  bool contentEquals(TooltipMenu other) {
    return identical(option, other.option) &&
        toolTip == other.toolTip &&
        title == other.title &&
        titleStyle == other.titleStyle &&
        const ListEquality<TooltipItem>().equals(itemList, other.itemList);
  }

  @override
  List<Object?> get props => [option, toolTip, anchor, title, titleStyle, itemList, markers];
}

/// 提示框中的单条展示项，封装对应图元、标记样式、名称、格式化文本与原始值
class TooltipItem {
  final LeafElement element;
  final int markIndex;

  final Object? value;

  final PaintStyle style;
  final ShapeSpec shape;

  final String title;
  final TextStyle titleStyle;

  final String desc;
  final TextStyle descStyle;

  const TooltipItem({
    required this.title,
    required this.element,
    required this.markIndex,
    required this.value,
    required this.titleStyle,
    required this.desc,
    this.shape = ShapeSpec.circle,
    required this.style,
    required this.descStyle,
  });

  Comparable? getOrderValue() {
    Object? value = this.value;
    if (value != null) {
      if (value is List) {
        value = value.firstOrNull;
      }
      if (value is Comparable) {
        return value;
      }
    }
    return null;
  }

  Mark get mark => element.mark;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is TooltipItem &&
            identical(mark, other.mark) &&
            markIndex == other.markIndex &&
            title == other.title &&
            desc == other.desc &&
            shape == other.shape &&
            style == other.style &&
            titleStyle == other.titleStyle &&
            descStyle == other.descStyle &&
            (identical(value, other.value) || _deepEquality.equals(value, other.value));
  }

  @override
  int get hashCode => Object.hash(
    identityHashCode(mark),
    markIndex,
    _deepEquality.hash(value),
    style,
    shape,
    title,
    titleStyle,
    desc,
    descStyle,
  );
}

const _deepEquality = DeepCollectionEquality();
