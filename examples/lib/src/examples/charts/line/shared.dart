import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

const lineBlue = Color(0xFF2D7EFF);
const linePalette = [
  lineBlue,
  Color(0xFF06BFC4),
  Color(0xFFFF7A35),
  Color(0xFFD078FF),
  Color(0xFF785CFF),
  Color(0xFF62BF30),
  Color(0xFFC2952C),
  Color(0xFFFF76C7),
  Color(0xFF2195B6),
  Color(0xFF1FC98C),
];
final lineTheme = ChartTheme.light.copyWith(palette: linePalette, labelStyle: lineValueLabel);
const linePadding = EdgeInsets.fromLTRB(24, 18, 24, 16);
const lineValueLabel = LabelStyle(
  textStyle: TextStyle(color: Color(0xFF686D76), fontSize: 11, fontFamily: 'NotoSansSC'),
);
const _axisLabel = LabelStyle(
  textStyle: TextStyle(color: Color(0xFF90949B), fontSize: 11, fontFamily: 'NotoSansSC'),
);
const lineTitle = LabelStyle(
  textStyle: TextStyle(color: Color(0xFF303540), fontSize: 12, fontFamily: 'NotoSansSC'),
);
const _gridStyle = PaintStyle.stroke(strokeColor: Color(0xFFE8EBEF));
const _grid = SplitLine(dash: [3, 3], s1: _gridStyle, s2: _gridStyle);

const _ticks = AxisTick(
  inside: false,
  tick: MainTick(inside: false, length: 3, style: PaintStyle.stroke(strokeColor: Color(0xFF969AA0))),
);

Cartesian lineAxes(
  String? xTitle,
  String? yTitle, {
  String Function(Object?)? xFormat,
  String Function(Object?)? yFormat,
  bool xGrid = false,
}) => Cartesian(
  axisStyles: [
    AxisSpec.ofX(
      tick: _ticks,
      line: null,
      title: xTitle == null ? null : AxisTitle(xTitle, align: Align.center, labelStyle: lineTitle),
      label: AxisLabel(style: _axisLabel, formatter: xFormat),
      splitLine: xGrid ? _grid : null,
    ),
    AxisSpec.ofY(
      tick: _ticks,
      line: null,
      title: yTitle == null ? null : AxisTitle.ofY(yTitle, labelStyle: lineTitle),
      label: AxisLabel(style: _axisLabel, formatter: yFormat),
      splitLine: _grid,
    ),
  ],
);

const lineLegend = Legend(
  maxWidth: null,
  margin: EdgeInsets.only(bottom: 12),
  icon: ShapeSpec.rect,
  itemBuilder: DefaultLegendItemBuilder(iconSize: Size(8, 2)),
);

Legend lineColorLegend(String title, {LegendRange? range}) => Legend(
  type: LegendType.continuous,
  title: DefaultLegendTitle(text: title, style: lineTitle, gap: 4),
  continuous: ContinuousLegendSpec(dim: Dim.style, range: range),
  margin: const EdgeInsets.only(bottom: 14),
);

const stockAsset = 'assets/data/alipay/551d80c6-a6be-4f3c-a82a-abd739e12977.csv';
const symbolAsset = 'assets/data/alipay/cb99c4ab-e0a3-4c76-9586-fe7fa2ff1a8c.csv';
const monthNames = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

DateTime stockDate(Map<String, Object?> row) => row['date'] as DateTime;

DateTime symbolDate(Map<String, Object?> row) {
  final parts = (row['date'] as String).split(' ');
  final month = monthNames.indexWhere((name) => name.startsWith(parts[0])) + 1;
  return DateTime.utc(int.parse(parts[2]), month, int.parse(parts[1]));
}

double calendarPosition(DateTime date) {
  final start = DateTime.utc(date.year, date.month);
  final end = DateTime.utc(date.year, date.month + 1);
  final utc = DateTime.utc(date.year, date.month, date.day, date.hour, date.minute, date.second);
  return date.year * 12 + date.month - 1 + utc.difference(start).inSeconds / end.difference(start).inSeconds;
}

Encoder<D> calendarX<D>(DateTime Function(D) date, {int months = 12}) => Encoder.of(
  dim: Dim.x,
  fieldName: 'date',
  accessor: (row, _) => calendarPosition(date(row)),
  scale: ScaleSpec(start0: false, nice: false, tickMethod: LineIntervalTicks(months)),
);

String calendarYear(Object? value) => ((value as num) ~/ 12).toString();
String calendarMonth(Object? value) => monthNames[(value as num).round() % 12];
String calendarQuarter(Object? value) => (value as num).round() % 12 == 0 ? calendarYear(value) : calendarMonth(value);

class LineIntervalTicks implements TickMethod {
  final int interval;

  const LineIntervalTicks(this.interval);

  @override
  List<num> ticks(num start, num stop, [int? count, TickOption? options]) => [
    for (var tick = (start / interval).ceil() * interval; tick <= stop; tick += interval) tick,
  ];
}

class LineDataTransform<D> implements DataTransform<D> {
  final List<D> Function(List<D>) convert;

  const LineDataTransform(this.convert);

  @override
  List<D> transform(List<D> input) => convert(input);
}

typedef StepSegment = ({List<num> x, List<num> y, Object style});

LinkMark<StepSegment> stepSegments(
  List<StepSegment> segments, {
  required ScaleSpec xScale,
  required ScaleSpec yScale,
}) => LinkMark<StepSegment>(
  dataProvider: ConstDataProvider(segments),
  encoders: [
    Encoder.of(dim: Dim.x, accessor: (segment, _) => segment.x, scale: xScale),
    Encoder.of(dim: Dim.y, accessor: (segment, _) => segment.y, scale: yScale),
    Encoder.of(dim: Dim.style, accessor: (segment, _) => segment.style),
  ],
);
