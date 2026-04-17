import 'dart:math' as math;

import 'package:examples/src/data/asset_data_provider.dart';
import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final _chart = _buildChart();

final lineExample = ExampleItem(
  '手绘折线图',
  'assets/previews/style/rough/line.png',
  sourceCode: exampleSources['style/rough/line.dart']!,
  option: _chart,
);

ChartOption _buildChart() {
  final data = AssetDataProvider(
    asset: 'assets/data/alipay/cb99c4ab-e0a3-4c76-9586-fe7fa2ff1a8c.csv',
  );
  final position = <Encoder<Map<String, Object?>>>[
    Encoder.of(
      dim: Dim.x,
      fieldName: 'year',
      accessor: (row, _) => int.parse((row['date'] as String).split(' ').last),
      scale: const ScaleSpec(domains: [2000, 2010.32], start0: false, nice: false, interval: 2),
    ),
    yField('price', scale: const ScaleSpec(domains: [0, 565], nice: false, interval: 100)),
    seriesField('symbol'),
  ];
  final aggregate = GroupNTransform(
    groupBy: const [Dim.x, Dim.series],
    reducers: [ReducerItem.of(dim: Dim.y, reducer: Reducers.mean)],
  );
  return ChartOption(
    padding: const EdgeInsets.fromLTRB(20, 12, 22, 12),
    legend: const Legend(
      icon: ShapeSpec.rect,
      itemBuilder: DefaultLegendItemBuilder(iconSize: Size(7, 2)),
      margin: EdgeInsets.only(bottom: 10),
    ),
    theme: ChartTheme.light.copyWith(
      palette: const [
        Color(0xff3988ff),
        Color(0xff28c3c7),
        Color(0xfff28a48),
        Color(0xffd676ff),
        Color(0xff846bff),
      ],
    ),
    coord: [
      Cartesian(
        axisStyles: [
          AxisSpec.ofX(
            label: AxisLabel(
              style: _axisLabel,
              formatter: (value) => (value as num).toInt().toString(),
            ),
            tick: null,
            splitLine: const SplitLine(dash: [2, 5]),
          ),
          const AxisSpec.ofY(
            title: AxisTitle.ofY(
              'mean of price',
              labelStyle: LabelStyle(
                textStyle: TextStyle(
                  color: Color(0xff303030),
                  fontSize: 12,
                  fontFamily: 'NotoSansSC',
                ),
              ),
            ),
            label: AxisLabel(style: _axisLabel),
            splitLine: SplitLine(dash: [2, 5]),
            tick: null,
          ),
        ],
      ),
    ],
    marks: [
      LineMark<Map<String, Object?>>(
        lineStyle: const _PencilLine(),
        encoders: [...position, styleField('symbol')],
        dataProvider: data,
        transforms: [aggregate],
      ),
      PointMark<Map<String, Object?>>(
        clip: false,
        tileCache: false,
        encoders: [
          ...position,
          Encoder.valueOf(dim: Dim.style, value: PaintStyle.empty),
          Encoder.of(dim: Dim.label, accessor: (row, _) => row['price']),
        ],
        dataProvider: data,
        transforms: [aggregate],
        label: DataLabel.of(
          dim: Dim.label,
          position: (_) => LabelPosition.centerRight,
          style: (_) => _axisLabel.copyWith(textStyle: _axisLabel.textStyle.copyWith(fontSize: 9)),
        ),
      ),
    ],
    interactions: [LegendFilter(), TooltipInteraction(shared: true)],
  );
}

const _axisLabel = LabelStyle(
  textStyle: TextStyle(color: Color(0xff858990), fontSize: 11, fontFamily: 'NotoSansSC'),
);

class _PencilLine implements LineStyle {
  const _PencilLine();

  @override
  List<Curve> apply(List<Offset> points) {
    final random = math.Random(7);
    final lines = <Curve>[];
    for (var i = 1; i < points.length; i++) {
      final start = points[i - 1];
      final end = points[i];
      final delta = end - start;
      if (delta.distance <= 0.01) continue;
      final normal = Offset(-delta.dy, delta.dx) / delta.distance;
      final center = (start + end) / 2;
      final bow = normal * (1 + random.nextDouble() * 2.5);
      // 每段往返描两笔，控制点落在基准线两侧。
      lines.addAll([
        CurveUtil.ofLine(start, end),
        CurveUtil.ofLine(end, center + bow),
        CurveUtil.ofLine(center + bow, start),
        CurveUtil.ofLine(start, end),
      ]);
    }
    return lines;
  }
}
