import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:graviz/graviz.dart' hide Align, Stack;
import 'package:material_ui/material_ui.dart';

import 'legend_label.dart';

class ContinuousLegendView extends StatelessWidget {
  final ContinuousLegendItem item;
  final ContinuousLegendSpec spec;
  final AxisDir direction;
  final LabelStyle fallbackLabelStyle;

  /// 单独使用时传入回调即可启用拖动。默认在松手后回调一次
  final ValueChanged<RangeValues>? onRangeChanged;

  const ContinuousLegendView({
    super.key,
    required this.item,
    required this.spec,
    required this.direction,
    required this.fallbackLabelStyle,
    this.onRangeChanged,
  });

  @override
  Widget build(BuildContext context) {
    final style = spec.labelStyle ?? fallbackLabelStyle;
    final size = spec.sizeFor(direction);
    final horizontal = direction == AxisDir.horizontal;
    final min = item.min;
    final max = item.max;
    final interactive = (spec.filterable || onRangeChanged != null) && spec.hasDraggableHandle;
    final numeric =
        min is num &&
        max is num &&
        min.isFinite &&
        max.isFinite &&
        min.toDouble() < max.toDouble() &&
        (max.toDouble() - min.toDouble()).isFinite;
    final ticks = <num, double>{};
    if (numeric) {
      for (final tick in spec.ticks) {
        if (tick.isFinite && min <= tick && tick <= max) {
          ticks[tick] = (tick.toDouble() - min.toDouble()) / (max.toDouble() - min.toDouble());
        }
      }
    }

    final bar = SizedBox(
      key: const ValueKey('graviz-continuous-legend-gradient'),
      width: size.width,
      height: size.height,
      child: DecoratedBox(
        decoration: BoxDecoration(gradient: item.gradient, borderRadius: spec.borderRadius),
        child: ticks.isEmpty || spec.tickWidth == 0
            ? null
            : Stack(
                fit: StackFit.expand,
                children: [
                  for (final position in ticks.values)
                    Align(
                      alignment: _alignment(horizontal, position),
                      child: SizedBox(
                        width: horizontal ? spec.tickWidth : double.infinity,
                        height: horizontal ? double.infinity : spec.tickWidth,
                        child: ColoredBox(color: spec.tickColor),
                      ),
                    ),
                ],
              ),
      ),
    );

    if (ticks.isEmpty && !(numeric && interactive)) {
      return Flex(
        direction: horizontal ? Axis.horizontal : Axis.vertical,
        textDirection: TextDirection.ltr,
        mainAxisSize: MainAxisSize.min,
        spacing: spec.labelGap,
        children: [
          if (style.show && item.minLabel.isNotEmpty) buildLegendLabel(item.minLabel, style),
          Flexible(child: bar),
          if (style.show && item.maxLabel.isNotEmpty) buildLegendLabel(item.maxLabel, style),
        ],
      );
    }

    final labels = !style.show || ticks.isEmpty
        ? null
        : Stack(
            children: [
              for (final tick in ticks.entries)
                Align(
                  alignment: _alignment(horizontal, tick.value),
                  widthFactor: horizontal ? null : 1,
                  heightFactor: horizontal ? 1 : null,
                  child: buildLegendLabel(spec.formatter?.call(tick.key) ?? tick.key.toString(), style),
                ),
            ],
          );
    return _NumericLegend(
      key: ValueKey((item.dim, min, max, interactive)),
      item: item,
      spec: spec,
      style: style,
      horizontal: horizontal,
      size: size,
      bar: bar,
      labels: labels,
      interactive: interactive,
      onRangeChanged: onRangeChanged,
    );
  }
}

Alignment _alignment(bool horizontal, double t) => horizontal ? Alignment(t * 2 - 1, 0) : Alignment(0, t * 2 - 1);

class _NumericLegend extends StatefulWidget {
  final ContinuousLegendItem item;
  final ContinuousLegendSpec spec;
  final LabelStyle style;
  final bool horizontal;
  final Size size;
  final Widget bar;
  final Widget? labels;
  final bool interactive;
  final ValueChanged<RangeValues>? onRangeChanged;

  const _NumericLegend({
    super.key,
    required this.item,
    required this.spec,
    required this.style,
    required this.horizontal,
    required this.size,
    required this.bar,
    required this.labels,
    required this.interactive,
    required this.onRangeChanged,
  });

  @override
  State<_NumericLegend> createState() => _NumericLegendState();
}

class _NumericLegendState extends State<_NumericLegend> {
  late final _min = (widget.item.min as num).toDouble();
  late final _max = (widget.item.max as num).toDouble();
  late RangeValues _committed = RangeValues(_min, _max);
  late RangeValues _values = _committed;
  ({bool start, double offset})? _drag;
  double _dragOrigin = 0;

  bool get _horizontal => widget.horizontal;
  ContinuousLegendSpec get _spec => widget.spec;
  double _along(Size size) => _horizontal ? size.width : size.height;
  double _across(Size size) => _horizontal ? size.height : size.width;
  double _position(double value) => (value - _min) / (_max - _min);

  String _format(double value) {
    if (value == _min) return widget.item.minLabel;
    if (value == _max) return widget.item.maxLabel;
    return _spec.formatter?.call(value) ?? const NumberFormatter(compact: false, grouping: false).format(value);
  }

  void _commit() {
    if (_values == _committed) return;
    _committed = _values;
    widget.onRangeChanged?.call(_values);
  }

  double _target(bool start, double position) {
    final value = lerpDouble(_min, _max, position.clamp(0.0, 1.0))!;
    return start ? math.min(value, _values.end) : math.max(value, _values.start);
  }

  void _move(bool start, double position, {bool dragging = false}) {
    if (!(start ? _spec.startHandle : _spec.endHandle).draggable) return;
    final value = _target(start, position);
    final next = start ? RangeValues(value, _values.end) : RangeValues(_values.start, value);
    if (_values == next) return;
    setState(() => _values = next);
    if (!dragging || _spec.filterOnDrag) _commit();
  }

  bool _nearestIsStart(double position, double delta) {
    // 两端重合时根据拖动方向分开手柄。
    if (_values.start == _values.end && delta != 0) return delta < 0;
    return position < (_position(_values.start) + _position(_values.end)) / 2;
  }

  Widget _rangeLabels() => Flex(
    direction: _horizontal ? Axis.horizontal : Axis.vertical,
    textDirection: TextDirection.ltr,
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      Flexible(child: buildLegendLabel(_format(_values.start), widget.style)),
      Flexible(child: buildLegendLabel(_format(_values.end), widget.style)),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final size = widget.size;
    final defaultHandle = _horizontal ? Size(5, size.height + 8) : Size(size.width + 8, 5);
    final start = _spec.startHandle.size ?? defaultHandle;
    final end = _spec.endHandle.size ?? defaultHandle;
    final inset = widget.interactive ? math.max(_along(start), _along(end)) / 2 : 0.0;
    final length = _along(size) + 2 * inset;
    final thickness = math.max(_across(size), math.max(_across(start), _across(end)));
    return SizedBox(
      width: _horizontal ? length : null,
      height: _horizontal ? null : length,
      child: Flex(
        direction: _horizontal ? Axis.vertical : Axis.horizontal,
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: _spec.labelGap,
        children: [
          if (widget.interactive)
            SizedBox(
              width: _horizontal ? null : math.max(32, thickness + 4),
              height: _horizontal ? math.max(32, thickness + 4) : null,
              child: LayoutBuilder(
                builder: (context, constraints) => _selector(_along(constraints.biggest), inset, start, end),
              ),
            )
          else
            ClipRRect(borderRadius: _spec.borderRadius, child: widget.bar),
          if (widget.style.show) Flexible(child: widget.labels ?? _rangeLabels()),
        ],
      ),
    );
  }

  Widget _selector(double extent, double inset, Size start, Size end) {
    final length = extent - 2 * inset;
    if (length <= 0) return const SizedBox.shrink();
    final from = _position(_values.start);
    final to = _position(_values.end);
    double position(Offset point) => ((_horizontal ? point.dx : point.dy) - inset) / length;
    void begin(DragStartDetails details) {
      _dragOrigin = position(details.localPosition);
      _drag = null;
    }

    void update(DragUpdateDetails details) {
      final current = position(details.localPosition);
      if (_drag == null) {
        final isStart = _nearestIsStart(_dragOrigin, current - _dragOrigin);
        // 从手柄边缘按下时保留抓取偏移，避免开始拖动时手柄跳到指针中心。
        final offset = _dragOrigin - (isStart ? from : to);
        final onHandle = offset.abs() * length <= _along(isStart ? start : end) / 2;
        _drag = (start: isStart, offset: onHandle ? offset : 0.0);
      }
      _move(_drag!.start, current - _drag!.offset, dragging: true);
    }

    void finish(DragEndDetails details) => _commit();
    void cancel() {
      if (mounted && _values != _committed) setState(() => _values = _committed);
    }

    Widget mask(double fraction, double side) => Align(
      alignment: _alignment(_horizontal, side),
      child: FractionallySizedBox(
        widthFactor: _horizontal ? fraction : 1,
        heightFactor: _horizontal ? 1 : fraction,
        child: ColoredBox(color: _spec.inactiveColor),
      ),
    );

    return MouseRegion(
      cursor: _horizontal ? SystemMouseCursors.resizeLeftRight : SystemMouseCursors.resizeUpDown,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        dragStartBehavior: DragStartBehavior.down,
        excludeFromSemantics: true,
        onTapUp: (details) {
          final t = position(details.localPosition);
          _move(_nearestIsStart(t, 0), t);
        },
        onHorizontalDragStart: _horizontal ? begin : null,
        onHorizontalDragUpdate: _horizontal ? update : null,
        onHorizontalDragEnd: _horizontal ? finish : null,
        onHorizontalDragCancel: _horizontal ? cancel : null,
        onVerticalDragStart: _horizontal ? null : begin,
        onVerticalDragUpdate: _horizontal ? null : update,
        onVerticalDragEnd: _horizontal ? null : finish,
        onVerticalDragCancel: _horizontal ? null : cancel,
        child: Stack(
          alignment: Alignment.center,
          children: [
            SizedBox(
              width: _horizontal ? length : widget.size.width,
              height: _horizontal ? widget.size.height : length,
              child: ClipRRect(
                borderRadius: _spec.borderRadius,
                child: Stack(
                  fit: StackFit.expand,
                  children: [widget.bar, if (from > 0) mask(from, 0), if (to < 1) mask(1 - to, 1)],
                ),
              ),
            ),
            _handle(true, start, inset + from * length),
            _handle(false, end, inset + to * length),
          ],
        ),
      ),
    );
  }

  Widget _handle(bool start, Size size, double center) {
    final handle = start ? _spec.startHandle : _spec.endHandle;
    final value = start ? _values.start : _values.end;
    final offset = center - _along(size) / 2;
    final grip = DecoratedBox(decoration: handle.decoration);
    Widget child = grip;
    if (handle.draggable) {
      final up = _position(value) + .05;
      final down = _position(value) - .05;
      void increase() => _move(start, up);
      void decrease() => _move(start, down);
      String accessibleValue(double value) {
        final text = _format(value);
        return text.isEmpty ? value.toString() : text;
      }

      child = Semantics(
        container: true,
        slider: true,
        value: accessibleValue(value),
        increasedValue: accessibleValue(_target(start, up)),
        decreasedValue: accessibleValue(_target(start, down)),
        onIncrease: increase,
        onDecrease: decrease,
        child: CallbackShortcuts(
          bindings: {
            SingleActivator(_horizontal ? LogicalKeyboardKey.arrowRight : LogicalKeyboardKey.arrowDown): increase,
            SingleActivator(_horizontal ? LogicalKeyboardKey.arrowLeft : LogicalKeyboardKey.arrowUp): decrease,
          },
          child: Focus(
            child: Builder(
              builder: (context) => Focus.of(context).hasFocus ? Transform.scale(scale: 1.2, child: grip) : grip,
            ),
          ),
        ),
      );
    }
    return Positioned(
      key: ValueKey(start ? 'graviz-continuous-legend-start' : 'graviz-continuous-legend-end'),
      left: _horizontal ? offset : null,
      top: _horizontal ? null : offset,
      width: size.width,
      height: size.height,
      child: child,
    );
  }
}
