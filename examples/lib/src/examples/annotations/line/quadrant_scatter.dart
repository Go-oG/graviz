import 'package:examples/src/data/asset_data_provider.dart';
import 'package:material_ui/material_ui.dart' hide Animation, Tooltip;
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart' as shared;

final quadrantScatterExample = _quadrantScatter();

ExampleItem _quadrantScatter() {
  final data = AssetDataProvider(
    asset: 'assets/data/alipay/0b37279d-1674-42b4-b285-29683747ad9a.json',
    transform: [FilterTransform((e) => e['change in male rate'] != 'NA')],
  );
  return ExampleItem(
    '区域标记的四象限散点图',
    'assets/previews/annotations/line/quadrant_scatter.png',
    sourceCode: exampleSources['annotations/line/quadrant_scatter.dart']!,
    option: ChartOption(
      legend: const Legend(itemBuilder: _ContinentLegendItemBuilder()),
      coord: [
        Cartesian(
          axisStyles: const [
            AxisSpec.ofX(title: AxisTitle('Female')),
            AxisSpec.ofY(title: AxisTitle.ofY('Male')),
          ],
          sliders: const [
            SliderSpec.x(initValue: [0, 1], handle: _RateSliderHandle(-25, 5)),
            SliderSpec.y(initValue: [0, 1], handle: _RateSliderHandle(20, -30)),
          ],
        ),
      ],
      marks: [
        RangeMark<Map<String, Object?>>(
          id: 'quadrants',
          encoders: [
            xField('x', scale: const ScaleSpec(domains: [-25, 5], nice: false)),
            yField('y', scale: const ScaleSpec(domains: [-30, 20], nice: false)),
            Encoder.of(
              dim: Dim.style,
              accessor: (e, _) => PaintStyle.fill(
                fillColor: e['region'] == 1 ? const Color(0x33d8d0c0) : const Color(0x33a3dda1),
              ),
            ),
          ],
          dataProvider: ConstDataProvider(_quadrants),
          animation: const AnimationSpec(enter: AnimData(animation: FadeInAnimation())),
        ),
        shared.fixedLineX(0, dash: const []),
        shared.fixedLineY(0, dash: const []),
        PointMark<Map<String, Object?>>(
          id: 'rate-changes',
          expectedStyleType: StyleType.both,
          encoders: [
            xField('change in female rate', fieldName: 'Female'),
            yField('change in male rate', fieldName: 'Male'),
            Encoder.of(
              dim: Dim.width,
              accessor: (e, _) => e['pop'],
              scale: const ScaleSpec(type: ScaleType.power, base: 0.5, ranges: [8, 60]),
            ),
            Encoder.of(
              dim: Dim.height,
              accessor: (e, _) => e['pop'],
              scale: const ScaleSpec(type: ScaleType.power, base: 0.5, ranges: [8, 60]),
            ),
            Encoder.of(
              dim: Dim.style,
              fieldName: 'continent',
              accessor: (e, _) => e['continent'],
              scale: const ScaleSpec(
                type: ScaleType.ordinal,
                ranges: [
                  PaintStyle(fillColor: Color(0xccffd500), strokeColor: Color(0xffbbbbbb)),
                  PaintStyle(fillColor: Color(0xcc82cab2), strokeColor: Color(0xffbbbbbb)),
                  PaintStyle(fillColor: Color(0xcc193442), strokeColor: Color(0xffbbbbbb)),
                  PaintStyle(fillColor: Color(0xccd18768), strokeColor: Color(0xffbbbbbb)),
                  PaintStyle(fillColor: Color(0xcc7e827a), strokeColor: Color(0xffbbbbbb)),
                ],
              ),
            ),
          ],
          dataProvider: data,
          tooltip: Tooltip(
            item: CallbackTooltipItemSpec((context, view, element, tooltip) {
              final node = element as LeafElement;
              final row = node.datum.origin as Map<String, Object?>;
              final female = node.datum.rowDimData(Dim.x) as num;
              final male = node.datum.rowDimData(Dim.y) as num;
              return TooltipItem(
                title: row['EN'] as String,
                desc: 'Female: ${female.toStringAsFixed(1)}\nMale: ${male.toStringAsFixed(1)}',
                value: female,
                element: node,
                markIndex: node.datum.markIndex,
                shape: node.generateShapeType(),
                style: node.style,
                titleStyle: tooltip.getTitleStyle(context),
                descStyle: tooltip.getItemDescStyle(context),
              );
            }),
          ),
        ),
      ],
      interactions: [ElementHighlight(), TooltipInteraction()],
    ),
  );
}

/// 图例只展示洲名，装饰区域和参考线不生成可见图例项
class _ContinentLegendItemBuilder extends DefaultLegendItemBuilder {
  const _ContinentLegendItemBuilder();

  @override
  Widget build(BuildContext context, LegendItemContext details) {
    if (details.item.seriesKey.value is! String) return const SizedBox.shrink();
    return super.build(context, details);
  }
}

/// 拖动或悬停时显示缩略轴端点，数值保留一位小数
class _RateSliderHandle extends DefaultSliderHandle {
  final double from;
  final double to;

  const _RateSliderHandle(this.from, this.to);

  @override
  void draw(Canvas2 canvas, SliderBuildContext context, SliderPart part) {
    super.draw(canvas, context, part);
    if (context.activePart != part && context.hoveredPart != part) return;
    final ratio = part == SliderPart.startHandle
        ? context.state.range.start.value
        : context.state.range.end.value;
    final painter = TextPainter(
      text: TextSpan(
        text: (from + (to - from) * ratio).toStringAsFixed(1),
        style: const TextStyle(
          fontFamily: 'NotoSansSC',
          fontSize: 10,
          color: Color(0xff667085),
          backgroundColor: Colors.white,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final rect = context.rectOf(part);
    final horizontal = context.spec.direction == AxisDim.x;
    painter.paint(
      canvas.canvas,
      horizontal
          ? Offset(
              (rect.center.dx - painter.width / 2).clamp(
                0.0,
                context.trackRect.right - painter.width,
              ),
              0,
            )
          : Offset(
              0,
              (rect.center.dy - painter.height / 2).clamp(
                0.0,
                context.trackRect.bottom - painter.height,
              ),
            ),
    );
    painter.dispose();
  }
}

const List<Map<String, Object?>> _quadrants = [
  {
    'x': [-25, 0],
    'y': [-30, 0],
    'region': 1,
  },
  {
    'x': [-25, 0],
    'y': [0, 20],
    'region': 2,
  },
  {
    'x': [0, 5],
    'y': [-30, 0],
    'region': 2,
  },
  {
    'x': [0, 5],
    'y': [0, 20],
    'region': 1,
  },
];
