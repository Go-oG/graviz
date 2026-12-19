import 'dart:math' as math;
import 'dart:typed_data';

/// 形状外圈补一圈零，画布边缘和内部孔洞都参与距离变换
/// 内部坐标（包括分区中心）用补边后的一维下标表示
final class ShapeField {
  final int width;
  final int height;
  int get stride => width + 2;
  final Float64List distance;
  final Int32List labels;
  final parts = <ShapePart>[];
  int area = 0;

  ShapeField(this.width, this.height, bool Function(int x, int y)? mask)
    : distance = Float64List((width + 2) * (height + 2)),
      labels = Int32List((width + 2) * (height + 2)) {
    _transform(mask);
    if (area > 0) {
      _ascend();
      _mergeShallowPeaks();
      _collectParts();
    }
  }

  int index(int x, int y) => (y + 1) * stride + x + 1;
  int xOf(int pixel) => pixel % stride - 1;
  int yOf(int pixel) => pixel ~/ stride - 1;

  // 先沿列求到背景的垂直距离，再逐行求抛物线 (x-i)² + d[i]²
  // 的下包络 每条抛物线至多进栈、出栈一次，复杂度 O(width * height)
  void _transform(bool Function(int, int)? mask) {
    final s = stride;
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        if (mask != null && !mask(x, y)) continue;
        final p = index(x, y);
        distance[p] = distance[p - s] + 1;
        area++;
      }
    }
    if (area == 0) return;
    for (var p = index(width - 1, height - 1); p >= s; p--) {
      distance[p] = math.min(distance[p], distance[p + s] + 1);
    }

    final sites = Int32List(s);
    final starts = Float64List(s);
    final squared = Float64List(s);
    starts[0] = double.negativeInfinity;
    for (var row = s; row <= height * s; row += s) {
      var last = 0;
      for (var x = 1; x < s; x++) {
        final d = distance[row + x];
        squared[x] = d * d;
        double intersection;
        while (true) {
          final i = sites[last];
          intersection =
              (squared[x] - squared[i] + (x - i) * (x + i)) / (2 * (x - i));
          if (intersection > starts[last]) break;
          last--;
        }
        sites[++last] = x;
        starts[last] = intersection;
      }
      var k = 0;
      for (var x = 1; x <= width; x++) {
        while (k < last && starts[k + 1] <= x) {
          k++;
        }
        final dx = x - sites[k];
        distance[row + x] = math.sqrt(dx * dx + squared[sites[k]]);
      }
    }
  }

  // 每个前景像素沿距离场上升到局部极大值 不同连通分量不会互通，
  // 同一非凸分量也可以产生多个中心
  void _ascend() {
    final s = stride;
    final offsets = [-s, s, -1, 1, -s - 1, -s + 1, s - 1, s + 1];
    final queue = Int32List(area);
    var tail = 0;
    for (var p = s; p < distance.length - s; p++) {
      if (distance[p] == 0) continue;
      var best = p;
      for (final delta in offsets) {
        if (distance[p + delta] > distance[best]) best = p + delta;
      }
      if (best != p) {
        labels[p] = best;
        queue[tail++] = p;
      }
    }

    // 平台优先流向最近的上升出口 没有出口的平台只产生一个峰，
    // 取平台上最靠近其质心的像素，避免宽矩形的中心落在一端
    void flood() {
      for (var head = 0; head < tail; head++) {
        final p = queue[head];
        for (final delta in offsets) {
          final q = p + delta;
          if (labels[q] == 0 && distance[q] == distance[p]) {
            labels[q] = p;
            queue[tail++] = q;
          }
        }
      }
    }

    flood();
    for (var p = s; p < distance.length - s; p++) {
      if (distance[p] == 0 || labels[p] != 0) continue;
      labels[p] = p;
      queue[0] = p;
      tail = 1;
      flood();
      var sumX = 0, sumY = 0;
      for (var i = 0; i < tail; i++) {
        sumX += xOf(queue[i]);
        sumY += yOf(queue[i]);
      }
      var center = p;
      var nearest = double.infinity;
      for (var i = 0; i < tail; i++) {
        final dx = xOf(queue[i]) - sumX / tail;
        final dy = yOf(queue[i]) - sumY / tail;
        final d = dx * dx + dy * dy;
        if (d < nearest) {
          center = queue[i];
          nearest = d;
        }
      }
      for (var i = 0; i < tail; i++) {
        labels[queue[i]] = center;
      }
    }
  }

  // 路径压缩，将各条上升路径归并为区域
  int _peak(int root) {
    while (labels[root] != root) {
      labels[root] = labels[labels[root]];
      root = labels[root];
    }
    return root;
  }

  // 斜边和圆弧的像素阶梯会在中轴线上产生密集的浅峰 仅在相邻
  // 区域的鞍点距较低峰不足 1.5 像素，且两峰接近时，合并到较高峰
  void _mergeShallowPeaks() {
    final s = stride;
    final previous = [-1, -s, -s - 1, -s + 1];
    for (var p = s; p < distance.length - s; p++) {
      if (labels[p] == 0) continue;
      var a = _peak(p);
      labels[p] = a;
      for (final delta in previous) {
        final q = p + delta;
        if (labels[q] == 0 || labels[q] == a) continue;
        final b = _peak(q);
        if (a == b) continue;
        final lower = math.min(distance[a], distance[b]);
        if (lower - math.min(distance[p], distance[q]) >= 1.5) continue;
        final dx = xOf(a) - xOf(b), dy = yOf(a) - yOf(b);
        if (dx * dx + dy * dy > math.max(100, lower * lower)) continue;
        if (distance[a] > distance[b] ||
            (distance[a] == distance[b] && a < b)) {
          labels[b] = a;
        } else {
          labels[a] = b;
          a = b;
        }
      }
    }
  }

  void _collectParts() {
    final s = stride;
    final regions = <int, ShapePart>{};
    for (var p = s; p < distance.length - s; p++) {
      if (labels[p] == 0) continue;
      final root = _peak(p);
      labels[p] = root;
      final part = regions[root] ??= ShapePart(root);
      part.area++;
      final dx = xOf(p) - xOf(root), dy = yOf(p) - yOf(root);
      part.radiusSquared = math.max(part.radiusSquared, dx * dx + dy * dy);
    }
    parts.addAll(regions.values);
    parts.sort(
      (a, b) => a.area == b.area
          ? a.center.compareTo(b.center)
          : b.area.compareTo(a.area),
    );
  }
}

final class ShapePart {
  final int center;
  int area = 0;
  int radiusSquared = 0;

  ShapePart(this.center);
}
