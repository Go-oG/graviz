import 'package:graviz/graviz.dart';
import 'package:material_ui/material_ui.dart';

class LegendPagerContext {
  final int pageIndex;
  final int pageCount;
  final bool canPrevious;
  final bool canNext;
  final AxisDir direction;
  final ChartOption option;
  final VoidCallback previous;
  final VoidCallback next;

  const LegendPagerContext({
    required this.pageIndex,
    required this.pageCount,
    required this.canPrevious,
    required this.canNext,
    required this.direction,
    required this.option,
    required this.previous,
    required this.next,
  });
}

abstract interface class LegendPager {
  Widget build(BuildContext context, LegendPagerContext details);
}

class DefaultLegendPager implements LegendPager {
  final LegendPageIcon previousIcon;
  final LegendPageIcon nextIcon;
  final double buttonGap;
  final LabelStyle? labelStyle;
  final BoxConstraints buttonConstraints;

  const DefaultLegendPager({
    this.previousIcon = const LegendPageIcon.prev(),
    this.nextIcon = const LegendPageIcon.next(),
    this.buttonGap = 4,
    this.labelStyle,
    this.buttonConstraints = const BoxConstraints.tightFor(
      width: 24,
      height: 24,
    ),
  }) : assert(buttonGap >= 0);

  @override
  Widget build(BuildContext context, LegendPagerContext details) {
    final themeLabelStyle = details.option.theme.legendTextStyle;
    final resolvedLabelStyle =
        labelStyle ??
        themeLabelStyle.copyWith(
          textStyle: themeLabelStyle.textStyle.copyWith(
            fontSize: themeLabelStyle.textStyle.fontSize ?? 12,
          ),
        );
    final localizations = Localizations.of<MaterialLocalizations>(
      context,
      MaterialLocalizations,
    );
    final previous = IconButton(
      tooltip: localizations?.previousPageTooltip,
      visualDensity: VisualDensity.compact,
      padding: EdgeInsets.zero,
      constraints: buttonConstraints,
      color: resolvedLabelStyle.textStyle.color,
      onPressed: details.canPrevious ? details.previous : null,
      icon: IconTheme.merge(
        data: IconThemeData(size: previousIcon.size),
        child: previousIcon.icon,
      ),
    );
    final next = IconButton(
      tooltip: localizations?.nextPageTooltip,
      visualDensity: VisualDensity.compact,
      padding: EdgeInsets.zero,
      constraints: buttonConstraints,
      color: resolvedLabelStyle.textStyle.color,
      onPressed: details.canNext ? details.next : null,
      icon: IconTheme.merge(
        data: IconThemeData(size: nextIcon.size),
        child: nextIcon.icon,
      ),
    );
    final page = _buildLabel(
      '${details.pageIndex + 1}/${details.pageCount}',
      resolvedLabelStyle,
    );
    final children = <Widget>[
      previous,
      if (resolvedLabelStyle.show) page,
      next,
    ];
    final separator = SizedBox(width: buttonGap);
    final spaced = <Widget>[];
    for (var index = 0; index < children.length; index++) {
      if (index > 0) spaced.add(separator);
      spaced.add(children[index]);
    }
    return Row(mainAxisSize: MainAxisSize.min, children: spaced);
  }

  Widget _buildLabel(String text, LabelStyle style) {
    Widget result = Text(
      text,
      style: style.textStyle,
      maxLines: style.maxLines,
      overflow: style.overFlow,
      textAlign: style.textAlign,
      textScaler: TextScaler.linear(style.textScale),
    );
    if (style.decoration != null ||
        style.maxWidth != null ||
        style.maxHeight != null) {
      result = Container(
        constraints: BoxConstraints(
          maxWidth: style.maxWidth ?? double.infinity,
          maxHeight: style.maxHeight ?? double.infinity,
        ),
        decoration: style.decoration,
        child: result,
      );
    }
    if (style.rotate.radians != 0) {
      result = Transform.rotate(
        angle: style.rotate.radians,
        alignment: style.rotateAlign,
        child: result,
      );
    }
    return result;
  }
}

class LegendPageIcon {
  final Widget icon;
  final double size;

  const LegendPageIcon({required this.icon, this.size = 16})
    : assert(size >= 0);

  const LegendPageIcon.prev()
    : icon = const Icon(Icons.chevron_left),
      size = 16;

  const LegendPageIcon.next()
    : icon = const Icon(Icons.chevron_right),
      size = 16;
}
