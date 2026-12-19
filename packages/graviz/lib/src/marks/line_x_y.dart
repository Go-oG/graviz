import 'dart:async';
import 'dart:ui';

import 'package:graviz/graviz.dart';

class LineXMark<D> extends BasicLineXYMark<D> {
  final Fun3<D, int, Num>? xFun;

  LineXMark({
    required super.encoders,
    this.xFun,
    super.dash,
    super.bandOffset,
    super.animation,
    super.backgroundColor,
    super.clip,
    super.coordId,
    super.dataProvider,
    super.expectedStyleType,
    super.id,
    super.label,
    super.lineStyle,
    super.tileCache,
    super.shapeBuilder,
    super.stateResolver,
    super.tooltip,
    super.transforms,
    super.defaultShape,
    super.expectedCoordType,
  }) : super(layoutTransform: const LineXLayout());

  static LineXMark<Num> of({
    required Num x,
    List<Encoder<Num>> encoders = const [],
    String? coordId,
    StyleType expectedStyleType = StyleType.side,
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
    final codeList = List<Encoder<Num>>.from(encoders);
    codeList.removeWhere((e) => e.dim.isPosDim);

    return LineXMark<Num>(
      encoders: codeList,
      dataProvider: ConstDataProvider<Num>([x]),
      xFun: (_, _) => x,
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

  /// 在数据域 x = value 处绘制垂直参考线（自动共享 x 轴比例尺）
  static LineXMark<Object> at(
    Object value, {
    PaintStyle style = const PaintStyle.stroke(strokeColor: Color(0x73000000)),
    List<double> dash = const [],
    String? coordId,
    String? scaleId,
    String? id,
    DataLabel? label,
    AnimationSpec? animation,
    bool clip = true,
  }) {
    return LineXMark<Object>(
      id: id,
      coordId: coordId,
      dash: dash,
      label: label,
      animation: animation,
      clip: clip,
      dataProvider: ConstDataProvider<Object>([value]),
      encoders: [
        Encoder<Object>.of(dim: Dim.x, scaleId: scaleId, accessor: (v, _) => v),
        Encoder<Object>.valueOf(dim: Dim.style, value: style),
      ],
    );
  }

  @override
  MarkView<LineXMark<D>> asView(Context context) => LineXYView<LineXMark<D>>(
    context,
    this,
    dim: AxisDim.x,
    usePickerWhenOffsetZero: true,
    zeroOffsetBandRatio: 0.5,
    offsetBandBase: 0.5,
  );

  @override
  Mark<D> copyWith({
    required String id,
    required String coordId,
    required List<Encoder<D>> encoders,
    required DataProvider<D> dataProvider,
  }) {
    return LineXMark(
      id: id,
      coordId: coordId,
      encoders: encoders,
      dataProvider: dataProvider,
      xFun: xFun,
      dash: dash,
      bandOffset: bandOffset,
      animation: animation,
      backgroundColor: backgroundColor,
      clip: clip,
      expectedStyleType: expectedStyleType,
      label: label,
      lineStyle: lineStyle,
      tileCache: tileCache,
      shapeBuilder: shapeBuilder,
      stateResolver: stateResolver,
      tooltip: tooltip,
      transforms: rawInputTransforms,
    );
  }

  @override
  MarkType get markType => const MarkType("lineX", 1);

  @override
  Fun3<D, int, Num>? get _positionGetter => xFun;
}

class LineYMark<D> extends BasicLineXYMark<D> {
  final Fun3<D, int, Num>? yFun;

  LineYMark({
    required super.encoders,
    this.yFun,
    super.dash,
    super.bandOffset,
    super.animation,
    super.backgroundColor,
    super.clip,
    super.coordId,
    super.dataProvider,
    super.expectedStyleType,
    super.id,
    super.label,
    super.lineStyle,
    super.tileCache,
    super.shapeBuilder,
    super.stateResolver,
    super.tooltip,
    super.transforms,
    super.defaultShape,
    super.expectedCoordType,
    super.layoutTransform = const LineYLayout(),
  });

  static LineYMark<Num> of({
    required Num y,
    List<Encoder<Num>> encoders = const [],
    String? coordId,
    StyleType expectedStyleType = StyleType.side,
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
    final codeList = List<Encoder<Num>>.from(encoders);
    codeList.removeWhere((e) => e.dim.isPosDim);

    return LineYMark<Num>(
      encoders: codeList,
      dataProvider: ConstDataProvider<Num>([y]),
      yFun: (_, _) => y,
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

  /// 在数据域 y = value 处绘制水平参考线（自动共享 y 轴比例尺）
  static LineYMark<Object> at(
    Object value, {
    PaintStyle style = const PaintStyle.stroke(strokeColor: Color(0x73000000)),
    List<double> dash = const [],
    String? coordId,
    String? scaleId,
    String? id,
    DataLabel? label,
    AnimationSpec? animation,
    bool clip = true,
  }) {
    return LineYMark<Object>(
      id: id,
      coordId: coordId,
      dash: dash,
      label: label,
      animation: animation,
      clip: clip,
      dataProvider: ConstDataProvider<Object>([value]),
      encoders: [
        Encoder<Object>.of(dim: Dim.y, scaleId: scaleId, accessor: (v, _) => v),
        Encoder<Object>.valueOf(dim: Dim.style, value: style),
      ],
    );
  }

  @override
  MarkView<LineYMark<D>> asView(Context context) => LineXYView<LineYMark<D>>(
    context,
    this,
    dim: AxisDim.y,
    usePickerWhenOffsetZero: false,
    zeroOffsetBandRatio: 0,
    offsetBandBase: 0,
  );

  @override
  Mark<D> copyWith({
    required String id,
    required String coordId,
    required List<Encoder<D>> encoders,
    required DataProvider<D> dataProvider,
  }) {
    return LineYMark(
      id: id,
      coordId: coordId,
      encoders: encoders,
      dataProvider: dataProvider,
      yFun: yFun,
      dash: dash,
      bandOffset: bandOffset,
      animation: animation,
      backgroundColor: backgroundColor,
      clip: clip,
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
  MarkType get markType => const MarkType("lineY", 1);

  @override
  Fun3<D, int, Num>? get _positionGetter => yFun;
}

abstract class BasicLineXYMark<D> extends Mark<D> {
  static const lineShapeSpec = EmptyShapeSpec('line');
  final double bandOffset;

  BasicLineXYMark({
    required super.encoders,
    this.bandOffset = 0,
    super.dash,
    super.animation,
    super.backgroundColor,
    super.clip,
    super.coordId,
    super.dataProvider,
    super.expectedStyleType,
    super.id,
    super.label,
    super.lineStyle,
    super.tileCache,
    super.shapeBuilder,
    super.stateResolver,
    super.tooltip,
    super.transforms,
    super.defaultShape = lineShapeSpec,
    super.expectedCoordType = CoordType.grid,
    super.layoutTransform,
  });

  Fun3<D, int, Num>? get _positionGetter;

  Num? _resolveDirectPosition(LeafElement element) {
    final getter = _positionGetter;
    final origin = element.datum.origin;
    if (getter == null || origin is! D) {
      return null;
    }
    return getter(origin, element.datum.index);
  }

  @override
  StyleType get expectedStyleType => StyleType.side;

  @override
  List<MarkTransform> postInferenceTransform() {
    return const [MaybeSeriesTransform()];
  }
}

class LineXYLayoutAttr extends LayoutAttr {
  final AxisDim dim;
  Num position = Num.zero;

  LineXYLayoutAttr(this.dim);

  @override
  FutureOr<Shape> toShape(
    MarkView view,
    MarkElement element,
    ShapeSpec shapeType,
    LineStyle lineStyle,
    List<double> dash,
  ) async {
    final visualDim = view.coord.visualAxisOf(dim);
    final raw = position.resolve(visualDim == AxisDim.x ? view.width : view.height);
    final boundary = view.coord.paintBoundary?.asRect ?? Rect.fromLTWH(0, 0, view.width, view.height);
    final shape = await chartFactory.createShape(
      view,
      shapeType,
      ShapeDesc(element: element, boundary: _boundaryOf(raw, boundary, visualDim), dash: dash, lineStyle: lineStyle),
    );
    return shape ?? _lineShape(raw, boundary, dash, visualDim);
  }

  LineShape _lineShape(double raw, Rect paintBoundary, List<double> dash, AxisDim visualDim) {
    final start = visualDim == AxisDim.x ? Offset(raw, paintBoundary.top) : Offset(paintBoundary.left, raw);
    final end = visualDim == AxisDim.x ? Offset(raw, paintBoundary.bottom) : Offset(paintBoundary.right, raw);
    return LineShape(start, end, dash: dash);
  }

  Boundary _boundaryOf(double raw, Rect paintBoundary, AxisDim visualDim) {
    if (visualDim == AxisDim.x) {
      return RectBoundary(left: raw - 0.5, top: paintBoundary.top, right: raw + 0.5, bottom: paintBoundary.bottom);
    }
    return RectBoundary(left: paintBoundary.left, top: raw, right: paintBoundary.right, bottom: raw);
  }
}

class LineXYLayout extends StaticMarkLayout {
  final AxisDim dim;
  final bool usePickerWhenOffsetZero;
  final double zeroOffsetBandRatio;
  final double offsetBandBase;

  const LineXYLayout({
    required this.dim,
    required this.usePickerWhenOffsetZero,
    required this.zeroOffsetBandRatio,
    required this.offsetBandBase,
  });

  @override
  void layout(CoreMarkView view, List<MarkElement> elementList) {
    final mark = view.mark as BasicLineXYMark;
    final coordDim = dim == AxisDim.x ? Dim.x : Dim.y;
    final axisEncoder = dim == AxisDim.x ? view.xEncoder : view.yEncoder;
    final scale = view.scaleOf(mark, coordDim);
    if (axisEncoder == null && mark._positionGetter == null) {
      for (final element in elementList) {
        element.clearAttr();
      }
      return;
    }

    for (final element in elementList) {
      if (element is! LeafElement) {
        continue;
      }
      final directPosition = mark._resolveDirectPosition(element);
      final encoderPosition = directPosition == null ? _pickPosition(mark, element.datum, scale) : null;
      if (directPosition == null && encoderPosition == null) {
        element.clearAttr();
        continue;
      }
      var attr = element.attr;
      if (attr is! LineXYLayoutAttr || attr.dim != dim) {
        attr = LineXYLayoutAttr(dim);
      }
      attr.position = directPosition ?? Num.percent(encoderPosition!.value);
      element.attr = attr;
    }
  }

  Normalized? _pickPosition(BasicLineXYMark mark, Datum datum, Scale? scale) {
    final offset = mark.bandOffset;
    if (offset == 0 && usePickerWhenOffsetZero) {
      return PositionPicker.pick(datum, scale, isX: dim == AxisDim.x);
    }

    final list = dim == AxisDim.x ? datum.xList : datum.yList;
    if (list.isEmpty) {
      return null;
    }

    final band = list.first.band;
    if (band == null || !band.start.isFinite || !band.end.isFinite) {
      return PositionPicker.pick(datum, scale, isX: dim == AxisDim.x);
    }

    final start = band.start.value;
    final end = band.end.value;
    final min = start <= end ? start : end;
    final max = start <= end ? end : start;
    final ratio = offset == 0 ? zeroOffsetBandRatio : offsetBandBase + offset;
    if (ratio == 0) {
      return start <= end ? band.start : band.end;
    }
    if (ratio == 1) {
      return start <= end ? band.end : band.start;
    }
    return Normalized(min + (max - min) * ratio);
  }
}

final class LineXLayout extends LineXYLayout {
  const LineXLayout()
    : super(
        dim: AxisDim.x,
        usePickerWhenOffsetZero: true,
        zeroOffsetBandRatio: 0.5,
        offsetBandBase: 0.5,
      );
}

final class LineYLayout extends LineXYLayout {
  const LineYLayout()
    : super(
        dim: AxisDim.y,
        usePickerWhenOffsetZero: false,
        zeroOffsetBandRatio: 0,
        offsetBandBase: 0,
      );
}

class LineXYView<T extends BasicLineXYMark> extends NormalMarkView<T> {
  final AxisDim dim;
  final bool usePickerWhenOffsetZero;
  final double zeroOffsetBandRatio;
  final double offsetBandBase;

  LineXYView(
    super.context,
    super.mark, {
    required this.dim,
    required this.usePickerWhenOffsetZero,
    required this.zeroOffsetBandRatio,
    required this.offsetBandBase,
  });

  bool usesBuiltInLineShape(ShapeSpec shapeType) {
    return shapeType == BasicLineXYMark.lineShapeSpec &&
        mark.shapeBuilder == null &&
        context.option.shapeBuilders.isEmpty;
  }
}
