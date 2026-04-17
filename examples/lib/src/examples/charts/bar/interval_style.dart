import 'dart:ui';

import '../../../data/common.dart';
import '../../../model/base.dart';
import 'package:graviz/graviz.dart';

import '../../source_code.g.dart';

final intervalStyleExample = ExampleItem(
  "interval样式配置",
  'assets/previews/charts/bar/interval_style.png',
  sourceCode: exampleSources['charts/bar/interval_style.dart']!,
  option: ChartOption(
    marks: [
      IntervalMark<Map<String, Object>>(
        encoders: CommonDatas.encodes3(),
        dataProvider: ConstDataProvider(CommonDatas.data3),
        shapeBuilder: (view, type, desc) async {
          final dr = desc.boundary.asRect;
          final mark = desc.datum;
          if (mark != null && mark.rowDimData(Dim.style) == 'London') {
            return RectShape(left: dr.left, top: dr.top, right: dr.right, bottom: dr.bottom);
          }
          final rect = RRect.fromRectAndCorners(
            dr,
            topLeft: Radius.circular(dr.width / 2),
            topRight: Radius.circular(dr.width / 2),
          );
          return RectShape.fromRRect(rect);
        },
        transforms: [StackMarkTransform()],
      ),
    ],
  ),
);
