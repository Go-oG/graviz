import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart';

final spiderLabelExample = ExampleItem(
  '饼图, 蜘蛛布局标签',
  'assets/previews/charts/pie/spider_label.png',
  sourceCode: exampleSources['charts/pie/spider_label.dart']!,
  option: ChartOption(
    marks: [
      IntervalMark<Map<String, Object>>(
        clip: false,
        corner: const Corner.all(5),
        padAngle: const Angle.degrees(0.85),
        animation: const AnimationSpec(enter: AnimData(animation: WaveInAnimation())),
        encoders: [
          yField('value', scale: pieValueScale),
          styleField(
            'id',
            scale: const ScaleSpec(
              ranges: [
                Color(0xffe9c4a6),
                Color(0xfff47d67),
                Color(0xfff2e165),
                Color(0xffe9ac45),
                Color(0xff6acfbe),
              ],
            ),
          ),
        ],
        dataProvider: ConstDataProvider([
          {'id': 'c', 'value': 526},
          {'id': 'sass', 'value': 220},
          {'id': 'php', 'value': 325},
          {'id': 'elixir', 'value': 561},
          {'id': 'rust', 'value': 54},
        ]),
        transforms: const [pieStack],
        label: DataLabel(
          position: (_) => LabelPosition.inside,
          ignoreViewportClip: true,
          labelLine: const PaintStyle.stroke(strokeColor: Color(0xffa9b9c6), strokeWidth: 1.5),
          transform: const _SpiderLabels(),
          text: (element) {
            final row = (element as LeafElement).datum.origin as Map<String, Object>;
            return LabelData([
              LabelItem(row['value'].toString(), style: _spiderStyle(const Color(0xfffff9f5))),
              LabelItem(row['id'].toString(), style: _spiderStyle(const Color(0xff666666))),
            ]);
          },
        ),
      ),
    ],
    coord: [
      Theta(
        centerX: const Num.percent(0.45),
        outerRadius: const Num.percent(0.8),
        innerRadius: const Num.percent(0.26),
        padding: const EdgeInsets.symmetric(horizontal: 50, vertical: 16),
        axisStyles: pieAxes,
      ),
    ],
    interactions: [ElementHighlight(), TooltipInteraction(shared: false)],
  ),
);

LabelStyle _spiderStyle(Color color) => LabelStyle(
  textStyle: TextStyle(
    fontFamily: 'NotoSansSC',
    color: color,
    fontSize: 18,
    fontWeight: FontWeight.bold,
  ),
);

/// 分类文字贴在引导线末端上方，数值仍显示在扇区内。
class _SpiderLabels extends LabelTransform {
  const _SpiderLabels();

  @override
  void transform(MarkView view, Iterable<MarkElement> elements, Boundary viewport) {
    for (final element in elements) {
      final sector = element.boundary;
      if (sector is! PolarBoundary || element.labels.length != 2) continue;
      final angle = (sector.startAngle + sector.endAngle) / 2;
      final right = angle.cos >= 0;
      final start = CoordUtil.circlePoint(sector.or, angle, center: sector.center);
      final bend = CoordUtil.circlePoint(sector.or + 19, angle, center: sector.center);
      final end = Offset(sector.center.dx + (right ? 1 : -1) * sector.or * 1.55, bend.dy);
      element.labels.first.update(
        position: CoordUtil.circlePoint(
          sector.ir + (sector.or - sector.ir) * 0.65,
          angle,
          center: sector.center,
        ),
        align: Alignment.center,
      );
      element.labels.last
        ..update(
          position: end.translate(0, -3),
          align: right ? Alignment.bottomRight : Alignment.bottomLeft,
        )
        ..updateLabelLine(
          path: Path()
            ..moveTo(start.dx, start.dy)
            ..lineTo(bend.dx, bend.dy)
            ..lineTo(end.dx, end.dy),
        );
    }
  }
}
