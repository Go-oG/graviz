import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart' hide Align;
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final barNormalizeYElementPointMoveExample = ExampleItem.of(
  '条形图-百分比堆叠-数形交互',
  'assets/previews/interaction/data/bar_normalize_y_element_point_move.gif',
  sourceCode: exampleSources['interaction/data/bar_normalize_y_element_point_move.dart']!,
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

typedef _Row = ({String month, String city, double value, bool active});

const _colors = {'London': Color(0xFF368AFF), 'Berlin': Color(0xFF44CCCD)};
const _axisText = LabelStyle(
  textStyle: TextStyle(color: Color(0xFF969696), fontSize: 12, fontFamily: 'NotoSansSC'),
);
const _axisTitle = LabelStyle(
  textStyle: TextStyle(color: Color(0xFF25282C), fontSize: 12, fontFamily: 'NotoSansSC'),
);

ChartOption _buildChart() {
  const months = ['Jan.', 'Feb.', 'Mar.', 'Apr.', 'May', 'Jun.', 'Jul.', 'Aug.'];
  const rainfall = {
    'London': [18.9, 28.8, 39.3, 81.4, 47.0, 20.3, 24.0, 35.6],
    'Berlin': [12.4, 23.2, 34.5, 99.7, 52.6, 35.5, 37.4, 42.4],
  };
  final data = ConstDataProvider<_Row>([
    for (final entry in rainfall.entries)
      for (var i = 0; i < months.length; i++)
        (
          month: months[i],
          city: entry.key,
          value: entry.value[i],
          active: entry.key == 'London' && months[i] == 'Jun.',
        ),
  ], idGetter: (row) => '${row.city}:${row.month}');
  final x = Encoder<_Row>.of(
    dim: Dim.x,
    fieldName: '月份',
    accessor: (row, _) => row.month,
    scale: const ScaleSpec(
      domains: ['May', 'Mar.', 'Jun.', 'Jul.', 'Jan.', 'Feb.', 'Aug.', 'Apr.'],
      innerPadding: 0.1,
    ),
  );
  final y = Encoder<_Row>.of(
    dim: Dim.y,
    fieldName: '月均降雨量',
    accessor: (row, _) => row.value,
    scale: const ScaleSpec(domains: [0, 1], interval: 0.2, nice: false),
  );
  const transforms = [StackMarkTransform(), NormalizeMarkTransform()];
  final intervals = IntervalMark<_Row>(
    dataProvider: data,
    animation: AnimationSpec.none,
    transforms: transforms,
    stateResolver: (states) => states?.contains(NodeState.active) == true
        ? const ColorMatrixFilter(ColorFilter.mode(Color(0x32FFFFFF), BlendMode.srcATop))
        : null,
    encoders: [
      x,
      y,
      Encoder.of(
        dim: Dim.style,
        fieldName: '城市',
        accessor: (row, _) => row.city,
        scale: ScaleSpec(ranges: _colors.values.toList()),
      ),
    ],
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
          fillColor: _colors[row.city],
          strokeColor: const Color(0xE6FFFFFF),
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
    marks: [intervals, handles],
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
        transposed: true,
        axisStyles: const [
          AxisSpec.ofX(
            title: AxisTitle.ofY('月份', align: Align.center, labelStyle: _axisTitle),
            label: AxisLabel(padding: 4, style: _axisText),
            tick: AxisTick(inside: false, tick: MainTick(length: 4)),
          ),
          AxisSpec.ofY(
            title: AxisTitle('月均降雨量', align: Align.center, labelStyle: _axisTitle),
            label: AxisLabel(padding: 4, style: _axisText),
            tick: AxisTick(inside: false, tick: MainTick(length: 4)),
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
      minWidth: 106,
      transitionDuration: Duration.zero,
      item: TooltipItemSpec.mapper((context, view, element, tooltip) {
        final leaf = element as LeafElement;
        final row = leaf.datum.origin as _Row;
        final value =
            (leaf.datum.rowDimData(Dim.y1) as num) - (leaf.datum.rowDimData(Dim.y0) as num);
        return TooltipItem(
          element: leaf,
          markIndex: leaf.datum.markIndex,
          title: '月均降雨量',
          value: value,
          desc: value.toStringAsFixed(3).replaceFirst(RegExp(r'\.?0+$'), ''),
          titleStyle: _axisTitle.textStyle,
          descStyle: tooltip.getItemDescStyle(context),
          shape: ShapeSpec.circle,
          style: PaintStyle.fill(fillColor: _colors[row.city]),
        );
      }),
    ),
    interactions: [
      _RainfallDrag(data, intervals, handles),
      ElementHighlight(),
      TooltipInteraction(filter: (item) => identical(item.mark, intervals)),
    ],
  );
}

class _RainfallDrag extends Interaction {
  _RainfallDrag(this.data, this.intervals, this.handles)
    : super(events: const [TriggerEvent.point]);

  final ConstDataProvider<_Row> data;
  final IntervalMark<_Row> intervals;
  final PointMark<_Row> handles;
  ({
    int pointer,
    int index,
    int otherIndex,
    double otherValue,
    double start,
    double value,
    double unitsPerPixel,
  })?
  _drag;

  @override
  void onPoint(Context c, PointerEvent event) {
    final drag = _drag;
    if (drag != null) {
      if (drag.pointer != event.pointer) return;
      if (event is PointerMoveEvent || event is PointerUpEvent || event is PointerCancelEvent) {
        final change = (event.localPosition.dx - drag.start) * drag.unitsPerPixel;
        _move(drag, change, cancel: event is PointerCancelEvent);
        if (event is! PointerMoveEvent) {
          _drag = null;
          c.controller.mouseCursorObs.value = MouseCursor.defer;
        }
      }
      return;
    }
    if (event is PointerExitEvent) {
      c.controller.mouseCursorObs.value = MouseCursor.defer;
      return;
    }
    if (event is! PointerHoverEvent && event is! PointerDownEvent) return;

    final view = c.viewManager.markViewMap[intervals];
    if (view == null || !view.hasSize || view.yBinding == null) return;
    final pointView = c.viewManager.markViewMap[handles];
    final position = event.localPosition;
    final point = pointView == null ? null : _activePointAt(pointView, position);
    final hit =
        point ??
        view
            .hitTestElements(view.globalToLocal(position, includeScroll: true))
            .whereType<LeafElement>()
            .firstOrNull;
    c.controller.mouseCursorObs.value = hit == null
        ? MouseCursor.defer
        : SystemMouseCursors.resizeLeftRight;
    if (hit == null) return;

    final row = hit.datum.origin as _Row;
    final index = data.value.indexWhere((item) => item.month == row.month && item.city == row.city);
    if (index < 0) return;
    _select(index);
    if (event is! PointerDownEvent || event.buttons & kPrimaryButton == 0) return;

    final scale = c.scaleManager.getBy(view.yBinding!);
    final extent = view.coord.windowBox.width;
    if (scale is! ContinuousScale || extent <= 0) return;
    final otherIndex = data.value.indexWhere(
      (item) => item.month == row.month && item.city != row.city,
    );
    _drag = (
      pointer: event.pointer,
      index: index,
      start: position.dx,
      value: data[index].value,
      otherIndex: otherIndex,
      otherValue: data[otherIndex].value,
      unitsPerPixel: (ScaleAdapter.domainMax(scale) - ScaleAdapter.domainMin(scale)) / extent,
    );
  }

  LeafElement? _activePointAt(MarkView view, Offset position) {
    final local = view.globalToLocal(position, includeScroll: true);
    for (final point in view.getAllElements().whereType<LeafElement>()) {
      final row = point.datum.origin as _Row;
      if (row.active && (local - point.boundary.boxCenter).distance <= 9) return point;
    }
    return null;
  }

  void _select(int index) {
    if (data[index].active) return;
    data.setData([
      for (final (i, row) in data.value.indexed)
        (month: row.month, city: row.city, value: row.value, active: i == index),
    ]);
  }

  void _move(
    ({
      int pointer,
      int index,
      int otherIndex,
      double otherValue,
      double start,
      double value,
      double unitsPerPixel,
    })
    drag,
    double change, {
    required bool cancel,
  }) {
    final total = drag.value + drag.otherValue;
    final share = (drag.value / total + change).clamp(0.01, 0.99);
    // 同月两段共享 100%，拖动选中段时同步更新另一段。
    final next = cancel ? drag.value : share * total;
    _writeValue(drag.index, next);
    _writeValue(drag.otherIndex, cancel ? drag.otherValue : total - next);
  }

  void _writeValue(int index, double value) {
    final row = data[index];
    if (value == row.value) return;
    data.setAt(index, (month: row.month, city: row.city, value: value, active: row.active));
  }
}
