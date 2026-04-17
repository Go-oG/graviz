import 'dart:math' as math;

import 'package:examples/src/data/asset_data_provider.dart';
import 'package:flutter/widgets.dart' hide Align;
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final _chart = _buildChart();

final layoutAreaExample = ExampleItem.of(
  '视图模型',
  'assets/previews/style/themes/layout_area.png',
  sourceCode: exampleSources['style/themes/layout_area.dart']!,
  builder: (_) => SizedBox.expand(
    child: FittedBox(
      fit: BoxFit.contain,
      child: SizedBox(
        width: 640,
        height: 307.5,
        child: ColoredBox(color: Color(0xff5878a3), child: Chart(_chart)),
      ),
    ),
  ),
);

ChartOption _buildChart() {
  final coord = _LayoutCoord();
  return ChartOption(
    padding: const EdgeInsets.fromLTRB(40, 30, 20, 10),
    theme: ChartTheme.light.copyWith(background: const Color(0xff5878a3)),
    legend: const Legend(show: false),
    composition: CoordComposition(coord.id),
    coord: [coord],
    marks: [
      PointMark<Map<String, Object?>>(
        coordId: coord.id,
        animation: AnimationSpec.none,
        clip: false,
        dataProvider: AssetDataProvider(
          asset: 'assets/data/antv/commits.json',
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
        ),
        encoders: [
          xField(
            'hour',
            scale: const ScaleSpec(domains: [0, 23], nice: false, tickMethod: _HourTicks()),
          ),
          Encoder.of(
            dim: Dim.y,
            fieldName: 'day',
            accessor: (row, _) => 6 - (row['day'] as int),
            scale: const ScaleSpec(
              domains: [-0.5, 6.5],
              nice: false,
              interval: 1,
              tickMethod: _DayTicks(),
            ),
          ),
          Encoder.of(dim: Dim.width, accessor: _diameter),
          Encoder.of(dim: Dim.height, accessor: _diameter),
          Encoder.valueOf(dim: Dim.style, value: const Color(0xff6ca05d)),
          Encoder.of(dim: Dim.label, fieldName: '提交数', accessor: (row, _) => row['count']),
        ],
        tooltip: const Tooltip(
          item: FieldTooltipItemSpec(titleDim: Dim.label, valueDim: Dim.label),
        ),
      ),
    ],
    interactions: [ElementHighlight(), TooltipInteraction()],
  );
}

double _diameter(Map<String, Object?> row, int index) =>
    2.75 * math.sqrt(row['count'] as num) - 2.5;

class _HourTicks implements TickMethod {
  const _HourTicks();

  @override
  List<num> ticks(num start, num stop, [int? count, TickOption? options]) => [
    for (var hour = 0; hour < 24; hour++) hour,
  ];
}

class _DayTicks implements TickMethod {
  const _DayTicks();

  @override
  List<num> ticks(num start, num stop, [int? count, TickOption? options]) => [
    for (var day = 0; day < 7; day++) day,
  ];
}

const _label = LabelStyle(
  textStyle: TextStyle(color: Color(0xff815b38), fontSize: 12, fontFamily: 'NotoSansSC'),
);
const _title = LabelStyle(
  textStyle: TextStyle(
    color: Color(0xff382716),
    fontSize: 12,
    fontWeight: FontWeight.bold,
    fontFamily: 'NotoSansSC',
  ),
);
const _gridLine = PaintStyle.stroke(strokeColor: Color(0x244e796a));
const _grid = SplitLine(s1: _gridLine, s2: _gridLine);

class _LayoutCoord extends Cartesian {
  _LayoutCoord()
    : super(
        padding: const EdgeInsets.fromLTRB(20, 40, 60, 2),
        background: const Color(0xffe49344),
        axisStyles: [
          const AxisSpec.ofX(
            title: AxisTitle('time (hours)', labelStyle: _title, nameGap: 0),
            label: AxisLabel(style: _label, padding: 45),
            splitLine: _grid,
            tick: null,
          ),
          AxisSpec.ofY(
            title: const AxisTitle.ofY('time (day)', labelStyle: _title, nameGap: 3),
            label: AxisLabel(
              style: _label,
              formatter: (value) => '${6 - (value as num).toInt()}',
              padding: 16,
            ),
            splitLine: _grid,
            tick: null,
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
    canvas.drawRect(
      Rect.fromLTRB(
        windowBox.left - 10,
        windowBox.top - 20,
        windowBox.right + 29,
        windowBox.bottom + 39,
      ),
      Paint()..color = const Color(0xffd1605e),
    );
    canvas.drawRect(windowBox, Paint()..color = const Color(0xff86b5b2));
  }
}
