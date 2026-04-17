import 'dart:math' as math;

import 'package:flutter/widgets.dart' hide Align;
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final rectBarExample = ExampleItem.of(
  '日历条形图',
  'assets/previews/views/facet/rect_bar.png',
  sourceCode: exampleSources['views/facet/rect_bar.dart']!,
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

// 每行记录一天的活动用量。
const _dailyValues = [
  [53, 98, 45],
  [20, 0, 96],
  [46, 62, 16],
  [11, 96, 71],
  [31, 10, 67],
  [22, 23, 76],
  [44, 42, 40],
  [46, 35, 42],
  [5, 48, 73],
  [13, 83, 24],
  [35, 84, 24],
  [85, 27, 27],
  [1, 91, 62],
  [3, 50, 22],
  [10, 67, 71],
  [90, 8, 80],
  [39, 36, 99],
  [32, 6, 20],
  [95, 11, 47],
  [67, 88, 28],
  [71, 89, 26],
  [3, 39, 0],
  [24, 87, 96],
  [29, 39, 88],
  [63, 53, 45],
  [14, 3, 31],
  [31, 68, 93],
  [92, 36, 9],
  [100, 34, 74],
  [22, 35, 14],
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
    padding: EdgeInsets.fromLTRB(68 * unit, 83 * unit, 47 * unit, 65 * unit),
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
          xField(
            'activity',
            scale: const ScaleSpec(type: ScaleType.band, domains: _activities, innerPadding: .14),
          ),
          yField('value', scale: const ScaleSpec(domains: [0, 1], interval: .2, nice: false)),
          styleField(
            'activity',
            scale: const ScaleSpec(domains: _activities, ranges: _colors),
          ),
        ],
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

class _CalendarPanel extends Cartesian {
  _CalendarPanel({super.id});

  @override
  Coord copyWith({required String id}) => _CalendarPanel(id: id);

  @override
  GridCoordView asCoordView(Context context) {
    final mark = context.compositionRuntime.markCoordMap.entries
        .firstWhere((entry) => entry.value == this)
        .key;
    final cell = mark.dataProvider.value.first as Map;
    final week = cell['week'] as int;
    final weekday = cell['day'] as String;
    final date = cell['date'] as int;
    return _DayView(
      context,
      Cartesian(
        id: id,
        padding: const EdgeInsets.all(2),
        axisStyles: const [AxisSpec.ofX(enable: false), AxisSpec.ofY(enable: false)],
      ),
      week: week,
      weekday: weekday,
      occupied: date >= 1 && date <= 30,
    );
  }
}

class _DayView extends GridCoordView {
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
  Size onMeasure(LayoutReason reason, MeasureSpec widthSpec, MeasureSpec heightSpec) {
    layoutParams
      ..leftPadding = coord.padding.left
      ..topPadding = coord.padding.top
      ..rightPadding = coord.padding.right
      ..bottomPadding = coord.padding.bottom;
    return super.onMeasure(reason, widthSpec, heightSpec);
  }

  @override
  void onDrawBackground(Canvas2 canvas) {
    super.onDrawBackground(canvas);
    if (!occupied) return;
    const grid = PaintStyle.stroke(strokeColor: Color(0xffe8e8e8));
    for (var tick = 1; tick <= 4; tick++) {
      final y = windowBox.bottom - windowBox.height * tick / 5;
      final line = LineShape(Offset(windowBox.left, y), Offset(windowBox.right, y), dash: [3, 3]);
      line.draw(canvas, null, grid);
    }
  }

  @override
  void drawForeground(Canvas2 canvas) {
    super.drawForeground(canvas);
    final frame = windowBox;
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

    if (week == 5) {
      for (final (index, activity) in _activities.indexed) {
        final x = frame.left + frame.width * (index + .5) / _activities.length;
        _caption(
          canvas,
          activity,
          Offset(x, frame.bottom + 3),
          Alignment.topCenter,
          fontSize: math.min(11, frame.width / 7.5),
        );
      }
    }
    if (weekday == _weekdays.first) {
      final step = frame.height >= 55 ? 1 : (frame.height >= 31 ? 2 : 4);
      for (var tick = 0; tick <= 4; tick += step) {
        final y = frame.bottom - frame.height * tick / 5;
        _caption(
          canvas,
          tick == 0 ? '0' : (tick / 5).toStringAsFixed(1),
          Offset(frame.left - 4, y),
          Alignment.centerRight,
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
