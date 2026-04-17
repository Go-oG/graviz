import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../data/asset_data_provider.dart';
import '../../../model/base.dart';
import '../../source_code.g.dart';

final overlapHideExample = ExampleItem(
  '数据标签碰撞隐藏',
  'assets/previews/components/label/overlap_hide.png',
  sourceCode: exampleSources['components/label/overlap_hide.dart']!,
  option: _chart(),
);

ChartOption _chart() {
  final data = AssetDataProvider(asset: 'assets/data/antv/aapl.json');
  final encoders = <Encoder<Map<String, Object?>>>[
    Encoder.of(
      dim: Dim.x,
      fieldName: 'date',
      accessor: (row, _) => DateTime.parse(row['date'].toString()),
      scale: const ScaleSpec(timeUnit: TimeUnit.day),
    ),
    yField('close', scale: const ScaleSpec(start0: false, interval: 100, nice: false)),
  ];
  return ChartOption(
    padding: const EdgeInsets.only(right: 22),
    animation: AnimationSpec.none,
    coord: [
      Cartesian(
        axisStyles: const [
          AxisSpec.ofX(
            tick: null,
            label: AxisLabel(formatter: _year, interval: 0),
            splitLine: SplitLine(dash: [2, 3], styleFun: _dateGrid),
          ),
          AxisSpec.ofY(
            title: AxisTitle.ofY('close'),
            splitLine: SplitLine(dash: [2, 3]),
          ),
        ],
      ),
    ],
    marks: [
      LineMark<Map<String, Object?>>(
        dataProvider: data,
        encoders: [
          ...encoders,
          Encoder.valueOf(
            dim: Dim.style,
            value: const PaintStyle.stroke(strokeColor: Color(0xff3285f9), strokeWidth: 1),
          ),
        ],
      ),
      PointMark<Map<String, Object?>>(
        dataProvider: data,
        encoders: [
          ...encoders,
          Encoder.valueOf(dim: Dim.style, value: PaintStyle.empty),
        ],
        label: DataLabel(
          text: (element) => LabelFormatters.ofDim(
            element,
            Dim.y,
            formatter: (value) => (value as num).toStringAsFixed(2).replaceFirst(RegExp(r'0$'), ''),
          ),
          position: (_) => LabelPosition.center,
          style: (_) =>
              const LabelStyle(textStyle: TextStyle(fontSize: 11, color: Color(0xff777777))),
          transform: const HideOverlapTransform(),
        ),
      ),
    ],
    interactions: const [],
  );
}

String _year(Object? value) =>
    value is DateTime && value.month == 1 && value.day == 1 ? '${value.year}' : '';

PaintStyle _dateGrid(ScaleData tick) => _year(tick.value).isEmpty
    ? PaintStyle.empty
    : const PaintStyle.stroke(strokeColor: Color(0xffeeeeee));
