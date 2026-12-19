import 'dart:math';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:graviz/graviz.dart';

import '../../core/runtime.dart';
import '../../core/static_layout.dart';
import 'hex.dart';

///正六边形布局
/// https://www.redblobgames.com/grids/hexagons/implementation.html#rounding
typedef HexbinRuntime<D> = GraphLayoutRuntime<D, D, HexBinAttr, NoneLayoutAttr>;

abstract class HexBinLayout<D>
    extends StaticGraphLayout<D, D, HexBinAttr, NoneLayoutAttr> {
  static const double _sqrt3 = 1.7320508;
  static const _pointy = _Orientation(
    _sqrt3,
    _sqrt3 / 2.0,
    0.0,
    3.0 / 2.0,
    _sqrt3 / 3.0,
    -1.0 / 3.0,
    0.0,
    2.0 / 3.0,
    Angle.radians(pi * 0.5),
  );
  static const _flat = _Orientation(
    3.0 / 2.0,
    0.0,
    _sqrt3 / 2.0,
    _sqrt3,
    2.0 / 3.0,
    0.0,
    -1.0 / 3.0,
    _sqrt3 / 3.0,
    Angle.zero,
  );

  final Offset center;
  final bool flat;
  final bool ignoreNull;
  final double radius;

  // ///Hex(0,0,0)的位置
  Offset _zeroCenter = Offset.zero;

  Offset get zeroCenter => _zeroCenter;

  HexBinLayout({
    this.radius = 24,
    this.flat = false,
    this.ignoreNull = true,
    this.center = const Offset(0.5, 0.5),
  });

  Offset hexToPixel(Offset zeroCenter, Hex h, Size size, bool flat) {
    _Orientation M = flat ? _flat : _pointy;
    double x = (M.f0 * h.q + M.f1 * h.r) * size.width;
    double y = (M.f2 * h.q + M.f3 * h.r) * size.height;
    return Offset(x + zeroCenter.dx, y + zeroCenter.dy);
  }

  Hex pixelToHex(Offset zeroCenter, Offset offset, bool flat) {
    _Orientation M = flat ? _flat : _pointy;
    Point pt = Point(
      (offset.dx - zeroCenter.dx) / radius,
      (offset.dy - zeroCenter.dy) / radius,
    );
    double qt = M.b0 * pt.x + M.b1 * pt.y;
    double rt = M.b2 * pt.x + M.b3 * pt.y;
    double st = -qt - rt;
    return Hex.round(qt, rt, st);
  }

  @override
  bool get isDynamicLayout => false;

  @override
  NoneLayoutAttr buildEdgeAttr(Edge<D> edge) => NoneLayoutAttr.none;

  @override
  HexBinAttr buildVertexAttr(ele, Vertex<D> vertex) => HexBinAttr();

  @nonVirtual
  @override
  void onLayout(CoreMarkView view, covariant HexbinRuntime<D> dr, _) {
    final viewSize = view.size;
    final width = viewSize.width;
    final height = viewSize.height;
    final params = HexbinParams(center, width, height, radius.toDouble(), flat);
    final hexMap = onLayoutPosition(dr, AnimationType.layout, params);

    final angleOffset = params.flat ? _flat.angle : _pointy.angle;
    final layoutCenter = zeroPosition(params);
    _zeroCenter = layoutCenter;

    final cellSize = Size.square(radius);
    dr.data.vertexIterator.each((data, i) {
      final hex = hexMap[data];
      if (hex == null) {
        if (ignoreNull) {
          return;
        }
        throw StateError(
          'Can not find hex layout result for vertex(${data.id}).',
        );
      }
      final result = dr[data];
      final center = hexToPixel(layoutCenter, hex, cellSize, params.flat);
      result.x = center.dx;
      result.y = center.dy;
      result.r = radius;
      result.angleOffset = angleOffset;
      result.hex = hex;
    });
  }

  Map<Vertex<D>, Hex> onLayoutPosition(
    HexbinRuntime<D> runtime,
    AnimationType type,
    HexbinParams params,
  );

  ///计算Hex(0，0，0)节点的中心位置(其它节点需要根据该节点位置来计算当前位置)
  ///子类可以复写该方法实现不同的位置中心
  Offset zeroPosition(HexbinParams params) {
    var center = params.center;
    return Offset(center.dx * params.width, center.dy * params.height);
  }
}

class _Orientation {
  final double f0;
  final double f1;
  final double f2;
  final double f3;
  final double b0;
  final double b1;
  final double b2;
  final double b3;
  final Angle angle;

  const _Orientation(
    this.f0,
    this.f1,
    this.f2,
    this.f3,
    this.b0,
    this.b1,
    this.b2,
    this.b3,
    this.angle,
  );
}

class HexBinAttr extends LayoutAttr {
  double r = 0;
  double x = 0;
  double y = 0;
  Hex hex = Hex(0, 0, 0);
  Angle angleOffset = Angle.zero;

  HexBinAttr();

  @override
  Shape toShape(view, ele, shapeType, lineStyle, List<double> dash) =>
      PositiveShape(
        center: Offset(x, y),
        radius: r,
        sideCount: 6,
        rotate: angleOffset,
      );
}

class HexbinParams {
  final Offset center;
  final double width;
  final double height;
  final double radius;

  bool flat;

  HexbinParams(this.center, this.width, this.height, this.radius, this.flat);
}
