import '../../../model/base.dart';
import 'package:examples/src/data/asset_data_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:graviz/graviz.dart';

import '../../source_code.g.dart';

final barExample = ExampleItem(
  "水平条形图",
  'assets/previews/charts/bar/bar.png',
  sourceCode: exampleSources['charts/bar/bar.dart']!,
  option: ChartOption(
    coord: [
      Cartesian(
        transform: [FlipYTransform()],
        axisStyles: [
          AxisSpec.ofY(line: null, title: AxisTitle.ofY('letter')),
          AxisSpec.ofX(
            tick: AxisTick(inside: false),
            title: AxisTitle('frequency'),
            label: AxisLabel(
              formatter: (e) {
                if (e is num) {
                  return "${(e * 100).round()}%";
                }
                return '';
              },
            ),
          ),
        ],
      ),
    ],
    marks: [
      IntervalMark<Map<String, Object?>>(
        label: DataLabel(
          text: (e) => LabelFormatters.ofDim(
            e,
            Dim.x,
            formatter: (v) {
              if (v is num) {
                return "${(v * 100).toStringAsFixed(1)}%";
              }
              return v.toString();
            },
          ),
          position: (v) {
            if (v is! LeafElement) {
              return LabelPosition.center;
            }
            final value = v.datum.rowDimData(Dim.x);
            if (value is num) {
              return LabelPosition.centerRight;
            }
            return LabelPosition.center;
          },
          offset: (v) {
            if (v is! LeafElement) {
              return Offset.zero;
            }
            final value = v.datum.rowDimData(Dim.x);
            if (value is num) {
              if (value > 0.008) {
                return const Offset(-18, 0);
              }
              return const Offset(5, 0);
            }
            return Offset.zero;
          },
          style: (v) {
            if (v is! LeafElement) {
              return const LabelStyle();
            }
            final value = v.datum.rowDimData(Dim.x);
            if (value is num) {
              if (value > 0.008) {
                return LabelStyle(textStyle: TextStyle(color: Colors.white));
              }
              return LabelStyle(textStyle: TextStyle(color: Colors.black87));
            }
            return const LabelStyle();
          },
        ),
        encoders: [
          ...xyFields(
            'frequency',
            'letter',
            yScale: ScaleSpec(innerPadding: 0.1),
          ),
        ],
        dataProvider: AssetDataProvider(
          asset: 'assets/data/alipay/fb9db6b7-23a5-4c23-bbef-c54a55fee580.csv',
        ),
      ),
    ],
  ),
);
