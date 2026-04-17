import 'package:examples/src/data/asset_data_provider.dart';
import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart' hide Align;

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart';

final missingDataAreaExample = ExampleItem(
  '数据缺失面积图',
  'assets/previews/charts/area/missing_data_area.png',
  sourceCode: exampleSources['charts/area/missing_data_area.dart']!,
  option: _buildMissingDataArea(),
);

ChartOption _buildMissingDataArea() {
  const gradient = LinearGradient(
    colors: [Color(0xFFFFFFFF), Color(0xFF7EC2F3), Color(0xFF1890FF)],
    begin: Alignment.bottomCenter,
    end: Alignment.topCenter,
  );
  final data = AssetDataProvider(
    asset: 'assets/data/antv/aapl.json',
    transform: [
      MapTransform((row) => {...row, 'date': DateTime.parse(row['date'] as String)}),
    ],
  );
  final connectors = AssetDataProvider(
    asset: data.asset,
    transform: [CustomTransform(_gapEndpoints)],
  );
  final x = Encoder<Map<String, Object?>>.of(
    dim: Dim.x,
    fieldName: 'date',
    accessor: (row, _) => areaDatePosition(row['date'] as DateTime),
    scale: const ScaleSpec(start0: false, nice: false, tickMethod: AreaCalendarTicks(12)),
  );
  const yScale = ScaleSpec(nice: false, interval: 100);
  return ChartOption(
    padding: const EdgeInsets.all(16),
    coord: [
      Cartesian(
        axisStyles: [
          AxisSpec.ofX(
            label: areaAxisLabel.copyWith(formatter: areaCalendarLabel),
            splitLine: areaGrid,
          ),
          AxisSpec.ofY(splitLine: SplitLine(dash: [3, 3])),
        ],
      ),
    ],
    marks: [
      AreaMark<Map<String, Object?>>(
        connectNull: true,
        encoders: [
          x,
          Encoder.of(
            dim: Dim.y,
            fieldName: 'close',
            accessor: (row, _) => (row['date'] as DateTime).month <= 4 ? null : row['close'],
            scale: yScale,
          ),
          Encoder.valueOf(
            dim: Dim.style,
            value: const PaintStyle.fill(fillGradient: gradient),
          ),
        ],
        dataProvider: data,
      ),
      AreaMark<Map<String, Object?>>(
        tooltip: null,
        encoders: [
          x,
          Encoder.of(dim: Dim.y, accessor: (row, _) => [0, row['close']], scale: yScale),
          seriesField('gap'),
          Encoder.valueOf(
            dim: Dim.style,
            value: const PaintStyle(
              strokeColor: Color(0xFFFFFF00),
              strokeWidth: 1,
              fillColor: Color(0x08000000),
            ),
          ),
        ],
        dataProvider: connectors,
      ),
    ],
  );
}

List<Map<String, Object?>> _gapEndpoints(List<Map<String, Object?>> input) {
  final points = <Map<String, Object?>>[];
  Map<String, Object?>? previous;
  for (final row in input) {
    final date = DateTime.parse(row['date'] as String);
    final month = date.month;
    if (month <= 4) continue;
    final current = {...row, 'date': date};
    if (previous != null && (previous['date'] as DateTime).year != date.year) {
      points.addAll([
        {...previous, 'gap': date.year},
        {...current, 'gap': date.year},
      ]);
    }
    previous = current;
  }
  return points;
}
