import 'package:examples/src/data/asset_data_provider.dart';
import 'package:material_ui/material_ui.dart' hide Animation;
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final barMultiMeasureExample = ExampleItem(
  "多度量条形图",
  'assets/previews/analysis/group/bar_multi_measure.jpg',
  sourceCode: exampleSources['analysis/group/bar_multi_measure.dart']!,
  option: _barMultiMeasure(),
);

ChartOption _barMultiMeasure() {
  final dataProvider = AssetDataProvider(asset: 'assets/data/antv/movies.json');
  return ChartOption(
    coord: [
      Cartesian(
        axisStyles: [AxisSpec.ofX(label: AxisLabel(rotate: Angle.degrees(90), padding: 4))],
      ),
    ],
    marks: [
      _measureBar(dataProvider, 'Worldwide Gross', const Color(0xff1677ff)),
      _measureBar(dataProvider, 'US Gross', const Color(0xffff7f0e)),
    ],
    interactions: Interactions.basic(),
  );
}

IntervalMark<Map<String, Object?>> _measureBar(
  DataProvider<Map<String, Object?>> dataProvider,
  String field,
  Color color,
) {
  return IntervalMark<Map<String, Object?>>(
    encoders: [
      xOf((e) => e['Major Genre'] ?? 'null', fieldName: 'Major Genre'),
      yOf((e) => e[field], fieldName: field),
      seriesOf((e) => field),
      styleOf((e) => PaintStyle.fill(fillColor: color.withValues(alpha: 0.72))),
    ],
    dataProvider: dataProvider,
    transforms: [
      GroupXTransform.sum(Dim.y),
      DodgeTransform(),
    ],
  );
}
