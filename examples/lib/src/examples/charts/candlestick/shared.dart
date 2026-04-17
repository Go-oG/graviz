import 'dart:math';

import 'package:examples/src/data/asset_data_provider.dart';
import 'package:material_ui/material_ui.dart' hide Animation, Tooltip;
import 'package:graviz/graviz.dart';

BoxMark<Map<String, Object?>> candlestickMark(
  DataProvider<Map<String, Object?>> dataProvider, {
  required String xField,
  required String openField,
  required String highField,
  required String lowField,
  required String closeField,
  String? trendField,
}) {
  return BoxMark<Map<String, Object?>>(
    encoders: [
      Encoder.of(
        dim: Dim.x,
        fieldName: xField,
        accessor: (e, _) => e[xField],
        scale: const ScaleSpec(innerPadding: 0.35, outerPadding: 0.05),
      ),
      Encoder.of(
        dim: Dim.y,
        fieldName: '',
        accessor: (e, _) =>
            _candlestickValues(e[lowField], e[openField], e[closeField], e[highField]),
        scale: const ScaleSpec(start0: false),
      ),
      Encoder.of(
        dim: Dim.style,
        fieldName: trendField ?? '',
        accessor: (e, _) {
          final trend = trendField == null ? _trend(e[openField], e[closeField]) : e[trendField];
          return _stockStyle(trend);
        },
      ),
    ],
    dataProvider: dataProvider,
    boxType: BoxType.candlestick,
  );
}

Cartesian stockCoord() {
  return Cartesian(
    axisStyles: [
      AxisSpec.ofX(
        label: AxisLabel(interval: 3, rotate: Angle.degrees(45), padding: 4),
        tick: const AxisTick(inside: false),
      ),
      const AxisSpec.ofY(title: null),
    ],
  );
}

DataProvider<Map<String, Object?>> stockDataProvider(String url, {required String dateField}) {
  return AssetDataProvider(
    asset: url,
    transform: [
      SortTransform<Map<String, Object?>>(
        (a, b) => _dateOf(a[dateField]).compareTo(_dateOf(b[dateField])),
      ),
      MapTransform((row) {
        row[dateField] = _dateLabel(row[dateField]);
        if (dateField != 'date') {
          row['date'] = row[dateField];
        }
        return row;
      }),
    ],
  );
}

String _trend(Object? open, Object? close) {
  final start = _numOf(open);
  final end = _numOf(close);
  if (start == null || end == null || start == end) {
    return 'flat';
  }
  return end > start ? 'up' : 'down';
}

PaintStyle _stockStyle(Object? trend) {
  if (trend == 'up' || trend == '上涨') {
    return const PaintStyle(strokeColor: Color(0xffe41a1c), fillColor: Color(0xffe41a1c));
  }
  if (trend == 'down' || trend == '下跌') {
    return const PaintStyle(strokeColor: Color(0xff4daf4a), fillColor: Color(0xff4daf4a));
  }
  return const PaintStyle(strokeColor: Color(0xff999999), fillColor: Color(0xff999999));
}

List<num?> _candlestickValues(Object? low, Object? open, Object? close, Object? high) {
  final start = _numOf(open);
  final end = _numOf(close);
  final bodyLow = start == null || end == null ? start : min(start, end);
  final bodyHigh = start == null || end == null ? end : max(start, end);
  return [_numOf(low), bodyLow, bodyHigh, _numOf(high)];
}

num? _numOf(Object? value) {
  return value is num ? value : num.tryParse(value.toString());
}

DateTime _dateOf(Object? value) {
  if (value is DateTime) {
    return value;
  }
  if (value is num) {
    return DateTime.fromMillisecondsSinceEpoch(value.toInt());
  }
  return DateTime.tryParse(value.toString()) ?? DateTime.fromMillisecondsSinceEpoch(0);
}

String _dateLabel(Object? value) {
  final date = _dateOf(value);
  final month = date.month.toString().padLeft(2, '0');
  final day = date.day.toString().padLeft(2, '0');
  return '${date.year}-$month-$day';
}
