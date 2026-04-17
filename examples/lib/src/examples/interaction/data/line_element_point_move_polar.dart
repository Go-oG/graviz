import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart' hide Align, Element;
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final lineElementPointMovePolarExample = ExampleItem.of(
  '雷达图-数形交互',
  'assets/previews/interaction/data/line_element_point_move_polar.gif',
  sourceCode: exampleSources['interaction/data/line_element_point_move_polar.dart']!,
  builder: (_) => const _Example(),
);

class _Example extends StatefulWidget {
  const _Example();

  @override
  State<_Example> createState() => _ExampleState();
}

class _ExampleState extends State<_Example> {
  late final _option = _buildChart();

  @override
  Widget build(BuildContext context) =>
      ColoredBox(color: const Color(0xFFFFFFFF), child: Chart(_option));
}

typedef _Row = ({String item, String series, double value, bool active});

const _colors = {'a': Color(0xFF3285F5), 'b': Color(0xFF40C5C7)};
const _axisText = LabelStyle(
  textStyle: TextStyle(color: Color(0xFF969696), fontSize: 12, fontFamily: 'NotoSansSC'),
);

ChartOption _buildChart() {
  const values = {
    'a': [70.0, 60.0, 50.0, 40.0, 60.0, 70.0, 50.0, 30.0, 60.0, 50.0],
    'b': [30.0, 70.0, 60.0, 50.0, 70.0, 50.0, 40.0, 40.0, 40.0, 60.0],
  };
  const items = [
    'Design',
    'Development',
    'Marketing',
    'Users',
    'Test',
    'Language',
    'Technology',
    'Support',
    'Sales',
    'UX',
  ];
  final data = ConstDataProvider<_Row>([
    for (final entry in values.entries)
      for (var i = 0; i < entry.value.length; i++)
        (item: items[i], series: entry.key, value: entry.value[i], active: entry.key == 'b'),
  ], idGetter: (row) => '${row.series}:${row.item}');
  final x = Encoder<_Row>.of(
    dim: Dim.x,
    fieldName: 'item',
    accessor: (row, _) => row.item,
    scale: ScaleSpec(domains: items, ranges: [0, 0.9], bandAxisMode: BandMode.bb, innerPadding: 0),
  );
  final y = Encoder<_Row>.of(
    dim: Dim.y,
    fieldName: 'score',
    accessor: (row, _) => row.value,
    scale: const ScaleSpec(domains: [0, 80], nice: false, interval: 20),
  );
  final color = Encoder<_Row>.of(
    dim: Dim.style,
    fieldName: 'type',
    accessor: (row, _) => row.series,
    scale: ScaleSpec(ranges: _colors.values.toList()),
  );

  final plot = AreaMark<_Row>(
    dataProvider: data,
    animation: AnimationSpec.none,
    closed: true,
    encoders: [
      x,
      Encoder<_Row>.of(
        dim: Dim.y,
        fieldName: 'score',
        accessor: (row, _) => [0.0, row.value],
        scale: y.scale,
      ),
      color,
      Encoder.valueOf(dim: Dim.opacity, value: 0.5),
    ],
  );
  final outline = LineMark<_Row>(
    dataProvider: data,
    animation: AnimationSpec.none,
    closed: true,
    encoders: [
      x,
      y,
      Encoder.of(
        dim: Dim.style,
        scaleId: 'outline',
        accessor: (row, _) => row.series,
        scale: ScaleSpec(
          ranges: [
            for (final color in _colors.values)
              PaintStyle.stroke(strokeColor: color, strokeWidth: 2),
          ],
        ),
      ),
    ],
  );
  final handles = PointMark<_Row>(
    dataProvider: data,
    animation: AnimationSpec.none,
    clip: false,
    tileCache: false,
    encoders: [
      x,
      y,
      Encoder.of(
        dim: Dim.style,
        accessor: (row, _) => PaintStyle(
          fillColor: _colors[row.series],
          strokeColor: const Color(0x660F3B42),
          strokeWidth: 1,
        ),
      ),
      Encoder.of(
        dim: Dim.opacity,
        accessor: (row, _) => row.active ? 1.0 : 0.0,
        scale: const ScaleSpec(domains: [0, 1], ranges: [0.0, 1.0]),
      ),
      Encoder.valueOf(dim: Dim.width, value: 11),
      Encoder.valueOf(dim: Dim.height, value: 11),
    ],
  );

  return ChartOption(
    marks: [plot, outline, handles],
    coord: [
      Polar(
        splitUseLine: true,
        outerRadius: const Num.percent(0.91),
        padding: const EdgeInsets.fromLTRB(36, 8, 36, 16),
        axisStyles: const [
          AxisSpec.ofX(
            tick: null,
            label: AxisLabel(
              inside: false,
              padding: 8,
              layout: AngleLabelLayout.tangent,
              style: _axisText,
            ),
            splitLine: SplitLine(),
          ),
          AxisSpec.ofY(
            tick: null,
            label: AxisLabel(inside: true, padding: 4, style: _axisText),
            splitLine: SplitLine(),
          ),
        ],
      ),
    ],
    theme: ChartTheme.light.copyWith(
      legendTextStyle: const LabelStyle(
        textStyle: TextStyle(color: Color(0xFF25282C), fontSize: 12, fontFamily: 'NotoSansSC'),
      ),
    ),
    legend: const Legend(icon: ShapeSpec.rect, margin: EdgeInsets.fromLTRB(15, 14, 12, 5)),
    toolTip: Tooltip(
      minWidth: 96,
      transitionDuration: Duration.zero,
      item: TooltipItemSpec.mapper((context, view, element, tooltip) {
        final leaf = element as LeafElement;
        final row = leaf.datum.origin as _Row;
        final value = row.value;
        return TooltipItem(
          element: leaf,
          markIndex: leaf.datum.markIndex,
          titleStyle: tooltip.getTitleStyle(context),
          descStyle: tooltip.getItemDescStyle(context),
          title: row.series,
          value: value,
          desc: _formatValue(value),
          shape: ShapeSpec.circle,
          style: PaintStyle.fill(fillColor: _colors[row.series]),
        );
      }),
    ),
    interactions: [
      _PointDrag(data, plot, handles),
      TooltipInteraction(
        shared: true,
        crosshairsX: true,
        filter: (item) => identical(item.mark, handles),
      ),
    ],
  );
}

String _formatValue(num value) => value.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');

class _PointDrag extends Interaction {
  _PointDrag(this.data, this.plot, this.handles) : super(events: const [TriggerEvent.point]);

  final ConstDataProvider<_Row> data;
  final Mark<_Row> plot;
  final PointMark<_Row> handles;
  String _activeSeries = 'b';
  ({int pointer, Offset start, Offset units, int index, double value})? _drag;

  @override
  void onPoint(Context c, PointerEvent event) {
    final drag = _drag;
    if (drag != null) {
      if (drag.pointer != event.pointer) return;
      if (event is PointerMoveEvent || event is PointerUpEvent || event is PointerCancelEvent) {
        final delta = event.localPosition - drag.start;
        _move(
          drag,
          delta.dx * drag.units.dx + delta.dy * drag.units.dy,
          cancel: event is PointerCancelEvent,
        );
        if (event is! PointerMoveEvent) {
          _drag = null;
          c.controller.mouseCursorObs.value = MouseCursor.defer;
        }
      }
      return;
    }

    final position = event.localPosition;
    if (event is PointerExitEvent) {
      c.controller.mouseCursorObs.value = MouseCursor.defer;
      return;
    }
    if (event is! PointerHoverEvent && event is! PointerDownEvent) return;

    final view = c.viewManager.markViewMap[handles];
    if (view == null || !view.hasSize || view.yBinding == null) return;
    final hit = _pointAt(view, position);
    if (event is PointerHoverEvent) {
      if (hit != null) {
        _selectSeries((hit.datum.origin as _Row).series);
      } else {
        final plotView = c.viewManager.markViewMap[plot];
        final group = plotView
            ?.hitTestElements(plotView.globalToLocal(position, includeScroll: true))
            .whereType<ElementGroup>()
            .firstOrNull;
        if (group?.elementList.first.datum.origin case final _Row row) _selectSeries(row.series);
      }
      c.controller.mouseCursorObs.value = hit == null ? MouseCursor.defer : SystemMouseCursors.move;
    } else if (event.buttons & kPrimaryButton != 0 && hit != null) {
      final row = hit.datum.origin as _Row;
      final index = data.value.indexWhere(
        (item) => item.item == row.item && item.series == row.series,
      );
      if (index < 0) return;
      final polar = view.coord as BasicPolarView;
      final binding = view.xBinding;
      if (binding == null || polar.radius.length <= 0) return;
      final angle = PositionPicker.pick(hit.datum, c.scaleManager.getBy(binding), isX: true);
      if (angle == null) return;
      final direction = polar.angleAt(angle);
      final units = Offset(direction.cos, direction.sin) * (80 / polar.radius.length);
      _selectSeries(row.series);
      _drag = (
        pointer: event.pointer,
        start: position,
        units: units,
        index: index,
        value: row.value,
      );
      c.controller.mouseCursorObs.value = SystemMouseCursors.move;
    }
  }

  LeafElement? _pointAt(MarkView view, Offset position) {
    final local = view.globalToLocal(position, includeScroll: true);
    LeafElement? nearest;
    var distance = 9.0;
    for (final point in view.getAllElements().whereType<LeafElement>()) {
      if (point.shape is EmptyShape) continue;
      final candidate = (local - point.boundary.boxCenter).distance;
      if (candidate <= distance) {
        nearest = point;
        distance = candidate;
      }
    }
    return nearest;
  }

  void _selectSeries(String series) {
    if (series == _activeSeries) return;
    _activeSeries = series;
    data.setData([
      for (final row in data.value)
        (item: row.item, series: row.series, value: row.value, active: row.series == series),
    ]);
  }

  void _move(
    ({int pointer, Offset start, Offset units, int index, double value}) drag,
    double change, {
    required bool cancel,
  }) {
    final row = data[drag.index];
    final next = cancel ? drag.value : (drag.value + change).clamp(0.0, 80.0);
    if (next == row.value) return;
    data.setAt(drag.index, (item: row.item, series: row.series, value: next, active: true));
  }
}
