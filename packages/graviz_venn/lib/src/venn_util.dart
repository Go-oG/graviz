import 'dart:math';

import 'config.dart';
import 'model.dart';

const _kSmall = 1e-10;

abstract class VennUtil {
  static double intersectionArea(List<VennCircle> circles, [VennStats? stats]) {
    List<VennPoint> intersectionPoints = getIntersectionPoints(circles);
    List<VennPoint> innerPoints = intersectionPoints
        .where((p) => containedInCircles(p, circles))
        .toList();
    double arcArea = 0;
    double polygonArea = 0;
    List<VennArc> arcs = [];
    if (innerPoints.length > 1) {
      var center = getCenter(innerPoints);
      for (int i = 0; i < innerPoints.length; ++i) {
        var p = innerPoints[i];
        p.angle = atan2(p.x - center.x, p.y - center.y);
      }
      innerPoints.sort((a, b) => b.angle.compareTo(a.angle));

      var p2 = innerPoints[innerPoints.length - 1];
      for (int i = 0; i < innerPoints.length; ++i) {
        var p1 = innerPoints[i];
        polygonArea += (p2.x + p1.x) * (p1.y - p2.y);

        VennPoint midPoint = VennPoint((p1.x + p2.x) / 2, (p1.y + p2.y) / 2);
        VennArc? arc;

        for (var j = 0; j < p1.parentIndex.length; ++j) {
          if (p2.parentIndex.contains(p1.parentIndex[j])) {
            VennCircle circle = circles[p1.parentIndex[j]];
            double a1 = atan2(p1.x - circle.x, p1.y - circle.y);
            double a2 = atan2(p2.x - circle.x, p2.y - circle.y);

            var angleDiff = (a2 - a1);
            if (angleDiff < 0) {
              angleDiff += 2 * pi;
            }
            double a = a2 - angleDiff / 2;
            double width = distance(
              midPoint,
              VennPoint(
                circle.x + circle.radius * sin(a),
                circle.y + circle.radius * cos(a),
              ),
            );

            if (width > circle.radius * 2) {
              width = circle.radius * 2;
            }

            if ((arc == null) || (arc.width > width)) {
              arc = VennArc(circle, width, p1, p2);
            }
          }
        }

        if (arc != null) {
          arcs.add(arc);
          arcArea += circleArea(arc.circle.radius, arc.width);
          p2 = p1;
        }
      }
    } else {
      var smallest = circles[0];
      for (int i = 1; i < circles.length; ++i) {
        if (circles[i].radius < smallest.radius) {
          smallest = circles[i];
        }
      }

      bool disjoint = false;
      for (int i = 0; i < circles.length; ++i) {
        if (distance(circles[i], smallest) >
            (smallest.radius - circles[i].radius).abs()) {
          disjoint = true;
          break;
        }
      }

      if (disjoint) {
        arcArea = polygonArea = 0;
      } else {
        arcArea = smallest.radius * smallest.radius * pi;

        final arc = VennArc(
          smallest,
          smallest.radius * 2,
          VennPoint(smallest.x, smallest.y + smallest.radius),
          VennPoint(smallest.x - _kSmall, smallest.y + smallest.radius),
        );
        arcs.add(arc);
      }
    }

    polygonArea /= 2;
    if (stats != null) {
      stats.area = arcArea + polygonArea;
      stats.arcArea = arcArea;
      stats.polygonArea = polygonArea;
      stats.arcs = arcs;
      stats.innerPoints = innerPoints;
      stats.intersectionPoints = intersectionPoints;
    }
    return arcArea + polygonArea;
  }

  static bool containedInCircles(VennPoint point, List<VennCircle> circles) {
    for (var i = 0; i < circles.length; ++i) {
      if (distance(point, circles[i]) > circles[i].radius + _kSmall) {
        return false;
      }
    }
    return true;
  }

  static List<VennPoint> getIntersectionPoints(List<VennCircle> circles) {
    List<VennPoint> ret = [];
    for (var i = 0; i < circles.length; ++i) {
      for (var j = i + 1; j < circles.length; ++j) {
        List<VennPoint> intersect = circleCircleIntersection(
          circles[i],
          circles[j],
        );
        for (var k = 0; k < intersect.length; ++k) {
          final p = intersect[k];
          p.parentIndex = [i, j];
          ret.add(p);
        }
      }
    }
    return ret;
  }

  static double circleArea(double r, double width) {
    return r * r * acos(1 - width / r) -
        (r - width) * sqrt(width * (2 * r - width));
  }

  static double distance(VennPoint p1, VennPoint p2) {
    return sqrt((p1.x - p2.x) * (p1.x - p2.x) + (p1.y - p2.y) * (p1.y - p2.y));
  }

  static double circleOverlap(double r1, double r2, double d) {
    // no overlap
    if (d >= r1 + r2) {
      return 0;
    }

    // completely overlapped
    if (d <= (r1 - r2).abs()) {
      return pi * min(r1, r2) * min(r1, r2);
    }

    var w1 = r1 - (d * d - r2 * r2 + r1 * r1) / (2 * d),
        w2 = r2 - (d * d - r1 * r1 + r2 * r2) / (2 * d);

    return circleArea(r1, w1) + circleArea(r2, w2);
  }

  static List<VennPoint> circleCircleIntersection(
    VennCircle p1,
    VennCircle p2,
  ) {
    var d = distance(p1, p2), r1 = p1.radius, r2 = p2.radius;

    if ((d >= (r1 + r2)) || (d <= (r1 - r2).abs())) {
      return [];
    }

    var a = (r1 * r1 - r2 * r2 + d * d) / (2 * d),
        h = sqrt(r1 * r1 - a * a),
        x0 = p1.x + a * (p2.x - p1.x) / d,
        y0 = p1.y + a * (p2.y - p1.y) / d,
        rx = -(p2.y - p1.y) * (h / d),
        ry = -(p2.x - p1.x) * (h / d);
    return [VennPoint(x0 + rx, y0 - ry), VennPoint(x0 - rx, y0 + ry)];
  }

  static VennPoint getCenter(List<VennPoint> points) {
    double x = 0;
    double y = 0;
    for (var i = 0; i < points.length; ++i) {
      x += points[i].x;
      y += points[i].y;
    }
    x /= points.length;
    y /= points.length;
    return VennPoint(x, y);
  }

  static List<double> zeros(int x) => List.filled(x, 0);

  static List<List<double>> zerosM(int x, int y) {
    return List.generate(x, (_) => List.filled(y, 0.0));
  }

  static double dot<T extends num>(List<T> a, List<T> b) {
    double ret = 0;
    for (int i = 0; i < a.length; ++i) {
      ret += a[i] * b[i];
    }
    return ret;
  }

  static double norm2<T extends num>(List<T> a) {
    return sqrt(dot(a, a));
  }

  static void scale<T extends num>(List<double> ret, List<T> value, num c) {
    for (int i = 0; i < value.length; ++i) {
      ret[i] = (value[i] * c).toDouble();
    }
  }

  static List<double> scale2(List<num> src, double scale) {
    return src.map((v) => v * scale).toList();
  }

  static void weightedSum(
    List<double> ret,
    double w1,
    List<double> v1,
    double w2,
    List<double> v2,
  ) {
    for (int j = 0; j < ret.length; ++j) {
      ret[j] = w1 * v1[j] + w2 * v2[j];
    }
  }

  static void gemv(List<double> output, List<List<double>> A, List<double> x) {
    for (int i = 0; i < output.length; ++i) {
      output[i] = dot(A[i], x);
    }
  }

  static double bisect(
    double Function(double v) f,
    double a,
    double b,
    VennConfig config,
  ) {
    final maxIterations = config.maxIterations;
    final tolerance = config.tolerance;
    final fA = f(a);
    final fB = f(b);
    double delta = b - a;

    if (fA * fB > 0) {
      throw 'Initial bisect points must have opposite signs';
    }

    if (fA == 0) return a;
    if (fB == 0) return b;

    for (int i = 0; i < maxIterations; ++i) {
      delta /= 2;
      final mid = a + delta;
      final fMid = f(mid);

      if (fMid * fA >= 0) {
        a = mid;
      }
      if ((delta).abs() < tolerance || fMid == 0) {
        return mid;
      }
    }
    return a + delta;
  }
}
