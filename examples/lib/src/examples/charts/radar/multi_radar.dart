import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../data/radars_data.dart';
import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart';

final multiRadarExample = ExampleItem(
  '多个维度的雷达图',
  'assets/previews/charts/radar/multi_radar.webp',
  sourceCode: exampleSources['charts/radar/multi_radar.dart']!,
  option: multiRadar(),
);

const _playerText = LabelStyle(
  textStyle: TextStyle(color: Color(0xFF35393D), fontSize: 12, fontFamily: 'NotoSansSC'),
);
const _tickText = LabelStyle(
  textStyle: TextStyle(color: Color(0xFF808386), fontSize: 10, fontFamily: 'NotoSansSC'),
);

ChartOption multiRadar() {
  return ChartOption(
    title: const ChartTitle(
      show: true,
      text: 'Jordan vs LeBron James NBA Stats Comparison',
      align: Align.start,
      textStyle: LabelStyle(
        textStyle: TextStyle(
          color: Color(0xFF35393D),
          fontSize: 16,
          fontWeight: FontWeight.w700,
          fontFamily: 'NotoSansSC',
        ),
      ),
      padding: EdgeInsets.zero,
      margin: EdgeInsets.fromLTRB(12, 10, 12, 8),
    ),
    legend: const Legend(
      icon: ShapeSpec.rect,
      itemBuilder: DefaultLegendItemBuilder(iconSize: Size(7, 1)),
      margin: EdgeInsets.fromLTRB(12, 5, 12, 8),
    ),
    theme: ChartTheme.light.copyWith(legendTextStyle: _playerText),
    marks: [
      LineMark<Map<String, Object>>(
        encoders: [
          // 雷达坐标系展开宽表后，角度轴使用指标名称
          xField('metric', scale: metricRadarCategories(RadarsData.nbaMetrics)),
          Encoder.of(
            dim: Dim.style,
            fieldName: 'name',
            accessor: (row, _) => row['name'],
            scale: const ScaleSpec(
              domains: ['Jordan', 'LeBron James'],
              ranges: [
                PaintStyle.stroke(strokeColor: Color(0xFFABCAEF), strokeWidth: 1.6),
                PaintStyle.stroke(strokeColor: Color(0xFFAFE2DC), strokeWidth: 1.6),
              ],
            ),
          ),
        ],
        dataProvider: ConstDataProvider(RadarsData.nbaStats),
      ),
    ],
    coord: [
      _ComparisonRadar(
        axes: [
          _metric('Points', 35, 7, showZero: true),
          _metric('Rebounds', 8, 4),
          _metric('Assists', 8, 4),
          _metric('Steals', 2.5, 5),
          _metric('Blocks', 0.8, 4),
        ],
      ),
    ],
    interactions: [ElementHighlight(), TooltipInteraction(shared: true)],
  );
}

RadarAxis _metric(String name, num max, int ticks, {bool showZero = false}) {
  return RadarAxis.field(
    name,
    scale: ScaleSpec(domains: [0, max], nice: false, splitCount: ticks),
    axis: AxisSpec.ofY(
      line: const AxisLine(style: radarGridStroke),
      tick: null,
      label: AxisLabel(inside: true, padding: 3, style: _tickText, showMinLabel: showZero),
    ),
  );
}

class _ComparisonRadar extends Radar {
  _ComparisonRadar({required super.axes, super.id})
    : super(
        centerX: const Num.percent(0.534),
        centerY: const Num.percent(0.502),
        outerRadius: const Num.percent(1.035),
        padding: const EdgeInsets.fromLTRB(62, 13, 62, 10),
        angleAxisStyle: const AxisSpec.ofX(
          tick: null,
          label: AxisLabel(
            inside: false,
            layout: AngleLabelLayout.horizontal,
            padding: 7,
            style: LabelStyle(
              textStyle: TextStyle(color: Color(0xFF35393D), fontSize: 10, fontFamily: 'NotoSansSC'),
            ),
          ),
        ),
      );

  @override
  _ComparisonRadar copyWith({required String id}) => _ComparisonRadar(id: id, axes: this.axes);

  @override
  RadarCoordView asCoordView(Context context) => _ComparisonRadarView(context, this);
}

class _ComparisonRadarView extends RadarCoordView {
  _ComparisonRadarView(super.context, super.coord);

  @override
  void onDraw(Canvas2 canvas) {
    super.onDraw(canvas);
    final slots = radarAxisSlots;
    if (radius.outer <= 0 || slots.length < 3) return;
    final paint = Paint()
      ..color = const Color(0xFFBEC2C5)
      ..strokeWidth = 0.5
      ..style = PaintingStyle.stroke;
    for (var level = 1; level <= 7; level++) {
      final r = radius.atT(level / 7);
      final path = Path()
        ..addPolygon([
          for (final slot in slots) CoordUtil.circlePoint(r, angleAt(slot), center: windowBox.center),
        ], true);
      canvas.drawPath(path.dashPath(const [3, 4]), paint);
    }
  }
}
