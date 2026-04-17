import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart' hide Align, Element;
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final areaNormalizeYElementPointMoveExample = ExampleItem.of(
  '面积图-百分比堆叠-数形交互',
  'assets/previews/interaction/data/area_normalize_y_element_point_move.gif',
  sourceCode: exampleSources['interaction/data/area_normalize_y_element_point_move.dart']!,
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

typedef _Row = ({int year, String series, double value, bool active});

const _colors = {
  'type1': Color(0xFF4296FF),
  'type2': Color(0xFF4DD1D0),
  'type3': Color(0xFFF39A67),
};
const _axisText = LabelStyle(
  textStyle: TextStyle(color: Color(0xFF969696), fontSize: 12, fontFamily: 'NotoSansSC'),
);
const _axisTitle = LabelStyle(
  textStyle: TextStyle(color: Color(0xFF25282C), fontSize: 12, fontFamily: 'NotoSansSC'),
);

ChartOption _buildChart() {
  const values = {
    'type1': [3.0, 4.0, 3.5, 5.0, 4.9, 2.0, 7.0, 11.0, 13.0],
    'type2': [6.0, 1.0, 4.0, 9.0, 1.9, 5.0, 4.0, 6.0, 15.0],
    'type3': [6.0, 1.0, 4.0, 9.0, 1.9, 5.0, 4.0, 6.0, 15.0],
  };
  final data = ConstDataProvider<_Row>([
    for (final entry in values.entries)
      for (var i = 0; i < entry.value.length; i++)
        (year: 1991 + i, series: entry.key, value: entry.value[i], active: entry.key == 'type2'),
  ], idGetter: (row) => '${row.series}:${row.year}');
  final x = Encoder<_Row>.of(
    dim: Dim.x,
    fieldName: 'year',
    accessor: (row, _) => row.year,
    scale: const ScaleSpec(domains: [1991, 1999], nice: false, tickMethod: _YearTicks()),
  );
  final y = Encoder<_Row>.of(
    dim: Dim.y,
    fieldName: 'value',
    accessor: (row, _) => row.value,
    scale: const ScaleSpec(domains: [0, 1], nice: false, interval: 0.2),
  );
  final color = Encoder<_Row>.of(
    dim: Dim.style,
    fieldName: 'type',
    accessor: (row, _) => row.series,
    scale: ScaleSpec(ranges: _colors.values.toList()),
  );
  const transforms = [StackMarkTransform(), NormalizeMarkTransform()];
  final plot = AreaMark<_Row>(
    dataProvider: data,
    animation: AnimationSpec.none,
    transforms: transforms,
    encoders: [x, y, color],
  );

  final handles = PointMark<_Row>(
    dataProvider: data,
    animation: AnimationSpec.none,
    clip: false,
    tileCache: false,
    transforms: transforms,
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
    marks: [plot, handles],
    composition: SpaceLayer(
      children: [
        LayerItem(
          child: CoordComposition('plot'),
          margin: const EdgeInsets.fromLTRB(16, 10, 16, 18),
        ),
      ],
    ),
    coord: [
      Cartesian(
        id: 'plot',
        axisStyles: const [
          AxisSpec.ofX(
            title: AxisTitle('year', align: Align.center, labelStyle: _axisTitle),
            label: AxisLabel(
              padding: 4,
              style: _axisText,
              formatter: _yearLabel,
              interval: 0,
              showMinLabel: true,
              showMaxLabel: true,
            ),
            tick: AxisTick(inside: false, tick: MainTick(length: 4)),
          ),
          AxisSpec.ofY(
            title: AxisTitle.ofY('value', labelStyle: _axisTitle),
            label: AxisLabel(padding: 4, style: _axisText),
            tick: AxisTick(inside: false, tick: MainTick(length: 4)),
            splitLine: SplitLine(dash: [3, 4]),
          ),
        ],
      ),
    ],
    theme: ChartTheme.light.copyWith(
      legendTextStyle: const LabelStyle(
        textStyle: TextStyle(color: Color(0xFF25282C), fontSize: 12, fontFamily: 'NotoSansSC'),
      ),
    ),
    legend: const Legend(icon: ShapeSpec.rect, margin: EdgeInsets.fromLTRB(15, 14, 12, 7)),
    toolTip: Tooltip(
      minWidth: 96,
      transitionDuration: Duration.zero,
      item: TooltipItemSpec.mapper((context, view, element, tooltip) {
        final leaf = element as LeafElement;
        final row = leaf.datum.origin as _Row;
        final value =
            (leaf.datum.rowDimData(Dim.y1) as num) - (leaf.datum.rowDimData(Dim.y0) as num);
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

String? _yearLabel(Object? value) => value is num ? value.toStringAsFixed(0) : null;

String _formatValue(num value) => value.toStringAsFixed(3).replaceFirst(RegExp(r'\.?0+$'), '');

class _PointDrag extends Interaction {
  _PointDrag(this.data, this.plot, this.handles) : super(events: const [TriggerEvent.point]);

  final ConstDataProvider<_Row> data;
  final Mark<_Row> plot;
  final PointMark<_Row> handles;
  String _activeSeries = 'type2';
  ({int pointer, Offset start, Offset units, int year, String series, List<_Row> rows})? _drag;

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
        if (group?.series.value case final String series) _selectSeries(series);
      }
      c.controller.mouseCursorObs.value = hit == null
          ? MouseCursor.defer
          : SystemMouseCursors.resizeUpDown;
    } else if (event.buttons & kPrimaryButton != 0 && hit != null) {
      final row = hit.datum.origin as _Row;

      final scale = c.scaleManager.getBy(view.yBinding!);
      final height = view.coord.windowBox.height;
      if (scale is! ContinuousScale || height <= 0) return;
      final units = Offset(
        0,
        -(ScaleAdapter.domainMax(scale) - ScaleAdapter.domainMin(scale)) / height,
      );
      _selectSeries(row.series);
      _drag = (
        pointer: event.pointer,
        start: position,
        units: units,
        year: row.year,
        series: row.series,
        rows: data.value.where((candidate) => candidate.year == row.year).toList(),
      );
      c.controller.mouseCursorObs.value = SystemMouseCursors.resizeUpDown;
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
        (year: row.year, series: row.series, value: row.value, active: row.series == series),
    ]);
  }

  void _move(
    ({int pointer, Offset start, Offset units, int year, String series, List<_Row> rows}) drag,
    double change, {
    required bool cancel,
  }) {
    final range = drag.rows;
    final original = range.firstWhere((row) => row.series == drag.series).value;
    final total = range.fold(0.0, (sum, row) => sum + row.value);
    final share = cancel ? original / total : (original / total + change).clamp(0.01, 0.99);
    final next = share * total;
    final remainder = (total - next) / (total - original);
    final bySeries = {for (final row in range) row.series: row.value};
    // 分配同一年的剩余占比，百分比堆叠始终填满绘图区。
    data.setData([
      for (final row in data.value)
        if (row.year == drag.year)
          (
            year: row.year,
            series: row.series,
            value: row.series == drag.series ? next : bySeries[row.series]! * remainder,
            active: row.active,
          )
        else
          row,
    ]);
  }
}

class _YearTicks implements TickMethod {
  const _YearTicks();

  @override
  List<num> ticks(num start, num stop, [int? count, TickOption? options]) => [
    for (var year = start.ceil(); year <= stop; year++) year,
  ];
}
