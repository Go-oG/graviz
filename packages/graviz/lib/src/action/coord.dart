import 'package:flutter/rendering.dart';
import 'package:graviz/graviz.dart';

sealed class CoordAction implements ChartAction {
  final Coord coord;

  const CoordAction({required this.coord});
}

class CoordScrollAction extends CoordAction {
  final double? scrollX;
  final double? scrollY;
  final bool scrollTo;

  const CoordScrollAction({required super.coord, this.scrollX, this.scrollY, required this.scrollTo});
}

class CoordScrollToDataAction extends CoordAction {
  final AxisDim direction;
  final Normalized data;
  final bool center;

  CoordScrollToDataAction({required super.coord, required this.data, required this.center, required this.direction});
}

class CoordFlingAction extends CoordAction {
  final double xSpeed;
  final double ySpeed;

  CoordFlingAction({required super.coord, this.xSpeed = 0, this.ySpeed = 0});
}

class CoordZoomAction extends CoordAction {
  /// 相对当前横轴缩放值的乘法因子 1 表示保持不变
  final double scaleXDelta;

  /// 相对当前纵轴缩放值的乘法因子 1 表示保持不变
  final double scaleYDelta;

  /// 相对坐标系 windowBox 左上角的缩放焦点
  final Offset localPoint;

  const CoordZoomAction({
    required super.coord,
    required this.scaleXDelta,
    required this.scaleYDelta,
    required this.localPoint,
  });
}

class CoordZoomToRangeAction extends CoordAction {
  final AxisDim direction;
  final NormalizedRange range;

  /// 是否在缩放前扩展当前视口允许的最大缩放倍数
  final bool expandMaxZoom;

  const CoordZoomToRangeAction({
    required super.coord,
    required this.direction,
    required this.range,
    this.expandMaxZoom = false,
  });
}

class CoordIndicatorAction extends CoordAction {
  final List<Indicator>? config;

  final Offset? position;

  CoordIndicatorAction.show({required super.coord, required List<Indicator> this.config, required this.position});

  CoordIndicatorAction.hide({required super.coord}) : position = null, config = null;

  bool isIndicatorDimVisible(AxisDim dim) => config?.any((e) => dim == e.axisDim) ?? false;
}
