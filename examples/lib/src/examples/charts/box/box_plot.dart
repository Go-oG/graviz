import 'dart:math' as math;
import 'dart:ui' hide TextStyle;

import 'package:flutter/painting.dart' show EdgeInsets, TextStyle;
import 'package:flutter/services.dart' show rootBundle;
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

// 迁移自 https://observablehq.com/@d3/box-plot/2
final boxPlotExample = ExampleItem(
  '钻石价格箱线图',
  'assets/previews/charts/box/box_plot.png',
  sourceCode: exampleSources['charts/box/box_plot.dart']!,
  option: _buildChart(),
);

const _diamondsAsset = 'assets/data/observable/diamonds.csv';

// 原图宽度为 928，D3 自动生成 0.2 克拉的分箱间隔，范围为 0.2 至 5.2
const _xScale = ScaleSpec(
  type: ScaleType.linear,
  domains: [0.2, 5.2],
  start0: false,
  nice: false,
  interval: 0.2,
  splitCount: 25,
);
const _yScale = ScaleSpec(
  type: ScaleType.linear,
  domains: [0, 20000],
  nice: false,
  interval: 2000,
  splitCount: 10,
);

const _axisLabelStyle = LabelStyle(
  textStyle: TextStyle(fontFamily: 'NotoSansSC', fontSize: 10, color: Color(0xFF000000)),
);
const _axisTick = AxisTick(
  inside: false,
  tick: MainTick(length: 6, style: PaintStyle.stroke(strokeColor: Color(0xFF000000))),
);

ChartOption _buildChart() {
  final bins = TransformDataProvider<Map<String, Object?>, _DiamondBin>(
    source: ConstDataProvider<Map<String, Object?>>(
      const [],
      transform: [
        CustomTransform(
          (_) async =>
              CSVDataProvider(await rootBundle.loadString(_diamondsAsset)).onBuildDataTable(),
        ),
      ],
    ),
    converter: _summarize,
  );
  final outliers = TransformDataProvider<_DiamondBin, _Outlier>(
    source: bins,
    converter: (data) {
      final random = math.Random(42);
      return [
        for (final bin in data)
          for (final price in bin.outliers)
            _Outlier((bin.x0 + bin.x1) / 2, price, (random.nextDouble() - 0.5) * 4),
      ];
    },
  );
  final caratRange = Encoder<_DiamondBin>.of(
    dim: Dim.x,
    fieldName: 'carat',
    accessor: (bin, _) => [bin.x0, bin.x1],
    scale: _xScale,
  );
  return ChartOption(
    padding: const EdgeInsets.fromLTRB(10, 20, 20, 10),
    marks: [
      LinkMark<_DiamondBin>(
        dataProvider: bins,
        animation: AnimationSpec.none,
        encoders: [
          Encoder.of(
            dim: Dim.x,
            fieldName: 'carat',
            accessor: (bin, _) => (bin.x0 + bin.x1) / 2,
            scale: _xScale,
          ),
          Encoder.of(
            dim: Dim.y,
            fieldName: 'price',
            accessor: (bin, _) => [bin.lowerWhisker, bin.upperWhisker],
            scale: _yScale,
          ),
          Encoder.valueOf(
            dim: Dim.style,
            value: const PaintStyle.stroke(strokeColor: Color(0xFF000000)),
          ),
        ],
      ),
      RectMark<_DiamondBin>(
        dataProvider: bins,
        animation: AnimationSpec.none,
        encoders: [
          caratRange,
          Encoder.of(
            dim: Dim.y,
            fieldName: 'price',
            accessor: (bin, _) => [bin.lowerQuartile, bin.upperQuartile],
            scale: _yScale,
          ),
          Encoder.valueOf(
            dim: Dim.style,
            value: const PaintStyle.fill(fillColor: Color(0xFFDDDDDD)),
          ),
        ],
        shapeBuilder: (_, _, desc) {
          final rect = desc.boundary.asRect;
          return RectShape.fromRect(
            Rect.fromLTRB(rect.left + 1, rect.top, rect.right, rect.bottom),
          );
        },
      ),
      RectMark<_DiamondBin>(
        dataProvider: bins,
        animation: AnimationSpec.none,
        expectedStyleType: StyleType.side,
        encoders: [
          caratRange,
          Encoder.of(
            dim: Dim.y,
            fieldName: 'price',
            accessor: (bin, _) => [bin.median, bin.median],
            scale: _yScale,
          ),
          Encoder.valueOf(
            dim: Dim.style,
            value: const PaintStyle.stroke(strokeColor: Color(0xFF000000), strokeWidth: 2),
          ),
        ],
        shapeBuilder: (_, _, desc) {
          final rect = desc.boundary.asRect;
          return LineShape(rect.topLeft + const Offset(1, 0), rect.topRight);
        },
      ),
      PointMark<_Outlier>(
        dataProvider: outliers,
        animation: AnimationSpec.none,
        encoders: [
          Encoder.of(
            dim: Dim.x,
            fieldName: 'carat',
            accessor: (point, _) => point.carat,
            scale: _xScale,
          ),
          Encoder.of(
            dim: Dim.y,
            fieldName: 'price',
            accessor: (point, _) => point.price,
            scale: _yScale,
          ),
          Encoder.valueOf(dim: Dim.width, value: 4),
          Encoder.valueOf(dim: Dim.height, value: 4),
          Encoder.valueOf(
            dim: Dim.style,
            value: const PaintStyle.fill(fillColor: Color(0x33000000)),
          ),
        ],
        shapeBuilder: (view, spec, desc) {
          final point = desc.datum!.origin as _Outlier;
          return CircleShape(center: desc.boundary.boxCenter + Offset(point.jitter, 0), radius: 2);
        },
      ),
    ],
    coord: [
      Cartesian(
        padding: EdgeInsets.zero,
        containLabel: false,
        axisStyles: [
          AxisSpec.ofX(
            line: const AxisLine(style: PaintStyle.stroke(strokeColor: Color(0xFF000000))),
            label: AxisLabel(
              style: _axisLabelStyle,
              padding: 3,
              hideOverLap: true,
              formatter: (value) => (value as num).toStringAsFixed(1),
            ),
            tick: _axisTick,
          ),
          AxisSpec.ofY(
            line: const AxisLine(
              width: 0,
              style: PaintStyle.stroke(strokeColor: Color(0x00000000)),
            ),
            label: AxisLabel(
              style: _axisLabelStyle,
              padding: 3,
              formatter: (value) => '${((value as num) / 1000).round()}k',
            ),
            tick: _axisTick,
          ),
        ],
      ),
    ],
    legend: const Legend(show: false),
    toolTip: null,
    interactions: const [],
  );
}

class _DiamondBin {
  final double x0;
  final double x1;
  final num lowerWhisker;
  final num lowerQuartile;
  final num median;
  final num upperQuartile;
  final num upperWhisker;
  final List<double> outliers;

  _DiamondBin({
    required this.x0,
    required this.x1,
    required this.lowerWhisker,
    required this.lowerQuartile,
    required this.median,
    required this.upperQuartile,
    required this.upperWhisker,
    required this.outliers,
  });
}

class _Outlier {
  final double carat;
  final double price;
  final double jitter;

  _Outlier(this.carat, this.price, this.jitter);
}

List<_DiamondBin> _summarize(List<Map<String, Object?>> rows) {
  final groups = List.generate(25, (_) => <double>[]);
  for (final row in rows) {
    final carat = double.tryParse('${row['carat']}');
    final price = double.tryParse('${row['price']}');
    if (carat == null || price == null || !carat.isFinite || !price.isFinite) continue;
    // 乘以 5 定位分箱，避免除以 0.2 时的浮点边界误差
    final index = ((carat * 5).floor() - 1).clamp(0, groups.length - 1);
    groups[index].add(price);
  }
  final bins = <_DiamondBin>[];
  for (var i = 0; i < groups.length; i++) {
    final prices = groups[i]..sort();
    if (prices.isEmpty) continue;
    final [q1, median, q3] = createQuartile(prices, 4, true);
    final iqr = q3 - q1;
    // 原例直接使用 IQR 边界，不将须线吸附到边界内的实际样本
    final lower = math.max(prices.first, q1 - 1.5 * iqr);
    final upper = math.min(prices.last, q3 + 1.5 * iqr);
    bins.add(
      _DiamondBin(
        x0: (i + 1) / 5,
        x1: (i + 2) / 5,
        lowerWhisker: lower,
        lowerQuartile: q1,
        median: median,
        upperQuartile: q3,
        upperWhisker: upper,
        outliers: prices.where((price) => price < lower || price > upper).toList(),
      ),
    );
  }
  return bins;
}
