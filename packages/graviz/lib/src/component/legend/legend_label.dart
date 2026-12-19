import 'package:flutter/widgets.dart';
import 'package:graviz/graviz.dart';

Widget buildLegendLabel(String text, LabelStyle style) {
  if (!style.show || text.isEmpty) return const SizedBox.shrink();
  Widget result = Text(
    text,
    style: style.textStyle,
    maxLines: style.maxLines,
    overflow: style.overFlow,
    textAlign: style.textAlign,
    textScaler: TextScaler.linear(style.textScale),
  );
  if (style.decoration != null || style.maxWidth != null || style.maxHeight != null) {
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
    result = Transform.rotate(angle: style.rotate.radians, alignment: style.rotateAlign, child: result);
  }
  return result;
}
