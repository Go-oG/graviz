import 'package:graviz/graviz.dart';
import 'package:material_ui/material_ui.dart';

import '../../component/legend/legend_label.dart';

abstract interface class LegendItemBuilder {
  const LegendItemBuilder();

  Widget build(BuildContext context, LegendItemContext details);
}

class DefaultLegendItemBuilder implements LegendItemBuilder {
  final Size? iconSize;
  final Fun3<SeriesKey, bool, PaintStyle>? iconStyle;
  final Fun3<SeriesKey, bool, LabelStyle>? textStyle;
  final LegendIconResolver? iconFun;
  final double itemGap;
  final double valueGap;

  const DefaultLegendItemBuilder({
    this.iconSize,
    this.iconStyle,
    this.iconFun,
    this.textStyle,
    this.itemGap = 8,
    this.valueGap = 4,
  }) : assert(itemGap >= 0),
       assert(valueGap >= 0);

  @override
  Widget build(BuildContext context, LegendItemContext details) {
    final legend = details.legend;
    final item = details.item;
    final selected = details.selected;
    final key = item.seriesKey;
    final resolvedIcon = iconFun?.call(key) ?? legend.icon ?? item.shape;
    final resolvedIconStyle = iconStyle?.call(key, selected) ?? item.style;
    final resolvedLabelStyle = textStyle?.call(key, selected) ?? details.option.theme.legendTextStyle;
    final resolvedValueStyle = legend.valueTextStyle?.call(key, selected) ?? resolvedLabelStyle;
    final resolvedIconSize = iconSize ?? details.option.theme.legendIconSize;
    final icon = ShapeWidget(
      key: ValueKey((key, resolvedIcon, resolvedIconSize)),
      option: details.option,
      controller: details.controller,
      mark: item.shapeMark ?? item.effectMarks.firstOrNull,
      shape: resolvedIcon,
      style: resolvedIconStyle,
      size: resolvedIconSize,
    );
    final label = resolvedLabelStyle.show ? buildLegendLabel(item.displayName, resolvedLabelStyle) : null;
    final value = item.displayValue == null || !resolvedValueStyle.show
        ? null
        : buildLegendLabel(item.displayValue!, resolvedValueStyle);
    final textGroup = _buildTextGroup(label, value, valueGap, legend.labelPosition);
    final content = LayoutBuilder(
      builder: (context, constraints) => _buildContent(icon, textGroup, itemGap, legend.labelPosition, constraints),
    );
    final result = Container(
      padding: legend.itemPadding,
      decoration: legend.itemDecoration?.call(key, selected),
      child: content,
    );
    final animation = legend.animator?.update;
    return AnimatedOpacity(
      duration: animation?.duration ?? const Duration(milliseconds: 120),
      curve: animation?.curve ?? Curves.linear,
      opacity: selected ? 1 : 0.45,
      child: result,
    );
  }

  Widget? _buildTextGroup(Widget? label, Widget? value, double gap, Position labelPosition) {
    final children = <Widget>[?label, ?value];
    if (children.isEmpty) return null;
    if (children.length == 1) return children.single;
    final vertical = labelPosition == Position.top || labelPosition == Position.bottom;
    if (vertical) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          label!,
          SizedBox(height: gap),
          value!,
        ],
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final rowChildren = <Widget>[label!, SizedBox(width: gap), value!];
        if (!constraints.hasBoundedWidth) {
          return Row(mainAxisSize: MainAxisSize.min, children: rowChildren);
        }
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(child: label),
            SizedBox(width: gap),
            Flexible(child: value),
          ],
        );
      },
    );
  }

  Widget _buildContent(
    Widget icon,
    Widget? textGroup,
    double gap,
    Position labelPosition,
    BoxConstraints constraints,
  ) {
    if (textGroup == null) return icon;
    final textFirst = labelPosition == Position.left || labelPosition == Position.top;
    final children = textFirst ? <Widget>[textGroup, icon] : <Widget>[icon, textGroup];
    final vertical = labelPosition == Position.top || labelPosition == Position.bottom;
    if (vertical) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          children.first,
          SizedBox(height: gap),
          children.last,
        ],
      );
    }
    if (!constraints.hasBoundedWidth) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          children.first,
          SizedBox(width: gap),
          children.last,
        ],
      );
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: textFirst
          ? [Flexible(child: textGroup), SizedBox(width: gap), icon]
          : [icon, SizedBox(width: gap), Flexible(child: textGroup)],
    );
  }
}

class LegendItemContext {
  final ChartOption option;
  final ChartController? controller;
  final Legend legend;
  final LegendItem item;
  final bool selected;

  const LegendItemContext({
    required this.item,
    required this.selected,
    required this.option,
    required this.controller,
    required this.legend,
  });
}
