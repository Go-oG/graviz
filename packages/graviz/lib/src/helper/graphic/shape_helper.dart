import 'dart:typed_data';
import 'dart:ui';

import 'package:dart_graph/dart_graph.dart';
import 'package:vector_math/vector_math.dart';

abstract class ShapeHelper {
  ShapeHelper._();

  static Float32List encodeVectors(List<Vector2> list) {
    Float32List fl = Float32List(list.length * 2);
    int i = 0;
    for (var p in list) {
      fl[i] = p.x;
      fl[i + 1] = p.y;
      i += 2;
    }
    return fl;
  }

  static Float32List encodePoints(List<Offset> list) {
    Float32List fl = Float32List(list.length * 2);
    int i = 0;
    for (var p in list) {
      fl[i] = p.dx;
      fl[i + 1] = p.dy;
      i += 2;
    }
    return fl;
  }

  static List<double> adjustDash(List<double> dash) {
    if (dash.isEmpty) {
      return const [];
    }
    final result = List<double>.from(dash);
    if (result.length == 1) {
      result.add(result.first);
    } else if (result.length.isOdd) {
      result.addAll(dash);
    }
    return result;
  }

  static List<List<Offset>> groupVertex(List<Offset?> vertexList) {
    List<List<Offset>> segList = [];
    List<Offset> next = [];
    for (var p in vertexList) {
      if (p == null) {
        if (next.isNotEmpty) {
          segList.add(next);
          next = [];
        }
      } else {
        next.add(p);
      }
    }
    if (next.isNotEmpty) {
      segList.add(next);
    }
    return segList;
  }

  static List<List<Curve>> buildCurves(List<Offset?> vertexList, LineStyle style) {
    List<List<Offset>> segList = groupVertex(vertexList);
    return segList.map((e) => style.apply(e)).toList();
  }

  /// O(N) 无分配判定简单凸多边形（同时校验叉积同号与单调性翻转次数 <= 2，排除多圈自交星形）
  static bool isSimpleConvex(List<Offset> points) {
    final n = points.length;
    if (n < 3) {
      return false;
    }
    var crossSign = 0;
    var xDir = 0;
    var firstXDir = 0;
    var xFlips = 0;
    var yDir = 0;
    var firstYDir = 0;
    var yFlips = 0;

    for (var i = 0; i < n; i++) {
      final p0 = points[i];
      final p1 = points[i + 1 < n ? i + 1 : 0];
      final p2 = points[i + 2 < n ? i + 2 : i + 2 - n];
      final dx1 = p1.dx - p0.dx;
      final dy1 = p1.dy - p0.dy;
      final dx2 = p2.dx - p1.dx;
      final dy2 = p2.dy - p1.dy;
      final cross = dx1 * dy2 - dy1 * dx2;
      if (cross > 1e-12) {
        if (crossSign < 0) return false;
        crossSign = 1;
      } else if (cross < -1e-12) {
        if (crossSign > 0) return false;
        crossSign = -1;
      }
      final curX = dx1 > 0 ? 1 : (dx1 < 0 ? -1 : 0);
      if (curX != 0) {
        if (firstXDir == 0) {
          firstXDir = curX;
          xDir = curX;
        } else if (curX != xDir) {
          xFlips++;
          if (xFlips > 2) return false;
          xDir = curX;
        }
      }
      final curY = dy1 > 0 ? 1 : (dy1 < 0 ? -1 : 0);
      if (curY != 0) {
        if (firstYDir == 0) {
          firstYDir = curY;
          yDir = curY;
        } else if (curY != yDir) {
          yFlips++;
          if (yFlips > 2) return false;
          yDir = curY;
        }
      }
    }
    if (firstXDir != 0 && xDir != firstXDir) {
      xFlips++;
    }
    if (firstYDir != 0 && yDir != firstYDir) {
      yFlips++;
    }
    return crossSign != 0 && xFlips <= 2 && yFlips <= 2;
  }
}
