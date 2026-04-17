import 'dart:math' as math;

import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

typedef FunnelStage = ({String name, int value});
typedef FunnelPlot = Rect Function(Size size);

const shoppingStages = <FunnelStage>[
  (name: '浏览网站', value: 50000),
  (name: '放入购物车', value: 35000),
  (name: '生成订单', value: 25000),
  (name: '支付订单', value: 15000),
  (name: '完成交易', value: 8000),
];

const funnelColors = [Color(0xFF3589FF), Color(0xFF44CCCC), Color(0xFFF18E56), Color(0xFFD787FF), Color(0xFF7F6BFF)];

const pyramidColors = [
  Color(0xF21783FF),
  Color(0xF200C9C9),
  Color(0xF2F0884D),
  Color(0xF2D581FF),
  Color(0xF27863FF),
  Color(0xF260C42D),
];

const funnelPadding = EdgeInsets.fromLTRB(30, 29, 30, 32);
const compactPadding = EdgeInsets.fromLTRB(16, 16, 16, 16);
const insideLabelStyle = LabelStyle(
  textStyle: TextStyle(color: Color(0xFF101318), fontFamily: 'NotoSansSC', fontSize: 12, height: 1.3),
);
const outsideLabelStyle = LabelStyle(
  textStyle: TextStyle(color: Color(0xFF656A72), fontFamily: 'NotoSansSC', fontSize: 12, height: 1.3),
);

class FunnelBand {
  final FunnelStage stage;
  final int index;
  final double topLeft;
  final double topRight;
  final double bottomLeft;
  final double bottomRight;

  const FunnelBand(
    this.stage,
    this.index, {
    required this.topLeft,
    required this.topRight,
    required this.bottomLeft,
    required this.bottomRight,
  });

  String get name => stage.name;
  int get value => stage.value;

  double get _left => math.min(topLeft, bottomLeft);
  double get _right => math.max(topRight, bottomRight);
}

List<FunnelBand> funnelBands(List<FunnelStage> stages, {bool forward = false, bool pointed = false}) {
  final maximum = stages.map((stage) => stage.value).reduce(math.max);
  final widths = [for (final stage in stages) stage.value / maximum];
  final edges = forward ? [0.0, ...widths] : [...widths, pointed ? 0.0 : widths.last];
  return [for (var i = 0; i < stages.length; i++) _centeredBand(stages[i], i, top: edges[i], bottom: edges[i + 1])];
}

FunnelBand _centeredBand(FunnelStage stage, int index, {required double top, required double bottom}) => FunnelBand(
  stage,
  index,
  topLeft: (1 - top) / 2,
  topRight: (1 + top) / 2,
  bottomLeft: (1 - bottom) / 2,
  bottomRight: (1 + bottom) / 2,
);

ChartOption funnelChart(
  List<FunnelBand> bands, {
  required int stageCount,
  List<Color> colors = funnelColors,
  DataLabel? labels,
  EdgeInsets padding = funnelPadding,
  Corner corner = Corner.zero,
  bool showLegend = true,
  double legendGap = 12,
  double separatorWidth = 0,
  FunnelPlot? plot,
  List<Mark> annotations = const [],
}) {
  final names = {for (final band in bands) band.name}.toList();
  final styles = [
    for (final color in colors.take(names.length))
      PaintStyle(
        fillColor: color,
        strokeColor: separatorWidth == 0 ? null : const Color(0xFFFFFFFF),
        strokeWidth: separatorWidth,
      ),
  ];

  return ChartOption(
    padding: padding,
    theme: _funnelTheme,
    coord: [
      Cartesian(
        padding: EdgeInsets.zero,
        axisStyles: const [AxisSpec.ofX(enable: false), AxisSpec.ofY(enable: false)],
        transform: [if (plot != null) _FunnelPlotTransform(plot)],
      ),
    ],
    legend: showLegend
        ? Legend(
            icon: ShapeSpec.rect,
            margin: const EdgeInsets.only(bottom: 12),
            maxWidth: null,
            hGap: legendGap,
            vGap: 5,
          )
        : null,
    marks: [
      IntervalMark<FunnelBand>(
        dataProvider: ConstDataProvider(bands),
        animation: null,
        corner: corner,
        expectedStyleType: separatorWidth == 0 ? StyleType.fill : StyleType.both,
        encoders: [
          Encoder.of(
            dim: Dim.x,
            accessor: (band, _) => [band._left, band._right],
            scale: const ScaleSpec(type: ScaleType.linear, domains: [0, 1], nice: false),
          ),
          Encoder.of(
            dim: Dim.y,
            accessor: (band, _) => band.index,
            scale: ScaleSpec(
              type: ScaleType.band,
              domains: List.generate(stageCount, (index) => index),
              innerPadding: 0,
            ),
          ),
          Encoder.of(
            dim: Dim.style,
            fieldName: '阶段',
            accessor: (band, _) => band.name,
            scale: ScaleSpec(domains: names, ranges: styles),
          ),
        ],
        label: labels ?? funnelLabels((band, _) => LabelItem('${band.name}\n${band.value}')),
        shapeBuilder: (_, _, desc) => _funnelShape(desc),
      ),
      ...annotations,
    ],
  );
}

Shape? _funnelShape(ShapeDesc desc) {
  final band = desc.datum?.origin;
  if (band is! FunnelBand) return null;
  // IntervalMark 排布外接区间，两个端点的宽度由阶段数据决定。
  final box = desc.boundary.asRect;
  final span = band._right - band._left;
  final scale = span == 0 ? 0.0 : box.width / span;
  double x(double edge) => box.left + (edge - band._left) * scale;
  final points = [
    Offset(x(band.topLeft), box.top),
    Offset(x(band.topRight), box.top),
    Offset(x(band.bottomRight), box.bottom),
    Offset(x(band.bottomLeft), box.bottom),
  ];
  final corner = desc.corner;
  if (corner == null || corner.isEmpty) {
    return FunnelShape(points: points, collapseLast: false, dash: desc.dash);
  }

  final terminal = band.topLeft == band.bottomLeft && band.topRight == band.bottomRight;
  final radii = [
    corner.topLeft,
    corner.topRight,
    terminal ? 0.0 : corner.bottomRight,
    terminal ? 0.0 : corner.bottomLeft,
  ];
  return PathShape(_roundedBandPath(points, radii), true);
}

final class _FunnelPlotTransform implements CoordTransform {
  const _FunnelPlotTransform(this.plot);

  final FunnelPlot plot;

  @override
  NormalizedOffset apply(CoordApi view, ScaleBinding xBinding, Normalized x, ScaleBinding yBinding, Normalized y) {
    final size = view.windowBox.size;
    if (size.isEmpty) return NormalizedOffset(x, y);
    final rect = plot(size);
    return NormalizedOffset.of(
      (rect.left + x.value * rect.width) / size.width,
      (rect.top + y.value * rect.height) / size.height,
    );
  }

  @override
  NormalizedOffset invert(CoordApi view, ScaleBinding xBinding, Normalized x, ScaleBinding yBinding, Normalized y) {
    final size = view.windowBox.size;
    if (size.isEmpty) return NormalizedOffset(x, y);
    final rect = plot(size);
    if (rect.isEmpty) return NormalizedOffset(x, y);
    return NormalizedOffset.of(
      (x.value * size.width - rect.left) / rect.width,
      (y.value * size.height - rect.top) / rect.height,
    );
  }
}

Path _roundedBandPath(List<Offset> points, List<double> radii) {
  final path = Path();
  for (var i = 0; i < points.length; i++) {
    final vertex = points[i];
    final previous = points[(i - 1) % points.length];
    final next = points[(i + 1) % points.length];
    final incoming = previous - vertex;
    final outgoing = next - vertex;
    // 圆角切点留在相邻边的中点内，避免窄屏下各圆角互相穿过
    final before = vertex + incoming * (radii[i] / math.max(incoming.distance, 1)).clamp(0, 0.5);
    final after = vertex + outgoing * (radii[i] / math.max(outgoing.distance, 1)).clamp(0, 0.5);
    if (i == 0) {
      path.moveTo(before.dx, before.dy);
    } else {
      path.lineTo(before.dx, before.dy);
    }
    path.quadraticBezierTo(vertex.dx, vertex.dy, after.dx, after.dy);
  }
  return path..close();
}

DataLabel funnelLabels(
  LabelItem Function(FunnelBand band, MarkElement element) inside, {
  LabelItem? Function(FunnelBand band, MarkElement element)? outside,
}) => DataLabel(
  position: (_) => LabelPosition.center,
  style: (_) => insideLabelStyle,
  text: (element) {
    final band = element is LeafElement ? element.datum.origin : null;
    if (band is! FunnelBand) return null;
    return LabelData([inside(band, element), ?outside?.call(band, element)]);
  },
);

LabelItem rightLabel(MarkElement element, String text, {double gap = 0, LabelStyle style = outsideLabelStyle}) {
  final halfWidth = element.shape.boundary.asRect.width / 2;
  return LabelItem(text, style: style, offset: Offset(halfWidth + gap + style.measure(text).width / 2, 0));
}

final _funnelTheme = ChartTheme.light.copyWith(legendTextStyle: insideLabelStyle);
