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
    interactions: [ElementHighlight(), TooltipInteraction(shared: true)],
  );
}

IntervalMark<Map<String, Object?>> _measureBar(
  DataProvider<Map<String, Object?>> dataProvider,
  String field,
  Color color,
) {
  return IntervalMark<Map<String, Object?>>(
    encoders: [
      Encoder.of(
        dim: Dim.x,
        fieldName: 'Major Genre',
        accessor: (e, _) => e['Major Genre'] ?? 'null',
      ),
      Encoder.of(dim: Dim.y, fieldName: field, accessor: (e, _) => e[field]),
      Encoder.of(dim: Dim.series, accessor: (e, _) => field),
      Encoder.of(
        dim: Dim.style,
        accessor: (e, _) => PaintStyle.fill(fillColor: color.withValues(alpha: 0.72)),
      ),
    ],
    dataProvider: dataProvider,
    transforms: [
      GroupXTransform(
        reducers: [ReducerItem.of(dim: Dim.y, reducer: Reducers.sum)],
      ),
      DodgeTransform(),
    ],
  );
}
