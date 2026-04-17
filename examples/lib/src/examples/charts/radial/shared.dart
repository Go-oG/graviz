import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

const radialAxisColor = Color(0xFF999B9E);
const radialTextColor = Color(0xFF262B33);
const radialAxisStroke = PaintStyle.stroke(strokeColor: Color(0xFFAFB2B6), strokeWidth: 0.6);
const radialTick = AxisTick(inside: false, tick: MainTick(length: 3, style: radialAxisStroke));
const hiddenRadialAxes = [AxisSpec.ofX(enable: false), AxisSpec.ofY(enable: false)];

AxisLabel radialBandLabels({double fontSize = 12, double padding = 4, double? maxWidth, bool showAll = false}) =>
    AxisLabel(
      inside: true,
      padding: padding,
      interval: showAll ? 0 : -1,
      hideOverLap: !showAll,
      style: LabelStyle(
        maxWidth: maxWidth,
        maxLines: 1,
        ellipsis: '…',
        textAlign: TextAlign.left,
        textStyle: TextStyle(color: radialAxisColor, fontSize: fontSize, fontFamily: 'NotoSansSC'),
      ),
    );
