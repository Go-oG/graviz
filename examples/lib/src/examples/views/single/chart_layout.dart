import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' hide Align;
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final chartLayoutExample = ExampleItem.of(
  '图表布局',
  'assets/previews/views/single/chart_layout.png',
  sourceCode: exampleSources['views/single/chart_layout.dart']!,
  builder: (context) => FittedBox(
    fit: BoxFit.contain,
    child: SizedBox(
      width: 700,
      height: 600,
      child: ColoredBox(
        color: const Color(0xffdceefe),
        child: Padding(padding: const EdgeInsets.all(100), child: Chart(_option)),
      ),
    ),
  ),
);

const _inset = 30.0;
// 延伸横轴定义域，在两端各留出 30 像素的气泡活动空间。
const _hourPadding = 23 * _inset / (340 - 2 * _inset);
const _numbers = AxisLabel(
  padding: 7,
  style: LabelStyle(textStyle: TextStyle(fontSize: 12, color: Color(0xff697d92))),
);
const _titles = LabelStyle(textStyle: TextStyle(fontSize: 12, color: Color(0xff262f3b)));
const _gridStroke = PaintStyle.stroke(strokeColor: Color(0x207b5850));
const _grid = SplitLine(dash: [3, 4], s1: _gridStroke, s2: _gridStroke);
final _option = _chart();

ChartOption _chart() {
  final coord = _LayoutCoord();
  final data = _CommitDataProvider(
    transform: [
      MapTransform((row) {
        final time = DateTime.parse(row['time'] as String).toUtc();
        return {'hour': time.hour, 'day': time.weekday % 7, 'count': row['count']};
      }),
      const AggregateTransform(
        fields: ['count'],
        operations: [AggregateOp.sum],
        asFields: ['count'],
        groupBy: ['day', 'hour'],
      ),
    ],
  );

  return ChartOption(
    animation: AnimationSpec.none,
    legend: const Legend(show: false),
    composition: CoordComposition(coord.id),
    coord: [coord],
    marks: [
      PointMark<Map<String, Object?>>(
        coordId: coord.id,
        dataProvider: data,
        encoders: [
          xField(
            'hour',
            scale: const ScaleSpec(
              domains: [-_hourPadding, 23 + _hourPadding],
              start0: false,
              nice: false,
              tickMethod: _Hours(),
            ),
          ),
          yField(
            'day',
            scale: const ScaleSpec(
              type: ScaleType.band,
              domains: [0, 1, 2, 3, 4, 5, 6],
              innerPadding: 0,
            ),
          ),
          Encoder.of(dim: Dim.width, accessor: _diameter),
          Encoder.of(dim: Dim.height, accessor: _diameter),
          Encoder.of(
            dim: Dim.label,
            fieldName: '提交数',
            accessor: (row, _) => (row['count'] as num).toInt(),
          ),
          Encoder.valueOf(dim: Dim.style, value: const Color(0xff7db5af)),
        ],
        tooltip: const Tooltip(
          item: FieldTooltipItemSpec(titleDim: Dim.label, valueDim: Dim.label),
        ),
      ),
    ],
    interactions: [ElementHighlight(), TooltipInteraction(shared: false, clickLock: true)],
  );
}

double _diameter(Map<String, Object?> row, int index) =>
    2.75 * math.sqrt(row['count'] as num) - 2.5;

class _Hours implements TickMethod {
  const _Hours();

  @override
  List<num> ticks(num start, num stop, [int? count, TickOption? options]) => [
    for (var hour = 0; hour <= 23; hour++)
      if (hour >= start && hour <= stop) hour,
  ];
}

class _LayoutCoord extends Cartesian {
  _LayoutCoord()
    : super(
        padding: const EdgeInsets.fromLTRB(63, 60, 60, 16),
        background: const Color(0xffa2d4f6),
        axisStyles: [
          AxisSpec.ofX(
            title: const AxisTitle('time (hours)', align: Align.center, labelStyle: _titles),
            label: _numbers.copyWith(
              formatter: (value) {
                final hour = (value as num).toInt();
                return hour.isEven ? '$hour' : '';
              },
            ),
            splitLine: _grid,
            line: const AxisLine(style: PaintStyle.stroke(strokeColor: Color(0xffb7796c))),
          ),
          const AxisSpec.ofY(
            title: AxisTitle.ofY('time (day)', labelStyle: _titles),
            label: _numbers,
            splitLine: _grid,
          ),
        ],
      );

  @override
  GridCoordView asCoordView(Context context) => _LayoutView(context, this);
}

class _LayoutView extends GridCoordView {
  _LayoutView(super.context, super.coord);

  @override
  void onDrawBackground(Canvas2 canvas) {
    super.onDrawBackground(canvas);
    canvas.drawRect(windowBox, Paint()..color = const Color(0xffffc6a1));
    final content = Rect.fromLTRB(
      windowBox.left + _inset,
      windowBox.top,
      windowBox.right - _inset,
      windowBox.bottom,
    );
    canvas.drawRect(content, Paint()..color = const Color(0xffff8e72));
  }
}

class _CommitDataProvider extends DataProvider<Map<String, Object?>> {
  _CommitDataProvider({required super.transform});

  @override
  Future<List<Map<String, Object?>>> onBuildDataTable() async {
    final json = await rootBundle.loadString('assets/data/antv/commits.json');
    return JsonDataProvider(json).onBuildDataTable();
  }
}
