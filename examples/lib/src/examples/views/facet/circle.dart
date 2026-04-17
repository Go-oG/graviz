import 'dart:math' as math;

import 'package:flutter/widgets.dart' hide Align;
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final circleExample = ExampleItem.of(
  '圆形分面',
  'assets/previews/views/facet/circle.png',
  sourceCode: exampleSources['views/facet/circle.dart']!,
  builder: (context) => Center(child: AspectRatio(aspectRatio: 1.03, child: Chart(_chart))),
);

// 按月保留缩略图中四根柱子的相对高度。
const _monthlyValues = {
  'Jan.': [58, 46, 32, 13],
  'Feb.': [21, 41, 44, 40],
  'Mar.': [77, 49, 6, 73],
  'Apr.': [9, 36, 18, 31],
  'May': [1, 11, 38, 10],
  'Jun.': [17, 65, 43, 38],
  'Jul.': [1, 74, 38, 49],
  'Aug.': [52, 38, 3, 58],
  'Sept.': [12, 1, 66, 19],
  'Oct.': [56, 16, 39, 52],
  'Nov.': [60, 24, 51, 58],
  'Dec.': [50, 35, 6, 73],
};
const _series = ['A', 'B', 'C', 'D'];
const _colors = [Color(0xff3689ff), Color(0xff45cccc), Color(0xfff08e56), Color(0xffd787ff)];
final _chart = _options();

ChartOption _options() {
  final panel = _MonthPanel();
  return ChartOption(
    animation: AnimationSpec.none,
    padding: const EdgeInsets.fromLTRB(34, 32, 34, 8),
    legend: const Legend(
      icon: ShapeSpec.rect,
      maxWidth: null,
      hGap: 12,
      itemBuilder: DefaultLegendItemBuilder(iconSize: Size.square(8), itemGap: 4),
    ),
    coord: [panel],
    composition: FacetCircle(
      field: const CompositionField('month'),
      coord: [panel.id],
      radius: const Num.percent(.35),
      startAngle: const Angle.degrees(-75),
    ),
    marks: [
      IntervalMark<Map<String, Object?>>(
        id: 'columns',
        coordId: panel.id,
        dataProvider: ConstDataProvider([
          for (final month in _monthlyValues.entries)
            for (final (index, series) in _series.indexed)
              <String, Object?>{
                'month': month.key,
                'series': series,
                'value': month.value[index] / 80,
              },
        ]),
        encoders: [
          xField('series', scale: const ScaleSpec(domains: _series, innerPadding: .1)),
          yField('value', scale: const ScaleSpec(domains: [0, 1], nice: false)),
          styleField(
            'series',
            scale: const ScaleSpec(domains: _series, ranges: _colors),
          ),
        ],
      ),
    ],
    interactions: [
      LegendFilter(enableHover: false),
      TooltipInteraction(
        shared: false,
        clickLock: true,
        filter: (item) => item.mark.id.startsWith('columns:'),
      ),
    ],
  );
}

class _MonthPanel extends Cartesian {
  _MonthPanel({super.id});

  @override
  Coord copyWith({required String id}) => _MonthPanel(id: id);

  @override
  GridCoordView asCoordView(Context context) {
    final mark = context.compositionRuntime.markCoordMap.entries
        .firstWhere((entry) => entry.value == this)
        .key;
    final month = (mark.dataProvider.value.first as Map)['month'] as String;
    final index = _monthlyValues.keys.toList().indexOf(month);
    return _MonthView(
      context,
      Cartesian(
        id: id,
        axisStyles: const [AxisSpec.ofX(enable: false), AxisSpec.ofY(enable: false)],
      ),
      month,
      Angle.degrees(-75 + index * 30),
    );
  }
}

class _MonthView extends GridCoordView {
  _MonthView(super.context, super.coord, this.month, this.angle);

  final String month;
  final Angle angle;

  @override
  Size onMeasure(LayoutReason reason, MeasureSpec widthSpec, MeasureSpec heightSpec) {
    layoutParams
      ..leftPadding = widthSpec.size * .22
      ..rightPadding = widthSpec.size * .22
      ..topPadding = heightSpec.size * .21
      ..bottomPadding = heightSpec.size * .20;
    return super.onMeasure(reason, widthSpec, heightSpec);
  }

  @override
  void drawForeground(Canvas2 canvas) {
    super.drawForeground(canvas);
    final direction = Offset(math.cos(angle.radians), math.sin(angle.radians));
    final rotation = angle.radians + (direction.dy < 0 ? math.pi / 2 : -math.pi / 2);
    final caption = Text2(
      text: month,
      alignPoint: Offset(width / 2, height / 2) + direction * (width * .57),
      labelStyle: LabelStyle(
        rotate: Angle.radians(rotation),
        textStyle: const TextStyle(fontSize: 10, color: Color(0xff777777)),
      ),
    );
    caption.draw(canvas, null);
    caption.dispose();
  }
}
