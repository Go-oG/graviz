import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart' hide Align;
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final pieElementPointMoveExample = ExampleItem.of(
  '饼图-数形交互',
  'assets/previews/interaction/data/pie_element_point_move.gif',
  sourceCode: exampleSources['interaction/data/pie_element_point_move.dart']!,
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

typedef _Slice = ({String name, double share, bool active});

const _colors = {
  '事例一': Color(0xFF368AFF),
  '事例二': Color(0xFF44CCCD),
  '事例三': Color(0xFFF39260),
  '事例四': Color(0xFFD985F8),
  '事例五': Color(0xFF806DF9),
};

ChartOption _buildChart() {
  final data = ConstDataProvider<_Slice>(const [
    (name: '事例一', share: 40, active: false),
    (name: '事例二', share: 21, active: true),
    (name: '事例三', share: 17, active: false),
    (name: '事例四', share: 13, active: false),
    (name: '事例五', share: 9, active: false),
  ], idGetter: (slice) => slice.name);
  final angle = Encoder<_Slice>.of(
    dim: Dim.y,
    fieldName: '占比',
    accessor: (row, _) => row.share,
    scale: const ScaleSpec(domains: [0, 100], nice: false),
  );
  const stack = [StackMarkTransform(groupBy: [])];
  final slices = IntervalMark<_Slice>(
    dataProvider: data,
    animation: AnimationSpec.none,
    transforms: stack,
    stateResolver: (states) => states?.contains(NodeState.active) == true
        ? const ColorMatrixFilter(ColorFilter.mode(Color(0x32FFFFFF), BlendMode.srcATop))
        : null,
    encoders: [
      angle,
      Encoder.of(
        dim: Dim.style,
        fieldName: '事例',
        accessor: (row, _) => row.name,
        scale: ScaleSpec(ranges: _colors.values.toList()),
      ),
    ],
  );
  final handles = PointMark<_Slice>(
    dataProvider: data,
    animation: AnimationSpec.none,
    transforms: stack,
    clip: false,
    tileCache: false,
    encoders: [
      angle,
      Encoder.valueOf(
        dim: Dim.x,
        value: 1,
        scale: const ScaleSpec(domains: [0, 1], nice: false),
      ),
      Encoder.of(
        dim: Dim.style,
        accessor: (row, _) => PaintStyle(
          fillColor: _colors[row.name],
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
    marks: [slices, handles],
    coord: [
      Theta(
        outerRadius: const Num.percent(0.80),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        axisStyles: const [AxisSpec.ofX(enable: false), AxisSpec.ofY(enable: false)],
      ),
    ],
    legend: const Legend(icon: ShapeSpec.rect, margin: EdgeInsets.fromLTRB(15, 14, 12, 5)),
    theme: ChartTheme.light.copyWith(
      legendTextStyle: const LabelStyle(
        textStyle: TextStyle(color: Color(0xFF25282C), fontSize: 12, fontFamily: 'NotoSansSC'),
      ),
    ),
    toolTip: Tooltip(
      minWidth: 106,
      transitionDuration: Duration.zero,
      item: TooltipItemSpec.mapper((context, view, element, tooltip) {
        final leaf = element as LeafElement;
        final row = leaf.datum.origin as _Slice;
        final share = row.share.toStringAsFixed(1).replaceFirst(RegExp(r'\.0$'), '');
        return TooltipItem(
          element: leaf,
          markIndex: leaf.datum.markIndex,
          title: row.name,
          value: row.share,
          desc: '$share%',
          shape: ShapeSpec.circle,
          style: PaintStyle.fill(fillColor: _colors[row.name]),
          titleStyle: context.option.theme.legendTextStyle.textStyle,
          descStyle: tooltip.getItemDescStyle(context),
        );
      }),
    ),
    interactions: [
      _SliceDrag(data, slices, handles),
      ElementHighlight(),
      TooltipInteraction(filter: (item) => identical(item.mark, slices)),
    ],
  );
}

class _SliceDrag extends Interaction {
  _SliceDrag(this.data, this.slices, this.handles) : super(events: const [TriggerEvent.point]);

  final ConstDataProvider<_Slice> data;
  final IntervalMark<_Slice> slices;
  final PointMark<_Slice> handles;
  ({int pointer, int index, Offset center, List<_Slice> original})? _drag;
  double _lastAngle = 0;
  double _angleDelta = 0;

  @override
  void onPoint(Context c, PointerEvent event) {
    final drag = _drag;
    final position = event.localPosition;
    if (drag != null) {
      if (drag.pointer != event.pointer) return;
      if (event is PointerMoveEvent || event is PointerUpEvent) {
        final offset = position - drag.center;
        if (offset.distance > 8) {
          final angle = _turn(offset);
          // 跨越 12 点方向时沿用连续的拖动角度。
          _angleDelta += (angle - _lastAngle + 1.5) % 1 - 0.5;
          _lastAngle = angle;
          _resize(drag.index, drag.original);
        }
      }
      if (event is PointerCancelEvent) data.setData(drag.original);
      if (event is PointerUpEvent || event is PointerCancelEvent) {
        _drag = null;
        c.controller.mouseCursorObs.value = MouseCursor.defer;
      }
      return;
    }
    if (event is PointerExitEvent) {
      c.controller.mouseCursorObs.value = MouseCursor.defer;
      return;
    }
    if (event is! PointerHoverEvent && event is! PointerDownEvent) return;

    final view = c.viewManager.markViewMap[slices];
    final handleView = c.viewManager.markViewMap[handles];
    if (view == null || !view.hasSize || handleView == null) return;
    final local = view.globalToLocal(position, includeScroll: true);
    final leaf =
        _handleAt(handleView, position) ??
        view.hitTestElements(local).whereType<LeafElement>().firstOrNull;
    c.controller.mouseCursorObs.value = leaf == null ? MouseCursor.defer : SystemMouseCursors.move;
    if (leaf == null) return;
    final slice = leaf.datum.origin as _Slice;
    final index = data.value.indexWhere((row) => row.name == slice.name);
    if (index < 0) return;
    // 起始角固定在 12 点方向，最后一块扇区的手柄位于它的起边。
    final boundary = math.min(index, data.length - 2);
    _select(boundary);
    if (event is! PointerDownEvent || event.buttons & kPrimaryButton == 0) return;

    final polar = view.coord as BasicPolarView;
    final center = view.localToGlobal(polar.coordCenter, includeScroll: true);
    _lastAngle = _turn(position - center);
    _angleDelta = 0;
    _drag = (
      pointer: event.pointer,
      index: boundary,
      center: center,
      original: data.value.toList(),
    );
  }

  double _turn(Offset offset) => math.atan2(offset.dx, -offset.dy) / (2 * math.pi);

  LeafElement? _handleAt(MarkView view, Offset position) {
    final local = view.globalToLocal(position, includeScroll: true);
    for (final point in view.getAllElements().whereType<LeafElement>()) {
      final row = point.datum.origin as _Slice;
      if (row.active && (local - point.boundary.boxCenter).distance <= 9) return point;
    }
    return null;
  }

  void _select(int index) {
    if (data[index].active) return;
    data.setData([
      for (final (i, row) in data.value.indexed)
        (name: row.name, share: row.share, active: i == index),
    ]);
  }

  void _resize(int index, List<_Slice> original) {
    final start = original.take(index).fold(0.0, (sum, row) => sum + row.share);
    final end = start + original[index].share;
    final remaining = 100 - end;
    if (remaining <= 1e-9) return;
    final minEnd = start + math.min(original[index].share, 0.1);
    final maxEnd = 100 - math.min(remaining, 0.1);
    final nextEnd = (end + 100 * _angleDelta).clamp(minEnd, maxEnd);
    if ((data[index].share - (nextEnd - start)).abs() < 1e-9) return;
    final ratio = (100 - nextEnd) / remaining;
    // 保留起边之前的扇区，按比例缩放剩余扇区，让整张图始终合计 100%。
    data.setData([
      ...original.take(index),
      (name: original[index].name, share: nextEnd - start, active: true),
      for (final row in original.skip(index + 1))
        (name: row.name, share: row.share * ratio, active: false),
    ]);
  }
}
