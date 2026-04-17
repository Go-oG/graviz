import 'dart:math' as math;
import 'dart:ui';

import '../../../model/base.dart';
import 'package:examples/src/data/asset_data_provider.dart';
import 'package:graviz/graviz.dart';

import '../../source_code.g.dart';

final windExample = ExampleItem(
  "风向量场",
  'assets/previews/charts/vector/wind.png',
  sourceCode: exampleSources['charts/vector/wind.dart']!,
  option: _build(),
);

ChartOption _build() {
  return ChartOption(
    marks: [
      PointMark<Map<String, Object?>>(
        encoders: [
          Encoder.of(dim: Dim.x, accessor: (e, _) => e['longitude']),
          Encoder.of(dim: Dim.y, accessor: (e, _) => e['latitude']),
          Encoder.of(
            dim: Dim.width,
            accessor: (e, _) => _speed(e),
            scale: const ScaleSpec(ranges: [6, 20]),
          ),
          Encoder.of(
            dim: Dim.height,
            accessor: (e, _) => _speed(e),
            scale: const ScaleSpec(ranges: [6, 20]),
          ),
          Encoder.of(dim: Dim.style, accessor: (e, _) => _windStyle(_speed(e))),
          Encoder.of(dim: Dim.rotate, accessor: (e, _) => _rotate(e)),
        ],
        dataProvider: AssetDataProvider(asset: 'assets/data/alipay/wind.json'),
        shapeBuilder: windArrowShape,
        animation: AnimationSpec.none,
      ),
    ],
    coord: [
      Cartesian(axisStyles: [const AxisSpec.ofX(splitLine: null), const AxisSpec.ofY(splitLine: null)]),
    ],
    legend: const Legend(show: false),
    interactions: [ElementHighlight(), TooltipInteraction(shared: false)],
    toolTip: Tooltip(confine: true),
  );
}

double _speed(Map<String, Object?> row) {
  final u = (row['u'] as num?)?.toDouble() ?? 0;
  final v = (row['v'] as num?)?.toDouble() ?? 0;
  return math.sqrt(u * u + v * v);
}

double _rotate(Map<String, Object?> row) {
  final u = (row['u'] as num?)?.toDouble() ?? 0;
  final v = (row['v'] as num?)?.toDouble() ?? 0;
  return math.atan2(v, u) * 180 / math.pi;
}

PaintStyle _windStyle(double speed) {
  final t = (speed / 15).clamp(0.0, 1.0);
  final color = Color.lerp(const Color(0xff2c7bb6), const Color(0xfffde725), t)!;
  return PaintStyle.stroke(
    strokeColor: color,
    strokeWidth: 1.4,
    strokeCap: StrokeCap.round,
    strokeJoin: StrokeJoin.round,
  );
}
