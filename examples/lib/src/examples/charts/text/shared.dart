import 'package:flutter/widgets.dart';
import 'package:graviz/graviz.dart';

const textFont = 'NotoSansSC';
const textInk = Color(0xFF1D2129);

ChartOption textChart(List<Mark> marks) => ChartOption(
  marks: marks,
  coord: [
    Cartesian(
      padding: EdgeInsets.zero,
      axisStyles: const [AxisSpec.ofX(enable: false), AxisSpec.ofY(enable: false)],
    ),
  ],
  toolTip: null,
  interactions: const [],
);

Widget fittedTextChart(Size size, ChartOption option) => SizedBox.expand(
  child: FittedBox(
    fit: BoxFit.contain,
    child: SizedBox.fromSize(size: size, child: Chart(option)),
  ),
);

TextMark<T> positionedText<T>(
  DataProvider<T> data, {
  required String Function(T, int) text,
  required Offset Function(T, int) position,
  required LabelStyle Function(T, int) style,
  Alignment align = Alignment.center,
  double? maxWidth,
}) => TextMark<T>(
  dataProvider: data,
  encoders: [Encoder.of(dim: Dim.label, accessor: text)],
  xFun: (row, index) => Num.fixed(position(row, index).dx),
  yFun: (row, index) => Num.fixed(position(row, index).dy),
  align: (_, _) => align,
  style: style,
  maxWidth: maxWidth,
);
