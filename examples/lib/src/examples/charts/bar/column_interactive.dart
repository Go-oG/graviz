import 'dart:ui';

import '../../../model/base.dart';
import 'package:examples/src/data/asset_data_provider.dart';
import 'package:graviz/graviz.dart';

import '../../source_code.g.dart';

final columnInteractiveExample = ExampleItem(
  "可交互柱形图",
  'assets/previews/charts/bar/column_interactive.png',
  sourceCode: exampleSources['charts/bar/column_interactive.dart']!,
  option: ChartOption(
    coord: [
      Cartesian(
        axisStyles: [
          AxisSpec.ofY(
            label: AxisLabel(
              formatter: (e) {
                if (e is num) {
                  return "${(e * 100).round()}%";
                }
                return "";
              },
            ),
          ),
        ],
      ),
    ],
    marks: [
      IntervalMark<Map<String, Object?>>(
        encoders: [
          Encoder.of(
            dim: Dim.x,
            accessor: (e, _) => (e)['letter'],
            scale: ScaleSpec(outerPadding: 0.05, innerPadding: 0.1),
          ),
          yField<Map<String, Object?>>('frequency'),
        ],
        dataProvider: AssetDataProvider(
          asset: 'assets/data/alipay/fb9db6b7-23a5-4c23-bbef-c54a55fee580.csv',
          useJson: false,
        ),
        stateResolver: (states) {
          if (states == null || states.isEmpty || !states.contains(NodeState.selected)) {
            return const TintFilter(Color(0xFFCCCCCC));
          }
          return const TintFilter(Color(0xFF1783FF));
        },
      ),
    ],
    interactions: [ElementSelect(multiSelect: true, toggleOnHit: false), TooltipInteraction()],
  ),
);
