import 'package:collection/collection.dart';
import 'package:equatable/equatable.dart';
import 'package:graviz/graviz.dart';
import 'package:material_ui/material_ui.dart' hide Tooltip;

class TooltipMenu extends Equatable {
  final ChartOption option;
  final Tooltip toolTip;
  final Offset anchor;
  final String? title;
  final TextStyle titleStyle;
  final List<TooltipItem> itemList;

  const TooltipMenu(
    this.option,
    this.toolTip,
    this.anchor,
    this.itemList, {
    this.title,
    this.titleStyle = const TextStyle(),
  });

  TooltipMenu copyWith({Offset? anchor}) {
    return TooltipMenu(option, toolTip, anchor ?? this.anchor, itemList, title: title, titleStyle: titleStyle);
  }

  bool contentEquals(TooltipMenu other) {
    return identical(option, other.option) &&
        toolTip == other.toolTip &&
        title == other.title &&
        titleStyle == other.titleStyle &&
        _tooltipItemsEqual(itemList, other.itemList);
  }

  @override
  List<Object?> get props => [option, toolTip, anchor, title, titleStyle, itemList];
}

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
    required this.shape,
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
            _deepEquality.equals(value, other.value) &&
            style == other.style &&
            shape == other.shape &&
            title == other.title &&
            titleStyle == other.titleStyle &&
            desc == other.desc &&
            descStyle == other.descStyle;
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

bool _tooltipItemsEqual(List<TooltipItem> a, List<TooltipItem> b) {
  if (identical(a, b)) {
    return true;
  }
  if (a.length != b.length) {
    return false;
  }
  for (var i = 0; i < a.length; i++) {
    final left = a[i];
    final right = b[i];
    if (!identical(left.mark, right.mark) ||
        left.markIndex != right.markIndex ||
        !_deepEquality.equals(left.value, right.value) ||
        left.style != right.style ||
        left.shape != right.shape ||
        left.title != right.title ||
        left.titleStyle != right.titleStyle ||
        left.desc != right.desc ||
        left.descStyle != right.descStyle) {
      return false;
    }
  }
  return true;
}
