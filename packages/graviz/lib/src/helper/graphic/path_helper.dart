import 'dart:math';
import 'dart:typed_data';
import 'dart:ui';

import 'package:graviz/graviz.dart';
import 'package:vector_math/vector_math.dart';

abstract class PathHelper {
  PathHelper._();

  static const double _dashPrecision = 1e-8;

  static Path curvesPath(List<Curve> curves) {
    Path path = Path();
    path.moveTo2(curves.first.start);
    for (var curve in curves) {
      path.cubicTo(curve.c1.x, curve.c1.y, curve.c2.x, curve.c2.y, curve.end.x, curve.end.y);
    }
    if (curves.last.end == curves.first.start) {
      path.close();
    }

    return path;
  }

  ///这个是按照长度百分比计算的
  static Curve? percentCurve(Curve curve, double percent, {int maxIter = 10}) {
    if (percent <= 0.0) {
      return null;
    }
    if (percent >= 1.0) {
      return curve;
    }
    final t = curve.evenSpacer.evenTValueAt(percent, maxIter: maxIter);
    final v = curve.bezier.leftSubcurveAt(t).points.map((e) => Offset(e.x, e.y)).toList();
    return Curve(start: v[0], c1: v[1], c2: v[2], end: v[3]);
  }

  /// 按曲线长度范围截取子曲线
  static Curve? lengthCurve(Curve curve, double start, double end, {int maxIter = 10}) {
    final length = curve.length;
    if (length <= _dashPrecision) {
      return null;
    }
    final from = start.clamp(0.0, length).toDouble();
    final to = end.clamp(0.0, length).toDouble();
    if (to - from <= _dashPrecision) {
      return null;
    }
    if (from <= _dashPrecision && to >= length - _dashPrecision) {
      return curve;
    }
    if (curve.isLine) {
      final lineStart = Offset.lerp(curve.start, curve.end, from / length)!;
      final lineEnd = Offset.lerp(curve.start, curve.end, to / length)!;
      return CurveUtil.ofLine(lineStart, lineEnd);
    }

    final sp = curve.evenSpacer;
    final t1 = from <= _dashPrecision ? 0.0 : sp.evenTValueAt(from / length, maxIter: maxIter);
    final t2 = to >= length - _dashPrecision ? 1.0 : sp.evenTValueAt(to / length, maxIter: maxIter);
    if (t2 - t1 <= _dashPrecision) {
      return null;
    }

    final bezier = t1 <= _dashPrecision
        ? curve.bezier.leftSubcurveAt(t2)
        : t2 >= 1.0 - _dashPrecision
        ? curve.bezier.rightSubcurveAt(t1)
        : curve.bezier.subcurveBetween(t1, t2);
    final points = bezier.points.map((e) => Offset(e.x, e.y)).toList();
    return Curve(start: points[0], c1: points[1], c2: points[2], end: points[3]);
  }

  /// 按曲线长度范围直接追加到 [path]，避免构造临时 [Curve] 与 [Offset]
  ///
  /// [curveLength] 为已知曲线长度，可避免重复计算。
  /// [penX] / [penY] 为当前路径画笔位置（[moveToStart] 为 false 时用于跳过冗余零长度 lineTo）。
  /// 返回追加后的终点坐标；若范围无效返回 null。
  static ({double endX, double endY})? appendLengthCurveToPath(
    Path path,
    Curve curve,
    double start,
    double end, {
    required bool moveToStart,
    double? curveLength,
    double? penX,
    double? penY,
    int maxIter = 10,
  }) {
    final length = curveLength ?? (curve.isLine ? (curve.end - curve.start).distance : curve.length);
    if (length <= _dashPrecision) {
      return null;
    }
    final from = start <= 0.0 ? 0.0 : (start >= length ? length : start);
    final to = end <= 0.0 ? 0.0 : (end >= length ? length : end);
    if (to - from <= _dashPrecision) {
      return null;
    }

    final isFull = from <= _dashPrecision && to >= length - _dashPrecision;
    if (curve.isLine) {
      final p0 = curve.start;
      final p3 = curve.end;
      final double sx;
      final double sy;
      final double ex;
      final double ey;
      if (isFull) {
        sx = p0.dx;
        sy = p0.dy;
        ex = p3.dx;
        ey = p3.dy;
      } else {
        final dx = p3.dx - p0.dx;
        final dy = p3.dy - p0.dy;
        final invLen = 1.0 / length;
        final t1 = from * invLen;
        final t2 = to * invLen;
        sx = p0.dx + dx * t1;
        sy = p0.dy + dy * t1;
        ex = p0.dx + dx * t2;
        ey = p0.dy + dy * t2;
      }
      _moveOrConnect(path, sx, sy, moveToStart, penX, penY);
      path.lineTo(ex, ey);
      return (endX: ex, endY: ey);
    }

    if (isFull) {
      final p0 = curve.start;
      final c1 = curve.c1;
      final c2 = curve.c2;
      final p3 = curve.end;
      _moveOrConnect(path, p0.dx, p0.dy, moveToStart, penX, penY);
      path.cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, p3.dx, p3.dy);
      return (endX: p3.dx, endY: p3.dy);
    }

    final sp = curve.evenSpacer;
    final t1 = from <= _dashPrecision ? 0.0 : sp.evenTValueAt(from / length, maxIter: maxIter);
    final t2 = to >= length - _dashPrecision ? 1.0 : sp.evenTValueAt(to / length, maxIter: maxIter);
    if (t2 - t1 <= _dashPrecision) {
      return null;
    }

    var q0x = curve.start.dx;
    var q0y = curve.start.dy;
    var q1x = curve.c1.dx;
    var q1y = curve.c1.dy;
    var q2x = curve.c2.dx;
    var q2y = curve.c2.dy;
    var q3x = curve.end.dx;
    var q3y = curve.end.dy;

    final splitRight = t2 < 1.0 - _dashPrecision;
    if (splitRight) {
      final ax = q0x + (q1x - q0x) * t2;
      final ay = q0y + (q1y - q0y) * t2;
      final bx = q1x + (q2x - q1x) * t2;
      final by = q1y + (q2y - q1y) * t2;
      final cx = q2x + (q3x - q2x) * t2;
      final cy = q2y + (q3y - q2y) * t2;
      final dx = ax + (bx - ax) * t2;
      final dy = ay + (by - ay) * t2;
      final ex = bx + (cx - bx) * t2;
      final ey = by + (cy - by) * t2;
      final fx = dx + (ex - dx) * t2;
      final fy = dy + (ey - dy) * t2;
      q1x = ax;
      q1y = ay;
      q2x = dx;
      q2y = dy;
      q3x = fx;
      q3y = fy;
    }

    if (t1 > _dashPrecision) {
      final u = splitRight ? t1 / t2 : t1;
      final ax = q0x + (q1x - q0x) * u;
      final ay = q0y + (q1y - q0y) * u;
      final bx = q1x + (q2x - q1x) * u;
      final by = q1y + (q2y - q1y) * u;
      final cx = q2x + (q3x - q2x) * u;
      final cy = q2y + (q3y - q2y) * u;
      final dx = ax + (bx - ax) * u;
      final dy = ay + (by - ay) * u;
      final ex = bx + (cx - bx) * u;
      final ey = by + (cy - by) * u;
      final fx = dx + (ex - dx) * u;
      final fy = dy + (ey - dy) * u;
      q0x = fx;
      q0y = fy;
      q1x = ex;
      q1y = ey;
      q2x = cx;
      q2y = cy;
    }

    _moveOrConnect(path, q0x, q0y, moveToStart, penX, penY);
    path.cubicTo(q1x, q1y, q2x, q2y, q3x, q3y);
    return (endX: q3x, endY: q3y);
  }

  static void _moveOrConnect(
    Path path,
    double sx,
    double sy,
    bool moveToStart,
    double? penX,
    double? penY,
  ) {
    if (moveToStart) {
      path.moveTo(sx, sy);
    } else if (penX == null || penY == null) {
      path.lineTo(sx, sy);
    } else {
      final dx = sx - penX;
      final dy = sy - penY;
      if (dx * dx + dy * dy > _dashPrecision * _dashPrecision) {
        path.lineTo(sx, sy);
      }
    }
  }

  /// 按长度步长采样曲线，返回采样点及其在曲线内的长度偏移。
  static List<({Offset position, double length})> sampleCurve(Curve curve, {double step = 1}) {
    if (step <= 0) {
      throw ArgumentError.value(step, "step", "must be positive");
    }
    if (curve.isLine) {
      return _sampleLineCurve(curve, step);
    }
    final length = curve.length;
    if (length <= _dashPrecision) {
      return [(position: curve.start, length: 0.0)];
    }

    final sp = curve.evenSpacer;
    final result = <({Offset position, double length})>[(position: curve.start, length: 0.0)];
    double cursor = step;
    while (cursor < length) {
      final p = sp.pointAtLength(cursor);
      result.add((position: Offset(p.x, p.y), length: cursor));
      cursor += step;
    }
    result.add((position: curve.end, length: length));
    return result;
  }

  ///直线段无需数值积分与 LUT，按线性插值采样即可
  ///
  ///采样点沿直线等比分布，任意密度连接后与原线段重合；
  ///限制单段最多 64 个采样点，避免长直线产生无意义的密集采样。
  static List<({Offset position, double length})> _sampleLineCurve(Curve curve, double step) {
    final length = (curve.end - curve.start).distance;
    if (length <= _dashPrecision) {
      return [(position: curve.start, length: 0.0)];
    }
    final lineStep = max(step, length / 64);
    final result = <({Offset position, double length})>[(position: curve.start, length: 0.0)];
    double cursor = lineStep;
    while (cursor < length) {
      final t = cursor / length;
      result.add((position: Offset.lerp(curve.start, curve.end, t)!, length: cursor));
      cursor += lineStep;
    }
    result.add((position: curve.end, length: length));
    return result;
  }

  ///给定线段端点[start] [end],和当前线段开始位置在整个线段的累积位置 [startLenOffset]，
  /// 以及dash 和 dash总长度，以及当前线段终止位置[lenT], `[0,1]`
  ///求返回所有的实线端点
  static List<Offset> dashLine(Offset start, Offset end, double startLenOffset, List<double> dashList, double lenT) {
    final resultList = <Offset>[];
    _appendDashLine(resultList, start, end, startLenOffset, dashList, lenT);
    return resultList;
  }

  static Path? dashPath(List<PathMetric> pathMetrics, double startLenOffset, List<double> dashList, double t) {
    if (t <= 0) {
      return null;
    }
    final dashTotal = _validateDashList(dashList);
    final path = Path();
    final totalLength = pathMetrics.sum((e) => e.length).toDouble();
    final maxLength = totalLength * t.clamp(0.0, 1.0).toDouble();
    if (maxLength <= 0) {
      return path;
    }

    final state = _dashStateAt(startLenOffset, dashList, dashTotal);
    double consumedLength = 0;
    for (final metric in pathMetrics) {
      final metricLen = metric.length;
      if (metricLen <= 0) continue;
      double metricCursor = 0;
      while (metricCursor < metricLen && consumedLength < maxLength) {
        final drawLen = min(state.remaining, min(metricLen - metricCursor, maxLength - consumedLength));
        if (drawLen <= _dashPrecision) {
          break;
        }
        if (state.index.isEven) {
          path.addPath(metric.extractPath(metricCursor, metricCursor + drawLen), Offset.zero);
        }
        metricCursor += drawLen;
        consumedLength += drawLen;
        _consumeDash(state, dashList, drawLen);
      }
    }
    return path;
  }

  static List<Vector2>? dashCurve(
    Curve curve,
    double startLenOffset,
    List<double> dashList,
    double curveLenT, {
    double sampleStep = 1,
  }) {
    if (curveLenT <= 0) return null;
    final dashTotal = _validateDashList(dashList);
    if (sampleStep <= 0) {
      throw ArgumentError.value(sampleStep, "sampleStep", "must be positive");
    }

    final maxDrawLen = curve.length * curveLenT.clamp(0.0, 1.0);
    if (maxDrawLen <= 0) return null;
    final state = _dashStateAt(startLenOffset, dashList, dashTotal);
    final lookUpTable = curve.evenSpacer;
    final segList = <Vector2>[];
    double cursor = 0;
    while (cursor < maxDrawLen) {
      final drawLen = min(state.remaining, maxDrawLen - cursor);
      if (drawLen <= _dashPrecision) {
        break;
      }
      if (state.index.isEven) {
        segList.addAll(discretizeCurve(curve, cursor, cursor + drawLen, lookUpTable, step: sampleStep));
      }
      cursor += drawLen;
      _consumeDash(state, dashList, drawLen);
    }
    return segList;
  }

  static List<Vector2> discretizeCurve(Curve curve, double start, double end, EvenSpacer2 sp, {double step = 1}) {
    if (step <= 0) {
      throw ArgumentError.value(step, "step", "must be positive");
    }
    final stop = min(end, curve.length);
    if (stop <= start) {
      return const [];
    }
    final ol = <Vector2>[];
    double cursor = max(0, start);
    while (cursor < stop) {
      final next = min(cursor + step, stop);
      final s = sp.pointAtLength(cursor);
      final e = sp.pointAtLength(next);
      cursor = next;
      ol.add(s);
      ol.add(e);
    }
    return ol;
  }

  static List<DoubleRange> dashRanges(double totalLength, List<double> dashList, {double startLenOffset = 0}) {
    if (dashList.isEmpty || totalLength <= 0) {
      return const [];
    }
    final dashTotal = _validateDashList(dashList);
    final result = <DoubleRange>[];
    final state = _dashStateAt(startLenOffset, dashList, dashTotal);
    double cursor = 0;
    while (cursor < totalLength - _dashPrecision) {
      final len = min(state.remaining, totalLength - cursor);
      if (len <= _dashPrecision) {
        break;
      }
      if (state.index.isEven) {
        result.add(DoubleRange(cursor, cursor + len));
      }
      cursor += len;
      _consumeDash(state, dashList, len);
    }
    return result;
  }

  static List<DoubleRange> intersectRanges(
    List<DoubleRange> left,
    List<DoubleRange> right, {
    double precision = _dashPrecision,
  }) {
    if (left.isEmpty || right.isEmpty) {
      return const [];
    }
    final result = <DoubleRange>[];
    int i = 0;
    int j = 0;
    while (i < left.length && j < right.length) {
      final a = left[i];
      final b = right[j];
      final start = max(a.start, b.start);
      final end = min(a.end, b.end);
      if (end - start > precision) {
        result.add(DoubleRange(start, end));
      }
      if (a.end < b.end) {
        i += 1;
      } else {
        j += 1;
      }
    }
    return result;
  }

  static Float32List buildDashPolygon(List<Offset> vertexList, List<double> dash) {
    final dashTotal = _validateDashList(dash);
    final resultList = <Offset>[];
    double startLenOffset = 0;
    for (int i = 0; i < vertexList.length - 1; i++) {
      final start = vertexList[i];
      final end = vertexList[i + 1];
      final segLength = (end - start).distance;
      if (segLength == 0) {
        continue;
      }
      _appendDashLine(resultList, start, end, startLenOffset, dash, 1, dashTotal: dashTotal);
      startLenOffset += segLength;
    }
    return ShapeHelper.encodePoints(resultList);
  }

  static void _appendDashLine(
    List<Offset> result,
    Offset start,
    Offset end,
    double startLenOffset,
    List<double> dashList,
    double lenT, {
    double? dashTotal,
  }) {
    if (lenT <= 0) {
      return;
    }
    final total = dashTotal ?? _validateDashList(dashList);
    final dx = end.dx - start.dx;
    final dy = end.dy - start.dy;
    final segLen = sqrt(dx * dx + dy * dy);
    if (segLen == 0) {
      return;
    }

    final maxCursor = segLen * lenT.clamp(0.0, 1.0).toDouble();
    final state = _dashStateAt(startLenOffset, dashList, total);
    double cursor = 0;
    while (cursor < maxCursor) {
      final drawLen = min(state.remaining, maxCursor - cursor);
      if (drawLen <= _dashPrecision) {
        break;
      }
      if (state.index.isEven) {
        result.add(Offset.lerp(start, end, cursor / segLen)!);
        result.add(Offset.lerp(start, end, (cursor + drawLen) / segLen)!);
      }
      cursor += drawLen;
      _consumeDash(state, dashList, drawLen);
    }
  }

  static double _validateDashList(List<double> dashList) {
    if (dashList.isEmpty) {
      throw ArgumentError.value(dashList, "dashList", "must not be empty");
    }
    double total = 0;
    for (final dash in dashList) {
      if (dash <= 0 || !dash.isFinite) {
        throw ArgumentError.value(dashList, "dashList", "must contain positive finite values");
      }
      total += dash;
    }
    return total;
  }

  static _DashState _dashStateAt(double startLenOffset, List<double> dashList, double dashTotal) {
    if (startLenOffset <= 0) {
      return _DashState(0, dashList.first);
    }
    final phase = startLenOffset % dashTotal;
    if (phase <= _dashPrecision || dashTotal - phase <= _dashPrecision) {
      return _DashState(0, dashList.first);
    }

    double cursor = 0;
    for (int i = 0; i < dashList.length; i++) {
      final next = cursor + dashList[i];
      if (phase < next - _dashPrecision) {
        return _DashState(i, next - phase);
      }
      if ((phase - next).abs() <= _dashPrecision) {
        final nextIndex = (i + 1) % dashList.length;
        return _DashState(nextIndex, dashList[nextIndex]);
      }
      cursor = next;
    }
    return _DashState(0, dashList.first);
  }

  static void _consumeDash(_DashState state, List<double> dashList, double length) {
    if (state.remaining - length > _dashPrecision) {
      state.remaining -= length;
      return;
    }
    state.index = (state.index + 1) % dashList.length;
    state.remaining = dashList[state.index];
  }
}

final class _DashState {
  int index;
  double remaining;

  _DashState(this.index, this.remaining);
}
