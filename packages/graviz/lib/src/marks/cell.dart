import 'package:graviz/graviz.dart';

class CellMark<D> extends Mark<D> {
  CellMark({
    required super.encoders,
    required DataProvider<D> super.dataProvider,
    super.animation = const AnimationSpec(enter: AnimData(animation: ZoomInAnimation())),
    super.backgroundColor,
    super.clip,
    super.coordId,
    super.id,
    super.label,
    super.tileCache,
    super.shapeBuilder,
    super.tooltip,
    super.transforms,
    super.expectedStyleType = StyleType.fill,
    super.stateResolver,
    super.dash,
    super.defaultShape = ShapeSpec.rect,
    super.expectedCoordType = CoordType.grid,
    super.layoutTransform = const CellLayout(),
  });

  @override
  MarkView asView(Context context) => NormalMarkView<CellMark>(context, this);

  @override
  Mark<D> copyWith({
    required String id,
    required String coordId,
    required List<Encoder<D>> encoders,
    required DataProvider<D> dataProvider,
  }) {
    return CellMark(
      id: id,
      coordId: coordId,
      encoders: encoders,
      dataProvider: dataProvider,
      animation: animation,
      backgroundColor: backgroundColor,
      clip: clip,
      label: label,
      tileCache: tileCache,
      shapeBuilder: shapeBuilder,
      tooltip: tooltip,
      transforms: rawInputTransforms,
      expectedStyleType: expectedStyleType,
      stateResolver: stateResolver,
      dash: dash,
      layoutTransform: layoutTransform,
    );
  }

  @override
  MarkType get markType => MarkType.cell;

  @override
  List<MarkTransform> preInferenceTransform() {
    return const [MaybeZeroXTransform(), MaybeZeroYTransform()];
  }

  @override
  List<MarkTransform> postInferenceTransform() {
    return const [MaybeSeriesTransform(), _CellBandScaleTransform()];
  }
}

class _CellBandScaleTransform extends MarkTransform {
  const _CellBandScaleTransform();

  @override
  Set<Dim> get dataDimSets => const {};

  @override
  Map<Encoder, Scale> onAdjustScales(Context context, Mark mark, List<Datum> input, Map<Encoder, Scale> scales) {
    final result = Map<Encoder, Scale>.from(scales);
    _zeroBandPadding(context, mark, Dim.x, input, result);
    _zeroBandPadding(context, mark, Dim.y, input, result);
    return result;
  }

  void _zeroBandPadding(Context context, Mark mark, Dim dim, List<Datum> input, Map<Encoder, Scale> scales) {
    final encoder = context.encodeManager.get(mark, dim);
    if (encoder == null) {
      return;
    }
    final scale = scales[encoder];
    if (scale is BandScale) {
      if (scale.paddingInner <= 0 && scale.paddingOuter <= 0) {
        return;
      }
      scales[encoder] = ScaleAdapter.copyBandWith(scale, innerPadding: 0, outerPadding: 0);
      return;
    }
    if (scale == null) {
      return;
    }
    final domains = _domainsOf(input, dim);
    if (domains.isEmpty) {
      return;
    }
    scales[encoder] = BandScale<Object>(
      domain: domains,
      range: _numericRangeOf(scale),
      paddingInner: 0,
      paddingOuter: 0,
      labelAlign: LabelAlign.center,
      axisMode: BandMode.cc,
    );
  }

  List<Object> _domainsOf(List<Datum> input, Dim dim) {
    final domains = UniqueList<Object>();
    for (final datum in input) {
      for (final value in rowDimValues(datum.rowData, dim)) {
        if (value != null) {
          domains.add(value);
        }
      }
    }
    return domains;
  }

  List<num> _numericRangeOf(Scale scale) {
    if (scale.range.length < 2) {
      return const [0, 1];
    }
    final start = scale.range.first;
    final end = scale.range.last;
    if (start is num && end is num && start != end) {
      return [start, end];
    }
    return const [0, 1];
  }
}

class CellLayout extends StaticMarkLayout {
  const CellLayout();

  @override
  void layout(CoreMarkView view, List<MarkElement> elementList) {
    for (final element in elementList) {
      if (element is! LeafElement) {
        continue;
      }
      final xRange = _bandRange(element.datum.xList);
      final yRange = _bandRange(element.datum.yList);
      if (xRange == null || yRange == null) {
        element.clearAttr();
        continue;
      }

      var attr = element.attr;
      if (attr is! NormalizedRectAttr) {
        attr = NormalizedRectAttr();
      }
      attr.left = xRange.first;
      attr.right = xRange.last;
      attr.top = yRange.first;
      attr.bottom = yRange.last;
      element.attr = attr;
    }
  }

  List<Normalized>? _bandRange(List<DatumPosition> list) {
    Normalized? min;
    Normalized? max;
    for (final item in list) {
      final band = item.band;
      if (band == null) {
        continue;
      }
      final start = band.start <= band.end ? band.start : band.end;
      final end = band.start <= band.end ? band.end : band.start;
      if (!start.isFinite || !end.isFinite) {
        continue;
      }
      if (min == null || start < min) {
        min = start;
      }
      if (max == null || end > max) {
        max = end;
      }
    }
    if (min == null || max == null) {
      return null;
    }
    return [min, max];
  }
}
