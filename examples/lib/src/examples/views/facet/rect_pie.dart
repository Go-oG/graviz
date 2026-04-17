import 'dart:math' as math;

import 'package:flutter/widgets.dart' hide Align;
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final rectPieExample = ExampleItem.of(
  '日历饼图',
  'assets/previews/views/facet/rect_pie.png',
  sourceCode: exampleSources['views/facet/rect_pie.dart']!,
  builder: (context) => Center(
    child: AspectRatio(
      aspectRatio: 948 / 601,
      child: LayoutBuilder(builder: (context, bounds) => Chart(_chart(bounds.maxWidth / 948))),
    ),
  ),
);

const _weekdays = ['Sun.', 'Mon.', 'Tues.', 'Wed.', 'Thur.', 'Fri.', 'Sat.'];
const _activities = ['Eat', 'Play', 'Sleep'];
const _colors = [Color(0xff3689ff), Color(0xff45cccc), Color(0xfff08e56)];

// 每行记录一天的三项活动占比。
const _dailyValues = [
  [39, 33, 28],
  [70, 5, 26],
  [10, 79, 11],
  [34, 34, 32],
  [63, 29, 8],
  [23, 33, 45],
  [68, 6, 25],
  [19, 23, 58],
  [42, 22, 36],
  [31, 57, 11],
  [44, 18, 38],
  [35, 39, 26],
  [28, 14, 58],
  [24, 61, 15],
  [20, 68, 12],
  [20, 43, 37],
  [30, 3, 67],
  [61, 36, 3],
  [54, 31, 15],
  [33, 43, 25],
  [39, 22, 39],
  [33, 17, 49],
  [37, 54, 9],
  [40, 53, 7],
  [35, 6, 59],
  [44, 30, 26],
  [16, 54, 30],
  [25, 70, 5],
  [86, 4, 9],
  [72, 7, 21],
];

ChartOption _chart(double unit) {
  final panel = _CalendarPanel();
  final first = DateTime.utc(2022, 6);
  final offset = first.weekday % 7;
  final cells = [
    for (var week = 1; week <= 5; week++)
      for (final (index, weekday) in _weekdays.indexed)
        <String, Object?>{
          'week': week,
          'day': weekday,
          'date': (week - 1) * 7 + index - offset + 1,
        },
  ];
  final activities = [
    for (final cell in cells)
      if ((cell['date'] as int) >= 1 && (cell['date'] as int) <= 30)
        for (final (index, activity) in _activities.indexed)
          {
            ...cell,
            'activity': activity,
            'value': _dailyValues[(cell['date'] as int) - 1][index] / 100,
          },
  ];
  return ChartOption(
    animation: AnimationSpec.none,
    theme: ChartTheme.light.copyWith(
      legendTextStyle: const LabelStyle(
        textStyle: TextStyle(fontSize: 11, color: Color(0xff383b40)),
      ),
    ),
    padding: EdgeInsets.fromLTRB(28 * unit, 81 * unit, 50 * unit, 27 * unit),
    legend: Legend(
      position: Position.right,
      align: Align.center,
      direction: AxisDir.vertical,
      margin: EdgeInsets.only(left: 12 + 25 * unit),
      icon: ShapeSpec.rect,
      vGap: 6,
      itemBuilder: const DefaultLegendItemBuilder(iconSize: Size.square(7), itemGap: 4),
    ),
    coord: [panel],
    composition: FacetRect(
      fieldX: const CompositionField('day'),
      fieldY: const CompositionField('week'),
      coord: [panel.id],
      gap: 6 * unit,
    ),
    marks: [
      // 占位数据保留月初和月末的空白单元格。
      ShapeMark<Map<String, Object?>>(
        coordId: panel.id,
        dataProvider: ConstDataProvider(cells),
        xFun: (_, _) => const Num.percent(.5),
        yFun: (_, _) => const Num.percent(.5),
        encoders: [Encoder.valueOf(dim: Dim.style, value: PaintStyle.empty)],
      ),
      IntervalMark<Map<String, Object?>>(
        id: 'activities',
        coordId: panel.id,
        dataProvider: ConstDataProvider(activities),
        encoders: [
          yField('value', scale: const ScaleSpec(nice: false)),
          styleField(
            'activity',
            scale: const ScaleSpec(domains: _activities, ranges: _colors),
          ),
        ],
        transforms: const [StackMarkTransform(groupBy: [])],
      ),
    ],
    interactions: [
      LegendFilter(enableHover: false),
      TooltipInteraction(
        shared: false,
        clickLock: true,
        filter: (item) => item.mark.id.startsWith('activities:'),
      ),
    ],
  );
}

class _CalendarPanel extends Theta {
  _CalendarPanel({super.id});

  @override
  Coord copyWith({required String id}) => _CalendarPanel(id: id);

  @override
  ThetaCoordView asCoordView(Context context) {
    final mark = context.compositionRuntime.markCoordMap.entries
        .firstWhere((entry) => entry.value == this)
        .key;
    final cell = mark.dataProvider.value.first as Map;
    final week = cell['week'] as int;
    final weekday = cell['day'] as String;
    final date = cell['date'] as int;
    return _DayView(
      context,
      Theta(
        id: id,
        outerRadius: const Num.percent(.98),
        padding: const EdgeInsets.all(2),
        axisStyles: const [AxisSpec.ofX(enable: false), AxisSpec.ofY(enable: false)],
      ),
      week: week,
      weekday: weekday,
      occupied: date >= 1 && date <= 30,
    );
  }
}

class _DayView extends ThetaCoordView {
  _DayView(
    super.context,
    super.coord, {
    required this.week,
    required this.weekday,
    required this.occupied,
  });

  final int week;
  final String weekday;
  final bool occupied;

  @override
  void drawForeground(Canvas2 canvas) {
    super.drawForeground(canvas);
    final padding = coord.padding;
    final frame = Rect.fromLTRB(
      padding.left,
      padding.top,
      width - padding.right,
      height - padding.bottom,
    );
    if (occupied) {
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..color = const Color(0xff7f7f7f)
        ..strokeWidth = 1.3;
      canvas.drawRect(frame, paint);
    }
    if (week == 1) {
      _caption(canvas, weekday, frame.topCenter.translate(0, -4), Alignment.bottomCenter);
      if (weekday == 'Wed.') {
        _caption(
          canvas,
          'day',
          frame.topCenter.translate(0, -math.min(34.0, frame.height * .64)),
          Alignment.bottomCenter,
        );
      }
    }
    if (weekday == _weekdays.last) {
      _caption(canvas, '$week', frame.centerRight.translate(5, 0), Alignment.centerLeft);
      if (week == 3 && frame.width > 42) {
        _caption(
          canvas,
          'week',
          frame.centerRight.translate(25, 0),
          Alignment.center,
          rotate: const Angle.degrees(-90),
        );
      }
    }
  }

  void _caption(
    Canvas2 canvas,
    String text,
    Offset position,
    Alignment align, {
    double fontSize = 10,
    Angle rotate = Angle.zero,
  }) {
    final caption = Text2(
      text: text,
      align: align,
      alignPoint: position,
      labelStyle: LabelStyle(
        rotate: rotate,
        textStyle: TextStyle(fontSize: fontSize, color: const Color(0xff75777a)),
      ),
    );
    caption.draw(canvas, null);
    caption.dispose();
  }
}
