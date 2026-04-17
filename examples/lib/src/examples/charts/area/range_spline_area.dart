import '../../../model/base.dart';
import 'package:examples/src/data/asset_data_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:graviz/graviz.dart';

import '../../source_code.g.dart';
import 'shared.dart';

final rangeSplineAreaExample = ExampleItem(
  "区间曲线面积图",
  'assets/previews/charts/area/range_spline_area.png',
  sourceCode: exampleSources['charts/area/range_spline_area.dart']!,
  option: _buildSmoothRangeArea(),
);

///曲线区间面积图
ChartOption _buildSmoothRangeArea() {
  final dp = AssetDataProvider(
    asset: 'assets/data/antv/range-spline-area.json',
    transform: [
      MapTransform((e) {
        final values = e['key'] as List;
        return {
          'x': int.parse(values[0] as String),
          'low': values[1],
          'high': values[2],
          'v2': values[3],
          'v3': values[4],
        };
      }),
    ],
  );
  final sm = MonotoneXCurve(smooth: 0.4);
  final x = xField<Map<String, Object?>>(
    'x',
    scale: const ScaleSpec(start0: false, nice: false, interval: 10),
  );
  return ChartOption(
    padding: areaPadding,
    marks: [
      AreaMark<Map<String, Object?>>(
        encoders: [
          x,
          yFields(['low', 'high'], scale: const ScaleSpec(nice: false)),
          Encoder.valueOf(
            dim: Dim.style,
            value: const PaintStyle(
              fillColor: Color(0xA664B5F6),
              strokeColor: Color(0xFF64B5F6),
              strokeWidth: 1,
            ),
          ),
        ],
        dataProvider: dp,
        lineStyle: sm,
      ),
      PointMark<Map<String, Object?>>(
        encoders: [
          x,
          yField('v2'),
          Encoder.valueOf(value: 2, dim: Dim.width),
          Encoder.valueOf(value: 2, dim: Dim.height),
        ],
        dataProvider: dp,
      ),
      LineMark<Map<String, Object?>>(
        encoders: [
          x,
          yField('v3'),
          Encoder.valueOf(
            dim: Dim.style,
            value: const PaintStyle.stroke(strokeColor: Color(0xFFFF6B3B)),
          ),
        ],
        lineStyle: sm,
        dataProvider: dp,
      ),
    ],
  );
}
