import 'dart:ui';

import 'package:graviz/graviz.dart';

import '../../../data/common.dart';
import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart';

final lineAreaClipPathExample = ExampleItem(
  '面积标注折线图',
  'assets/previews/charts/line/line_area_clip_path.png',
  sourceCode: exampleSources['charts/line/line_area_clip_path.dart']!,
  option: _buildAreaMarkLine(),
);

const _xScale = ScaleSpec(nice: false, tickMethod: LineIntervalTicks(30));
const _yScale = ScaleSpec(nice: false, tickMethod: LineIntervalTicks(10));
const _outside = Color(0xFFF6A408);

// 原始时间戳以 UTC+8 显示，与参考图使用同一时区
num _minuteOfDay(Map<String, Object> row) =>
    ((row['timestamp'] as int) ~/ Duration.millisecondsPerMinute + 8 * 60) % (24 * 60);

ChartOption _buildAreaMarkLine() {
  final data = CommonDatas.data11;
  final segments = <StepSegment>[];
  for (var i = 1; i < data.length; i++) {
    final before = data[i - 1];
    final after = data[i];
    final x0 = _minuteOfDay(before);
    final x1 = _minuteOfDay(after);
    final y0 = before['value'] as num;
    final y1 = after['value'] as num;
    final lower = after['lowerValue'] as num;
    final upper = after['upperValue'] as num;
    final cuts = [0.0, 1.0];

    // 在面积边界与水平阶梯的交点处切分
    for (final field in ['lowerValue', 'upperValue']) {
      final start = before[field] as num;
      final end = after[field] as num;
      if (start == end) continue;
      final t = (y0 - start) / (end - start);
      if (t > 0 && t < 1) cuts.add(t);
    }
    cuts.sort();
    for (var j = 1; j < cuts.length; j++) {
      final start = cuts[j - 1];
      final end = cuts[j];
      final mid = (start + end) / 2;
      final lowerAtMid = lerpDouble(before['lowerValue'] as num, lower, mid)!;
      final upperAtMid = lerpDouble(before['upperValue'] as num, upper, mid)!;
      segments.add((
        x: [lerpDouble(x0, x1, start)!, lerpDouble(x0, x1, end)!],
        y: [y0, y0],
        style: y0 < lowerAtMid || y0 > upperAtMid ? _outside : lineBlue,
      ));
    }

    // 在阶梯跳变处按上下限切分竖线
    final lo = y0 <= y1 ? y0 : y1;
    final hi = y0 <= y1 ? y1 : y0;
    final heights = [lo, if (lower > lo && lower < hi) lower, if (upper > lo && upper < hi) upper, hi];
    for (var j = 1; j < heights.length; j++) {
      final start = heights[j - 1];
      final end = heights[j];
      if (start == end) continue;
      final mid = (start + end) / 2;
      segments.add((x: [x1, x1], y: [start, end], style: mid < lower || mid > upper ? _outside : lineBlue));
    }
  }

  return ChartOption(
    padding: linePadding,
    theme: lineTheme,
    coord: [lineAxes('timestamp', 'value', xFormat: _clockLabel, xGrid: true)],
    marks: [
      AreaMark<Map<String, Object>>(
        encoders: [
          Encoder.of(dim: Dim.x, accessor: (row, _) => _minuteOfDay(row), scale: _xScale),
          Encoder.of(dim: Dim.y, accessor: (row, _) => [row['lowerValue'], row['upperValue']], scale: _yScale),
          Encoder.valueOf(
            dim: Dim.style,
            value: const PaintStyle.fill(fillColor: Color(0x5585C5A6)),
          ),
        ],
        dataProvider: ConstDataProvider(data),
      ),
      stepSegments(segments, xScale: _xScale, yScale: _yScale),
    ],
  );
}

String _clockLabel(Object? value) {
  final minutes = (value as num).round();
  return '${(minutes ~/ 60).toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')}';
}
