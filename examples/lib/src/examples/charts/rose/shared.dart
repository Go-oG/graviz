import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

const roseBlue = Color(0xFF298AFC);
const rosePalette = [
  roseBlue,
  Color(0xFF27CCCC),
  Color(0xFFF18E57),
  Color(0xFFD986F9),
  Color(0xFF806BFA),
  Color(0xFF6CC637),
  Color(0xFFC49A34),
  Color(0xFFFF83D1),
  Color(0xFF3397B0),
  Color(0xFF28C777),
  Color(0xFFA6BD29),
  Color(0xFFBE81F8),
];

const roseText = TextStyle(color: Color(0xFF323740), fontSize: 12, fontFamily: 'NotoSansSC');
const roseAxisText = LabelStyle(
  textStyle: TextStyle(color: Color(0xFF999B9E), fontSize: 12, fontFamily: 'NotoSansSC'),
);
const roseAxisStroke = PaintStyle.stroke(strokeColor: Color(0xFFAAAEB2), strokeWidth: 0.6);
const roseTick = MainTick(style: roseAxisStroke);
const roseGrid = SplitLine(dash: [3, 3], s1: _gridStroke, s2: _gridStroke);
const _gridStroke = PaintStyle.stroke(strokeColor: Color(0x309DA1A5));

const roseSpokeAxis = AxisSpec.ofX(
  line: AxisLine(width: 0.6, style: roseAxisStroke),
  label: AxisLabel(inside: false, style: roseAxisText, padding: 5),
  tick: AxisTick(inside: false, tick: roseTick),
  splitLine: SplitLine(s1: _gridStroke, s2: _gridStroke),
);

const roseHiddenAxes = [AxisSpec.ofX(enable: false), AxisSpec.ofY(enable: false)];
final roseTheme = ChartTheme.light.copyWith(legendTextStyle: const LabelStyle(textStyle: roseText));

PaintStyle roseBorderedFill(Color color) =>
    PaintStyle(fillColor: color, strokeColor: const Color(0xFFFFFFFF), strokeWidth: 0.8);


