import 'package:graviz/graviz.dart' hide Align, Stack;
import 'package:material_ui/material_ui.dart';

class ContinuousLegendView extends StatelessWidget {
  final ContinuousLegendItem item;
  final ContinuousLegendSpec spec;
  final AxisDir direction;
  final LabelStyle fallbackLabelStyle;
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
    final min = item.min;
    final max = item.max;
    if (direction == AxisDir.horizontal &&
        min is num &&
        max is num &&
        min.isFinite &&
        max.isFinite &&
        min < max &&
        (spec.ticks.isNotEmpty || onRangeChanged != null)) {
      return _NumericLegend(
        key: ValueKey((item.dim, min, max, onRangeChanged != null)),
        item: item,
        spec: spec,
        style: style,
        min: min.toDouble(),
        max: max.toDouble(),
        onRangeChanged: onRangeChanged,
      );
    }

    final children = [
      _legendLabel(item.minLabel, style),
      SizedBox(
        key: const ValueKey('graviz-continuous-legend-gradient'),
        width: spec.size.width,
        height: spec.size.height,
        child: DecoratedBox(decoration: BoxDecoration(gradient: item.gradient)),
      ),
      _legendLabel(item.maxLabel, style),
    ];

    if (direction == AxisDir.horizontal) {
      return Row(mainAxisSize: MainAxisSize.min, children: children);
    }
    return Column(mainAxisSize: MainAxisSize.min, children: children);
  }
}

class _NumericLegend extends StatefulWidget {
  final ContinuousLegendItem item;
  final ContinuousLegendSpec spec;
  final LabelStyle style;
  final double min;
  final double max;
  final ValueChanged<RangeValues>? onRangeChanged;

  const _NumericLegend({
    super.key,
    required this.item,
    required this.spec,
    required this.style,
    required this.min,
    required this.max,
    required this.onRangeChanged,
  });

  @override
  State<_NumericLegend> createState() => _NumericLegendState();
}

class _NumericLegendState extends State<_NumericLegend> {
  late final ValueNotifier<RangeValues> _valuesObs = ValueNotifier(RangeValues(widget.min, widget.max));
  late List<num> _ticks = _filterTicks();

  List<num> _filterTicks() {
    return widget.spec.ticks
        .where((tick) => tick.isFinite && tick >= widget.min && tick <= widget.max)
        .toList(growable: false);
  }

  @override
  void didUpdateWidget(covariant _NumericLegend oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.spec.ticks != widget.spec.ticks ||
        oldWidget.min != widget.min ||
        oldWidget.max != widget.max) {
      _ticks = _filterTicks();
    }
    if (oldWidget.min != widget.min || oldWidget.max != widget.max) {
      _valuesObs.value = RangeValues(widget.min, widget.max);
    }
  }

  @override
  void dispose() {
    _valuesObs.dispose();
    super.dispose();
  }

  double _position(num value) =>
      (value - widget.min) / (widget.max - widget.min);

  @override
  Widget build(BuildContext context) {
    final spec = widget.spec;
    final item = widget.item;
    final ticks = _ticks;
    final filterable = widget.onRangeChanged != null;
    final thumbHeight = spec.size.height + 8;
    return SizedBox(
      width: spec.size.width,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: filterable ? thumbHeight + 4 : spec.size.height,
            child: Stack(
              alignment: Alignment.center,
              children: [
                SizedBox(
                  key: const ValueKey('graviz-continuous-legend-gradient'),
                  width: double.infinity,
                  height: spec.size.height,
                  child: DecoratedBox(
                    decoration: BoxDecoration(gradient: item.gradient),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        for (final tick in ticks)
                          Align(
                            alignment: Alignment(_position(tick) * 2 - 1, 0),
                            child: SizedBox(
                              width: 1,
                              height: spec.size.height,
                              child: const ColoredBox(color: Color(0x50727B84)),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                if (filterable)
                  Positioned.fill(
                    child: SliderTheme(
                      data: SliderTheme.of(context).copyWith(
                        trackHeight: spec.size.height,
                        activeTrackColor: const Color(0x00000000),
                        inactiveTrackColor: const Color(0xBFFFFFFF),
                        rangeTrackShape:
                            const RectangularRangeSliderTrackShape(),
                        rangeThumbShape: const HandleRangeSliderThumbShape(),
                        thumbSize: WidgetStatePropertyAll(Size(5, thumbHeight)),
                        thumbColor: const Color(0xFF8C949D),
                        overlayShape: SliderComponentShape.noOverlay,
                      ),
                      child: ValueListenableBuilder<RangeValues>(
                        valueListenable: _valuesObs,
                        builder: (context, values, _) => RangeSlider(
                          min: widget.min,
                          max: widget.max,
                          values: values,
                          padding: EdgeInsets.zero,
                          onChanged: (next) => _valuesObs.value = next,
                          onChangeEnd: widget.onRangeChanged,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (ticks.isEmpty)
            Row(
              mainAxisSize: MainAxisSize.max,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _legendLabel(item.minLabel, widget.style),
                _legendLabel(item.maxLabel, widget.style),
              ],
            )
          else
            Stack(
              children: [
                for (final tick in ticks)
                  Align(
                    alignment: Alignment(_position(tick) * 2 - 1, 0),
                    child: _legendLabel(
                      spec.formatter?.call(tick) ?? tick.toString(),
                      widget.style,
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

Widget _legendLabel(String text, LabelStyle style) {
  if (!style.show || text.isEmpty) {
    return const SizedBox.shrink();
  }
  Widget child = Text(
    text,
    style: style.textStyle,
    maxLines: style.maxLines,
    overflow: style.overFlow,
    textAlign: style.textAlign,
    textScaler: style.textScale != 1 ? TextScaler.linear(style.textScale) : null,
  );
  if (style.decoration != null) {
    child = DecoratedBox(decoration: style.decoration!, child: child);
  }
  return child;
}
