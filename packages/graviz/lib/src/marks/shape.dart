import 'dart:async';
import 'dart:ui';

import 'package:graviz/graviz.dart';

class ShapeMark<D> extends BasePointMark<D> {
  ///通过函数指定位置
  final Fun3<D, int, Num>? xFun;
  final Fun3<D, int, Num>? yFun;
  final List<ShapeSpec> shapes;

  ShapeMark({
    required super.encoders,
    required super.dataProvider,
    this.xFun,
    this.yFun,
    this.shapes = const [],
    super.animation,
    super.backgroundColor,
    super.clip,
    super.id,
    super.coordId,
    super.dash,
    super.expectedStyleType = StyleType.fill,
    super.label,
    super.lineStyle,
    super.tileCache,
    super.shapeBuilder,
    super.stateResolver,
    super.tooltip,
    super.transforms,
    super.layoutTransform = const ShapeLayout(),
  });

  static ShapeMark<ShapeSpec> single({
    required ShapeSpec shape,
    required Num x,
    required Num y,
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
    return ShapeMark.of(
      shapes: [shape],
      x: (d, _) => x,
      y: (d, _) => y,
      encoders: encoders,
      clip: clip,
      coordId: coordId,
      expectedStyleType: expectedStyleType,
      id: id,
      dash: dash,
      transforms: transforms,
      tooltip: tooltip,
      animation: animation,
      backgroundColor: backgroundColor,
      label: label,
      lineStyle: lineStyle,
      tileCache: tileCache,
      shapeBuilder: shapeBuilder,
      stateResolver: stateResolver,
    );
  }

  static ShapeMark<ShapeSpec> of({
    required Iterable<ShapeSpec> shapes,
    required Fun3<ShapeSpec, int, Num> x,
    required Fun3<ShapeSpec, int, Num> y,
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
    codeList.removeWhere((e) => e.dim == Dim.shape || e.dim.isPosDim);
    codeList.add(Encoder<ShapeSpec>.of(dim: Dim.shape, accessor: (shape, _) => shape));
    return ShapeMark<ShapeSpec>(
      encoders: codeList,
      dataProvider: ConstDataProvider([...shapes]),
      xFun: x,
      yFun: y,
      shapes: [...shapes],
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
  Mark<D> copyWith({
    required String id,
    required String coordId,
    required List<Encoder<D>> encoders,
    required DataProvider<D> dataProvider,
  }) {
    return ShapeMark<D>(
      id: id,
      coordId: coordId,
      encoders: encoders,
      dataProvider: dataProvider,
      xFun: xFun,
      yFun: yFun,
      shapes: shapes,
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
  CoordType get expectedCoordType => CoordType.grid;

  @override
  MarkType get markType => MarkType.shape;

  bool _hasOrigin(LeafElement element) => element.datum.origin is D;

  Num? _resolveDirectNum(LeafElement element, {required bool isX}) {
    final getter = isX ? xFun : yFun;
    final origin = element.datum.origin;
    if (getter == null || origin is! D) {
      return null;
    }
    return getter(origin, element.datum.index);
  }

  @override
  MarkView asView(Context context) => NormalMarkView<ShapeMark>(context, this);
}

class ShapeLayout extends StaticMarkLayout {
  const ShapeLayout();

  @override
  void layout(CoreMarkView view, List<MarkElement> elements) {
    final mark = view.mark as ShapeMark;
    for (final element in elements) {
      if (element is! LeafElement) {
        continue;
      }
      _layoutElement(view, mark, element);
    }
  }

  void _layoutElement(CoreMarkView view, ShapeMark mark, LeafElement node) {
    if (!mark._hasOrigin(node)) {
      node.clearAttr();
      return;
    }
    final directX = mark._resolveDirectNum(node, isX: true);
    final directY = mark._resolveDirectNum(node, isX: false);
    final encoderX = directX == null ? _pickEncoderPosition(view, node, isX: true) : null;
    final encoderY = directY == null ? _pickEncoderPosition(view, node, isX: false) : null;
    if ((directX == null && encoderX == null) || (directY == null && encoderY == null)) {
      node.clearAttr();
      return;
    }

    var attr = node.attr;
    if (attr is! ShapeLayoutAttr) {
      attr = ShapeLayoutAttr();
      node.attr = attr;
    }
    final size = node.pickSize();
    attr.x = directX?.resolve(view.width);
    attr.y = directY?.resolve(view.height);
    attr.normalizedX = encoderX;
    attr.normalizedY = encoderY;
    attr.width = size.width;
    attr.height = size.height;
  }

  Normalized? _pickEncoderPosition(CoreMarkView view, LeafElement node, {required bool isX}) {
    final encoder = isX ? view.xEncoder : view.yEncoder;
    if (encoder == null) {
      return null;
    }
    return PositionPicker.pick(node.datum, view.scaleOf(view.mark, isX ? Dim.x : Dim.y), isX: isX);
  }
}

class ShapeLayoutAttr extends ComposeLayoutAttr {
  double width = 0;
  double height = 0;

  @override
  RectBoundary? createBoundary(MarkView view) {
    final position = positionOf(view);
    return position == null ? null : RectBoundary.fromCenter(center: position, width: width, height: height);
  }

  @override
  FutureOr<Shape> toShape(
    MarkView view,
    MarkElement element,
    ShapeSpec shapeType,
    LineStyle lineStyle,
    List<double> dash,
  ) async {
    final boundary = createBoundary(view);
    if (boundary == null) {
      return EmptyShape();
    }
    return await chartFactory.createShape(
          view,
          shapeType,
          ShapeDesc(element: element, boundary: boundary, dash: dash, lineStyle: lineStyle),
        ) ??
        EmptyShape();
  }
}
