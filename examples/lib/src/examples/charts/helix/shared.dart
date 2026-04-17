import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

Legend helixLegend(String title, List<num> ticks) => Legend(
  type: LegendType.continuous,
  title: DefaultLegendTitle(
    text: title,
    style: const LabelStyle(
      textStyle: TextStyle(fontFamily: 'NotoSansSC', fontSize: 13, color: Color(0xFF373D44)),
    ),
    gap: 3,
  ),
  continuous: ContinuousLegendSpec(
    dim: Dim.style,
    size: const Size(200, 12),
    ticks: ticks,
    filterable: true,
    labelStyle: const LabelStyle(
      textStyle: TextStyle(fontFamily: 'NotoSansSC', fontSize: 12, color: Color(0xFF777C82)),
    ),
  ),
  margin: const EdgeInsets.fromLTRB(10, 5, 10, 4),
);
