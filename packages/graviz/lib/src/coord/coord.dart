import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:graviz/graviz.dart';

enum CoordType {
  grid,
  polar,
  theta,
  helix,
  radar,
  parallel,
  calendar,
  custom
  ;

  bool get isGrid => this == grid;

  bool get isPolar => this == CoordType.polar || this == CoordType.radar;

  bool get isTheta => this == CoordType.theta;

  bool get isRadar => this == CoordType.radar;

  bool get isParallel => this == CoordType.parallel;

  bool get isCalendar => this == CoordType.calendar;

  bool get isCustom => this == CoordType.custom;

  bool get isHelix => this == CoordType.helix;
}

abstract class Coord {
  late final String id;
  final List<AxisSpec> axisStyles;
  final Color? background;
  final Brush? brush;
  final Tooltip? toolTip;
  final EdgeInsets padding;
  final SizeParams width;
  final SizeParams height;
  final FlingBehavior flingBehavior;
  final bool round;

  List<CoordTransform> transform;

  Coord({
    this.brush,
    this.toolTip,
    this.background,
    this.transform = const [],
    this.padding = EdgeInsets.zero,
    this.width = const SizeParams.match(),
    this.height = const SizeParams.match(),
    this.flingBehavior = FlingBehavior.none,
    this.axisStyles = const [],
    this.round = false,
    String? id,
  }) {
    this.id = id == null || id.isEmpty ? IdUtil.randomId() : id;
  }

  CoordType get type;

  bool get isTransposed => false;

  CoordView asCoordView(Context context);

  Coord copyWith({required String id});

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Coord && runtimeType == other.runtimeType && id == other.id && type == other.type;

  @override
  int get hashCode => Object.hash(id, type);
}

abstract class CoordApi<T extends Coord> extends ViewGroupNode with EncodeMixin, DisposerMixin {
  final T coord;

  ///存每个坐标系自身默认追加的变换
  @protected
  final List<CoordTransform> defaultActionList = [];

  late final viewport = buildCoordViewport();

  Viewport get xViewPort => viewport.x;

  Viewport get yViewPort => viewport.y;

  Viewport viewportOf(AxisDim visualAxis) => visualAxis.isX ? xViewPort : yViewPort;

  /// 坐标系是否交换逻辑横纵轴对应的屏幕方向
  bool get isTransposed => coord.isTransposed;

  /// 将数据轴映射为实际显示方向的视觉轴
  /// 默认保持轴方向不变 转置坐标系可重写此方法交换轴方向
  AxisDim visualAxisOf(AxisDim dataAxis) => dataAxis;

  /// 将视觉轴反向映射为对应的数据轴
  AxisDim dataAxisOf(AxisDim visualAxis) {
    return visualAxisOf(AxisDim.x) == visualAxis ? AxisDim.x : AxisDim.y;
  }

  /// 根据位置编码绑定确定其所属的数据轴
  AxisDim dataAxisOfBinding(ScaleBinding binding) => binding.isXPos ? AxisDim.x : AxisDim.y;

  /// 根据位置编码绑定确定其经过坐标系映射后的视觉轴
  AxisDim visualAxisOfBinding(ScaleBinding binding) => visualAxisOf(dataAxisOfBinding(binding));

  /// 获取数据轴经过坐标系映射后实际使用的视觉视口
  Viewport dataViewportOf(AxisDim dataAxis) => viewportOf(visualAxisOf(dataAxis));

  /// 将按数据轴顺序存储的归一化位置转换为按视觉轴顺序存储的位置
  /// 输入的 dx 和 dy 分别表示数据 x 轴和数据 y 轴
  NormalizedOffset visualPositionOfData(NormalizedOffset position) {
    if (visualAxisOf(AxisDim.x) == AxisDim.x) {
      return position;
    }
    return NormalizedOffset(position.dy, position.dx);
  }

  /// 将按视觉轴顺序存储的归一化位置转换为按数据轴顺序存储的位置
  /// 输入的 dx 和 dy 分别表示视觉 x 轴和视觉 y 轴
  NormalizedOffset dataPositionOfVisual(NormalizedOffset position) {
    if (dataAxisOf(AxisDim.x) == AxisDim.x) {
      return position;
    }
    return NormalizedOffset(position.dy, position.dx);
  }

  CoordApi(super.context, this.coord) {
    final padding = coord.padding;
    layoutParams = LayoutParams(
      coord.width,
      coord.height,
      leftPadding: padding.left,
      topPadding: padding.top,
      rightPadding: padding.right,
      bottomPadding: padding.bottom,
    );
  }

  ///存储坐标系中孩子的绘制区域，它不包含坐标轴的缩放倍数
  ///它实际等于坐标系大小减去 padding
  ///在某些坐标系中它还不会包含坐标轴的区域 例如 笛卡尔坐标系
  Rect windowBox = const Rect.fromLTRB(0, 0, 0, 0);

  /// 坐标系内容区域的总尺寸（含滚动/缩放后的完整逻辑尺寸）
  /// 在可滚动的图表中，[contentSize] 可能远大于 [viewSize]
  Size get contentSize;

  /// 不允许修改坐标系的滚动量
  @nonVirtual
  @override
  double get scrollX => 0;

  @nonVirtual
  @override
  set scrollX(double v) {}

  @nonVirtual
  @override
  double get scrollY => 0;

  @nonVirtual
  @override
  set scrollY(double v) {}

  @override
  Clipper? get clipper => null;

  String get id => coord.id;

  CoordType get coordType => coord.type;

  @protected
  Viewport buildViewport(AxisDim axisDim) => FiniteViewport(viewSize: 10);

  @override
  void dispose() {
    viewport.dispose();
    super.dispose();
  }

  @protected
  CoordViewport buildCoordViewport() {
    return CoordViewport(x: buildViewport(AxisDim.x), y: buildViewport(AxisDim.y));
  }

  ///==========内容坐标和世界坐标相互转换之间方法

  Offset contentToView(Offset point) => viewport.contentToView(point);

  Offset viewToContent(Offset point) => viewport.viewToContent(point);

  Rect contentToViewRect(Rect rect) => viewport.contentToViewRect(rect);

  Rect viewToContentRect(Rect rect) => viewport.viewToContentRect(rect);

  Rect get visibleContentRect => viewport.visibleContentRect;

  Offset get contentScale => viewport.contentScale;

  Offset get contentTranslation => viewport.contentTranslation;

  bool get hasUnboundedContent => viewport.hasUnboundedContent;

  bool viewportChangeNeedsLayout(CoordViewportEvent event) => viewport.needsLayout(event);

  ///===============绘制======================
  @override
  void onDrawBackground(Canvas2 canvas) {
    Color color = coord.background ?? context.option.theme.plotBackground;
    if (color.a.equal(0)) {
      return;
    }

    final paint = PaintCacher.colorPaint;
    paint.color = color;
    canvas.drawRect(Rect.fromLTWH(0, 0, width, height), paint);
  }

  ///=============坐标相关Api===================================

  ///将单一维度归一化坐标映射到像素坐标
  @nonVirtual
  double pixelOf(ScaleBinding binding, Normalized v, {bool transform = true}) {
    final encoder = binding.encoder;
    final bool isX = encoder.dim.isX;
    var inputX = isX ? v : Normalized.half;
    var inputY = isX ? Normalized.half : v;
    if (transform) {
      final transformed = applyCoordTransform(binding, inputX, binding, inputY);
      inputX = transformed.dx;
      inputY = transformed.dy;
    }
    final value = isX ? onPixelOf(binding, inputX) : onPixelOf(binding, inputY);
    if (!coord.round) {
      return value;
    }
    return value.roundToDouble();
  }

  ///将归一化坐标映射到像素坐标
  ///默认 应用所有的transform
  @nonVirtual
  Offset pixelPosOf(
    ScaleBinding xBinding,
    Normalized rawX,
    ScaleBinding yBinding,
    Normalized rawY, {
    bool transform = true,
  }) {
    if (transform) {
      final result = applyCoordTransform(xBinding, rawX, yBinding, rawY);
      rawX = result.dx;
      rawY = result.dy;
    }
    final offset = onPixelPosOf(xBinding, rawX, yBinding, rawY);
    if (!coord.round) {
      return offset;
    }
    return Offset(offset.x.roundToDouble(), offset.y.roundToDouble());
  }

  @protected
  NormalizedOffset applyCoordTransform(ScaleBinding xEncoder, Normalized rawX, ScaleBinding yEncoder, Normalized rawY) {
    Normalized nx = rawX;
    Normalized ny = rawY;
    for (final action in defaultActionList) {
      final result = action.apply(this, xEncoder, nx, yEncoder, ny);
      nx = result.dx;
      ny = result.dy;
    }
    for (final action in coord.transform) {
      final result = action.apply(this, xEncoder, nx, yEncoder, ny);
      nx = result.dx;
      ny = result.dy;
    }
    return NormalizedOffset(nx, ny);
  }

  ///给定最终的归一化坐标点将其转为像素点
  @protected
  Offset onPixelPosOf(ScaleBinding xBinding, Normalized x, ScaleBinding yBinding, Normalized y) {
    final xPixel = onPixelOf(xBinding, x);
    final yPixel = onPixelOf(yBinding, y);
    if (visualAxisOfBinding(xBinding) == AxisDim.x) {
      return Offset(xPixel, yPixel);
    }
    return Offset(yPixel, xPixel);
  }

  ///将最终的单一归一化值转为坐标位置
  @protected
  double onPixelOf(ScaleBinding binding, Normalized normalizedV);

  ///解析指定维度用于绘制的归一化区间
  NormalizedRange resolveNormalizedRange(ScaleBinding encoder, Normalized start, Normalized end) {
    return NormalizedRange(start, end);
  }

  NormalizedOffset normalizeOf(
    ScaleBinding xBinding,
    double pixelX,
    ScaleBinding yBinding,
    double pixelY, {
    bool includeScroll = false,
  }) {
    final visual = NormalizedOffset(
      Normalized(xViewPort.normalizeOf(pixelX, includeScroll: includeScroll)),
      Normalized(yViewPort.normalizeOf(pixelY, includeScroll: includeScroll)),
    );
    final data = dataPositionOfVisual(visual);
    return invertCoordTransform(xBinding, data.dx, yBinding, data.dy);
  }

  @protected
  NormalizedOffset invertCoordTransform(ScaleBinding xBinding, Normalized x, ScaleBinding yBinding, Normalized y) {
    Normalized nx = x;
    Normalized ny = y;

    for (final action in coord.transform.reversed) {
      final result = action.invert(this, xBinding, nx, yBinding, ny);
      nx = result.dx;
      ny = result.dy;
    }

    for (final action in defaultActionList.reversed) {
      final result = action.invert(this, xBinding, nx, yBinding, ny);
      nx = result.dx;
      ny = result.dy;
    }

    return NormalizedOffset(nx, ny);
  }

  Offset coordLocalToViewLocal(Offset local) {
    return local - windowBox.topLeft;
  }
}
