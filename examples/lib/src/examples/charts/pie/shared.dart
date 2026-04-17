import 'package:flutter/painting.dart';
import 'package:flutter/widgets.dart' show WrapAlignment;
import 'package:graviz/graviz.dart';

import '../../../data/asset_data_provider.dart';

const pieAxes = [AxisSpec.ofX(enable: false), AxisSpec.ofY(enable: false)];
const pieValueScale = ScaleSpec(nice: false);
const pieStack = StackMarkTransform(groupBy: []);
const piePlotPadding = EdgeInsets.fromLTRB(73, 16, 73, 48);

const pieColors = [Color(0xff4887f8), Color(0xff64c9cb), Color(0xffe59361), Color(0xffcd8bf9), Color(0xff7d6cf8)];

const _basicData = [
  {'item': '事例一', 'count': 40},
  {'item': '事例二', 'count': 21},
  {'item': '事例三', 'count': 17},
  {'item': '事例四', 'count': 13},
  {'item': '事例五', 'count': 9},
];

const _outsideStyle = LabelStyle(
  textStyle: TextStyle(fontFamily: 'NotoSansSC', color: Color(0xff666666), fontSize: 12),
);

IntervalMark<Map<String, Object>> basicPieMark({
  List<Object> colors = pieColors,
  AnimationSpec? animation,
  StateResolver stateResolver = StateResolvers.defaultResolver,
  bool tileCache = true,
}) {
  return IntervalMark<Map<String, Object>>(
    clip: false,
    animation: animation,
    stateResolver: stateResolver,
    tileCache: tileCache,
    dataProvider: ConstDataProvider(_basicData),
    encoders: [
      yField('count', scale: pieValueScale),
      styleField('item', scale: ScaleSpec(ranges: colors)),
      Encoder.of(dim: Dim.label, accessor: (row, _) => "${row['item']}: ${row['count']}%"),
    ],
    transforms: const [pieStack],
    label: DataLabel(
      position: (_) => LabelPosition.outside,
      style: (_) => _outsideStyle,
      labelLine: const PaintStyle.stroke(strokeColor: Color(0xff9aa0a6)),
      transform: const SpiderLabelLayout(),
    ),
  );
}

Legend pieLegend({double bottom = 4}) => Legend(
  position: Position.bottom,
  align: Align.center,
  hAlign: WrapAlignment.center,
  icon: ShapeSpec.rect,
  itemBuilder: DefaultLegendItemBuilder(
    iconSize: const Size.square(8),
    textStyle: (_, _) => const LabelStyle(
      textStyle: TextStyle(fontFamily: 'NotoSansSC', color: Color(0xff36373c), fontSize: 12),
    ),
    itemGap: 5,
  ),
  margin: EdgeInsets.only(bottom: bottom),
);

final piePercentageTooltip = Tooltip(
  minWidth: 144,
  padding: const EdgeInsets.all(8),
  transitionDuration: Duration.zero,
  item: TooltipItemSpec.mapper((context, view, element, tooltip) {
    final leaf = element as LeafElement;
    final row = leaf.datum.origin as Map<String, Object>;
    return TooltipItem(
      element: leaf,
      markIndex: leaf.datum.markIndex,
      title: row['item'].toString(),
      value: row['count'],
      desc: "${row['count']}%",
      titleStyle: _outsideStyle.textStyle,
      descStyle: _outsideStyle.textStyle,
      shape: ShapeSpec.circle,
      style: leaf.style,
    );
  }),
);

Cartesian pieTextCoord() => Cartesian(id: 'text', axisStyles: pieAxes, padding: EdgeInsets.zero);

TextMark<String> pieCenterText(
  String text, {
  double x = 0.5,
  double dy = 0,
  required double size,
  Color color = const Color(0xff1d212a),
  FontWeight weight = FontWeight.normal,
  String? coordId,
}) {
  return TextMark.of(
    coordId: coordId,
    x: Num.percent(x),
    y: const Num.percent(0.5),
    text: text,
    encoders: [Encoder.valueOf(dim: Dim.style, value: color)],
    align: Alignment.center,
    offset: Offset(0, dy),
    style: LabelStyle(
      textStyle: TextStyle(fontFamily: 'NotoSansSC', color: color, fontSize: size, fontWeight: weight),
    ),
  );
}

IntervalMark<Map<String, Object?>> populationPieMark({bool showLabels = true, double strokeWidth = 0, Corner? corner}) {
  return IntervalMark<Map<String, Object?>>(
    corner: corner,
    encoders: [
      yField('value', scale: pieValueScale),
      styleField(
        'name',
        scale: ScaleSpec(
          ranges: [
            for (final color in _populationColors)
              PaintStyle(fillColor: color, strokeColor: const Color(0xffffffff), strokeWidth: strokeWidth),
          ],
        ),
      ),
    ],
    dataProvider: AssetDataProvider(asset: 'assets/data/alipay/79fd9317-d2af-4bc4-90fa-9d07357398fd.csv'),
    transforms: const [pieStack],
    label: showLabels ? _populationLabel : null,
  );
}

const _populationColors = [
  Color(0xffd44654),
  Color(0xffe35c53),
  Color(0xffef7252),
  Color(0xfff78959),
  Color(0xfff8a363),
  Color(0xfff9bc73),
  Color(0xfffbd185),
  Color(0xfffce398),
  Color(0xfffdf1aa),
  Color(0xfffbf9b4),
  Color(0xfff4faaf),
  Color(0xffe6f5a7),
  Color(0xffd4eda3),
  Color(0xffbbe4a6),
  Color(0xffa0d9a8),
  Color(0xff84ccab),
  Color(0xff69bcae),
  Color(0xff54a6b5),
];

final _populationLabel = DataLabel(
  position: (_) => LabelPosition.inside,
  offset: (element) {
    final sector = element.boundary as PolarBoundary;
    final angle = (sector.startAngle + sector.endAngle) / 2;
    return CoordUtil.circlePoint(sector.or * 0.8, angle, center: sector.center) - sector.boxCenter;
  },
  style: (_) => const LabelStyle(
    textStyle: TextStyle(fontFamily: 'NotoSansSC', color: Color(0xffffffff), fontSize: 9),
  ),
  text: (element) {
    final row = (element as LeafElement).datum.origin as Map<String, Object?>;
    final name = row['name'].toString();
    final value = row['value'] as num;
    if (value < 10000000) return LabelData([LabelItem(name)]);
    return LabelData([
      LabelItem(name, offset: const Offset(0, -5)),
      LabelItem(value.toString(), offset: const Offset(0, 5)),
    ]);
  },
);
