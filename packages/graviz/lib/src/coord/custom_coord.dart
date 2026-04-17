import 'dart:ui';

import 'package:graviz/graviz.dart';

class CustomCoord extends Coord {
  CustomCoord({
    super.background,
    super.id,
    super.flingBehavior,
    super.padding,
    super.width,
    super.height,
    super.round,
    super.brush,
    super.toolTip,
    super.transform,
  });

  @override
  CoordType get type => CoordType.custom;

  @override
  CoordView asCoordView(Context context) => CustomCoordView(context, this);

  @override
  Coord copyWith({required String id}) {
    return CustomCoord(
      id: id,
      background: background,
      flingBehavior: flingBehavior,
      padding: padding,
      width: width,
      height: height,
      round: round,
      brush: brush,
      toolTip: toolTip,
      transform: transform,
    );
  }
}

///自定义的坐标系用于承载自定义布局视图
///MarkView 只会存在一个
/// 它不会执行任何转换 所有的布局参数都应该由子类实现
class CustomCoordView extends CoordView<CustomCoord> {
  CustomCoordView(super.context, super.coord);

  @override
  CoordViewport buildCoordViewport() => WorldCamera(viewSize: const Size(10, 10));

  @override
  AxisView<CoordView<Coord>> onBuildAxisView(ScaleBinding binding) {
    if (!binding.isXPos) {
      return NoneAxisView(context, this, binding, dim: AxisDim.y);
    }
    return NoneAxisView(context, this, binding, dim: AxisDim.x);
  }

  @override
  void onLayout(LayoutReason reason, bool changed, Rect bounds) {
    windowBox = Rect.fromLTWH(0, 0, width, height);
    viewport.setViewSize(width <= 0 ? 1 : width, height <= 0 ? 1 : height);
    for (var c in children) {
      if (c is NoneAxisView) {
        if (c.dim == AxisDim.x) {
          c.layout(reason, 0, height, width, height + 1);
        } else {
          c.layout(reason, -1, 0, 0, height);
        }
        continue;
      }
      c.layout(reason, 0, 0, width, height);
    }
  }

  @override
  double onPixelOf(ScaleBinding binding, double normalizedV) => normalizedV;

  @override
  Encoder? encoderOf(Mark mark, Dim dim) {
    if (dim.isXPos) {
      return const NoneEncoder(dim: Dim.x);
    }
    if (dim.isYPos) {
      return const NoneEncoder(dim: Dim.y);
    }
    return context.encodeManager.get(mark, dim);
  }

  @override
  Channel? channelOf(Mark mark, Dim dim) => dim.isPosDim ? null : context.encodeManager.getChannel(mark, dim);

  @override
  Scale? scaleOf(Mark mark, Dim dim) => dim.isPosDim ? null : context.scaleManager.get(mark, encoderOf(mark, dim));

  @override
  Boundary? get paintBoundary => null;

  @override
  List<IndicatorItem> buildIndicatorItems(IndicatorContext ctx, List<IndicatorValue> values) => const [];

  @override
  List<IndicatorValue> resolveIndicatorValues(IndicatorContext ctx) => const [];

  @override
  Size get contentSize => Size(xViewPort.viewSize, yViewPort.viewSize);
}
