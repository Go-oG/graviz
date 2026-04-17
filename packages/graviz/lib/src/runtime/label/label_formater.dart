import 'dart:ui';

import 'package:graviz/graviz.dart';

typedef LabelFormater = LabelData? Function(MarkElement element);
typedef ValueFormatter = String Function(Object? value);

final class LabelFormatters {
  LabelFormatters._();

  static LabelData? ofDimY(MarkElement element) => ofDim(element, Dim.y);

  static LabelData? ofDimX(MarkElement element) => ofDim(element, Dim.x);

  static LabelData? ofDim(MarkElement element, Dim dim, {ValueFormatter? formatter}) {
    if (element is LeafElement) {
      final value = element.datum.rowDimData(dim);
      var text = "";
      if (formatter != null) {
        text = formatter(value);
      } else {
        text = const ObjectFormatter().format(value);
      }
      return LabelData([LabelItem(text)]);
    }
    return null;
  }
}

class LabelData {
  final List<LabelItem> items;
  final AxisDir dir;

  const LabelData(this.items, {this.dir = AxisDir.vertical});
}

class LabelItem {
  final String text;
  final Offset? offset;
  final LabelStyle? style;

  const LabelItem(this.text, {this.style, this.offset});
}
