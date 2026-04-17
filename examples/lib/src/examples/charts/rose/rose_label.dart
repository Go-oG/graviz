import 'package:examples/src/data/asset_data_provider.dart';
import 'package:flutter/widgets.dart';
import 'package:graviz/graviz.dart' hide Stack;

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart';

final roseLabelExample = ExampleItem(
  "玫瑰图标签",
  'assets/previews/charts/rose/rose_label.png',
  sourceCode: exampleSources['charts/rose/rose_label.dart']!,
  option: _option,
  builder: (_) => const _RoseLabelChart(),
);

const _firstYear = 1850;
const _lastYear = 2000;
const _yearColors = [
  Color(0xFFFFFFDD),
  Color(0xFFF2FAC8),
  Color(0xFFDAF0BB),
  Color(0xFF89D5BD),
  Color(0xFF36B9C4),
  Color(0xFF0D91BC),
  Color(0xFF1862A7),
  Color(0xFF214393),
  Color(0xFF0E295F),
];
final _option = _build();

ChartOption _build() {
  return ChartOption(
    marks: [
      IntervalMark<Map<String, Object?>>(
        clip: false,
        encoders: [
          Encoder.of(dim: Dim.x, accessor: (e, _) => e['year'].toString(), scale: const ScaleSpec(innerPadding: 0)),
          Encoder.of(
            dim: Dim.y,
            accessor: (e, _) => e['people'],
            scale: const ScaleSpec(type: ScaleType.power, base: 0.5, nice: false),
          ),
          Encoder.of(
            dim: Dim.style,
            accessor: (e, _) => e['year'],
            scale: const ScaleSpec(
              type: ScaleType.color,
              domains: [_firstYear, _lastYear],
              ranges: _yearColors,
              colorInterpolator: RgbInterpolator(),
            ),
          ),
          // 缩略图的标签取每年首条记录，扇区半径取全年总人口
          Encoder.of(dim: Dim.label, accessor: (e, _) => e['people']),
        ],
        transforms: [
          GroupXTransform(
            reducers: [ReducerItem(resultDim: Dim.y, valueDim: Dim.y, reducer: Reducers.sum)],
          ),
        ],
        dataProvider: AssetDataProvider(asset: 'assets/data/alipay/87b2ff47-2a33-4509-869c-dae4cdd81163.csv'),
        label: DataLabel(
          position: (_) => LabelPosition.outside,
          style: (_) => LabelStyle(textStyle: roseText.copyWith(color: const Color(0xFF6C6E74))),
          labelLine: roseAxisStroke,
          transform: const _RadialLabels(),
          text: (element) => LabelFormatters.ofDim(
            element,
            Dim.label,
            formatter: (value) => value is num
                ? const NumberFormatter(fractionDigits: 5).format(num.parse(value.toStringAsPrecision(6)))
                : '',
          ),
        ),
      ),
    ],
    coord: [
      Polar(
        centerX: const Num.percent(0.505),
        centerY: const Num.percent(0.515),
        outerRadius: const Num.percent(0.87),
        padding: const EdgeInsets.symmetric(horizontal: 70, vertical: 16),
        axisStyles: roseHiddenAxes,
      ),
    ],
    interactions: [ElementHighlight(), TooltipInteraction(shared: false)],
  );
}

class _RoseLabelChart extends StatelessWidget {
  const _RoseLabelChart();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 56),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 392), child: const _YearLegend()),
          ),
          Expanded(child: Chart(_option)),
        ],
      ),
    );
  }
}

class _YearLegend extends StatelessWidget {
  const _YearLegend();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('year', style: roseText),
        const SizedBox(height: 4),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: LayoutBuilder(
            builder: (context, constraints) => SizedBox(
              height: 32,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  const Positioned(
                    left: 0,
                    right: 0,
                    top: 0,
                    height: 12,
                    child: DecoratedBox(
                      decoration: BoxDecoration(gradient: LinearGradient(colors: _yearColors)),
                    ),
                  ),
                  for (var year = 1860; year <= _lastYear; year += 20)
                    if (constraints.maxWidth >= 240 || (_lastYear - year) % 40 == 0)
                      Positioned(
                        top: 0,
                        left: constraints.maxWidth * (year - _firstYear) / (_lastYear - _firstYear) - 17,
                        width: 34,
                        child: Column(
                          children: [
                            const ColoredBox(color: Color(0x55000000), child: SizedBox(width: 1, height: 12)),
                            Text('$year', style: roseAxisText.textStyle),
                          ],
                        ),
                      ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _RadialLabels extends LabelTransform {
  const _RadialLabels();

  @override
  void transform(MarkView view, Iterable<MarkElement> elements, Boundary viewport) {
    final leaders = <(Text2, Offset, Offset, double)>[];
    for (final element in elements) {
      final sector = element.boundary;
      if (sector is! PolarBoundary || element.labels.isEmpty) continue;
      final angle = (sector.startAngle + sector.endAngle) / 2;
      final side = angle.cos < -1e-6 ? -1.0 : 1.0;
      final start = CoordUtil.circlePoint(sector.or, angle, center: sector.center);
      final radialLength = side > 0 && angle.sin < 0 ? 25.0 : 14.0;
      final elbow = CoordUtil.circlePoint(sector.or + radialLength, angle, center: sector.center);
      final label = element.labels.single;
      label.update(
        position: elbow.translate(side * 12, 0),
        align: side > 0 ? Alignment.centerLeft : Alignment.centerRight,
      );
      leaders.add((label, start, elbow, side));
    }
    const ShiftYOverlapTransform(step: 3).transform(view, elements, viewport);
    for (final (label, start, elbow, side) in leaders) {
      final end = label.offset.translate(-side * 4, 0);
      label.updateLabelLine(
        path: Path()
          ..moveTo(start.dx, start.dy)
          ..lineTo(elbow.dx, end.dy)
          ..lineTo(end.dx, end.dy),
      );
    }
  }
}
