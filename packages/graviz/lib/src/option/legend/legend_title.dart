import 'package:flutter/widgets.dart';
import 'package:graviz/graviz.dart';

import '../../component/legend/legend_label.dart';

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
    return buildLegendLabel(text, style);
  }
}
