import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../data/parallel_data.dart';

final _axes = <String, LinearScale>{
  'economy (mpg)': LinearScale(domain: [0, 46.6], tickCount: 10),
  'cylinders': LinearScale(domain: [3, 8], tickCount: 10),
  'displacement (cc)': LinearScale(domain: [68, 455], tickCount: 10),
  'power (hp)': LinearScale(domain: [0, 230], tickCount: 10),
  'weight (lb)': LinearScale(domain: [1613, 5140], tickCount: 10),
  '0-60 mph (s)': LinearScale(domain: [8, 24.8], tickCount: 10),
  'year': LinearScale(domain: [70, 82], tickCount: 10),
};

const _weight = 'weight (lb)';
typedef _PlotPosition = ({double x, double y});
typedef _CarPoint = ({int series, _PlotPosition position, Map<String, Object?> car});
typedef _AxisLabel = ({String text, _PlotPosition position, bool isTitle});

ChartOption parallelChart({required bool verticalAxes}) {
  final axes = _axes.entries.toList();
  _PlotPosition position(int index, double value) {
    final axis = index / (axes.length - 1);
    return verticalAxes ? (x: axis, y: value) : (x: value, y: 1 - axis);
  }

  final cars = TransformDataProvider<Map<String, Object?>, _CarPoint>(
    source: ParallelData.source(),
    converter: (cars) => [
      for (final (series, car) in cars.indexed)
        for (final (index, axis) in axes.indexed)
          (
            series: series,
            // G2 将缺失的燃油经济性和马力映射到各自的零刻度。
            position: position(index, axis.value.map(car[axis.key] as num? ?? 0)!.toDouble()),
            car: car,
          ),
    ],
  );
  final labels = ConstDataProvider<_AxisLabel>([
    for (final (index, axis) in axes.indexed) ...[
      (text: axis.key, position: position(index, verticalAxes ? 0.5 : 1), isTitle: true),
      for (final tick in axis.value.getTicks())
        (
          text: _formatNumber(tick),
          position: position(index, axis.value.map(tick)!.toDouble()),
          isTitle: false,
        ),
    ],
  ]);
  const positionScale = ScaleSpec(domains: [0, 1], nice: false);
  final axisPositions = [
    Encoder<_AxisLabel>.of(
      dim: Dim.x,
      accessor: (label, _) => label.position.x,
      scale: positionScale,
    ),
    Encoder<_AxisLabel>.of(
      dim: Dim.y,
      accessor: (label, _) => label.position.y,
      scale: positionScale,
    ),
  ];
  const text = TextStyle(color: Color(0xFF1D2129), fontFamily: 'NotoSansSC', fontSize: 10);
  const halo = BoxDecoration(
    color: Color(0xFFFFFFFF),
    borderRadius: BorderRadius.all(Radius.circular(2)),
  );
  const tickLabel = LabelStyle(textStyle: text, decoration: halo);
  final axisTitle = tickLabel.copyWith(
    textStyle: text.copyWith(fontWeight: FontWeight.w700),
    rotate: verticalAxes ? const Angle.degrees(-90) : Angle.zero,
  );
  final titleAlign = verticalAxes ? Alignment.center : Alignment.bottomRight;
  final labelAlign = verticalAxes ? Alignment.centerRight : Alignment.bottomCenter;
  final titleOffset = verticalAxes ? const Offset(-36, 0) : const Offset(0, -22);
  final labelOffset = verticalAxes ? const Offset(-7, 0) : const Offset(0, -7);
  final tickOffset = verticalAxes ? const Offset(-4, 0) : const Offset(0, -4);
  final axisInsets = verticalAxes
      ? const _AxisInsets(EdgeInsets.fromLTRB(44, 10, 2, 10))
      : const _AxisInsets(EdgeInsets.fromLTRB(12, 38, 12, 1));

  return ChartOption(
    padding: const EdgeInsets.fromLTRB(8, 12, 12, 15),
    coord: [
      Cartesian(
        padding: EdgeInsets.zero,
        axisStyles: const [AxisSpec.ofX(enable: false), AxisSpec.ofY(enable: false)],
        transform: [axisInsets],
      ),
    ],
    legend: const Legend(
      type: LegendType.continuous,
      align: Align.center,
      maxWidth: null,
      continuous: ContinuousLegendSpec(
        dim: Dim.style,
        size: Size(400, 8),
        formatter: _formatNumber,
        ticks: [2000, 2500, 3000, 3500, 4000, 4500, 5000],
        labelStyle: LabelStyle(textStyle: text),
      ),
    ),
    marks: [
      PathMark<_CarPoint>(
        dataProvider: cars,
        encoders: [
          Encoder.of(dim: Dim.x, accessor: (point, _) => point.position.x, scale: positionScale),
          Encoder.of(dim: Dim.y, accessor: (point, _) => point.position.y, scale: positionScale),
          Encoder.of(dim: Dim.series, accessor: (point, _) => point.series),
          Encoder.of(
            dim: Dim.style,
            fieldName: _weight,
            accessor: (point, _) => point.car[_weight],
            scale: ScaleSpec(
              ranges: Palette.schemeBrBG[11]!,
              colorInterpolator: Palette.brBg(),
              paletteOffset: (t) => 1 - t,
            ),
          ),
          Encoder.valueOf(dim: Dim.opacity, value: 0.4),
          Encoder.valueOf(dim: Dim.width, value: 1.5),
        ],
      ),
      ShapeMark<_AxisLabel>(
        dataProvider: labels,
        expectedStyleType: StyleType.side,
        encoders: [
          ...axisPositions,
          Encoder.valueOf(dim: Dim.style, value: const PaintStyle.stroke()),
        ],
        shapeBuilder: (view, _, desc) {
          final label = (desc.element as LeafElement).datum.origin as _AxisLabel;
          final point = desc.boundary.asRect.center;
          if (!label.isTitle) return LineShape(point + tickOffset, point);
          final plot = axisInsets.plot(view.size);
          if (verticalAxes) {
            return LineShape(
              Offset(point.dx, plot.top * view.height),
              Offset(point.dx, plot.bottom * view.height),
            );
          }
          return LineShape(Offset(plot.left * view.width, point.dy), point);
        },
      ),
      TextMark<_AxisLabel>(
        dataProvider: labels,
        align: (label, _) => label.isTitle ? titleAlign : labelAlign,
        offset: (label, _) => label.isTitle ? titleOffset : labelOffset,
        style: (label, _) => label.isTitle ? axisTitle : tickLabel,
        encoders: [
          ...axisPositions,
          Encoder.of(dim: Dim.label, accessor: (label, _) => label.text),
        ],
      ),
    ],
    toolTip: const Tooltip(title: '', item: CallbackTooltipItemSpec(_carTooltip)),
    interactions: [_CarTooltipInteraction()],
  );
}

// 为标题和端点刻度预留空间，标注与折线使用同一绘图区。
class _AxisInsets implements CoordTransform {
  final EdgeInsets padding;

  const _AxisInsets(this.padding);

  double _fraction(double pixels, double size) => (pixels / size).clamp(0.0, 0.25);

  Rect plot(Size size) => Rect.fromLTRB(
    _fraction(padding.left, size.width),
    _fraction(padding.top, size.height),
    1 - _fraction(padding.right, size.width),
    1 - _fraction(padding.bottom, size.height),
  );

  @override
  NormalizedOffset apply(
    CoordApi view,
    ScaleBinding xBinding,
    Normalized x,
    ScaleBinding yBinding,
    Normalized y,
  ) {
    final area = plot(view.windowBox.size);
    return NormalizedOffset.of(area.left + x.value * area.width, area.top + y.value * area.height);
  }

  @override
  NormalizedOffset invert(
    CoordApi view,
    ScaleBinding xBinding,
    Normalized x,
    ScaleBinding yBinding,
    Normalized y,
  ) {
    final area = plot(view.windowBox.size);
    return NormalizedOffset.of(
      (x.value - area.left) / area.width,
      (y.value - area.top) / area.height,
    );
  }
}

String _formatNumber(Object? value) {
  if (value is num && value == value.roundToDouble()) return value.toInt().toString();
  return value.toString();
}

class _CarTooltipInteraction extends Interaction {
  _CarTooltipInteraction() : super(events: const [TriggerEvent.hover]);

  @override
  void onHoverStart(Context context, GestureEvent event) => onHoverUpdate(context, event);

  @override
  void onHoverUpdate(Context context, GestureEvent event) {
    final tooltip = context.option.toolTip!;
    final view = searchMarkViews(
      context,
      event.position,
    ).where((view) => view.mark is PathMark<_CarPoint>).firstOrNull;
    final car = view == null ? null : _nearestCar(view, event.position);
    final item = car?.buildTooltipItem(view!, tooltip);
    final menu = item == null ? null : TooltipMenu(context.option, tooltip, event.position, [item]);
    dispatchAction(TooltipAction(menu: menu));
  }

  @override
  void onHoverEnd(Context context, GestureEvent event) =>
      dispatchAction(const TooltipAction(menu: null));

  PathElement? _nearestCar(MarkView view, Offset position) {
    final local = view.globalToLocal(position, includeScroll: true);
    PathElement? nearest;
    var minDistance = double.infinity;
    for (final car in view.hitTestElements(local).whereType<PathElement>()) {
      final path = car.shape as PathsShape;
      for (final segment in path.meta.segList) {
        final curve = segment.curve;
        final distance = SegmentLine(curve.start, curve.end).distanceWithPoint(local);
        if (distance < minDistance) {
          minDistance = distance;
          nearest = car;
        }
      }
    }
    return nearest;
  }
}

TooltipItem? _carTooltip(Context context, MarkView view, MarkElement element, Tooltip tooltip) {
  if (element is! LeafElement || element.datum.origin is! _CarPoint) return null;
  final point = element.datum.origin as _CarPoint;
  final weight = point.car[_weight];
  return TooltipItem(
    title: point.car['name'].toString(),
    desc: '${_formatNumber(weight)} lb',
    element: element,
    markIndex: element.datum.markIndex,
    value: weight,
    titleStyle: tooltip.getItemTitleStyle(context),
    descStyle: tooltip.getItemDescStyle(context),
    shape: ShapeSpec.circle,
    style: PaintStyle.fill(fillColor: element.style.pickColor),
  );
}
