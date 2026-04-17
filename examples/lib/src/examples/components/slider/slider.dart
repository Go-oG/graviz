import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../data/asset_data_provider.dart';
import '../../../model/base.dart';
import '../../source_code.g.dart';

final sliderExample = ExampleItem(
  '双向缩略轴',
  'assets/previews/components/slider/slider.gif',
  sourceCode: exampleSources['components/slider/slider.dart']!,
  option: _buildChart(),
);

ChartOption _buildChart() {
  final data = AssetDataProvider(
    asset: 'assets/data/alipay/551d80c6-a6be-4f3c-a82a-abd739e12977.csv',
  );
  return ChartOption(
    padding: const EdgeInsets.fromLTRB(16, 24, 24, 14),
    coord: [
      Cartesian(
        axisStyles: const [
          AxisSpec.ofX(tick: null, label: AxisLabel(formatter: _dateTick, interval: 0)),
          AxisSpec.ofY(splitLine: SplitLine(dash: [3, 4])),
        ],
        sliders: [
          const SliderSpec.x(
            initValue: [0, 1],
            trackSize: Num.fixed(20),
            padding: Num.zero,
            handle: _LabeledHandle(horizontal: true),
            selection: _selection,
          ),
          const SliderSpec.y(
            align: Align.start,
            handle: _LabeledHandle(horizontal: false),
            selection: _selection,
            initValue: [0, 1],
            trackSize: Num.fixed(20),
            padding: Num.zero,
          ),
        ],
      ),
    ],
    marks: [
      LineMark<Map<String, Object?>>(
        dataProvider: data,
        animation: AnimationSpec.none,
        encoders: [
          Encoder.of(
            dim: Dim.x,
            fieldName: 'date',
            accessor: (row, _) => row['date'],
            scale: const ScaleSpec(timeUnit: TimeUnit.day),
          ),
          yField('close', scale: const ScaleSpec(start0: false, nice: false, splitCount: 11)),
          Encoder.valueOf(
            dim: Dim.style,
            value: const PaintStyle.stroke(strokeColor: Color(0xFF6488C4), strokeWidth: 1.1),
          ),
        ],
      ),
    ],
    interactions: const [],
  );
}

const _selection = DefaultSliderSelection(
  selectionStyle: PaintStyle.fill(fillColor: Color(0xFFDFE4F7)),
);

class _LabeledHandle extends DefaultSliderHandle {
  const _LabeledHandle({required this.horizontal})
    : super(
        handleSize: 14,
        handleStyle: const PaintStyle(
          fillColor: Color(0xFFF9F9F9),
          strokeColor: Color(0xFFB8BDC7),
          strokeWidth: 1,
        ),
      );

  final bool horizontal;

  @override
  void draw(Canvas2 canvas, SliderBuildContext context, SliderPart part) {
    super.draw(canvas, context, part);
    final first = part == SliderPart.startHandle;
    final fraction = first ? context.state.range.start.value : context.state.range.end.value;
    final String label;
    if (horizontal) {
      final start = DateTime(2007, 4, 23);
      final end = DateTime(2012, 5, 1);
      final date = start.add(Duration(days: (end.difference(start).inDays * fraction).round()));
      label = '${date.year}/${date.month}/${date.day}';
    } else {
      label = (636.23 - (636.23 - 78.2) * fraction)
          .toStringAsFixed(2)
          .replaceFirst(RegExp(r'0$'), '');
    }
    final rect = context.rectOf(part);
    final text = TextPainter(
      text: TextSpan(
        text: label,
        style: const TextStyle(color: Color(0xFF6D747D), fontSize: 12),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final offset = horizontal
        ? Offset(
            first ? rect.right + 4 : rect.left - text.width - 4,
            rect.center.dy - text.height / 2,
          )
        : Offset(rect.center.dx - text.width / 2, first ? rect.top - text.height : rect.bottom);
    text.paint(canvas.canvas, offset);
    text.dispose();
  }
}

String? _dateTick(Object? value) {
  if (value is! DateTime || value.day != 1) return '';
  return switch (value.month) {
    1 => '${value.year}',
    4 => 'April',
    7 => 'July',
    10 => 'October',
    _ => '',
  };
}
