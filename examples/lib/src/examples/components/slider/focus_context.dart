import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../data/asset_data_provider.dart';
import '../../../model/base.dart';
import '../../source_code.g.dart';

final focusContextExample = ExampleItem(
  '带概览的缩略轴',
  'assets/previews/components/slider/focus_context.gif',
  sourceCode: exampleSources['components/slider/focus_context.dart']!,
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
          AxisSpec.ofY(
            title: AxisTitle.ofY("close"),
            splitLine: SplitLine(dash: [3, 4]),
          ),
        ],
        sliders: [
          SliderSpec.x(
            initValue: const [0, 1],
            viewSize: const Num.fixed(56),
            trackSize: const Num.fixed(56),
            padding: Num.zero,
            offset: 18,
            track: _Overview(data),
            selection: _Overview(data, selected: true),
            handle: const DefaultSliderHandle(
              handleSize: 8,
              handleStyle: PaintStyle(
                fillColor: Color(0xEFFFFFFF),
                strokeColor: Color(0xFFD2D7DF),
                strokeWidth: 1,
              ),
            ),
          ),
        ],
      ),
    ],
    marks: [
      AreaMark<Map<String, Object?>>(
        dataProvider: data,
        animation: AnimationSpec.none,
        encoders: [
          Encoder.of(
            dim: Dim.x,
            fieldName: 'date',
            accessor: (row, _) => row['date'],
            scale: const ScaleSpec(timeUnit: TimeUnit.day),
          ),
          yField('close', scale: const ScaleSpec(start0: true, nice: false, splitCount: 6)),
          Encoder.valueOf(
            dim: Dim.style,
            value: const PaintStyle.fill(fillColor: Color(0xFF3D91F7)),
          ),
        ],
      ),
    ],
    interactions: const [],
  );
}

// 缩略图始终读取完整数据，选框仅改变上方面积图的 X 轴视口。
class _Overview implements SliderTrack, SliderSelection {
  const _Overview(this.data, {this.selected = false});

  final DataProvider<Map<String, Object?>> data;
  final bool selected;

  @override
  void draw(Canvas2 canvas, SliderBuildContext context) {
    final bounds = context.trackRect;
    final rows = data.value;
    if (bounds.isEmpty || rows.length < 2) return;
    final start = rows.first['date'] as DateTime;
    final end = rows.last['date'] as DateTime;
    final span = end.difference(start).inDays;
    final path = Path()..moveTo(bounds.left, bounds.bottom);
    final step = (rows.length / bounds.width).ceil().clamp(1, rows.length);
    for (var i = 0; i < rows.length; i += step) {
      final row = rows[i];
      final t = (row['date'] as DateTime).difference(start).inDays / span;
      final close = (row['close'] as num).toDouble();
      path.lineTo(bounds.left + t * bounds.width, bounds.bottom - close / 660 * bounds.height);
    }
    path
      ..lineTo(bounds.right, bounds.bottom)
      ..close();
    canvas.save();
    if (selected) {
      canvas.clipRect(context.selectionRect);
      if (context.selectionRect.width < bounds.width - 1) {
        canvas.drawRect(bounds, Paint()..color = const Color(0x22777777));
      }
    }
    canvas.drawPath(
      path,
      Paint()..color = selected ? const Color(0xFF368AF4) : const Color(0xFF9AC9FF),
    );
    canvas.restore();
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
