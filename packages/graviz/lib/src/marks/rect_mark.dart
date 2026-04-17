import 'dart:ui';

import 'package:graviz/graviz.dart';

class RectMark<D> extends Mark<D> {
  final Fun3<D, int, Num>? xFun;
  final Fun3<D, int, Num>? x1Fun;
  final Fun3<D, int, Num>? yFun;
  final Fun3<D, int, Num>? y1Fun;

  RectMark({
    required super.encoders,
    this.xFun,
    this.x1Fun,
    this.yFun,
    this.y1Fun,
    super.animation,
    super.backgroundColor,
    super.clip,
    super.coordId,
    super.dash,
    super.dataProvider,
    super.id,
    super.label,
    super.lineStyle,
    super.tileCache,
    super.shapeBuilder,
    super.stateResolver,
    super.tooltip,
    super.transforms,
    super.expectedStyleType = StyleType.fill,
    super.defaultShape = ShapeSpec.rect,
    super.expectedCoordType = CoordType.grid,
    super.layoutTransform = const RectLayout(),
  });

  static RectMark<ShapeSpec> of({
    required Num x,
    required Num x1,
    required Num y,
    required Num y1,
    List<Encoder<ShapeSpec>> encoders = const [],
    String? coordId,
    StyleType expectedStyleType = StyleType.fill,
    String? id,
    List<double> dash = const [],
    List<MarkTransform>? transforms,
    Tooltip? tooltip,
    AnimationSpec? animation,
    Color? backgroundColor,
    bool clip = true,
    DataLabel? label,
    LineStyle lineStyle = const NormalLineStyle(),
    bool tileCache = true,
    ShapeBuilder? shapeBuilder,
    StateResolver stateResolver = StateResolvers.defaultResolver,
  }) {
    final codeList = List<Encoder<ShapeSpec>>.from(encoders);
    codeList.removeWhere((e) => e.dim.isPosDim);

    return RectMark<ShapeSpec>(
      encoders: codeList,
      dataProvider: ConstDataProvider([ShapeSpec.rect]),
      xFun: (_, _) => x,
      x1Fun: (_, _) => x1,
      yFun: (_, _) => y,
      y1Fun: (_, _) => y1,
      coordId: coordId,
      expectedStyleType: expectedStyleType,
      id: id,
      dash: dash,
      transforms: transforms,
      tooltip: tooltip,
      animation: animation,
      backgroundColor: backgroundColor,
      clip: clip,
      label: label,
      lineStyle: lineStyle,
      tileCache: tileCache,
      shapeBuilder: shapeBuilder,
      stateResolver: stateResolver,
    );
  }

  @override
  MarkView<RectMark<D>> asView(Context context) => RectView<D>(context, this);

  @override
  Mark<D> copyWith({
    required String id,
    required String coordId,
    required List<Encoder<D>> encoders,
    required DataProvider<D> dataProvider,
  }) {
    return RectMark<D>(
      id: id,
      coordId: coordId,
      encoders: encoders,
      dataProvider: dataProvider,
      xFun: xFun,
      x1Fun: x1Fun,
      yFun: yFun,
      y1Fun: y1Fun,
      animation: animation,
      backgroundColor: backgroundColor,
      clip: clip,
      dash: dash,
      expectedStyleType: expectedStyleType,
      label: label,
      lineStyle: lineStyle,
      tileCache: tileCache,
      shapeBuilder: shapeBuilder,
      stateResolver: stateResolver,
      tooltip: tooltip,
      transforms: rawInputTransforms,
      layoutTransform: layoutTransform,
    );
  }

  @override
  MarkType get markType => MarkType.rect;

  @override
  List<MarkTransform> preInferenceTransform() {
    return const [MaybeZeroY1Transform()];
  }

  @override
  List<MarkTransform> postInferenceTransform() {
    return const [MaybeSeriesTransform()];
  }

  bool _hasOrigin(LeafElement element) => element.datum.origin is D;

  Num? _resolveDirectNum(Fun3<D, int, Num>? getter, LeafElement element) {
    final origin = element.datum.origin;
    if (getter == null || origin is! D) {
      return null;
    }
    return getter(origin, element.datum.index);
  }
}

class RectLayout extends StaticMarkLayout {
  const RectLayout();

  @override
  void layout(CoreMarkView view, List<MarkElement> elementList) {
    final mark = view.mark as RectMark;
    for (final element in elementList) {
      if (element is! LeafElement) {
        continue;
      }

      if (!mark._hasOrigin(element) && _hasDirectGetter(mark)) {
        element.clearAttr();
        continue;
      }

      final directX = mark._resolveDirectNum(mark.xFun, element);
      final directX1 = mark._resolveDirectNum(mark.x1Fun, element);
      final directY = mark._resolveDirectNum(mark.yFun, element);
      final directY1 = mark._resolveDirectNum(mark.y1Fun, element);
      final xRange = directX == null || directX1 == null ? _rangeOf(element.datum.xList) : null;
      final yRange = directY == null || directY1 == null ? _rangeOf(element.datum.yList) : null;
      if ((directX == null && xRange == null) ||
          (directX1 == null && xRange == null) ||
          (directY == null && yRange == null) ||
          (directY1 == null && yRange == null)) {
        element.clearAttr();
        continue;
      }

      if (directX == null && directX1 == null && directY == null && directY1 == null) {
        var attr = element.attr;
        if (attr is! NormalizedRectAttr) {
          attr = NormalizedRectAttr();
        }
        attr.left = xRange!.first;
        attr.right = xRange.last;
        attr.top = yRange!.first;
        attr.bottom = yRange.last;
        element.attr = attr;
        continue;
      }

      final left = directX?.resolve(view.width) ?? view.pixelOf(xRange?.first, isX: true);
      final right = directX1?.resolve(view.width) ?? view.pixelOf(xRange?.last, isX: true);
      final top = directY?.resolve(view.height) ?? view.pixelOf(yRange?.first, isX: false);
      final bottom = directY1?.resolve(view.height) ?? view.pixelOf(yRange?.last, isX: false);
      if (left == null || right == null || top == null || bottom == null) {
        element.clearAttr();
        continue;
      }

      var attr = element.attr;
      if (attr is! RectLayoutAttr) {
        attr = RectLayoutAttr();
      }
      attr.left = left;
      attr.right = right;
      attr.top = top;
      attr.bottom = bottom;
      element.attr = attr;
    }
  }

  bool _hasDirectGetter(RectMark mark) =>
      mark.xFun != null || mark.x1Fun != null || mark.yFun != null || mark.y1Fun != null;

  List<Normalized>? _rangeOf(List<DatumPosition> list) {
    if (list.length < 2) {
      return null;
    }
    final start = list[0].pos;
    final end = list[1].pos;
    if (!start.isFinite || !end.isFinite) {
      return null;
    }
    return [start, end];
  }
}

class RectView<D> extends NormalMarkView<RectMark<D>> {
  RectView(super.context, super.mark);
}
