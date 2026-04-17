import 'package:graviz/graviz.dart';

class IntervalMark<D> extends PointMark<D> {
  final Corner? corner;

  ///极坐标扇区间隔角度
  final Angle padAngle;

  IntervalMark({
    required super.encoders,
    required super.dataProvider,
    super.dash,
    this.corner,
    this.padAngle = Angle.zero,
    super.transforms,
    super.tooltip,
    super.animation = const AnimationSpec(enter: AnimData(animation: GrowInYAnimation())),
    super.backgroundColor,
    super.coordId,
    super.id,
    super.clip,
    super.label,
    super.lineStyle,
    super.tileCache,
    super.shapeBuilder,
    super.stateResolver,
    super.expectedStyleType = StyleType.fill,
    super.defaultShape = ShapeSpec.rect,
    super.expectedCoordType = CoordType.grid,
  }) : super(layoutTransform: const IntervalLayout());

  IntervalMark.funnel({
    required super.encoders,
    required super.dataProvider,
    super.dash,
    this.corner = Corner.zero,
    bool collapseLast = true,
    super.transforms,
    super.tooltip,
    super.animation = const AnimationSpec(enter: AnimData(animation: ScaleInYAnimation())),
    super.backgroundColor,
    super.coordId,
    super.id,
    super.clip,
    super.label,
    super.lineStyle,
    super.tileCache,
    super.stateResolver,
    super.expectedStyleType = StyleType.fill,
    super.expectedCoordType = CoordType.grid,
  }) : padAngle = Angle.zero,
       super(
         shapeBuilder: funnelShapeBuilder(collapseLast: collapseLast),
         defaultShape: ShapeSpec.rect,
         layoutTransform: const IntervalLayout(),
       );

  @override
  NormalMarkView asView(Context context) => NormalMarkView<IntervalMark<D>>(context, this);

  @override
  Mark<D> copyWith({
    required String id,
    required String coordId,
    required List<Encoder<D>> encoders,
    required DataProvider<D> dataProvider,
  }) {
    return IntervalMark(
      id: id,
      coordId: coordId,
      encoders: encoders,
      dataProvider: dataProvider,
      dash: dash,
      corner: corner,
      padAngle: padAngle,
      transforms: rawInputTransforms,
      tooltip: tooltip,
      animation: animation,
      backgroundColor: backgroundColor,
      clip: clip,
      label: label,
      lineStyle: lineStyle,
      tileCache: tileCache,
      shapeBuilder: shapeBuilder,
      stateResolver: stateResolver,
      expectedStyleType: expectedStyleType,
    );
  }

  @override
  MarkType get markType => MarkType.interval;

  @override
  List<MarkTransform> postInferenceTransform() {
    return [const MaybeSeriesTransform()];
  }
}

class IntervalLayout extends StaticMarkLayout {
  const IntervalLayout();

  @override
  void sortElements(MarkView view, List<MarkElement> elements) {
    const IntervalDrawSorter().sort(view, elements);
  }

  @override
  void layout(CoreMarkView view, List<MarkElement> elementList) {
    final mark = view.mark as IntervalMark;
    final coord = view.coord;
    final xScale = view.scaleOf(mark, Dim.x);
    final yScale = view.scaleOf(mark, Dim.y);
    bool isPolar = coord is BasicPolarView;
    bool isGrid = coord is GridCoordView;
    for (final element in elementList) {
      if (element is! LeafElement) {
        element.clearAttr();
        continue;
      }
      if (isGrid) {
        _layoutForGrid(mark, coord, element, xScale, yScale);
      } else if (isPolar) {
        _layoutForPolar(view, mark, coord, element, xScale, yScale);
      } else {
        element.clearAttr();
        logW('not support coord $coord');
      }
    }
  }

  void _layoutForGrid(IntervalMark mark, GridCoordView coord, LeafElement element, Scale? xScale, Scale? yScale) {
    if (xScale == null || yScale == null) {
      element.clearAttr();
      return;
    }
    final xRange = IntervalHelper.compute(
      datum: element.datum,
      scale: xScale,
      isX: true,
      visualAxis: coord.visualAxisOf(AxisDim.x),
      contentLength: coord.dataViewportOf(AxisDim.x).contentLength,
    );
    final yRange = IntervalHelper.compute(
      datum: element.datum,
      scale: yScale,
      isX: false,
      visualAxis: coord.visualAxisOf(AxisDim.y),
      contentLength: coord.dataViewportOf(AxisDim.y).contentLength,
    );
    if (xRange == null || yRange == null) {
      element.clearAttr();
      return;
    }

    var region = element.attr;
    if (region is! NormalizedRectAttr) {
      region = NormalizedRectAttr();
    }
    region.corner = mark.corner;
    region.left = xRange.first;
    region.right = xRange.last;
    region.top = yRange.first;
    region.bottom = yRange.last;
    element.attr = region;
  }

  void _layoutForPolar(
    CoreMarkView view,
    IntervalMark mark,
    BasicPolarView coord,
    LeafElement element,
    Scale? xScale,
    Scale? yScale,
  ) {
    final xRange = _computeRange(coord, element.datum, xScale, AxisDim.x);
    final yRange = _computeRange(coord, element.datum, yScale, AxisDim.y);
    if ((xScale != null && xRange == null) ||
        (yScale != null && yRange == null) ||
        (xRange == null && yRange == null)) {
      element.clearAttr();
      return;
    }

    final xResolved = _resolveRange(view, coord, AxisDim.x, xRange);
    final yResolved = _resolveRange(view, coord, AxisDim.y, yRange);

    final xIsAngle = coord.visualAxisOf(AxisDim.x) == AxisDim.angle;

    final angleRange = xIsAngle ? xResolved : yResolved;
    final radiusRange = xIsAngle ? yResolved : xResolved;

    var region = element.attr;
    if (region is! NormalizedArcAttr) {
      region = NormalizedArcAttr();
    }
    region.corner = mark.corner;
    region.padAngle = mark.padAngle;
    region.startAngle = angleRange.start;
    region.endAngle = angleRange.end;
    region.innerRadius = radiusRange.start;
    region.outerRadius = radiusRange.end;
    element.attr = region;
  }

  List<Normalized>? _computeRange(BasicPolarView coord, Datum datum, Scale? scale, AxisDim dataAxis) {
    if (scale == null) {
      return null;
    }
    return IntervalHelper.compute(
      datum: datum,
      scale: scale,
      isX: dataAxis == AxisDim.x,
      visualAxis: coord.visualAxisOf(dataAxis),
      contentLength: coord.dataViewportOf(dataAxis).contentLength,
    );
  }

  NormalizedRange _resolveRange(
    CoreMarkView view,
    BasicPolarView coord,
    AxisDim dataAxis,
    List<Normalized>? range,
  ) {
    if (range == null) {
      return NormalizedRange.full;
    }
    final binding = dataAxis == AxisDim.x ? view.xBinding : view.yBinding;
    if (binding == null) {
      return NormalizedRange(range.first, range.last);
    }
    return coord.resolveNormalizedRange(binding, range.first, range.last);
  }
}
