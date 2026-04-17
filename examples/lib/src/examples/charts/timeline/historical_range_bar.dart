import 'dart:ui';

import '../../../model/base.dart';
import 'package:examples/src/data/asset_data_provider.dart';
import 'package:graviz/graviz.dart';

import '../../source_code.g.dart';

final historicalRangeBarExample = ExampleItem(
  '历史区间条形图',
  'assets/previews/charts/timeline/historical_range_bar.png',
  sourceCode: exampleSources['charts/timeline/historical_range_bar.dart']!,
  option: ChartOption(
    coord: [
      Cartesian(
        transposed: true,
        axisStyles: [
          AxisSpec.ofX(enable: false),
          AxisSpec.ofY(align: Align.start),
        ],
      ),
    ],
    marks: [
      IntervalMark<Map<String, Object?>>(
        label: DataLabel(
          transform: null,
          position: (e) {
            if (e is! LeafElement) {
              return LabelPosition.centerLeft;
            }
            final s = e.rawDimData(Dim.y)?.toString() ?? "";
            if (s.startsWith("Mesopotamian") || s.startsWith("Egyptian")) {
              return LabelPosition.centerRight;
            }
            return LabelPosition.centerLeft;
          },
          offset: (e) {
            if (e is! LeafElement) {
              return const Offset(-5, 0);
            }
            final s = e.rawDimData(Dim.y)?.toString() ?? "";
            if (s.startsWith("Mesopotamian") || s.startsWith("Egyptian")) {
              return const Offset(5, 0);
            }
            return const Offset(-5, 0);
          },
          text: LabelFormatters.ofDimY,
        ),
        encoders: [
          xField(
            'civilization',
            scale: ScaleSpec(outerPadding: 0.2, innerPadding: 0.2),
          ),
          Encoder.of(dim: Dim.y, accessor: (e, _) => [(e)['start'], e['end']]),
          styleField('region'),
        ],
        dataProvider: AssetDataProvider(
          asset: 'assets/data/antv/world-history.json',
        ),
        transforms: [
          SortXMarkTransform(by: Dim.y),
          SortByMarkTransform(
            channel: Dim.style,
            by: Dim.y,
            reducer: Reducers.min,
            reverse: true,
          ),
        ],
      ),
    ],
  ),
);
