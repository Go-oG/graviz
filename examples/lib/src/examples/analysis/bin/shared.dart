import 'dart:math' as math;

import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

const athletesAsset = 'assets/data/antv/athletes.json';
const moviesAsset = 'assets/data/antv/movies.json';
const imdbRating = 'IMDB Rating';
const rottenTomatoesRating = 'Rotten Tomatoes Rating';

const binBlue = Color(0xFF3589FF);
const binCyan = Color(0xFF44CCCC);
const binPadding = EdgeInsets.fromLTRB(30, 28, 29, 34);
const weightScale = ScaleSpec(domains: [30, 172], interval: 20, nice: false, start0: false);
const sexColors = ScaleSpec(domains: ['male', 'female'], ranges: [binBlue, binCyan]);
const binLegend = Legend(type: LegendType.discrete, icon: ShapeSpec.rect, margin: EdgeInsets.only(bottom: 10));
final binTheme = ChartTheme.light.copyWith(legendTextStyle: const LabelStyle(textStyle: binTitleText));
const binTitleText = TextStyle(color: Color(0xFF292F39), fontFamily: 'NotoSansSC', fontSize: 12);
const binTickText = TextStyle(color: Color(0xFF979A9F), fontFamily: 'NotoSansSC', fontSize: 12);
const _tick = AxisTick(
  inside: false,
  tick: MainTick(length: 4, style: PaintStyle.stroke(strokeColor: Color(0xFFAAAEB2))),
);

Cartesian binAxes({String? xTitle, required String yTitle, double? yTitleGap, bool solidGrid = false}) {
  final gridColor = solidGrid ? const Color(0xFFEDEFF1) : const Color(0xFFF0F1F3);
  final gridStroke = PaintStyle.stroke(strokeColor: gridColor);
  final grid = SplitLine(dash: solidGrid ? const [] : const [3, 4], s1: gridStroke, s2: gridStroke);
  final titles = LabelStyle(
    textStyle: solidGrid
        ? binTitleText.copyWith(fontSize: 18, color: const Color(0xFF171717), fontWeight: FontWeight.w700)
        : binTitleText,
  );
  final labels = AxisLabel(
    style: LabelStyle(
      textStyle: solidGrid ? binTickText.copyWith(fontSize: 18, color: const Color(0xFF606367)) : binTickText,
    ),
    padding: 4,
  );
  return Cartesian(
    padding: EdgeInsets.zero,
    axisStyles: [
      AxisSpec.ofX(
        title: xTitle == null
            ? null
            : AxisTitle(
                xTitle,
                align: solidGrid ? Align.end : Align.center,
                nameGap: solidGrid ? 0 : 8,
                labelStyle: titles,
              ),
        label: labels,
        tick: _tick,
        splitLine: grid,
      ),
      AxisSpec.ofY(
        title: AxisTitle.ofY(yTitle, nameGap: yTitleGap ?? (solidGrid ? 4 : 8), labelStyle: titles),
        label: labels,
        tick: _tick,
        splitLine: grid,
      ),
    ],
  );
}

Encoder<T> countEncoder<T>(Dim dim, {ScaleSpec? scale}) =>
    Encoder.valueOf(dim: dim, fieldName: 'count', value: 1, scale: scale);

Shape binColumn(MarkView _, ShapeSpec _, ShapeDesc desc, {double verticalGap = 0}) {
  final rect = desc.boundary.asRect;
  final gap = math.min(0.8, rect.width / 5);
  final top = rect.top + math.min(verticalGap, rect.height / 5);
  return RectShape.fromRect(Rect.fromLTRB(rect.left, top, rect.right - gap, rect.bottom));
}

Shape binCell(MarkView _, ShapeSpec _, ShapeDesc desc) {
  final rect = desc.boundary.asRect;
  return RectShape.fromRect(rect.deflate(math.min(0.4, rect.shortestSide / 5)));
}
