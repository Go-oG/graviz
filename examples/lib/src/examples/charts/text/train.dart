import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../data/asset_data_provider.dart';
import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart';

final trainExample = ExampleItem.of(
  '火车调度',
  'assets/previews/charts/text/train.jpg',
  sourceCode: exampleSources['charts/text/train.dart']!,
  builder: (_) => fittedTextChart(const Size(593, 342), _trainChart),
);

const _serviceColors = {'N': Color(0xFF000000), 'L': Color(0xFFCD853F), 'B': Color(0xFFA52A2A)};
const _hourAxisY = 176.0;
const _rowHeight = 33.0;
typedef _Departure = ({String minute, String service, Offset position});

double _hourX(int hour) => 87 + (hour - 5) * 24.85;

LabelStyle _style(Color color) => LabelStyle(
  textStyle: TextStyle(fontFamily: textFont, fontSize: 12, color: color),
);

List<_Departure> _visibleDepartures(List<Map<String, Object?>> rows) {
  final grouped = <(int, bool), List<Map<String, Object?>>>{};
  for (final row in rows) {
    final hour = int.parse(row['hours'] as String);
    final south = row['orientation'] == 'S';
    grouped.putIfAbsent((hour, south), () => []).add(row);
  }

  return [
    for (final MapEntry(key: (hour, south), value: trains) in grouped.entries)
      // 南向从时间行向上排列，北向从时间行向下排列，各显示三行。
      for (final (index, train) in (south ? trains.reversed : trains).take(3).indexed)
        (
          minute: (train['minutes'] as String).padLeft(2, '0'),
          service: train['type'] as String,
          position: Offset(_hourX(hour), _hourAxisY + (south ? -1 : 1) * (index + 1) * _rowHeight),
        ),
  ];
}

final _trainChart = textChart([
  TextMark.of(
    text: 'type',
    x: const Num.fixed(49),
    y: const Num.fixed(31),
    align: Alignment.centerLeft,
    style: const LabelStyle(
      textStyle: TextStyle(
        fontFamily: textFont,
        fontSize: 11,
        color: textInk,
        fontWeight: FontWeight.w700,
      ),
    ),
  ),
  ShapeMark<String>(
    dataProvider: ConstDataProvider(_serviceColors.keys.toList()),
    xFun: (_, index) => Num.fixed(53.0 + index * 28.5),
    yFun: (_, _) => const Num.fixed(51),
    encoders: [
      Encoder.valueOf(dim: Dim.width, value: 8),
      Encoder.valueOf(dim: Dim.height, value: 8),
      Encoder.of(dim: Dim.style, accessor: (service, _) => _serviceColors[service]),
    ],
  ),
  positionedText(
    ConstDataProvider(_serviceColors.keys.toList()),
    text: (service, _) => service,
    position: (_, index) => Offset(65.0 + index * 28.5, 51),
    style: (_, _) => _style(textInk),
  ),
  positionedText(
    ConstDataProvider(List.generate(20, (i) => i + 5)),
    text: (hour, _) => hour < 12 ? '${hour}a' : '${hour - 12}p',
    position: (hour, _) => Offset(_hourX(hour), _hourAxisY),
    style: (_, _) => _style(const Color(0xFF808080)),
  ),
  positionedText(
    ConstDataProvider(const ['South', 'North']),
    text: (direction, _) => direction,
    position: (_, i) => Offset(62, _hourAxisY + (2 * i - 1) * _rowHeight),
    style: (_, _) => _style(textInk),
    align: Alignment.centerRight,
  ),
  positionedText(
    TransformDataProvider<Map<String, Object?>, _Departure>(
      source: AssetDataProvider(asset: 'assets/data/antv/caltrain.json'),
      converter: _visibleDepartures,
    ),
    text: (train, _) => train.minute,
    position: (train, _) => train.position,
    style: (train, _) => _style(_serviceColors[train.service]!),
  ),
]);
