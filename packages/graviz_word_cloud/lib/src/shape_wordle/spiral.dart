import 'dart:math' as math;

import 'distance_field.dart';

/// 每个分区的候选中心只计算一次，缩放重排时也可以重复使用
final class SpiralSearch {
  final ShapeField field;
  final ShapePart part;

  SpiralSearch(this.field, this.part);

  late final List<int> core = _trace(shapeAware: true);
  late final List<int> marginal = _trace(shapeAware: false);

  List<int> _trace({required bool shapeAware}) {
    final center = part.center;
    final cx = field.xOf(center), cy = field.yOf(center);
    final points = <int>[center];
    var x = cx.toDouble(), y = cy.toDouble();
    var theta = 0.0;
    final limit = math.min(50000, part.area * 2);
    // 对大图自适应调节普通螺旋的采样间隔，避免达到步数上限时只搜到中心。
    final spacing = math.max(
      1.0,
      math.sqrt(part.radiusSquared / (1.8 * limit)),
    );
    for (var step = 0; step < limit; step++) {
      if (shapeAware) {
        final p = field.index(x.round(), y.round());
        if (field.distance[p] == 0) break;
        final (dx, dy) = _advance(p, x - cx, y - cy);
        x += dx;
        y += dy;
      } else {
        // 边缘词使用普通阿基米德螺旋，近似等弧长采样。
        final m = 0.65 * spacing;
        theta += math.min(math.pi / 4, 1.5 * spacing / math.max(1, m * theta));
        final radius = m * theta;
        if (radius * radius > part.radiusSquared + 1) break;
        x = cx + radius * math.cos(theta);
        y = cy + radius * math.sin(theta);
      }
      final ix = x.round(), iy = y.round();
      if (ix < 0 || ix >= field.width || iy < 0 || iy >= field.height) {
        if (shapeAware) break;
        continue;
      }
      final p = field.index(ix, iy);
      if (field.labels[p] == center && p != points.last) points.add(p);
    }
    return points;
  }

  // ShapeWordle 式 (5)、(6)。距离向形状内部递增，故外法线取负梯度。
  // 用中心差分求 Hessian，等值线的曲率为 |TᵀHT| / |∇φ|。
  (double, double) _advance(int p, double rx, double ry) {
    const m = 1.0;
    const dEta = math.pi / 5;
    final f = field.distance;
    final s = field.stride;
    final gx = (f[p + 1] - f[p - 1]) / 2;
    final gy = (f[p + s] - f[p - s]) / 2;
    final length = math.sqrt(gx * gx + gy * gy);
    final r = math.max(1.0, math.sqrt(rx * rx + ry * ry));
    if (rx == 0 && ry == 0) return (1, 0);

    // 中轴线上梯度可能为零，沿相对起点的径向继续。
    final nx = length < 1e-6 ? rx / r : -gx / length;
    final ny = length < 1e-6 ? ry / r : -gy / length;
    final xx = f[p + 1] + f[p - 1] - 2 * f[p];
    final yy = f[p + s] + f[p - s] - 2 * f[p];
    final xy = (f[p + s + 1] - f[p + s - 1] - f[p - s + 1] + f[p - s - 1]) / 4;
    final bend = (ny * ny * xx - 2 * nx * ny * xy + nx * nx * yy).abs();
    final radius = length < 1e-6 ? r : length / math.max(bend, 1e-6);
    final tangent = (radius * dEta).clamp(0.5, 1.5);
    final normal = m * tangent / r;
    return (normal * nx - tangent * ny, normal * ny + tangent * nx);
  }
}
