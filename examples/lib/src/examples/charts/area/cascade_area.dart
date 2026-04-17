import '../../../model/base.dart';
import 'package:examples/src/data/asset_data_provider.dart';
import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../source_code.g.dart';
import 'shared.dart';

final cascadeAreaExample = ExampleItem(
  "出现顺序堆叠面积图",
  'assets/previews/charts/area/cascade_area.png',
  sourceCode: exampleSources['charts/area/cascade_area.dart']!,
  option: _cascadeOption,
  builder: (_) => areaWithGroupLegend(_cascadeOption, _formats),
);

const _formats = ['Tape', 'Disc', 'Other', 'Download', 'Vinyl', 'Streaming'];
final _cascadeOption = _buildEnterOrderArea();

ChartOption _buildEnterOrderArea() {
  final dp = AssetDataProvider(
    asset: 'assets/data/alipay/f38a8ad0-6e1f-4bb3-894c-7db50781fdec.json',
  );
  final encodes = <Encoder<Map<String, Object?>>>[
    Encoder.of(
      dim: Dim.x,
      fieldName: 'year',
      accessor: (row, _) => DateTime.parse(row['year'] as String).year,
      scale: const ScaleSpec(start0: false, nice: false, interval: 10),
    ),
    yField<Map<String, Object?>>('revenue', scale: const ScaleSpec(nice: false, interval: 5000)),
    seriesField<Map<String, Object?>>('format'),
    styleField<Map<String, Object?>>('group', scale: const ScaleSpec(domains: _formats)),
  ];
  return ChartOption(
    padding: areaPadding,
    coord: [
      Cartesian(
        axisStyles: [
          AxisSpec.ofX(
            label: areaAxisLabel.copyWith(formatter: (year) => (year as num).toStringAsFixed(0)),
            splitLine: areaGrid,
          ),
          const AxisSpec.ofY(
            title: AxisTitle.ofY('revenue', labelStyle: areaAxisTitleStyle),
            label: areaAxisLabel,
            splitLine: areaGrid,
          ),
        ],
      ),
    ],
    marks: [
      AreaMark<Map<String, Object?>>(
        encoders: encodes,
        dataProvider: dp,
        transforms: [
          StackMarkTransform(sorter: OrderTypeSorter(OrderType.maxIndex), reversed: true),
        ],
        lineStyle: MonotoneXCurve(smooth: 0.25),
      ),
      LineMark<Map<String, Object?>>(
        encoders: [
          ...encodes.where((encoder) => encoder.dim != Dim.style),
          Encoder.valueOf(
            dim: Dim.style,
            value: const PaintStyle.stroke(strokeColor: Color(0xFFFFFFFF), strokeWidth: 0.8),
          ),
        ],
        dataProvider: dp,
        lineStyle: MonotoneXCurve(smooth: 0.25),
        transforms: [
          StackMarkTransform(sorter: OrderTypeSorter(OrderType.maxIndex), reversed: true),
        ],
      ),
    ],
  );
}
