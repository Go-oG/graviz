import 'package:flutter/widgets.dart';
import 'package:graviz/graviz.dart';

abstract interface class LegendTitle {
  bool get visible;

  double get gap;

  Widget build(BuildContext context);
}

class DefaultLegendTitle implements LegendTitle {
  final String text;
  final LabelStyle style;
  @override
  final double gap;

  const DefaultLegendTitle({
    this.text = '',
    this.style = const LabelStyle(),
    this.gap = 8,
  }) : assert(gap >= 0);

  @override
  bool get visible => text.isNotEmpty && style.show;

  @override
  Widget build(BuildContext context) {
    if (!visible) return const SizedBox.shrink();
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
