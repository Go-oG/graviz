import 'package:flutter/widgets.dart';
import 'package:graviz/graviz.dart';

const areaPadding = EdgeInsets.fromLTRB(24, 20, 24, 16);
const areaGrid = SplitLine(dash: [3, 3]);
const areaAxisLabel = AxisLabel(
  style: LabelStyle(
    textStyle: TextStyle(color: Color(0xFF70757D), fontSize: 12, fontFamily: 'NotoSansSC'),
  ),
);

Encoder<Map<String, Object?>> industryDate({double interval = 2}) => Encoder.of(
  dim: Dim.x,
  fieldName: 'date',
  accessor: (row, _) {
    final date = DateTime.parse(row['date'] as String);
    return date.year + (date.month - 1) / 12;
  },
  scale: ScaleSpec(start0: false, nice: false, interval: interval),
);

Cartesian industryAxes({String? xTitle}) => Cartesian(
  axisStyles: [
    AxisSpec.ofX(
      title: xTitle == null ? null : AxisTitle(xTitle, labelStyle: areaAxisTitleStyle),
      label: areaAxisLabel.copyWith(formatter: (value) => (value as num).toStringAsFixed(0)),
      splitLine: areaGrid,
    ),
    const AxisSpec.ofY(
      title: AxisTitle.ofY('unemployed', labelStyle: areaAxisTitleStyle),
      label: areaAxisLabel,
      splitLine: areaGrid,
    ),
  ],
);

const areaAxisTitleStyle = LabelStyle(
  textStyle: TextStyle(color: Color(0xFF303540), fontSize: 12, fontFamily: 'NotoSansSC'),
);

double areaDatePosition(DateTime date) {
  final utc = date.toUtc();
  final start = DateTime.utc(utc.year, utc.month);
  final end = DateTime.utc(utc.year, utc.month + 1);
  final monthFraction = utc.difference(start).inMilliseconds / end.difference(start).inMilliseconds;
  return utc.year + (utc.month - 1 + monthFraction) / 12;
}

class AreaCalendarTicks implements TickMethod {
  final int step;

  const AreaCalendarTicks(this.step);

  @override
  List<num> ticks(num start, num stop, [int? count, TickOption? options]) => [
    for (var month = (start * 12 / step).ceil() * step; month <= stop * 12; month += step)
      month / 12,
  ];
}

String areaCalendarLabel(Object? value) {
  if (value is! num) return '';
  final year = value.floor();
  return switch (((value - year) * 12).round()) {
    0 => '$year',
    3 => 'April',
    6 => 'July',
    9 => 'October',
    _ => '',
  };
}

Widget areaWithGroupLegend(ChartOption option, List<String> categories) => Column(
  crossAxisAlignment: CrossAxisAlignment.start,
  children: [
    Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
      child: Wrap(
        spacing: 12,
        runSpacing: 6,
        children: [
          for (var i = 0; i < categories.length; i++)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ColoredBox(
                  color: option.theme.getSeriesColor(i),
                  child: const SizedBox.square(dimension: 8),
                ),
                const SizedBox(width: 6),
                Text(categories[i], style: areaAxisTitleStyle.textStyle),
              ],
            ),
        ],
      ),
    ),
    Expanded(child: Chart(option)),
  ],
);
