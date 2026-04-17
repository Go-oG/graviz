import 'package:examples/src/data/asset_data_provider.dart';
import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

BoxMark<Map<String, Object?>> boxMark(
  DataProvider<Map<String, Object?>> data, {
  String xField = 'x',
  String yField = 'y',
  String? seriesField,
  ScaleSpec categoryScale = regionScale,
  ScaleSpec valueScale = regionValues,
  ScaleSpec? colors,
  Color color = boxBlue,
  List<MarkTransform>? transforms,
}) {
  return BoxMark<Map<String, Object?>>(
    encoders: [
      ...boxPositions(xField: xField, yField: yField, categoryScale: categoryScale, valueScale: valueScale),
      if (seriesField != null)
        Encoder.of(dim: Dim.series, fieldName: seriesField, accessor: (row, _) => row[seriesField]),
      if (colors != null)
        boxColorEncoder(seriesField ?? xField, colors)
      else
        Encoder.valueOf(dim: Dim.style, value: _boxStyle(color)),
    ],
    dataProvider: data,
    boxType: BoxType.boxplot,
    transforms: transforms,
  );
}

List<Encoder<Map<String, Object?>>> boxPositions({
  String xField = 'x',
  String yField = 'y',
  required ScaleSpec categoryScale,
  required ScaleSpec valueScale,
}) => [
  Encoder.of(dim: Dim.x, fieldName: xField, accessor: (row, _) => row[xField].toString(), scale: categoryScale),
  Encoder.of(dim: Dim.y, fieldName: yField, accessor: (row, _) => row[yField], scale: valueScale),
];

PointMark<Map<String, Object?>> outlierMark(
  DataProvider<Map<String, Object?>> dataProvider, {
  String xField = 'x',
  String yField = 'value',
  String? seriesField,
  required ScaleSpec categoryScale,
  required ScaleSpec valueScale,
  ScaleSpec? colors,
  Color color = boxBlue,
  List<MarkTransform>? transforms,
}) {
  return PointMark<Map<String, Object?>>(
    clip: false,
    encoders: [
      ...boxPositions(xField: xField, yField: yField, categoryScale: categoryScale, valueScale: valueScale),
      if (seriesField != null)
        Encoder.of(dim: Dim.series, fieldName: seriesField, accessor: (row, _) => row[seriesField]),
      Encoder.valueOf(dim: Dim.width, value: 6),
      Encoder.valueOf(dim: Dim.height, value: 6),
      if (colors != null)
        boxColorEncoder(seriesField ?? xField, colors, scaleId: 'outlier-colors')
      else
        Encoder.valueOf(
          dim: Dim.style,
          value: PaintStyle.stroke(strokeColor: color),
        ),
    ],
    dataProvider: dataProvider,
    transforms: transforms,
  );
}

Encoder<Map<String, Object?>> boxColorEncoder(String field, ScaleSpec scale, {String? scaleId}) =>
    Encoder.of(dim: Dim.style, fieldName: field, accessor: (row, _) => row[field], scale: scale, scaleId: scaleId);

ScaleSpec boxColors(List<String> categories, {bool outline = false}) => ScaleSpec(
  domains: categories,
  ranges: [
    for (var i = 0; i < categories.length; i++)
      if (outline) PaintStyle.stroke(strokeColor: _boxPalette[i]) else _boxStyle(_boxPalette[i]),
  ],
);

PaintStyle _boxStyle(Color color) => PaintStyle(strokeColor: boxStroke, fillColor: color);

const boxPadding = EdgeInsets.fromLTRB(26, 30, 34, 33);
const boxBlue = Color(0xFF3589FF);
const boxStroke = Color(0xFF282C33);
const _axisColor = Color(0xFF96999D);
const boxTick = AxisTick(
  inside: false,
  tick: MainTick(length: 4, style: PaintStyle.stroke(strokeColor: _axisColor, strokeWidth: 0.8)),
);
const boxLabel = LabelStyle(
  textStyle: TextStyle(color: _axisColor, fontFamily: 'NotoSansSC', fontSize: 12),
);
const boxTitle = LabelStyle(
  textStyle: TextStyle(color: boxStroke, fontFamily: 'NotoSansSC', fontSize: 12),
);
const _gridStroke = PaintStyle.stroke(strokeColor: Color(0xFFEFF0F2));
const boxGrid = SplitLine(dash: [3, 3], s1: _gridStroke, s2: _gridStroke);

Cartesian boxAxes({required String valueTitle, String? categoryTitle, bool horizontal = false}) => Cartesian(
  transposed: horizontal,
  axisStyles: [
    AxisSpec.ofX(
      enable: categoryTitle != null,
      title: categoryTitle == null
          ? null
          : horizontal
          ? AxisTitle.ofY(categoryTitle, labelStyle: boxTitle)
          : AxisTitle(categoryTitle, align: Align.center, labelStyle: boxTitle),
      tick: boxTick,
      label: const AxisLabel(padding: 4, style: boxLabel),
    ),
    AxisSpec.ofY(
      title: horizontal
          ? AxisTitle(valueTitle, align: Align.center, labelStyle: boxTitle)
          : AxisTitle.ofY(valueTitle, labelStyle: boxTitle),
      tick: boxTick,
      label: AxisLabel(
        padding: 4,
        style: boxLabel,
        formatter: (value) => value is num ? value.toStringAsFixed(0) : null,
      ),
      splitLine: boxGrid,
    ),
  ],
);

Legend boxLegend(List<String> categories) => Legend(
  icon: ShapeSpec.circle,
  hGap: 12,
  margin: const EdgeInsets.only(bottom: 10),
  itemBuilder: DefaultLegendItemBuilder(
    iconStyle: (key, _) {
      final index = categories.indexOf(key.value.toString());
      return PaintStyle.fill(fillColor: index < 0 ? boxBlue : _boxPalette[index]);
    },
  ),
);

final boxTheme = ChartTheme.light.copyWith(legendTextStyle: boxTitle);
const regionScale = ScaleSpec(innerPadding: 0.6, outerPadding: 0.3);
const regionValues = ScaleSpec(domains: [0, 30], interval: 5, nice: false);
const experimentScale = ScaleSpec(innerPadding: 0.1, outerPadding: 0.1);
const speedWithOutliers = ScaleSpec(domains: [615, 1076], start0: false, nice: false, interval: 100);

final regionColors = boxColors([for (final row in regionBoxData) row['x']! as String]);

DataProvider<Map<String, Object?>> boxplotDataProvider({
  String? url,
  AssetDataProvider? source,
  required String xField,
  required String yField,
  String? seriesField,
  bool Function(Map<String, Object?> row)? filter,
  Object? fallbackX,
  bool trimWhiskers = true,
}) {
  final input = source ?? AssetDataProvider(asset: url!);
  return TransformDataProvider<Map<String, Object?>, Map<String, Object?>>(
    source: input,
    converter: (rows) async {
      final grouped = _groupBoxplotRows(
        rows,
        xField: xField,
        yField: yField,
        seriesField: seriesField,
        filter: filter,
        fallbackX: fallbackX,
        trimWhiskers: trimWhiskers,
      );
      return [
        for (final entry in grouped.entries)
          {
            'x': entry.key.x,
            ?seriesField: entry.key.series ?? 'null',
            'value': entry.value.boxValues,
            if (xField != 'x') xField: entry.key.x,
          },
      ];
    },
  );
}

DataProvider<Map<String, Object?>> outlierDataProvider({
  required AssetDataProvider source,
  required String xField,
  required String yField,
  String? seriesField,
  bool Function(Map<String, Object?> row)? filter,
  Object? fallbackX,
}) {
  return TransformDataProvider<Map<String, Object?>, Map<String, Object?>>(
    source: source,
    converter: (rows) async {
      final grouped = _groupBoxplotRows(
        rows,
        xField: xField,
        yField: yField,
        seriesField: seriesField,
        filter: filter,
        fallbackX: fallbackX,
      );
      return [
        for (final entry in grouped.entries)
          for (final value in entry.value.outliers)
            {
              'x': entry.key.x,
              if (xField != 'x') xField: entry.key.x,
              ?seriesField: entry.key.series ?? 'null',
              'value': value,
            },
      ];
    },
  );
}

Map<_BoxGroupKey, _BoxStats> _groupBoxplotRows(
  List<Map<String, Object?>> rows, {
  required String xField,
  required String yField,
  String? seriesField,
  bool Function(Map<String, Object?> row)? filter,
  Object? fallbackX,
  bool trimWhiskers = true,
}) {
  final groups = <_BoxGroupKey, List<num>>{};
  for (final row in rows) {
    if (filter != null && !filter(row)) {
      continue;
    }
    final value = row[yField];
    if (value is! num || !value.isFinite) {
      continue;
    }
    final x = fallbackX ?? row[xField];
    final series = seriesField == null ? null : row[seriesField];
    final key = _BoxGroupKey(x ?? '', series);
    groups.putIfAbsent(key, () => []).add(value);
  }

  return {
    for (final entry in groups.entries)
      if (entry.value.isNotEmpty) entry.key: _BoxStats.from(entry.value, trimWhiskers: trimWhiskers),
  };
}

final class _BoxGroupKey {
  final Object x;
  final Object? series;

  const _BoxGroupKey(this.x, this.series);

  @override
  bool operator ==(Object other) {
    return other is _BoxGroupKey && other.x == x && other.series == series;
  }

  @override
  int get hashCode => Object.hash(x, series);
}

final class _BoxStats {
  final List<num> boxValues;
  final List<num> outliers;

  const _BoxStats(this.boxValues, this.outliers);

  factory _BoxStats.from(List<num> input, {required bool trimWhiskers}) {
    final values = [...input]..sort();
    final q1 = _quantile(values, 0.25);
    final q2 = _quantile(values, 0.5);
    final q3 = _quantile(values, 0.75);
    final iqr = q3 - q1;
    final lower = q1 - iqr * 1.5;
    final upper = q3 + iqr * 1.5;
    final inliers = values.where((value) => value >= lower && value <= upper).toList();
    final whiskers = !trimWhiskers || inliers.isEmpty ? values : inliers;
    final outliers = values.where((value) => value < lower || value > upper).toList();

    return _BoxStats([whiskers.first, q1, q2, q3, whiskers.last], outliers);
  }
}

num _quantile(List<num> values, double p) {
  if (values.length == 1) {
    return values.first;
  }
  final index = (values.length - 1) * p;
  final lower = index.floor();
  final upper = index.ceil();
  if (lower == upper) {
    return values[lower];
  }
  return values[lower] + (values[upper] - values[lower]) * (index - lower);
}

const morleyUrl = 'assets/data/antv/morley.json';

const _boxPalette = [
  boxBlue,
  Color(0xFF44CCCC),
  Color(0xFFF18E56),
  Color(0xFFD787FF),
  Color(0xFF7F6BFF),
  Color(0xFF67C839),
  Color(0xFFC19530),
  Color(0xFFF887CE),
];

const List<Map<String, Object?>> regionBoxData = [
  {
    'x': 'Oceania',
    'y': [1, 9, 16, 22, 24],
  },
  {
    'x': 'East Europe',
    'y': [1, 5, 8, 12, 16],
  },
  {
    'x': 'Australia',
    'y': [1, 8, 12, 19, 26],
  },
  {
    'x': 'South America',
    'y': [2, 8, 12, 21, 28],
  },
  {
    'x': 'North Africa',
    'y': [1, 8, 14, 18, 24],
  },
  {
    'x': 'North America',
    'y': [3, 10, 17, 28, 30],
  },
  {
    'x': 'West Europe',
    'y': [1, 7, 10, 17, 22],
  },
  {
    'x': 'West Africa',
    'y': [1, 6, 8, 13, 16],
  },
];
