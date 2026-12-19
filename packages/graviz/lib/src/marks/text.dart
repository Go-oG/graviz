import 'dart:async';

import 'package:flutter/widgets.dart' hide Element;
import 'package:graviz/graviz.dart';

class TextMark<D> extends BasePointMark<D> {
  ///指定x,y位置
  final Fun3<D, int, Num>? xFun;
  final Fun3<D, int, Num>? yFun;

  final Fun3<D, int, Alignment>? align;
  final Fun3<D, int, Offset>? offset;
  final Fun3<D, int, LabelStyle>? style;

  final double? maxWidth;
  final double? maxHeight;

  TextMark({
    required super.encoders,
    required super.dataProvider,
    this.xFun,
    this.yFun,
    this.style,
    this.maxWidth,
    this.maxHeight,
    this.align,
    this.offset,
    super.coordId,
    super.expectedStyleType,
    super.id,
    super.dash,
    super.transforms,
    super.tooltip,
    super.animation,
    super.backgroundColor,
    super.clip,
    super.label,
    super.lineStyle,
    super.shapeBuilder,
    super.stateResolver,
    super.tileCache,
    super.expectedCoordType = CoordType.grid,
    MarkLayout? layoutTransform,
  }) : super(
         defaultShape: const EmptyShapeSpec('text'),
         layoutTransform: layoutTransform ?? const TextLayout(),
       );

  static TextMark<String> of({
    required String text,
    required Num x,
    required Num y,
    List<Encoder<String>> encoders = const [],
    LabelStyle style = const LabelStyle(),
    double? maxWidth,
    double? maxHeight,
    Alignment align = Alignment.topLeft,
    Offset offset = Offset.zero,
    String? coordId,
    StyleType expectedStyleType = StyleType.both,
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
    final codeList = List<Encoder<String>>.from(encoders);
    codeList.removeWhere((e) => e.dim == Dim.label || e.dim.isPosDim);
    codeList.add(Encoder<String>.valueOf(value: text, dim: Dim.label));

    return TextMark<String>(
      encoders: codeList,
      dataProvider: ConstDataProvider<String>([text]),
      xFun: (e, _) => x,
      yFun: (e, _) => y,
      style: (e, _) => style,
      maxWidth: maxWidth,
      maxHeight: maxHeight,
      align: (_, _) => align,
      offset: (_, _) => offset,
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

  /// 坐标系正中文本（常用于环形图/仪表盘中心指标）
  static TextMark<String> center(
    String text, {
    double fontSize = 16,
    Color color = const Color(0xFF1D212A),
    FontWeight fontWeight = FontWeight.normal,
    String? fontFamily,
    Offset offset = Offset.zero,
    String? coordId,
    String? id,
    AnimationSpec? animation,
  }) {
    return TextMark.of(
      id: id,
      coordId: coordId,
      text: text,
      x: const Num.percent(0.5),
      y: const Num.percent(0.5),
      align: Alignment.center,
      offset: offset,
      animation: animation,
      encoders: [Encoder<String>.valueOf(dim: Dim.style, value: color)],
      style: LabelStyle.text(
        color: color,
        fontSize: fontSize,
        fontWeight: fontWeight,
        fontFamily: fontFamily,
      ),
    );
  }

  /// 在数据坐标 (x, y) 处标注文本
  static TextMark<String> at({
    Object? x,
    Object? y,
    required String text,
    LabelStyle? style,
    Alignment align = Alignment.center,
    Offset offset = Offset.zero,
    String? coordId,
    String? id,
    AnimationSpec? animation,
    bool clip = false,
  }) {
    final resolvedStyle = style ?? const LabelStyle();
    return TextMark<String>(
      id: id,
      coordId: coordId,
      animation: animation,
      clip: clip,
      dataProvider: ConstDataProvider<String>([text]),
      xFun: x == null ? (_, _) => const Num.percent(0.5) : null,
      yFun: y == null ? (_, _) => const Num.percent(0.5) : null,
      align: (_, _) => align,
      offset: (_, _) => offset,
      style: (_, _) => resolvedStyle,
      encoders: [
        if (x != null) Encoder<String>.valueOf(dim: Dim.x, value: x),
        if (y != null) Encoder<String>.valueOf(dim: Dim.y, value: y),
        Encoder<String>.valueOf(dim: Dim.label, value: text),
      ],
    );
  }

  @override
  MarkView asView(Context context) => NormalMarkView<TextMark<D>>(context, this);

  @override
  Mark<D> copyWith({
    required String id,
    required String coordId,
    required List<Encoder<D>> encoders,
    required DataProvider<D> dataProvider,
  }) {
    return TextMark<D>(
      id: id,
      coordId: coordId,
      encoders: encoders,
      dataProvider: dataProvider,
      xFun: xFun,
      yFun: yFun,
      style: style,
      maxWidth: maxWidth,
      maxHeight: maxHeight,
      align: align,
      offset: offset,
      expectedStyleType: expectedStyleType,
      dash: dash,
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
      layoutTransform: layoutTransform,
    );
  }

  @override
  MarkType get markType => MarkType.text;

  @override
  List<MarkTransform> postInferenceTransform() {
    return const [];
  }

  double? effectiveMaxWidthOf(Datum datum) {
    final fixedWidth = validNum(datum.width);
    if (fixedWidth != null) {
      return fixedWidth;
    }
    return validNum(datum.maxWidth) ?? maxWidth;
  }

  double? effectiveMaxHeightOf(Datum datum) {
    final fixedHeight = validNum(datum.height);
    if (fixedHeight != null) {
      return fixedHeight;
    }
    return validNum(datum.maxHeight) ?? maxHeight;
  }

  D? _originOf(LeafElement element) {
    final origin = element.datum.origin;
    return origin is D ? origin : null;
  }

  Num? _resolveDirectNum(Fun3<D, int, Num>? getter, D origin, int index) {
    return getter?.call(origin, index);
  }

  // 在泛型实例内解析回调，避免经由 TextMark<dynamic> 读取窄类型函数
  void _layoutElement(CoreMarkView view, LeafElement node) {
    final mark = this;
    final origin = mark._originOf(node);
    if (origin == null) {
      node.clearAttr();
      return;
    }
    final directX = mark._resolveDirectNum(mark.xFun, origin, node.datum.index);
    final directY = mark._resolveDirectNum(mark.yFun, origin, node.datum.index);
    final encoderX = directX == null ? _pickEncoderPosition(view, node, isX: true) : null;
    final encoderY = directY == null ? _pickEncoderPosition(view, node, isX: false) : null;
    if ((directX == null && encoderX == null) || (directY == null && encoderY == null)) {
      node.clearAttr();
      return;
    }

    final datum = node.datum;
    final index = datum.index;
    final text = datum.getAs<String>(Dim.label) ?? datum.rowDimData(Dim.label)?.toString();
    final align = mark.align?.call(origin, index) ?? Alignment.topLeft;
    final offset = mark.offset?.call(origin, index) ?? Offset.zero;
    final style = mark.style?.call(origin, index) ?? const LabelStyle();

    var attr = node.attr;
    if (attr is! TextLayoutAttr) {
      attr = TextLayoutAttr();
      node.attr = attr;
    }
    attr.x = directX?.resolve(view.width);
    attr.y = directY?.resolve(view.height);
    attr.normalizedX = encoderX;
    attr.normalizedY = encoderY;
    attr.align = align;
    attr.offset = offset;
    attr.style = style;
    attr.text = text;
  }

  Normalized? _pickEncoderPosition(CoreMarkView view, LeafElement node, {required bool isX}) {
    final encoder = isX ? view.xEncoder : view.yEncoder;
    if (encoder == null) {
      return null;
    }
    final pos = PositionPicker.pick(node.datum, view.scaleOf(view.mark, isX ? Dim.x : Dim.y), isX: isX);
    if (pos == null) {
      return null;
    }
    return pos;
  }
}

class TextLayout extends StaticMarkLayout {
  const TextLayout();

  @override
  void layout(CoreMarkView view, List<MarkElement> elements) {
    final mark = view.mark as TextMark;
    for (final element in elements) {
      if (element is LeafElement) {
        mark._layoutElement(view, element);
      }
    }
  }
}

class TextLayoutAttr extends ComposeLayoutAttr {
  String? text;
  Alignment align = Alignment.topLeft;
  Offset offset = Offset.zero;
  LabelStyle style = const LabelStyle();

  @override
  FutureOr<Shape> toShape(MarkView view, MarkElement element, _, _, _) {
    final mark = view.mark as TextMark;
    final datum = (element as LeafElement).datum;
    final position = positionOf(view);
    final text = this.text;
    if (text == null || text.isEmpty || position == null) {
      return EmptyShape();
    }
    final alignPoint = position.translate2(offset);

    return TextShape(
      text: text,
      labelStyle: style,
      maxWidth: mark.effectiveMaxWidthOf(datum),
      maxHeight: mark.effectiveMaxHeightOf(datum),
      alignPoint: alignPoint,
      align: align,
    );
  }
}
